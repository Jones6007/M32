`default_nettype none

module tb_m32_core_debug_drain;
    localparam [31:0] RESET_VECTOR = 32'h8000_0000;
    localparam [31:0] INSN_EBREAK = 32'h0010_0073;
    localparam [31:0] INSN_DRET = 32'h7b20_0073;

    reg clk;
    reg rst_n;
    reg debug_req;
    wire debug_mode;

    wire [31:0] imem_addr;
    wire imem_valid;
    wire imem_ready;
    reg [31:0] imem_rdata;
    reg imem_resp_valid;
    wire imem_resp_ready;
    reg imem_resp_err;
    wire unused_imem_redirect_valid;
    wire [31:0] unused_imem_redirect_addr;
    wire dmem_valid;
    wire dmem_we;
    wire [31:0] dmem_addr;
    wire [31:0] dmem_wdata;
    wire [3:0] dmem_wstrb;
    wire dmem_ready;
    wire dmem_resp_ready;
    reg dmem_resp_valid;
    reg [31:0] dmem_rdata;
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

    reg [31:0] imem_pending_addr;
    reg imem_pending;
    integer imem_delay;
    reg [31:0] dmem_pending_addr;
    reg dmem_pending;
    integer dmem_delay;
    integer cycle;
    integer iter;
    integer loads_retired;
    reg [31:0] drain_pc;
    reg [31:0] expected_dpc;
    reg saw_new_idex_after_req;
    reg saw_drain_retire;

    /* verilator lint_off UNUSEDSIGNAL */
    wire unused_dmem_resp_ready = dmem_resp_ready;
    wire unused_dmem_we = dmem_we;
    wire [31:0] unused_dmem_wdata = dmem_wdata;
    wire [3:0] unused_dmem_wstrb = dmem_wstrb;
    wire unused_retire_valid = retire_valid;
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

    assign imem_ready = !imem_pending || (imem_resp_valid && imem_resp_ready);
    assign dmem_ready = !dmem_pending;
    assign dmem_resp_err = 1'b0;

    function [31:0] program_word;
        input [31:0] addr;
        begin
            if (addr[31:12] == 20'h00000) begin
                case (addr[11:0])
                    12'h800: program_word = INSN_DRET;
                    default: program_word = INSN_EBREAK;
                endcase
            end else begin
                case (addr[5:2])
                    4'd0: program_word = 32'h0000_2283; // lw  x5,0(x0)
                    4'd1: program_word = 32'h0040_2303; // lw  x6,4(x0)
                    4'd2: program_word = 32'hff9f_f06f; // jal x0,RESET_VECTOR
                    default: program_word = 32'h0000_0013;
                endcase
            end
        end
    endfunction

    initial begin
        rst_n = 1'b0;
        debug_req = 1'b0;
        imem_rdata = 32'b0;
        imem_resp_valid = 1'b0;
        imem_resp_err = 1'b0;
        imem_pending_addr = 32'b0;
        imem_pending = 1'b0;
        imem_delay = 0;
        dmem_pending_addr = 32'b0;
        dmem_pending = 1'b0;
        dmem_delay = 0;
        dmem_resp_valid = 1'b0;
        dmem_rdata = 32'b0;
        cycle = 0;
        loads_retired = 0;
        drain_pc = 32'b0;
        expected_dpc = 32'b0;
        saw_new_idex_after_req = 1'b0;
        saw_drain_retire = 1'b0;

        repeat (5) @(posedge clk);
        rst_n = 1'b1;

        for (iter = 0; iter < 200 && (loads_retired < 2); iter = iter + 1) begin
            @(posedge clk);
        end
        if (loads_retired < 2) begin
            $fatal(1, "FAIL: load loop did not start loads_retired=%0d pc=0x%08x",
                   loads_retired, dut.if_pc_q);
        end

        for (iter = 0; iter < 100 &&
             (!(dut.dmem_pending_q || (dut.wb_valid_q && dut.wb_local_mem_pending_q)) ||
              !dut.idex_valid_q);
             iter = iter + 1) begin
            @(posedge clk);
        end
        if (!(dut.dmem_pending_q || (dut.wb_valid_q && dut.wb_local_mem_pending_q)) ||
            !dut.idex_valid_q ||
            !((dut.wb_instr_q == 32'h0000_2283) || (dut.wb_instr_q == 32'h0040_2303))) begin
            $fatal(1, "FAIL: did not catch delayed in-flight load pc=0x%08x instr=0x%08x pending=%0d",
                   dut.wb_pc_q, dut.wb_instr_q,
                   dut.dmem_pending_q || dut.wb_local_mem_pending_q);
        end
        drain_pc = dut.idex_pc_q;
        expected_dpc = dut.idex_pc_q + 32'd4;
        debug_req = 1'b1;

        for (iter = 0; iter < 80 && !debug_mode; iter = iter + 1) begin
            @(posedge clk);
            if (debug_req && !debug_mode && dut.idex_valid_q && (dut.idex_pc_q != drain_pc) &&
                !saw_drain_retire) begin
                saw_new_idex_after_req = 1'b1;
            end
        end
        if (!debug_mode) begin
            $fatal(1, "FAIL: debug halt did not drain within bound pc=0x%08x pending=%0d div=%0d",
                   dut.if_pc_q, dut.dmem_pending_q, dut.div_busy_q);
        end
        if (saw_new_idex_after_req) begin
            $fatal(1, "FAIL: accepted a new ID/EX instruction while debug_req was draining");
        end
        if (!saw_drain_retire) begin
            $fatal(1, "FAIL: in-flight load did not retire before debug entry");
        end
        if (dut.csr_dcsr_q[8:6] != 3'd1) begin
            $fatal(1, "FAIL: dcsr.cause expected haltreq observed=%0d dcsr=0x%08x",
                   dut.csr_dcsr_q[8:6], dut.csr_dcsr_q);
        end
        if (dut.csr_dpc_q != expected_dpc) begin
            $fatal(1, "FAIL: halt dpc expected=0x%08x observed=0x%08x drain_pc=0x%08x",
                   expected_dpc, dut.csr_dpc_q, drain_pc);
        end

        $display("PASS: debug halt drained load pc=0x%08x dpc=0x%08x cycles=%0d",
                 drain_pc, dut.csr_dpc_q, cycle);
        $finish;
    end

    always @(posedge clk) begin
        if (!rst_n) begin
            imem_resp_valid <= 1'b0;
            imem_pending <= 1'b0;
            imem_delay <= 0;
            dmem_resp_valid <= 1'b0;
            dmem_pending <= 1'b0;
            dmem_delay <= 0;
            loads_retired <= 0;
            saw_drain_retire <= 1'b0;
            cycle <= 0;
        end else begin
            cycle <= cycle + 1;
            dmem_resp_valid <= 1'b0;

            if (imem_resp_valid && imem_resp_ready) begin
                imem_resp_valid <= 1'b0;
            end else if (imem_pending) begin
                if (imem_delay == 0) begin
                    imem_resp_valid <= 1'b1;
                    imem_rdata <= program_word(imem_pending_addr);
                    imem_resp_err <= 1'b0;
                    imem_pending <= 1'b0;
                end else begin
                    imem_delay <= imem_delay - 1;
                end
            end

            if (imem_valid && imem_ready) begin
                imem_pending_addr <= imem_addr;
                imem_pending <= 1'b1;
                imem_delay <= 2;
            end

            if (dmem_pending) begin
                if (dmem_delay == 0) begin
                    dmem_resp_valid <= 1'b1;
                    dmem_rdata <= 32'hcafe_0000 | {24'b0, dmem_pending_addr[7:0]};
                    dmem_pending <= 1'b0;
                end else begin
                    dmem_delay <= dmem_delay - 1;
                end
            end
            if (dmem_valid && dmem_ready) begin
                dmem_pending_addr <= dmem_addr;
                dmem_pending <= 1'b1;
                dmem_delay <= 4;
            end

            if (retire_valid && retire_mem_valid && !retire_mem_we) begin
                loads_retired <= loads_retired + 1;
                if (debug_req && (retire_pc == drain_pc)) begin
                    saw_drain_retire <= 1'b1;
                end
            end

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
