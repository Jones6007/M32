`default_nettype none

module tb_m32_core_debug;
    localparam [31:0] RESET_VECTOR = 32'h8000_0000;
    localparam [31:0] DEBUG_ENTRY = 32'h0000_0800;
    localparam [31:0] INSN_NOP = 32'h0000_0013;
    localparam [31:0] INSN_EBREAK = 32'h0010_0073;
    localparam [31:0] INSN_DRET = 32'h7b20_0073;

    reg clk;
    reg rst_n;
    reg debug_req;
    wire debug_mode;

    wire [31:0] imem_addr;
    wire imem_valid;
    wire imem_ready;
    wire [31:0] imem_rdata;
    wire imem_resp_valid;
    wire imem_resp_ready;
    wire imem_resp_err;
    wire unused_imem_redirect_valid;
    wire [31:0] unused_imem_redirect_addr;
    wire dmem_valid;
    wire dmem_we;
    wire [31:0] dmem_addr;
    wire [31:0] dmem_wdata;
    wire [3:0] dmem_wstrb;
    wire dmem_ready;
    wire dmem_resp_ready;
    wire dmem_resp_valid;
    wire [31:0] dmem_rdata;
    wire dmem_resp_err;
    wire trap;
    wire [31:0] trap_pc;
    wire [31:0] trap_instr;
    wire [31:0] trap_cause;
    wire retire_valid;
    wire [31:0] retire_pc;
    wire [31:0] retire_instr;
    wire retire_wb_en;
    wire [4:0] retire_wb_rd;
    wire [31:0] retire_wb_data;
    wire retire_mem_valid;
    wire retire_mem_we;
    wire [31:0] retire_mem_addr;
    wire [31:0] retire_mem_wdata;
    wire [3:0] retire_mem_wstrb;
    wire retire_trap;
    wire [31:0] retire_trap_cause;

    reg [31:0] prog_mem [0:31];
    reg [31:0] dbg_data0;
    reg [31:0] dbg_halted_store_count;
    reg [31:0] dmem_rdata_q;
    reg dmem_resp_valid_q;
    reg saw_debug_fetch;
    integer cycle;

    /* verilator lint_off UNUSEDSIGNAL */
    wire unused_imem_resp_ready = imem_resp_ready;
    wire unused_dmem_resp_ready = dmem_resp_ready;
    wire [31:0] unused_dmem_wdata = dmem_wdata;
    wire [3:0] unused_dmem_wstrb = dmem_wstrb;
    wire unused_retire_valid = retire_valid;
    wire [31:0] unused_retire_pc = retire_pc;
    wire [31:0] unused_retire_instr = retire_instr;
    wire unused_retire_wb_en = retire_wb_en;
    wire [4:0] unused_retire_wb_rd = retire_wb_rd;
    wire [31:0] unused_retire_wb_data = retire_wb_data;
    wire unused_retire_mem_valid = retire_mem_valid;
    wire unused_retire_mem_we = retire_mem_we;
    wire [31:0] unused_retire_mem_addr = retire_mem_addr;
    wire [31:0] unused_retire_mem_wdata = retire_mem_wdata;
    wire [3:0] unused_retire_mem_wstrb = retire_mem_wstrb;
    wire unused_retire_trap = retire_trap;
    wire [31:0] unused_retire_trap_cause = retire_trap_cause;
    /* verilator lint_on UNUSEDSIGNAL */

    m32_core #(
        .RESET_VECTOR(RESET_VECTOR),
        .TRAP_TO_HANDLER(1'b1)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .timer_irq(1'b0),
        .software_irq(1'b0),
        .external_irq(1'b0),
        .debug_req(debug_req),
        .dmem_is_local(1'b1),
        .dmem_is_dtcm(1'b1),
        .debug_mode(debug_mode),
        .imem_addr(imem_addr),
        .imem_valid(imem_valid),
        .imem_ready(imem_ready),
        .imem_rdata(imem_rdata),
        .imem_resp_valid(imem_resp_valid),
        .imem_resp_ready(imem_resp_ready),
        .imem_resp_err(imem_resp_err),
        .imem_redirect_valid(unused_imem_redirect_valid),
        .imem_redirect_addr(unused_imem_redirect_addr),
        .dmem_valid(dmem_valid),
        .dmem_we(dmem_we),
        .dmem_addr(dmem_addr),
        .dmem_wdata(dmem_wdata),
        .dmem_wstrb(dmem_wstrb),
        .dmem_ready(dmem_ready),
        .dmem_resp_ready(dmem_resp_ready),
        .dmem_resp_valid(dmem_resp_valid),
        .dmem_rdata(dmem_rdata),
        .dmem_local_rdata(dmem_rdata),
        .dmem_resp_err(dmem_resp_err),
        .trap(trap),
        .trap_pc(trap_pc),
        .trap_instr(trap_instr),
        .trap_cause(trap_cause),
        .retire_valid(retire_valid),
        .retire_pc(retire_pc),
        .retire_instr(retire_instr),
        .retire_wb_en(retire_wb_en),
        .retire_wb_rd(retire_wb_rd),
        .retire_wb_data(retire_wb_data),
        .retire_mem_valid(retire_mem_valid),
        .retire_mem_we(retire_mem_we),
        .retire_mem_addr(retire_mem_addr),
        .retire_mem_wdata(retire_mem_wdata),
        .retire_mem_wstrb(retire_mem_wstrb),
        .retire_trap(retire_trap),
        .retire_trap_cause(retire_trap_cause)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    assign imem_ready = 1'b1;
    assign imem_resp_valid = imem_valid;
    assign imem_resp_err = 1'b0;
    assign imem_rdata = (imem_addr[31:12] == 20'h00000) ?
                        debug_word(imem_addr[11:0]) :
                        prog_mem[imem_addr[6:2]];

    assign dmem_ready = 1'b1;
    assign dmem_resp_valid = dmem_resp_valid_q;
    assign dmem_rdata = dmem_rdata_q;
    assign dmem_resp_err = 1'b0;

    function [31:0] debug_word;
        input [11:0] addr;
        begin
            case (addr)
                12'h800: debug_word = 32'h1000_2023; // sw x0,0x100(x0)
                12'h804: debug_word = INSN_DRET;
                default: debug_word = INSN_EBREAK;
            endcase
        end
    endfunction

    task init_program;
        integer idx;
        begin
            for (idx = 0; idx < 32; idx = idx + 1) begin
                prog_mem[idx] = INSN_NOP;
            end
            prog_mem[0] = 32'h0010_0093; // addi x1,x0,1
            prog_mem[1] = 32'h0020_0113; // addi x2,x0,2
            prog_mem[2] = INSN_EBREAK;
            prog_mem[3] = 32'h0030_0193; // addi x3,x0,3
            prog_mem[4] = 32'h0040_0213; // addi x4,x0,4
        end
    endtask

    task reset_core;
        begin
            rst_n = 1'b0;
            debug_req = 1'b0;
            saw_debug_fetch = 1'b0;
            dbg_data0 = 32'b0;
            dbg_halted_store_count = 32'b0;
            dmem_rdata_q = 32'b0;
            dmem_resp_valid_q = 1'b0;
            cycle = 0;
            repeat (5) @(posedge clk);
            rst_n = 1'b1;
            repeat (2) @(posedge clk);
        end
    endtask

    task wait_debug_mode_set;
        integer iter;
        begin
            for (iter = 0; iter < 100 && !debug_mode; iter = iter + 1) begin
                @(posedge clk);
            end
            if (!debug_mode) begin
                $fatal(1, "FAIL: debug_mode did not set pc=0x%08x", dut.if_pc_q);
            end
        end
    endtask

    task wait_debug_mode_clear;
        integer iter;
        begin
            for (iter = 0; iter < 100 && debug_mode; iter = iter + 1) begin
                @(posedge clk);
            end
            if (debug_mode) begin
                $fatal(1, "FAIL: debug_mode did not clear pc=0x%08x", dut.if_pc_q);
            end
        end
    endtask

    task wait_debug_fetch;
        integer iter;
        begin
            for (iter = 0; iter < 100 && !saw_debug_fetch; iter = iter + 1) begin
                @(posedge clk);
            end
            if (!saw_debug_fetch) begin
                $fatal(1, "FAIL: core did not fetch debug ROM entry pc=0x%08x", dut.if_pc_q);
            end
        end
    endtask

    task expect_entry;
        input [2:0] cause;
        integer iter;
        begin
            wait_debug_mode_set();
            wait_debug_fetch();
            if (dut.csr_dcsr_q[8:6] != cause) begin
                $fatal(1, "FAIL: dcsr.cause expected=%0d observed=%0d dcsr=0x%08x",
                       cause, dut.csr_dcsr_q[8:6], dut.csr_dcsr_q);
            end
            for (iter = 0; iter < 20 && (dbg_halted_store_count == 32'b0); iter = iter + 1) begin
                @(posedge clk);
            end
            if (dbg_halted_store_count == 32'b0) begin
                $fatal(1, "FAIL: debug ROM did not store HALTED flag");
            end
        end
    endtask

    task request_debug_entry;
        begin
            debug_req = 1'b1;
            wait_debug_mode_set();
            debug_req = 1'b0;
        end
    endtask

    initial begin
        init_program();
        reset_core();

        request_debug_entry();
        expect_entry(3'd1);
        if ((dut.csr_dpc_q & 32'hffff_0000) != RESET_VECTOR) begin
            $fatal(1, "FAIL: haltreq dpc outside program space dpc=0x%08x", dut.csr_dpc_q);
        end
        wait_debug_mode_clear();
        if (debug_mode || (dut.if_pc_q == DEBUG_ENTRY)) begin
            $fatal(1, "FAIL: dret did not return from debug mode pc=0x%08x mode=%0d",
                   dut.if_pc_q, debug_mode);
        end

        reset_core();
        dut.u_csr.csr_dcsr_q[15] = 1'b1;
        expect_entry(3'd3);
        if (dut.csr_dpc_q != (RESET_VECTOR + 32'h8)) begin
            $fatal(1, "FAIL: ebreak dpc expected=0x%08x observed=0x%08x",
                   RESET_VECTOR + 32'h8, dut.csr_dpc_q);
        end

        reset_core();
        request_debug_entry();
        expect_entry(3'd1);
        dut.u_csr.csr_dcsr_q[2] = 1'b1;
        wait_debug_mode_clear();
        saw_debug_fetch = 1'b0;
        dbg_halted_store_count = 32'b0;
        expect_entry(3'd4);

        reset_core();
        dut.u_csr.csr_tdata1_q = 32'h2000_1044;
        dut.u_csr.csr_tdata2_q = RESET_VECTOR + 32'h4;
        expect_entry(3'd2);
        if (dut.csr_dpc_q != (RESET_VECTOR + 32'h4)) begin
            $fatal(1, "FAIL: trigger dpc expected=0x%08x observed=0x%08x",
                   RESET_VECTOR + 32'h4, dut.csr_dpc_q);
        end

        $display("PASS: core debug dpc=0x%08x dcsr=0x%08x halted_stores=%0d",
                 dut.csr_dpc_q, dut.csr_dcsr_q, dbg_halted_store_count);
        $finish;
    end

    always @(posedge clk) begin
        if (!rst_n) begin
            dmem_resp_valid_q <= 1'b0;
            dmem_rdata_q <= 32'b0;
            saw_debug_fetch <= 1'b0;
        end else begin
            dmem_resp_valid_q <= dmem_valid;
            if (dmem_addr[11:0] == 12'h380) begin
                dmem_rdata_q <= dbg_data0;
            end else begin
                dmem_rdata_q <= 32'b0;
            end

            if (imem_valid && (imem_addr == DEBUG_ENTRY)) begin
                saw_debug_fetch <= 1'b1;
            end

            if (dmem_valid && dmem_we && (dmem_addr[11:0] == 12'h100)) begin
                dbg_halted_store_count <= dbg_halted_store_count + 32'd1;
            end
            if (dmem_valid && dmem_we && (dmem_addr[11:0] == 12'h380)) begin
                dbg_data0 <= dmem_wdata;
            end

            cycle <= cycle + 1;
            if (trap) begin
                $fatal(1, "FAIL: unexpected trap cause=%0d pc=0x%08x instr=0x%08x",
                       trap_cause, trap_pc, trap_instr);
            end
            if (cycle > 1000) begin
                $fatal(1, "FAIL: timeout pc=0x%08x debug_mode=%0d dcsr=0x%08x",
                       dut.if_pc_q, debug_mode, dut.csr_dcsr_q);
            end
        end
    end
endmodule

`default_nettype wire
