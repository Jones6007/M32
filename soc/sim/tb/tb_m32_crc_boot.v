`default_nettype none

module tb_m32_crc_boot;
    localparam MEM_WORDS = 65536;
    localparam ROM_WORDS = 2048;
    localparam TCM_WORDS = 4096;
    localparam TIMEOUT_CYCLES = 3000000;

    reg clk;
    reg rst_n;
    integer idx;
    integer cycle;
    integer hex_words;
    integer hex_last_word;
    integer timeout_cycles;
    integer expect_badcrc;
    reg xip_exec_test;
    reg [31:0] expect_marker;
    reg [1023:0] boot_hex_path;
    reg [1023:0] test_name;
    integer ok_index;
    integer fail_index;
    integer xip_read_count;
    integer trace_xip;
    reg seen_crc_ok;
    reg seen_crc_fail;

    wire uart_tx_valid;
    wire [7:0] uart_tx_data;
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
    wire [3:0] spi_dq_i;
    wire spi_sck_o;
    wire flash_rst_no;
    wire jtag_tdo;
    wire [15:0] uart_clks_per_bit;

    /* verilator lint_off UNUSEDSIGNAL */
    wire [7:0] unused_gpio_out = gpio_out;
    wire [7:0] unused_gpio_oe = gpio_oe;
    wire unused_flash_rst_no = flash_rst_no;
    wire unused_jtag_tdo = jtag_tdo;
    wire [15:0] unused_uart_clks_per_bit = uart_clks_per_bit;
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
        .uart_rx_valid(1'b0),
        .uart_rx_data(8'b0),
        .uart_rx_error(1'b0),
        .uart_clks_per_bit(uart_clks_per_bit),
        .gpio_in(8'h00),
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

    m32_spi_flash_model flash (
        .spi_cs_no(spi_cs_no),
        .spi_sck_o(spi_sck_o),
        .spi_dq_o(spi_dq_o),
        .spi_dq_oe(spi_dq_oe),
        .spi_dq_i(spi_dq_i)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    function [7:0] crc_ok_char;
        input integer pos;
        begin
            case (pos)
                0: crc_ok_char = "B";
                1: crc_ok_char = "O";
                2: crc_ok_char = "O";
                3: crc_ok_char = "T";
                4: crc_ok_char = ":";
                5: crc_ok_char = " ";
                6: crc_ok_char = "C";
                7: crc_ok_char = "R";
                8: crc_ok_char = "C";
                9: crc_ok_char = " ";
                10: crc_ok_char = "O";
                default: crc_ok_char = "K";
            endcase
        end
    endfunction

    function [7:0] crc_fail_char;
        input integer pos;
        begin
            case (pos)
                0: crc_fail_char = "B";
                1: crc_fail_char = "O";
                2: crc_fail_char = "O";
                3: crc_fail_char = "T";
                4: crc_fail_char = ":";
                5: crc_fail_char = " ";
                6: crc_fail_char = "C";
                7: crc_fail_char = "R";
                8: crc_fail_char = "C";
                9: crc_fail_char = " ";
                10: crc_fail_char = "F";
                11: crc_fail_char = "A";
                12: crc_fail_char = "I";
                default: crc_fail_char = "L";
            endcase
        end
    endfunction

    task update_uart_match;
        input [7:0] ch;
        begin
            if (ch == crc_ok_char(ok_index)) begin
                if (ok_index == 11) begin
                    seen_crc_ok <= 1'b1;
                    ok_index <= 0;
                end else begin
                    ok_index <= ok_index + 1;
                end
            end else begin
                ok_index <= (ch == crc_ok_char(0)) ? 1 : 0;
            end

            if (ch == crc_fail_char(fail_index)) begin
                if (fail_index == 13) begin
                    seen_crc_fail <= 1'b1;
                    fail_index <= 0;
                end else begin
                    fail_index <= fail_index + 1;
                end
            end else begin
                fail_index <= (ch == crc_fail_char(0)) ? 1 : 0;
            end
        end
    endtask

    initial begin
        for (idx = 0; idx < MEM_WORDS; idx = idx + 1) begin
            dut.dmem_bram.mem[idx] = 32'b0;
        end
        for (idx = 0; idx < ROM_WORDS; idx = idx + 1) begin
            dut.boot_rom.mem[idx] = 32'h0000_0013;
        end
        for (idx = 0; idx < TCM_WORDS; idx = idx + 1) begin
            dut.u_cluster.itcm.mem[idx] = 32'h0000_0013;
            dut.u_cluster.dtcm.mem[idx] = 32'b0;
        end

        boot_hex_path = "build/sw/m32_crc_flash_boot.hex";
        test_name = "crc_boot";
        if (!$value$plusargs("hex=%s", boot_hex_path)) begin
            boot_hex_path = "build/sw/m32_crc_flash_boot.hex";
        end
        if (!$value$plusargs("test=%s", test_name)) begin
            test_name = "crc_boot";
        end
        hex_words = ROM_WORDS;
        if (!$value$plusargs("hex_words=%d", hex_words)) begin
            hex_words = ROM_WORDS;
        end
        if (hex_words > ROM_WORDS) begin
            hex_words = ROM_WORDS;
        end
        hex_last_word = hex_words - 1;
        timeout_cycles = TIMEOUT_CYCLES;
        if (!$value$plusargs("timeout_cycles=%d", timeout_cycles)) begin
            timeout_cycles = TIMEOUT_CYCLES;
        end
        expect_badcrc = 0;
        if (!$value$plusargs("expect_badcrc=%d", expect_badcrc)) begin
            expect_badcrc = 0;
        end
        expect_marker = (expect_badcrc != 0) ? 32'hdead_0004 : 32'h0000_0001;
        xip_exec_test = (test_name == "xip_exec");
        ok_index = 0;
        fail_index = 0;
        xip_read_count = 0;
        trace_xip = 0;
        if (!$value$plusargs("trace_xip=%d", trace_xip)) begin
            trace_xip = 0;
        end
        seen_crc_ok = 1'b0;
        seen_crc_fail = 1'b0;

        $display("RUN: %0s boot_hex=%0s", test_name, boot_hex_path);
        $readmemh(boot_hex_path, dut.boot_rom.mem, 0, hex_last_word);

        rst_n = 1'b0;
        cycle = 0;
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
    end

    always @(posedge clk) begin
        if (rst_n) begin
            cycle <= cycle + 1;

            if (uart_tx_valid) begin
                $write("%c", uart_tx_data);
                update_uart_match(uart_tx_data);
            end

            if ((trace_xip != 0) && dut.spi_xip_axi_rvalid && dut.spi_xip_axi_rready && (xip_read_count < 16)) begin
                $display("\nXIP_READ[%0d]: addr=0x%08x data=0x%08x",
                         xip_read_count, dut.spi_xip_axi_araddr, dut.spi_xip_axi_rdata);
                xip_read_count <= xip_read_count + 1;
            end

            if (sim_pass_valid) begin
                if (xip_exec_test != 0) begin
                    $display("\nXIP_EXEC_MARKER: 0x%08x", sim_pass_value);
                end else begin
                    $display("\nCRC_BOOT_MARKER: 0x%08x", sim_pass_value);
                end
                if ((sim_pass_value & 32'hffff_ff00) == 32'h0000_b000) begin
                    // CRC boot ROM progress marker (0xb0xx): mark(0xb004+idx)
                    // fires once per copied segment, so multi-segment flash
                    // images (e.g. TCM: .text->ITCM, .rodata/.data->DTCM) emit
                    // b004, b005, ... before the application runs. Ignore them.
                end else if (sim_pass_value != expect_marker) begin
                    $display("FAIL: expected marker 0x%08x", expect_marker);
                    $fatal(1);
                end else if (trap) begin
                    $display("FAIL: trap coincident with pass marker cause=%0d", trap_cause);
                    $fatal(1);
                end else if (xip_exec_test != 0) begin
                    $display("PASS: xip_exec marker=0x%08x cycles=%0d", sim_pass_value, cycle);
                    $finish;
                end else if ((expect_badcrc == 0) && !seen_crc_ok) begin
                    $display("FAIL: expected UART BOOT: CRC OK");
                    $fatal(1);
                end else if ((expect_badcrc != 0) && !seen_crc_fail) begin
                    $display("FAIL: expected UART BOOT: CRC FAIL");
                    $fatal(1);
                end else begin
                    if (expect_badcrc == 0) begin
                        $display("PASS: crc_boot_valid marker=0x%08x cycles=%0d", sim_pass_value, cycle);
                    end else begin
                        $display("PASS: crc_boot_badcrc marker=0x%08x cycles=%0d", sim_pass_value, cycle);
                    end
                    $finish;
                end
            end

            if (trap) begin
                $display("\nFAIL: trap cause=%0d pc=0x%08x instr=0x%08x",
                         trap_cause, trap_pc, trap_instr);
                $fatal(1);
            end

            if (cycle > timeout_cycles) begin
                $display("\nFAIL: timeout pc=0x%08x if_ar=0x%08x xip_arvalid=%0d xip_arready=%0d",
                         dut.u_cluster.core.if_pc_q, dut.ifetch_axi_araddr,
                         dut.spi_xip_axi_arvalid, dut.spi_xip_axi_arready);
                $fatal(1);
            end
        end
    end
endmodule

`default_nettype wire
