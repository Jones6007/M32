`default_nettype none

module tb_m32_soc_uart;
    localparam MEM_WORDS = 4096;
    localparam TIMEOUT_CYCLES = 5000;

    reg clk;
    reg rst_n;
    integer idx;
    integer cycle;
    integer retire_count;
    integer hex_words;
    integer hex_last_word;
    integer data_hex_words;
    integer data_hex_last_word;
    integer data_base_word;
    integer max_cycles;
    integer timeout_cycles;
    reg bench_active;
    reg bench_seen;
    integer bench_start_cycle;
    integer bench_stop_cycle;
    integer bench_start_retire;
    integer bench_stop_retire;
    reg [1023:0] hex_path;
    reg [1023:0] data_hex_path;
    reg [1023:0] test_name;
    reg [1023:0] vcd_path;

    wire uart_tx_valid;
    wire [7:0] uart_tx_data;
    wire sim_pass_valid;
    wire [31:0] sim_pass_value;
    wire trap;
    wire [31:0] trap_pc;
    wire [31:0] trap_instr;
    wire [31:0] trap_cause;

    m32_soc_top #(
        .MEM_WORDS(MEM_WORDS),
        .MEM_ADDR_MSB(13)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .uart_tx_valid(uart_tx_valid),
        .uart_tx_data(uart_tx_data),
        .uart_tx_ready(1'b1),
        .sim_pass_valid(sim_pass_valid),
        .sim_pass_value(sim_pass_value),
        .trap(trap),
        .trap_pc(trap_pc),
        .trap_instr(trap_instr),
        .trap_cause(trap_cause)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    initial begin
        for (idx = 0; idx < MEM_WORDS; idx = idx + 1) begin
            dut.itcm.mem[idx] = 32'h0000_0013;
            dut.dtcm.mem[idx] = 32'b0;
        end

        hex_path = "build/sw/uart_hello.hex";
        data_hex_path = "";
        test_name = "uart_hello";
        if (!$value$plusargs("hex=%s", hex_path)) begin
            hex_path = "build/sw/uart_hello.hex";
        end
        if (!$value$plusargs("data_hex=%s", data_hex_path)) begin
            data_hex_path = "";
        end
        if (!$value$plusargs("test=%s", test_name)) begin
            test_name = "uart_hello";
        end
        hex_words = MEM_WORDS;
        if (!$value$plusargs("hex_words=%d", hex_words)) begin
            hex_words = MEM_WORDS;
        end
        hex_last_word = hex_words - 1;
        data_hex_words = 0;
        if (!$value$plusargs("data_hex_words=%d", data_hex_words)) begin
            data_hex_words = 0;
        end
        data_hex_last_word = data_hex_words - 1;
        data_base_word = 0;
        if (!$value$plusargs("data_base_word=%d", data_base_word)) begin
            data_base_word = 0;
        end
        max_cycles = -1;
        if (!$value$plusargs("max_cycles=%d", max_cycles)) begin
            max_cycles = -1;
        end
        timeout_cycles = TIMEOUT_CYCLES;
        if (!$value$plusargs("timeout_cycles=%d", timeout_cycles)) begin
            timeout_cycles = TIMEOUT_CYCLES;
        end
        vcd_path = "";
        if ($value$plusargs("vcd=%s", vcd_path)) begin
            $dumpfile(vcd_path);
            $dumpvars(0, tb_m32_soc_uart);
            $display("VCD: %0s", vcd_path);
        end

        $display("RUN: %0s hex=%0s", test_name, hex_path);
        $readmemh(hex_path, dut.itcm.mem, 0, hex_last_word);
        if (data_hex_words > 0) begin
            $display("DATA: %0s base_word=%0d", data_hex_path, data_base_word);
            $readmemh(data_hex_path, dut.dtcm.mem,
                      data_base_word, data_base_word + data_hex_last_word);
        end

        rst_n = 1'b0;
        cycle = 0;
        retire_count = 0;
        bench_active = 0;
        bench_seen = 0;
        bench_start_cycle = 0;
        bench_stop_cycle = 0;
        bench_start_retire = 0;
        bench_stop_retire = 0;
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
    end

    always @(posedge clk) begin
        if (rst_n) begin
            cycle <= cycle + 1;
            if (dut.core.retire_valid) begin
                retire_count <= retire_count + 1;
            end

            if (uart_tx_valid) begin
                $write("%c", uart_tx_data);
            end

            if (dut.mem_sel && dut.dmem_we && (dut.dmem_addr == 32'h8004_0fe0)) begin
                bench_active <= 1;
                bench_seen <= 1;
                bench_start_cycle <= cycle;
                bench_start_retire <= retire_count;
                $display("\nBENCH_START: cycle=%0d retire=%0d", cycle, retire_count);
            end

            if (dut.mem_sel && dut.dmem_we && (dut.dmem_addr == 32'h8004_0fe4)) begin
                bench_active <= 0;
                bench_stop_cycle <= cycle;
                bench_stop_retire <= retire_count;
                $display("\nBENCH_STOP: cycle=%0d retire=%0d", cycle, retire_count);
                $display("BENCH_CPI: cycles=%0d retired=%0d cpi_x1000=%0d",
                         cycle - bench_start_cycle, retire_count - bench_start_retire,
                         (retire_count == bench_start_retire) ? 0 :
                         (((cycle - bench_start_cycle) * 1000) /
                          (retire_count - bench_start_retire)));
            end

            if (sim_pass_valid) begin
                if (sim_pass_value == 32'h0000_0001) begin
                    if ((max_cycles >= 0) && (cycle > max_cycles)) begin
                        $display("\nFAIL: %0s completed in %0d cycles, exceeds max_cycles=%0d",
                                 test_name, cycle, max_cycles);
                        $fatal(1);
                    end
                    if (bench_seen) begin
                        $display("\nPASS: %0s completed in %0d cycles total_retired=%0d",
                                 test_name, cycle, retire_count);
                    end else begin
                        $display("\nPASS: %0s completed in %0d cycles", test_name, cycle);
                    end
                    $finish;
                end else begin
                    $display("\nFAIL: magic value 0x%08x", sim_pass_value);
                    $fatal(1);
                end
            end

            if (trap) begin
                $display("\nFAIL: trap cause=%0d pc=0x%08x instr=0x%08x",
                         trap_cause, trap_pc, trap_instr);
                $fatal(1);
            end

            if (cycle > timeout_cycles) begin
                $display("\nFAIL: timeout pc=0x%08x idex_valid=%0d idex_pc=0x%08x wb_valid=%0d wb_pc=0x%08x",
                         dut.core.if_pc_q, dut.core.idex_valid_q, dut.core.idex_pc_q,
                         dut.core.wb_valid_q, dut.core.wb_pc_q);
                $fatal(1);
            end
        end
    end
endmodule

`default_nettype wire
