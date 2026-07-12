`default_nettype none

module tb_m32_soc_axi_uart;
    localparam MEM_WORDS = 65536;
    localparam ROM_WORDS = 2048;
    localparam TCM_WORDS = 4096;
    localparam TIMEOUT_CYCLES = 12000;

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
    integer itcm_hex_words;
    integer itcm_hex_last_word;
    integer itcm_base_word;
    integer dtcm_hex_words;
    integer dtcm_hex_last_word;
    integer dtcm_base_word;
    integer max_cycles;
    integer timeout_cycles;
    integer uart_irq_test;
    integer uart_inject_only;
    integer uart_inject_index;
    integer uart_echo_index;
    integer uart_inject_gap;
    integer uart_irq_seen_mcause;
    integer uart_irq_seen_claim1;
    reg bench_active;
    reg bench_seen;
    integer bench_start_cycle;
    integer bench_stop_cycle;
    integer bench_start_retire;
    integer bench_stop_retire;
    reg [1023:0] hex_path;
    reg [1023:0] data_hex_path;
    reg [1023:0] itcm_hex_path;
    reg [1023:0] dtcm_hex_path;
    reg [1023:0] test_name;

    wire uart_tx_valid;
    wire [7:0] uart_tx_data;
    reg uart_rx_valid;
    reg [7:0] uart_rx_data;
    reg [7:0] gpio_in;
    wire [7:0] gpio_out;
    wire [7:0] gpio_oe;
    wire sim_pass_valid;
    wire [31:0] sim_pass_value;
    wire trap;
    wire [31:0] trap_pc;
    wire [31:0] trap_instr;
    wire [31:0] trap_cause;
    wire spi_cs_no;
    wire [3:0] spi_dq_o;
    wire [3:0] spi_dq_oe;
    wire [3:0] spi_dq_i = 4'hf;
    wire spi_sck_o;
    wire flash_rst_no;
    wire jtag_tdo;
    wire [15:0] uart_clks_per_bit;
    /* verilator lint_off UNUSEDSIGNAL */
    wire [15:0] unused_uart_clks_per_bit = uart_clks_per_bit;
    wire unused_spi_cs_no = spi_cs_no;
    wire [3:0] unused_spi_dq_o = spi_dq_o;
    wire [3:0] unused_spi_dq_oe = spi_dq_oe;
    wire unused_spi_sck_o = spi_sck_o;
    wire unused_flash_rst_no = flash_rst_no;
    wire unused_jtag_tdo = jtag_tdo;
    /* verilator lint_on UNUSEDSIGNAL */

    m32_soc_axi_top #(
        .ROM_WORDS(2048),
        .ROM_ADDR_MSB(12),
        .TCM_WORDS(TCM_WORDS),
        .TCM_ADDR_MSB(13),
        .BRAM_WORDS(MEM_WORDS),
        .BRAM_ADDR_MSB(17)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .uart_tx_valid(uart_tx_valid),
        .uart_tx_data(uart_tx_data),
        .uart_tx_ready(1'b1),
        .uart_rx_valid(uart_rx_valid),
        .uart_rx_data(uart_rx_data),
        .uart_rx_error(1'b0),
        .uart_clks_per_bit(uart_clks_per_bit),
        .gpio_in(gpio_in),
        .gpio_out(gpio_out),
        .gpio_oe(gpio_oe),
        .sim_pass_valid(sim_pass_valid),
        .sim_pass_value(sim_pass_value),
        .trap(trap),
        .trap_pc(trap_pc),
        .trap_instr(trap_instr),
        .trap_cause(trap_cause),
        .spi_cs_no(spi_cs_no),
        .spi_dq_o(spi_dq_o),
        .spi_dq_oe(spi_dq_oe),
        .spi_dq_i(spi_dq_i),
        .spi_sck_o(spi_sck_o),
        .flash_rst_no(flash_rst_no),
        .jtag_tck(1'b0),
        .jtag_tms(1'b1),
        .jtag_tdi(1'b0),
        .jtag_tdo(jtag_tdo)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    initial begin
        for (idx = 0; idx < MEM_WORDS; idx = idx + 1) begin
            dut.dmem_bram.mem[idx] = 32'b0;
        end
        for (idx = 0; idx < ROM_WORDS; idx = idx + 1) begin
            dut.boot_rom.mem[idx] = 32'h0000_0013;
        end
        for (idx = 0; idx < TCM_WORDS; idx = idx + 1) begin
            dut.itcm.mem[idx] = 32'h0000_0013;
            dut.dtcm.mem[idx] = 32'b0;
        end

        hex_path = "build/sw/uart_hello.hex";
        data_hex_path = "";
        itcm_hex_path = "";
        dtcm_hex_path = "";
        test_name = "uart_hello_axi";
        gpio_in = 8'h3c;
        if (!$value$plusargs("hex=%s", hex_path)) begin
            hex_path = "build/sw/uart_hello.hex";
        end
        if (!$value$plusargs("data_hex=%s", data_hex_path)) begin
            data_hex_path = "";
        end
        if (!$value$plusargs("itcm_hex=%s", itcm_hex_path)) begin
            itcm_hex_path = "";
        end
        if (!$value$plusargs("dtcm_hex=%s", dtcm_hex_path)) begin
            dtcm_hex_path = "";
        end
        if (!$value$plusargs("test=%s", test_name)) begin
            test_name = "uart_hello_axi";
        end
        hex_words = ROM_WORDS;
        if (!$value$plusargs("hex_words=%d", hex_words)) begin
            hex_words = ROM_WORDS;
        end
        if (hex_words > ROM_WORDS) begin
            hex_words = ROM_WORDS;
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
        itcm_hex_words = 0;
        if (!$value$plusargs("itcm_hex_words=%d", itcm_hex_words)) begin
            itcm_hex_words = 0;
        end
        itcm_hex_last_word = itcm_hex_words - 1;
        itcm_base_word = 0;
        if (!$value$plusargs("itcm_base_word=%d", itcm_base_word)) begin
            itcm_base_word = 0;
        end
        dtcm_hex_words = 0;
        if (!$value$plusargs("dtcm_hex_words=%d", dtcm_hex_words)) begin
            dtcm_hex_words = 0;
        end
        dtcm_hex_last_word = dtcm_hex_words - 1;
        dtcm_base_word = 0;
        if (!$value$plusargs("dtcm_base_word=%d", dtcm_base_word)) begin
            dtcm_base_word = 0;
        end
        max_cycles = -1;
        if (!$value$plusargs("max_cycles=%d", max_cycles)) begin
            max_cycles = -1;
        end
        timeout_cycles = TIMEOUT_CYCLES;
        if (!$value$plusargs("timeout_cycles=%d", timeout_cycles)) begin
            timeout_cycles = TIMEOUT_CYCLES;
        end
        uart_irq_test = 0;
        if (!$value$plusargs("uart_irq_test=%d", uart_irq_test)) begin
            uart_irq_test = 0;
        end
        uart_inject_only = 0;
        if (!$value$plusargs("uart_inject_only=%d", uart_inject_only)) begin
            uart_inject_only = 0;
        end
        uart_inject_index = 0;
        uart_echo_index = 0;
        uart_inject_gap = 0;
        uart_irq_seen_mcause = 0;
        uart_irq_seen_claim1 = 0;
        uart_rx_valid = 1'b0;
        uart_rx_data = 8'b0;

        $display("RUN: %0s hex=%0s", test_name, hex_path);
        $readmemh(hex_path, dut.boot_rom.mem, 0, hex_last_word);
        if (data_hex_words > 0) begin
            $display("DATA: %0s base_word=%0d", data_hex_path, data_base_word);
            $readmemh(data_hex_path, dut.dmem_bram.mem,
                      data_base_word, data_base_word + data_hex_last_word);
        end
        if (itcm_hex_words > 0) begin
            $display("ITCM: %0s base_word=%0d", itcm_hex_path, itcm_base_word);
            $readmemh(itcm_hex_path, dut.itcm.mem,
                      itcm_base_word, itcm_base_word + itcm_hex_last_word);
        end
        if (dtcm_hex_words > 0) begin
            $display("DTCM: %0s base_word=%0d", dtcm_hex_path, dtcm_base_word);
            $readmemh(dtcm_hex_path, dut.dtcm.mem,
                      dtcm_base_word, dtcm_base_word + dtcm_hex_last_word);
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
            if (uart_irq_test != 0) begin
                if (dut.core.csr_mcause_q == 32'h8000_000b) begin
                    uart_irq_seen_mcause <= 1;
                end
                if (dut.plic.claimed_q[1]) begin
                    uart_irq_seen_claim1 <= 1;
                end
            end

            if (uart_tx_valid) begin
                $write("%c", uart_tx_data);
                if (uart_irq_test != 0) begin
                    case (uart_echo_index)
                        0: begin
                            if (uart_tx_data != 8'h41) begin
                                $display("\nFAIL: UART ISR echo[0] expected 0x41 got 0x%02x", uart_tx_data);
                                $fatal(1);
                            end
                        end
                        1: begin
                            if (uart_tx_data != 8'h35) begin
                                $display("\nFAIL: UART ISR echo[1] expected 0x35 got 0x%02x", uart_tx_data);
                                $fatal(1);
                            end
                        end
                        2: begin
                            if (uart_tx_data != 8'h0a) begin
                                $display("\nFAIL: UART ISR echo[2] expected 0x0a got 0x%02x", uart_tx_data);
                                $fatal(1);
                            end
                        end
                        default: begin
                            $display("\nFAIL: unexpected extra UART ISR echo 0x%02x", uart_tx_data);
                            $fatal(1);
                        end
                    endcase
                    uart_echo_index <= uart_echo_index + 1;
                end
            end

            uart_rx_valid <= 1'b0;
            if (((uart_irq_test != 0) || (uart_inject_only != 0)) && (uart_inject_index < 3)) begin
                if (uart_inject_gap != 0) begin
                    uart_inject_gap <= uart_inject_gap - 1;
                end else if (cycle > 200) begin
                    uart_rx_valid <= 1'b1;
                    case (uart_inject_index)
                        0: uart_rx_data <= 8'h41;
                        1: uart_rx_data <= 8'h35;
                        default: uart_rx_data <= 8'h0a;
                    endcase
                    $display("\nUART_IRQ_INJECT: index=%0d data=0x%02x cycle=%0d",
                             uart_inject_index, uart_inject_index == 0 ? 8'h41 :
                             (uart_inject_index == 1 ? 8'h35 : 8'h0a), cycle);
                    uart_inject_index <= uart_inject_index + 1;
                    uart_inject_gap <= 20;
                end
            end

            if (dut.dmem_valid && dut.dmem_ready && dut.dmem_we && (dut.dmem_addr == 32'h8004_0fe0)) begin
                bench_active <= 1;
                bench_seen <= 1;
                bench_start_cycle <= cycle;
                bench_start_retire <= retire_count;
                $display("\nBENCH_START: cycle=%0d retire=%0d", cycle, retire_count);
            end

            if (dut.dmem_valid && dut.dmem_ready && dut.dmem_we && (dut.dmem_addr == 32'h8004_0fe4)) begin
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
                    if ((uart_irq_test != 0) && (uart_echo_index != 3)) begin
                        $display("\nFAIL: UART ISR pass before all echoes, saw %0d", uart_echo_index);
                        $fatal(1);
                    end
                    if ((uart_irq_test != 0) && (uart_irq_seen_mcause == 0)) begin
                        $display("\nFAIL: UART ISR pass without mcause 0x8000000b observation");
                        $fatal(1);
                    end
                    if ((uart_irq_test != 0) && (uart_irq_seen_claim1 == 0)) begin
                        $display("\nFAIL: UART ISR pass without PLIC claim source 1 observation");
                        $fatal(1);
                    end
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
                $display("CSR: mstatus=0x%08x mie=0x%08x mip=0x%08x mtvec=0x%08x mepc=0x%08x mcause=0x%08x",
                         dut.core.csr_mstatus_q, dut.core.csr_mie_q, dut.core.csr_mip_view,
                         dut.core.csr_mtvec_q, dut.core.csr_mepc_q, dut.core.csr_mcause_q);
                $display("CLINT: msip=0x%08x mtimecmp=0x%016x mtime=0x%016x timer_irq=%0d software_irq=%0d",
                         dut.clint.msip_q, dut.clint.mtimecmp_q, dut.clint.mtime_q,
                         dut.timer_irq, dut.software_irq);
                $display("UART_IRQ: rx_count=%0d ier=0x%0x irq=%0d plic_pending=0x%08x plic_enable=0x%08x plic_ext=%0d ext_irq=%0d",
                         dut.uart.uart.rx_count, dut.uart.uart.ier, dut.uart.irq,
                         dut.plic.pending_q, dut.plic.enable_q, dut.plic.external_irq, dut.external_irq);
                $display("IF_AXI: araddr=0x%08x arvalid=%0d arready=%0d rvalid=%0d rready=%0d resp=0x%0x sel=%0d err=%0d",
                         dut.ifetch_axi_araddr, dut.ifetch_axi_arvalid, dut.ifetch_axi_arready,
                         dut.ifetch_axi_rvalid, dut.ifetch_axi_rready, dut.ifetch_axi_rresp,
                         dut.ifetch_resp_sel, dut.ifetch_err_valid);
                $display("BRAM_ARB: out=%0d grant=%0d s0_arv=%0d s0_arr=%0d s1_arv=%0d s1_arr=%0d m_arv=%0d m_arr=%0d m_rv=%0d m_rr=%0d",
                         dut.bram_read_arb.outstanding, dut.bram_read_arb.grant_sel,
                         dut.ifetch_bram_axi_arvalid, dut.ifetch_bram_axi_arready,
                         dut.dbram_axi_arvalid, dut.dbram_axi_arready,
                         dut.bram_axi_arvalid, dut.bram_axi_arready,
                         dut.bram_axi_rvalid, dut.bram_axi_rready);
                $display("LSU: state=%0d req_valid=%0d req_ready=%0d addr=0x%08x we=%0d resp_valid=%0d resp_ready=%0d resp_err=%0d",
                         dut.lsu_axi.state, dut.dmem_valid, dut.dmem_ready, dut.dmem_addr, dut.dmem_we,
                         dut.dmem_resp_valid, dut.dmem_resp_ready, dut.dmem_resp_err);
                $fatal(1);
            end
        end
    end
endmodule

`default_nettype wire
