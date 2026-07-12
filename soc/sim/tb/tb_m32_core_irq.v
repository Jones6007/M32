`default_nettype none

module tb_m32_core_irq;
    localparam [31:0] RESET_VECTOR = 32'h8000_0000;
    localparam [31:0] HANDLER_PC = 32'h8000_0100;
    localparam [31:0] LOOP_PC = 32'h8000_0020;
    localparam [31:0] CAUSE_MACHINE_EXTERNAL_INTERRUPT = 32'h8000_000b;
    localparam [31:0] INSN_NOP = 32'h0000_0013;
    localparam [31:0] INSN_J_SELF = 32'h0000_006f;
    localparam MEM_WORDS = 256;

    reg clk;
    reg rst_n;
    reg timer_irq;
    reg external_irq;
    wire debug_mode;

    wire [31:0] imem_addr;
    wire        imem_valid;
    wire        imem_ready;
    wire [31:0] imem_rdata;
    wire        imem_resp_valid;
    wire        imem_resp_ready;
    wire        imem_resp_err;
    wire        unused_imem_redirect_valid;
    wire [31:0] unused_imem_redirect_addr;
    wire        dmem_valid;
    wire        dmem_we;
    // The zero-latency memory model makes its response combinational from this
    // address. Core request operands exclude WB response data, so the reported
    // flattened loop is not a realizable RTL cycle; suppress only this TB net.
    /* verilator lint_off UNOPTFLAT */
    wire [31:0] dmem_addr;
    /* verilator lint_on UNOPTFLAT */
    wire [31:0] dmem_wdata;
    wire [3:0]  dmem_wstrb;
    wire        dmem_ready;
    wire        dmem_resp_ready;
    wire        dmem_resp_valid;
    wire [31:0] dmem_rdata;
    wire        dmem_resp_err;
    wire        trap;
    wire [31:0] trap_pc;
    wire [31:0] trap_instr;
    wire [31:0] trap_cause;
    wire        retire_valid;
    wire [31:0] retire_pc;
    wire [31:0] retire_instr;
    wire        retire_wb_en;
    wire [4:0]  retire_wb_rd;
    wire [31:0] retire_wb_data;
    wire        retire_mem_valid;
    wire        retire_mem_we;
    wire [31:0] retire_mem_addr;
    wire [31:0] retire_mem_wdata;
    wire [3:0]  retire_mem_wstrb;
    wire        retire_trap;
    wire [31:0] retire_trap_cause;

    reg [31:0] imem [0:MEM_WORDS-1];
    reg [31:0] dmem [0:MEM_WORDS-1];
    integer cycle;
    reg [1023:0] vectored_hex;

    /* verilator lint_off UNUSEDSIGNAL */
    wire unused_debug_mode = debug_mode;
    wire unused_imem_resp_ready = imem_resp_ready;
    wire unused_dmem_resp_ready = dmem_resp_ready;
    wire unused_trap = trap;
    wire [31:0] unused_trap_pc = trap_pc;
    wire [31:0] unused_trap_instr = trap_instr;
    wire [31:0] unused_trap_cause = trap_cause;
    wire [31:0] unused_retire_instr = retire_instr;
    wire unused_retire_wb_en = retire_wb_en;
    wire [4:0] unused_retire_wb_rd = retire_wb_rd;
    wire [31:0] unused_retire_wb_data = retire_wb_data;
    wire unused_retire_mem_valid = retire_mem_valid;
    wire unused_retire_mem_we = retire_mem_we;
    wire [31:0] unused_retire_mem_addr = retire_mem_addr;
    wire [31:0] unused_retire_mem_wdata = retire_mem_wdata;
    wire [3:0] unused_retire_mem_wstrb = retire_mem_wstrb;
    /* verilator lint_on UNUSEDSIGNAL */

    m32_core #(
        .RESET_VECTOR(RESET_VECTOR),
        .TRAP_TO_HANDLER(1'b1)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .timer_irq(timer_irq),
        .software_irq(1'b0),
        .external_irq(external_irq),
        .debug_req(1'b0),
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
    assign imem_rdata = imem[imem_addr[9:2]];
    assign dmem_ready = 1'b1;
    assign dmem_resp_valid = dmem_valid;
    assign dmem_rdata = dmem[dmem_addr[9:2]];
    assign dmem_resp_err = 1'b0;

    task init_program;
        input [31:0] mie_value;
        integer idx;
        begin
            for (idx = 0; idx < MEM_WORDS; idx = idx + 1) begin
                imem[idx] = INSN_NOP;
                dmem[idx] = 32'b0;
            end

            imem[0] = 32'h8000_00b7; // lui x1,0x80000
            imem[1] = 32'h1000_8093; // addi x1,x1,0x100
            imem[2] = 32'h3050_9073; // csrw mtvec,x1
            if (mie_value == 32'h0000_0800) begin
                imem[3] = 32'h0000_1137; // lui x2,0x1
                imem[4] = 32'h0011_5113; // srli x2,x2,1
            end else if (mie_value == 32'h0000_0880) begin
                imem[3] = 32'h0000_1137; // lui x2,0x1
                imem[4] = 32'h8801_0113; // addi x2,x2,-1920
            end else begin
                imem[3] = 32'h0000_0113; // addi x2,x0,0
                imem[4] = INSN_NOP;
            end
            imem[5] = 32'h3041_1073; // csrw mie,x2
            imem[6] = 32'h0080_0193; // addi x3,x0,8
            imem[7] = 32'h3001_9073; // csrw mstatus,x3
            imem[8] = INSN_J_SELF;

            imem[HANDLER_PC[9:2]] = 32'h3420_2273; // csrr x4,mcause
            imem[HANDLER_PC[9:2] + 1] = 32'h3410_22f3; // csrr x5,mepc
            imem[HANDLER_PC[9:2] + 2] = INSN_J_SELF;
        end
    endtask

    task reset_core;
        begin
            rst_n = 1'b0;
            timer_irq = 1'b0;
            external_irq = 1'b0;
            cycle = 0;
            repeat (5) @(posedge clk);
            rst_n = 1'b1;
            repeat (2) @(posedge clk);
        end
    endtask

    task wait_for_loop;
        integer iter;
        begin
            for (iter = 0; iter < 200; iter = iter + 1) begin
                @(posedge clk);
                if (retire_valid && retire_trap) begin
                    $fatal(1, "FAIL: unexpected trap while entering loop cause=0x%08x pc=0x%08x",
                           retire_trap_cause, retire_pc);
                end
                if (retire_valid && (retire_pc == LOOP_PC)) begin
                    iter = 200;
                end
            end
            if (!(retire_valid && (retire_pc == LOOP_PC))) begin
                $fatal(1, "FAIL: core did not reach irq loop pc=0x%08x", dut.if_pc_q);
            end
        end
    endtask

    task expect_external_trap;
        input [1023:0] label;
        integer iter;
        reg seen;
        reg [31:0] observed_cause;
        begin
            seen = 1'b0;
            observed_cause = 32'b0;
            for (iter = 0; iter < 80; iter = iter + 1) begin
                @(posedge clk);
                if (retire_valid && (retire_pc == HANDLER_PC) && !seen) begin
                    seen = 1'b1;
                    observed_cause = dut.csr_mcause_q;
                    iter = 80;
                end
            end
            if (!seen) begin
                $fatal(1, "FAIL: %0s did not enter handler", label);
            end
            @(negedge clk);
            if (observed_cause != CAUSE_MACHINE_EXTERNAL_INTERRUPT) begin
                $fatal(1, "FAIL: %0s cause expected=0x%08x observed=0x%08x",
                       label, CAUSE_MACHINE_EXTERNAL_INTERRUPT, observed_cause);
            end
            if (dut.csr_mcause_q != CAUSE_MACHINE_EXTERNAL_INTERRUPT) begin
                $fatal(1, "FAIL: %0s mcause expected=0x%08x observed=0x%08x",
                       label, CAUSE_MACHINE_EXTERNAL_INTERRUPT, dut.csr_mcause_q);
            end
            if (dut.csr_mepc_q != LOOP_PC) begin
                $fatal(1, "FAIL: %0s mepc expected=0x%08x observed=0x%08x",
                       label, LOOP_PC, dut.csr_mepc_q);
            end
            $display("PASS: %0s mcause=0x%08x mepc=0x%08x handler_pc=0x%08x",
                     label, dut.csr_mcause_q, dut.csr_mepc_q, HANDLER_PC);
        end
    endtask

    task expect_masked_no_trap;
        integer iter;
        begin
            external_irq = 1'b1;
            for (iter = 0; iter < 40; iter = iter + 1) begin
                @(posedge clk);
                if (retire_valid && (retire_pc == HANDLER_PC)) begin
                    $fatal(1, "FAIL: masked MEIP entered handler mcause=0x%08x mepc=0x%08x",
                           dut.csr_mcause_q, dut.csr_mepc_q);
                end
            end
            external_irq = 1'b0;
            $display("PASS: masked external interrupt did not trap with mie[11]=0");
        end
    endtask

    task run_vectored_checks;
        integer iter;
        reg seen_timer_slot;
        reg seen_external_slot;
        reg seen_exception_slot;
        begin
            if (!$value$plusargs("vectored_hex=%s", vectored_hex)) begin
                $fatal(1, "FAIL: missing +vectored_hex=<path>");
            end
            $readmemh(vectored_hex, imem, 0, MEM_WORDS - 1);
            reset_core();
            seen_timer_slot = 1'b0;
            seen_external_slot = 1'b0;
            seen_exception_slot = 1'b0;

            for (iter = 0; iter < 500; iter = iter + 1) begin
                @(negedge clk);
                if (retire_valid && (retire_pc == 32'h8000_0100)) timer_irq = 1'b1;
                if (retire_valid && (retire_pc == 32'h8000_021c)) begin
                    seen_timer_slot = 1'b1;
                    timer_irq = 1'b0;
                end
                if (retire_valid && (retire_pc == 32'h8000_0120)) external_irq = 1'b1;
                if (retire_valid && (retire_pc == 32'h8000_022c)) begin
                    seen_external_slot = 1'b1;
                    external_irq = 1'b0;
                end
                if (retire_valid && (retire_pc == 32'h8000_0200)) begin
                    seen_exception_slot = 1'b1;
                end
                if (retire_valid && (retire_pc == 32'h8000_0350)) begin
                    $fatal(1, "FAIL: vectored trap entered an unexpected slot");
                end
                if (seen_timer_slot && seen_external_slot && seen_exception_slot) iter = 500;
            end
            if (!seen_timer_slot) $fatal(1, "FAIL: timer interrupt did not enter BASE+0x1c");
            if (!seen_external_slot) $fatal(1, "FAIL: external interrupt did not enter BASE+0x2c");
            if (!seen_exception_slot) $fatal(1, "FAIL: synchronous exception did not enter BASE");
            if (dut.csr_mtvec_q != 32'h8000_0201) begin
                $fatal(1, "FAIL: mtvec MODE=1 readback observed=0x%08x", dut.csr_mtvec_q);
            end
            $display("PASS: vectored timer, external, exception, and mtvec WARL checks complete");
        end
    endtask

    initial begin
        init_program(32'h0000_0800);
        reset_core();
        wait_for_loop();
        external_irq = 1'b1;
        expect_external_trap("external interrupt");

        init_program(32'h0000_0000);
        reset_core();
        wait_for_loop();
        expect_masked_no_trap();

        init_program(32'h0000_0880);
        reset_core();
        wait_for_loop();
        timer_irq = 1'b1;
        external_irq = 1'b1;
        expect_external_trap("external preempts timer");

        run_vectored_checks();

        $display("PASS: core irq external checks complete");
        $finish;
    end

    always @(posedge clk) begin
        if (!rst_n) begin
            cycle <= 0;
        end else begin
            cycle <= cycle + 1;
            if (dmem_valid && dmem_we) begin
                if (dmem_wstrb[0]) dmem[dmem_addr[9:2]][7:0] <= dmem_wdata[7:0];
                if (dmem_wstrb[1]) dmem[dmem_addr[9:2]][15:8] <= dmem_wdata[15:8];
                if (dmem_wstrb[2]) dmem[dmem_addr[9:2]][23:16] <= dmem_wdata[23:16];
                if (dmem_wstrb[3]) dmem[dmem_addr[9:2]][31:24] <= dmem_wdata[31:24];
            end
            if (cycle > 1000) begin
                $fatal(1, "FAIL: timeout pc=0x%08x mcause=0x%08x mepc=0x%08x",
                       dut.if_pc_q, dut.csr_mcause_q, dut.csr_mepc_q);
            end
        end
    end
endmodule

`default_nettype wire
