`default_nettype none

module tb_m32_soc_axi_debug;
    localparam MEM_WORDS = 65536;
    localparam ROM_WORDS = 2048;
    localparam TCM_WORDS = 4096;

    localparam [4:0] IR_IDCODE = 5'h01;
    localparam [4:0] IR_DTMCS = 5'h10;
    localparam [4:0] IR_DMI = 5'h11;
    localparam [31:0] EXPECTED_IDCODE = 32'h04d3_2db3;

    localparam [6:0] DMI_DATA0 = 7'h04;
    localparam [6:0] DMI_DATA1 = 7'h05;
    localparam [6:0] DMI_DMCONTROL = 7'h10;
    localparam [6:0] DMI_DMSTATUS = 7'h11;
    localparam [6:0] DMI_ABSTRACTCS = 7'h16;
    localparam [6:0] DMI_COMMAND = 7'h17;
    localparam [6:0] DMI_SBCS = 7'h38;
    localparam [6:0] DMI_SBADDRESS0 = 7'h39;
    localparam [6:0] DMI_SBDATA0 = 7'h3c;

    localparam [1:0] DMI_OP_NOP = 2'b00;
    localparam [1:0] DMI_OP_READ = 2'b01;
    localparam [1:0] DMI_OP_WRITE = 2'b10;
    localparam [1:0] DMI_RESP_SUCCESS = 2'b00;
    localparam [1:0] DMI_RESP_BUSY = 2'b11;

    localparam [31:0] DMCONTROL_DMACTIVE = 32'h0000_0001;
    localparam [31:0] DMCONTROL_RESUMEREQ = 32'h4000_0000;
    localparam [31:0] DMCONTROL_HALTREQ = 32'h8000_0000;
    localparam [31:0] ACCESS_REG_WRITE_X1 = 32'h0023_1001;
    localparam [31:0] ACCESS_REG_READ_X1 = 32'h0022_1001;
    localparam [31:0] ACCESS_REG_READ_MISA = 32'h0022_0301;
    localparam [31:0] ACCESS_REG_READ_DCSR = 32'h0022_07b0;
    localparam [31:0] ACCESS_REG_WRITE_DCSR = 32'h0023_07b0;
    localparam [31:0] ACCESS_MEM_WRITE_WORD = 32'h0221_0000;
    localparam [31:0] ACCESS_MEM_READ_WORD = 32'h0220_0000;
    localparam [31:0] SBCS_ACCESS32 = 32'h0004_0000;
    localparam [31:0] SBCS_ACCESS32_READONADDR = 32'h0014_0000;
    localparam [31:0] BRAM_TEST_ADDR0 = 32'h8004_0010;
    localparam [31:0] BRAM_TEST_ADDR1 = 32'h8004_0020;
    localparam [31:0] X1_TEST_WORD = 32'hdead_beef;
    localparam [31:0] BRAM_TEST_WORD0 = 32'hcafe_babe;
    localparam [31:0] BRAM_TEST_WORD1 = 32'h1357_9bdf;

    reg clk;
    reg rst_n;
    reg jtag_tck;
    reg jtag_tms;
    reg jtag_tdi;
    wire jtag_tdo;
    integer idx;
    integer cycle;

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
    wire [3:0] spi_dq_i = 4'hf;
    wire spi_sck_o;
    wire flash_rst_no;

    reg [31:0] idcode;
    reg [31:0] dtmcs;
    reg [31:0] dmstatus;
    reg [31:0] sbcs;
    reg [31:0] readback;
    reg [31:0] sba_readback;
    reg [31:0] abstract_mem_readback;
    reg [31:0] x1_readback;
    reg [31:0] misa_readback;
    reg [31:0] dcsr_readback;
    reg [31:0] abstractcs;
    reg [40:0] dr41_unused;
    reg [31:0] dr32_unused;
    wire [15:0] uart_clks_per_bit;

    /* verilator lint_off UNUSEDSIGNAL */
    wire [15:0] unused_uart_clks_per_bit = uart_clks_per_bit;
    wire unused_uart_tx_valid = uart_tx_valid;
    wire [7:0] unused_uart_tx_data = uart_tx_data;
    wire [7:0] unused_gpio_out = gpio_out;
    wire [7:0] unused_gpio_oe = gpio_oe;
    wire unused_sim_pass_valid = sim_pass_valid;
    wire [31:0] unused_sim_pass_value = sim_pass_value;
    wire unused_spi_cs_no = spi_cs_no;
    wire [3:0] unused_spi_dq_o = spi_dq_o;
    wire [3:0] unused_spi_dq_oe = spi_dq_oe;
    wire unused_spi_sck_o = spi_sck_o;
    wire unused_flash_rst_no = flash_rst_no;
    /* verilator lint_on UNUSEDSIGNAL */

    m32_soc_axi_top #(
        .ROM_WORDS(ROM_WORDS),
        .ROM_ADDR_MSB(12),
        .TCM_WORDS(TCM_WORDS),
        .TCM_ADDR_MSB(13),
        .BRAM_WORDS(MEM_WORDS),
        .BRAM_ADDR_MSB(17),
        .ENABLE_DEBUG(1'b1)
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
        .jtag_tck(jtag_tck),
        .jtag_tms(jtag_tms),
        .jtag_tdi(jtag_tdi),
        .jtag_tdo(jtag_tdo)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    task tap_clock;
        input tms;
        input tdi;
        begin
            jtag_tms = tms;
            jtag_tdi = tdi;
            #20;
            jtag_tck = 1'b1;
            #20;
            jtag_tck = 1'b0;
            #1;
        end
    endtask

    task jtag_reset;
        begin
            jtag_tck = 1'b0;
            jtag_tms = 1'b1;
            jtag_tdi = 1'b0;
            repeat (5) tap_clock(1'b1, 1'b0);
            tap_clock(1'b0, 1'b0);
        end
    endtask

    task shift_ir;
        input [4:0] ir;
        integer bit_idx;
        reg [4:0] unused_capture;
        begin
            tap_clock(1'b1, 1'b0);
            tap_clock(1'b1, 1'b0);
            tap_clock(1'b0, 1'b0);
            tap_clock(1'b0, 1'b0);
            for (bit_idx = 0; bit_idx < 5; bit_idx = bit_idx + 1) begin
                unused_capture[bit_idx] = jtag_tdo;
                tap_clock(bit_idx == 4, ir[bit_idx]);
            end
            tap_clock(1'b1, 1'b0);
            tap_clock(1'b0, 1'b0);
        end
    endtask

    task scan_dr;
        input integer width;
        input [40:0] din;
        output [40:0] dout;
        integer bit_idx;
        begin
            dout = 41'b0;
            tap_clock(1'b1, 1'b0);
            tap_clock(1'b0, 1'b0);
            tap_clock(1'b0, 1'b0);
            for (bit_idx = 0; bit_idx < width; bit_idx = bit_idx + 1) begin
                dout[bit_idx] = jtag_tdo;
                tap_clock(bit_idx == (width - 1), din[bit_idx]);
            end
            tap_clock(1'b1, 1'b0);
            tap_clock(1'b0, 1'b0);
        end
    endtask

    task scan_dr32;
        input [31:0] din;
        output [31:0] dout;
        reg [40:0] scan_out;
        begin
            scan_dr(32, {9'b0, din}, scan_out);
            dout = scan_out[31:0];
        end
    endtask

    task scan_dmi_dr;
        input [6:0] addr;
        input [31:0] data_in;
        input [1:0] op;
        output [6:0] resp_addr;
        output [31:0] data_out;
        output [1:0] resp_op;
        reg [40:0] scan_in;
        reg [40:0] scan_out;
        begin
            scan_in = {addr, data_in, op};
            scan_dr(41, scan_in, scan_out);
            resp_addr = scan_out[40:34];
            data_out = scan_out[33:2];
            resp_op = scan_out[1:0];
        end
    endtask

    task dtmcs_dmireset;
        begin
            shift_ir(IR_DTMCS);
            scan_dr32(32'h0001_0000, dr32_unused);
            shift_ir(IR_DMI);
        end
    endtask

    task dmi_op;
        input [6:0] addr;
        input [31:0] data_in;
        input [1:0] op;
        output [31:0] data_out;
        integer iter;
        integer retry;
        reg [6:0] resp_addr;
        reg [1:0] resp_op;
        reg done;
        begin
            data_out = 32'b0;
            done = 1'b0;
            for (retry = 0; retry < 3 && !done; retry = retry + 1) begin
                scan_dmi_dr(addr, data_in, op, resp_addr, data_out, resp_op);
                for (iter = 0; iter < 128 && !done; iter = iter + 1) begin
                    scan_dmi_dr(7'b0, 32'b0, DMI_OP_NOP,
                                resp_addr, data_out, resp_op);
                    if (resp_op == DMI_RESP_BUSY) begin
                    end else if (resp_op == DMI_RESP_SUCCESS) begin
                        done = 1'b1;
                    end else begin
                        $fatal(1, "FAIL: DMI op addr=0x%02x op=%0d failed resp=%0d data=0x%08x",
                               addr, op, resp_op, data_out);
                    end
                end
                if (!done) begin
                    dtmcs_dmireset();
                end
            end
            if (!done) begin
                $fatal(1, "FAIL: DMI op addr=0x%02x op=%0d timed out", addr, op);
            end
        end
    endtask

    task dmi_write;
        input [6:0] addr;
        input [31:0] data;
        reg [31:0] unused_data;
        begin
            dmi_op(addr, data, DMI_OP_WRITE, unused_data);
        end
    endtask

    task dmi_read;
        input [6:0] addr;
        output [31:0] data;
        begin
            dmi_op(addr, 32'b0, DMI_OP_READ, data);
        end
    endtask

    task wait_dmstatus_set;
        input [31:0] mask;
        input [31:0] value;
        output [31:0] status;
        integer iter;
        reg done;
        begin
            done = 1'b0;
            status = 32'b0;
            for (iter = 0; iter < 256 && !done; iter = iter + 1) begin
                dmi_read(DMI_DMSTATUS, status);
                if ((status & mask) == value) begin
                    done = 1'b1;
                end
            end
            if (!done) begin
                $fatal(1, "FAIL: DMSTATUS timeout mask=0x%08x value=0x%08x last=0x%08x",
                       mask, value, status);
            end
        end
    endtask

    task wait_sba_idle;
        output [31:0] status;
        integer iter;
        reg done;
        begin
            done = 1'b0;
            status = 32'b0;
            for (iter = 0; iter < 256 && !done; iter = iter + 1) begin
                dmi_read(DMI_SBCS, status);
                if (!status[21]) begin
                    done = 1'b1;
                end
            end
            if (!done) begin
                $fatal(1, "FAIL: SBA timeout SBCS=0x%08x", status);
            end
            if (status[22] || (status[14:12] != 3'b000)) begin
                $fatal(1, "FAIL: SBA error SBCS=0x%08x", status);
            end
        end
    endtask

    task wait_abstract_idle;
        output [31:0] status;
        integer iter;
        reg done;
        begin
            done = 1'b0;
            status = 32'b0;
            for (iter = 0; iter < 256 && !done; iter = iter + 1) begin
                dmi_read(DMI_ABSTRACTCS, status);
                if (!status[12]) begin
                    done = 1'b1;
                end
            end
            if (!done) begin
                $fatal(1, "FAIL: ABSTRACTCS timeout value=0x%08x", status);
            end
            if (status[10:8] != 3'b000) begin
                $fatal(1, "FAIL: ABSTRACTCS cmderr value=0x%08x", status);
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
        dut.boot_rom.mem[0] = 32'h0010_0093; // addi x1,x0,1
        dut.boot_rom.mem[1] = 32'h0020_0113; // addi x2,x0,2
        dut.boot_rom.mem[2] = 32'hff9f_f06f; // jal x0,0x80000000

        rst_n = 1'b0;
        jtag_tck = 1'b0;
        jtag_tms = 1'b1;
        jtag_tdi = 1'b0;
        cycle = 0;

        repeat (5) tap_clock(1'b1, 1'b0);
        repeat (8) @(posedge clk);
        rst_n = 1'b1;
        repeat (20) @(posedge clk);

        jtag_reset();

        shift_ir(IR_IDCODE);
        scan_dr32(32'b0, idcode);
        if (idcode != EXPECTED_IDCODE) begin
            $fatal(1, "FAIL: IDCODE expected=0x%08x observed=0x%08x",
                   EXPECTED_IDCODE, idcode);
        end

        shift_ir(IR_DTMCS);
        scan_dr32(32'b0, dtmcs);
        if ((dtmcs[9:4] != 6'd7) || (dtmcs[3:0] != 4'd1)) begin
            $fatal(1, "FAIL: DTMCS expected abits=7 version=1 observed=0x%08x", dtmcs);
        end

        shift_ir(IR_DMI);
        scan_dr(41, 41'b0, dr41_unused);
        dmi_write(DMI_DMCONTROL, DMCONTROL_DMACTIVE);
        dmi_read(DMI_DMSTATUS, dmstatus);
        if ((dmstatus[3:0] != 4'd2) || !dmstatus[10] || !dmstatus[11]) begin
            $fatal(1, "FAIL: running DMSTATUS=0x%08x", dmstatus);
        end

        dmi_write(DMI_DMCONTROL, DMCONTROL_HALTREQ | DMCONTROL_DMACTIVE);
        wait_dmstatus_set(32'h0000_0300, 32'h0000_0300, dmstatus);
        dmi_write(DMI_DMCONTROL, DMCONTROL_DMACTIVE);

        dmi_write(DMI_SBCS, SBCS_ACCESS32);
        dmi_write(DMI_SBADDRESS0, BRAM_TEST_ADDR0);
        dmi_write(DMI_SBDATA0, BRAM_TEST_WORD0);
        wait_sba_idle(sbcs);
        dmi_write(DMI_SBCS, SBCS_ACCESS32_READONADDR);
        dmi_write(DMI_SBADDRESS0, BRAM_TEST_ADDR0);
        wait_sba_idle(sbcs);
        dmi_read(DMI_SBDATA0, readback);
        if (readback != BRAM_TEST_WORD0) begin
            $fatal(1, "FAIL: SBA readback expected=0x%08x observed=0x%08x",
                   BRAM_TEST_WORD0, readback);
        end
        sba_readback = readback;

        dmi_write(DMI_DATA0, X1_TEST_WORD);
        dmi_write(DMI_COMMAND, ACCESS_REG_WRITE_X1);
        wait_abstract_idle(abstractcs);
        dmi_write(DMI_COMMAND, ACCESS_REG_READ_X1);
        wait_abstract_idle(abstractcs);
        dmi_read(DMI_DATA0, readback);
        if (readback != X1_TEST_WORD) begin
            $fatal(1, "FAIL: abstract x1 readback expected=0x%08x observed=0x%08x",
                   X1_TEST_WORD, readback);
        end
        x1_readback = readback;

        dmi_write(DMI_COMMAND, ACCESS_REG_READ_MISA);
        wait_abstract_idle(abstractcs);
        dmi_read(DMI_DATA0, readback);
        if (readback != 32'h4000_1104) begin
            $fatal(1, "FAIL: abstract misa readback expected=0x40001104 observed=0x%08x",
                   readback);
        end
        misa_readback = readback;

        dmi_write(DMI_DATA1, BRAM_TEST_ADDR1);
        dmi_write(DMI_DATA0, BRAM_TEST_WORD1);
        dmi_write(DMI_COMMAND, ACCESS_MEM_WRITE_WORD);
        wait_abstract_idle(abstractcs);
        dmi_write(DMI_DATA1, BRAM_TEST_ADDR1);
        dmi_write(DMI_COMMAND, ACCESS_MEM_READ_WORD);
        wait_abstract_idle(abstractcs);
        dmi_read(DMI_DATA0, readback);
        if (readback != BRAM_TEST_WORD1) begin
            $fatal(1, "FAIL: abstract memory readback expected=0x%08x observed=0x%08x",
                   BRAM_TEST_WORD1, readback);
        end
        abstract_mem_readback = readback;

        dmi_write(DMI_COMMAND, ACCESS_REG_READ_DCSR);
        wait_abstract_idle(abstractcs);
        dmi_read(DMI_DATA0, dcsr_readback);
        dmi_write(DMI_DATA0, dcsr_readback | 32'h0000_0004);
        dmi_write(DMI_COMMAND, ACCESS_REG_WRITE_DCSR);
        wait_abstract_idle(abstractcs);
        dmi_write(DMI_DMCONTROL, DMCONTROL_RESUMEREQ | DMCONTROL_DMACTIVE);
        wait_dmstatus_set(32'h0000_0300, 32'h0000_0300, dmstatus);
        dmi_write(DMI_COMMAND, ACCESS_REG_READ_DCSR);
        wait_abstract_idle(abstractcs);
        dmi_read(DMI_DATA0, dcsr_readback);
        if (dcsr_readback[8:6] != 3'd4) begin
            $fatal(1, "FAIL: single-step dcsr cause expected=4 observed dcsr=0x%08x",
                   dcsr_readback);
        end
        dmi_write(DMI_DATA0, dcsr_readback & ~32'h0000_0004);
        dmi_write(DMI_COMMAND, ACCESS_REG_WRITE_DCSR);
        wait_abstract_idle(abstractcs);

        dmi_write(DMI_DMCONTROL, DMCONTROL_RESUMEREQ | DMCONTROL_DMACTIVE);
        wait_dmstatus_set(32'h0002_0c00, 32'h0002_0c00, dmstatus);

        $display("PASS: tb_m32_soc_axi_debug IDCODE=0x%08x DTMCS=0x%08x DMSTATUS=0x%08x SBCS=0x%08x X1=0x%08x MISA=0x%08x SBA=0x%08x ABSTRACTCS=0x%08x AMEM=0x%08x DCSR=0x%08x",
                 idcode, dtmcs, dmstatus, sbcs, x1_readback, misa_readback,
                 sba_readback, abstractcs, abstract_mem_readback, dcsr_readback);
        $finish;
    end

    always @(posedge clk) begin
        if (!rst_n) begin
            cycle <= 0;
        end else begin
            cycle <= cycle + 1;
            if (trap) begin
                $fatal(1, "FAIL: trap cause=%0d pc=0x%08x instr=0x%08x",
                       trap_cause, trap_pc, trap_instr);
            end
            if (cycle > 200000) begin
                $fatal(1, "FAIL: timeout pc=0x%08x debug_mode=%0d dmstatus=0x%08x",
                       dut.u_cluster.core.if_pc_q, dut.u_cluster.core.debug_mode_q, dmstatus);
            end
        end
    end
endmodule

`default_nettype wire
