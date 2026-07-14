`default_nettype none

module m32_core #(
    parameter [31:0] RESET_VECTOR = 32'h8000_0000,
    parameter        TRAP_TO_HANDLER = 1'b0,
    parameter        ENABLE_RVC = 1'b0,
    parameter integer BTB_INDEX_BITS = 6
) (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        timer_irq,
    input  wire        software_irq,
    input  wire        external_irq,
    input  wire        debug_req,
    input  wire        dmem_is_local,
    // Only DTCM requests may leave EX before their response. ITCM and debug
    // D-side requests use the legacy response-complete-in-EX path.
    input  wire        dmem_is_dtcm,
    output wire        debug_mode,

    output wire [31:0] imem_addr,
    output wire        imem_valid,
    input  wire        imem_ready,
    input  wire [31:0] imem_rdata,
    input  wire        imem_resp_valid,
    output wire        imem_resp_ready,
    input  wire        imem_resp_err,
    output wire        imem_redirect_valid,
    output wire [31:0] imem_redirect_addr,

    output reg         dmem_valid,
    output reg         dmem_we,
    output reg  [31:0] dmem_addr,
    output reg  [31:0] dmem_wdata,
    output reg  [3:0]  dmem_wstrb,
    input  wire        dmem_ready,
    output wire        dmem_resp_ready,
    input  wire        dmem_resp_valid,
    input  wire [31:0] dmem_rdata,
    // DTCM's registered response word is the raw WB-boundary forwarding data.
    // ITCM, debug-memory, and non-local loads complete via dmem_rdata in EX.
    input  wire [31:0] dmem_local_rdata,
    input  wire        dmem_resp_err,

    output reg         trap,
    output reg  [31:0] trap_pc,
    output reg  [31:0] trap_instr,
    output reg  [31:0] trap_cause,

    output reg         retire_valid,
    output reg  [31:0] retire_pc,
    output reg  [31:0] retire_instr,
    output reg         retire_wb_en,
    output reg  [4:0]  retire_wb_rd,
    output reg  [31:0] retire_wb_data,
    output reg         retire_mem_valid,
    output reg         retire_mem_we,
    output reg  [31:0] retire_mem_addr,
    output reg  [31:0] retire_mem_wdata,
    output reg  [3:0]  retire_mem_wstrb,
    output reg         retire_trap,
    output reg  [31:0] retire_trap_cause
);
    localparam [31:0] CAUSE_INSTR_ADDR_MISALIGNED = 32'd0;
    localparam [31:0] CAUSE_INSTR_ACCESS_FAULT = 32'd1;
    localparam [31:0] CAUSE_ILLEGAL_INSTR = 32'd2;
    localparam [31:0] CAUSE_BREAKPOINT = 32'd3;
    localparam [31:0] CAUSE_LOAD_ADDR_MISALIGNED = 32'd4;
    localparam [31:0] CAUSE_LOAD_ACCESS_FAULT = 32'd5;
    localparam [31:0] CAUSE_STORE_ADDR_MISALIGNED = 32'd6;
    localparam [31:0] CAUSE_STORE_ACCESS_FAULT = 32'd7;
    localparam [31:0] CAUSE_ECALL_MMODE = 32'd11;
    localparam [31:0] CAUSE_MACHINE_SOFTWARE_INTERRUPT = 32'h8000_0003;
    localparam [31:0] CAUSE_MACHINE_TIMER_INTERRUPT = 32'h8000_0007;
    localparam [31:0] CAUSE_MACHINE_EXTERNAL_INTERRUPT = 32'h8000_000b;
    localparam [31:0] MISA_RV32IM = 32'h4000_1100;

    // CSR encodings are owned by m32_csr; the core only needs the three that are
    // read-only (writes to them are silently dropped in the decode below).
    localparam [11:0] CSR_MISA = 12'h301;
    localparam [11:0] CSR_MHARTID = 12'hf14;
    localparam [11:0] CSR_TINFO = 12'h7a4;
    localparam [31:0] DEBUG_ROM_ENTRY = 32'h0000_0800;

    // Architectural registers live in m32_regfile (u_regfile, below). These are
    // its raw combinational read ports; the operand wires layer WB write-
    // forwarding on top. Read addresses are driven at the instantiation.
    wire [31:0] rd_rs1, rd_rs2, rd_crd, rd_crs2, rd_crs1p, rd_crs2p;
    wire [31:0] rd_zr1s, rd_zr2s, rd_zpop, rd_sp, rd_a0, rd_a1;

    // Branch prediction (BTB + 2-bit BHT) is handled by the m32_branch_predict
    // submodule instantiated below.

    // Instruction fetch state lives in m32_fetch (u_fetch, instantiated below);
    // these nets re-expose the pieces the ID/dpc logic and testbench probes need.
    wire [31:0] if_pc_q;
    wire        ifetch_pending_q;
    wire [31:0] ifetch_pending_pc_q;

    reg        idex_valid_q;
    reg [31:0] idex_pc_q;
    reg [31:0] idex_instr_q;
    reg [15:0] idex_instr_half_q;
    reg        idex_compressed_q;
    reg [31:0] idex_pc_step_q;
    reg        idex_instr_err_q;
    reg        idex_pred_taken_q;
    reg [31:0] idex_pred_target_q;

    reg        wb_valid_q;
    reg [31:0] wb_pc_q;
    reg [31:0] wb_instr_q;
    reg        wb_trap_q;
    reg        wb_interrupt_q;
    reg [31:0] wb_trap_cause_q;
    reg [31:0] wb_trap_value_q;
    reg        wb_wb_en_q;
    reg [4:0]  wb_wb_rd_q;
    reg [31:0] wb_wb_data_q;
    reg        wb_mem_valid_q;
    reg        wb_mem_we_q;
    reg [31:0] wb_mem_addr_q;
    reg [31:0] wb_mem_wdata_q;
    reg [3:0]  wb_mem_wstrb_q;
    reg        wb_csr_write_en_q;
    reg [11:0] wb_csr_addr_q;
    reg [31:0] wb_csr_write_data_q;
    reg        wb_zcmp_first_q;
    reg        wb_minstret_skip_q;
    reg        wb_local_mem_pending_q;
    reg [2:0]  wb_load_funct3_q;

    reg        dmem_pending_q;
    reg        debug_step_pending_q;
    reg        debug_step_arm_q;

    // RV32M divide/remainder is handled by the m32_divider submodule below.
    // These nets carry its state back into the pipeline (and keep the historic
    // div_*_q names visible to hierarchical testbench probes).
    wire       div_busy_q;
    wire       div_result_valid_q;
    wire [31:0] div_result_q;
    reg        zcmp_move_busy_q;
    reg        zcmp_pushpop_busy_q;
    reg        zcmt_busy_q;
    reg [1:0]  zcmp_pushpop_op_q;
    reg [1:0]  zcmp_pushpop_phase_q;
    reg [3:0]  zcmp_pushpop_index_q;
    reg [3:0]  zcmp_pushpop_num_q;
    reg [31:0] zcmp_pushpop_sp_q;
    reg [31:0] zcmp_pushpop_adj_q;
    reg [31:0] zcmp_pushpop_ra_q;

    // The CSR file lives in m32_csr (u_csr, instantiated below). These nets carry
    // the register state and write-forwarding "views" it exports back to the
    // pipeline. The control logic reads only selected fields of each view, and
    // several raw *_q nets exist only so hierarchical testbench probes
    // (dut.csr_*_q) still resolve, so the whole group waives partial/unused bits.
    wire [31:0] csr_read_data;
    wire        csr_read_valid;
    /* verilator lint_off UNUSEDSIGNAL */
    wire [31:0] csr_mstatus_view;
    wire [31:0] csr_mie_view;
    wire [31:0] csr_mtvec_q;     // raw mtvec, for trap_vector_target
    wire [31:0] csr_jvt_view;
    wire [31:0] csr_mepc_view;
    wire [31:0] csr_dpc_view;
    wire [31:0] csr_dcsr_view;
    wire [31:0] csr_tdata1_q;
    wire [31:0] csr_tdata2_q;
    wire [31:0] csr_tdata1b_q;
    wire [31:0] csr_tdata2b_q;
    wire [31:0] csr_mepc_q;      // testbench probe only
    wire [31:0] csr_mcause_q;    // testbench probe only
    wire [31:0] csr_dpc_q;       // testbench probe only
    wire [31:0] csr_dcsr_q;      // testbench probe only
    /* verilator lint_on UNUSEDSIGNAL */
    reg        debug_mode_q;

    // Instruction field + immediate decode (m32_decoder, u_decoder). Pure
    // combinational: register specifiers and every RV32I/C immediate format.
    wire [6:0]  opcode;
    wire [4:0]  rd;
    wire [2:0]  funct3;
    wire [4:0]  rs1;
    wire [4:0]  rs2;
    wire [6:0]  funct7;
    wire [4:0]  c_rd;
    wire [4:0]  c_rs2;
    wire [4:0]  c_rs1p;
    wire [4:0]  c_rs2p;
    wire [4:0]  c_shamt;
    wire [31:0] imm_i;
    wire [31:0] imm_s;
    wire [31:0] imm_b;
    wire [31:0] imm_u;
    wire [31:0] imm_j;
    wire [31:0] c_imm_i;
    wire [31:0] c_imm_lui;
    wire [31:0] c_imm_addi4spn;
    wire [31:0] c_imm_addi16sp;
    wire        c_imm_ci_nonzero;
    wire [31:0] c_imm_lwsw;
    wire [31:0] c_imm_zcb_b;
    wire [31:0] c_imm_zcb_h;
    wire [31:0] c_imm_lwsp;
    wire [31:0] c_imm_swsp;
    wire [31:0] c_imm_j;
    wire [31:0] c_imm_b;
    m32_decoder u_decoder (
        .instr            (idex_instr_q),
        .instr_half       (idex_instr_half_q),
        .opcode           (opcode),
        .rd               (rd),
        .funct3           (funct3),
        .rs1              (rs1),
        .rs2              (rs2),
        .funct7           (funct7),
        .c_rd             (c_rd),
        .c_rs2            (c_rs2),
        .c_rs1p           (c_rs1p),
        .c_rs2p           (c_rs2p),
        .c_shamt          (c_shamt),
        .imm_i            (imm_i),
        .imm_s            (imm_s),
        .imm_b            (imm_b),
        .imm_u            (imm_u),
        .imm_j            (imm_j),
        .c_imm_i          (c_imm_i),
        .c_imm_lui        (c_imm_lui),
        .c_imm_addi4spn   (c_imm_addi4spn),
        .c_imm_addi16sp   (c_imm_addi16sp),
        .c_imm_ci_nonzero (c_imm_ci_nonzero),
        .c_imm_lwsw       (c_imm_lwsw),
        .c_imm_zcb_b      (c_imm_zcb_b),
        .c_imm_zcb_h      (c_imm_zcb_h),
        .c_imm_lwsp       (c_imm_lwsp),
        .c_imm_swsp       (c_imm_swsp),
        .c_imm_j          (c_imm_j),
        .c_imm_b          (c_imm_b)
    );

    // The EX operand-forwarding + address-generation cone forms an apparent
    // combinational loop under zero-latency test memories (request address ->
    // response data -> operand forward -> request address). It is not a real
    // synthesizable cycle (request operands use *_mem_data, which exclude the
    // WB response); waive UNOPTFLAT across the whole cone through the decode
    // always block. Pulling the ALU operands into this cone widened the SCC, so
    // the waiver now starts at the operand-forwarding wires.
    /* verilator lint_off UNOPTFLAT */
    // WB-stage load extract for the overlap-forwarded local-memory load. Uses a
    // second m32_lsu instance (u_lsu_wb below); only its load_data is consumed.
    wire [31:0] wb_load_result;
    wire [31:0] wb_effective_data = wb_local_mem_pending_q && !wb_mem_we_q ?
                                     wb_load_result : wb_wb_data_q;
    // A WB-local load can forward the registered local-memory data bus while
    // it waits. Completion remains gated by wb_commit_valid; deliberately do
    // not qualify operand data with dmem_resp_valid, because response-valid is
    // allowed to be combinational in core-level environments and must never
    // feed back into request issue.
    wire wb_gpr_write = wb_valid_q && !wb_trap_q && wb_wb_en_q && (wb_wb_rd_q != 5'd0);
    wire [31:0] rs1_data = (rs1 == 5'd0) ? 32'b0 :
                            ((wb_gpr_write && (wb_wb_rd_q == rs1)) ? wb_effective_data : rd_rs1);
    wire [31:0] rs2_data = (rs2 == 5'd0) ? 32'b0 :
                            ((wb_gpr_write && (wb_wb_rd_q == rs2)) ? wb_effective_data : rd_rs2);
    wire wb_nonlocal_gpr_write = wb_gpr_write && !wb_local_mem_pending_q;
    wire [31:0] rs1_mem_data = (rs1 == 5'd0) ? 32'b0 :
                                ((wb_nonlocal_gpr_write && (wb_wb_rd_q == rs1)) ?
                                 wb_wb_data_q : rd_rs1);
    wire [31:0] rs2_mem_data = (rs2 == 5'd0) ? 32'b0 :
                                ((wb_nonlocal_gpr_write && (wb_wb_rd_q == rs2)) ?
                                 wb_wb_data_q : rd_rs2);

    wire [31:0] c_rd_data = (c_rd == 5'd0) ? 32'b0 :
                             ((wb_gpr_write && (wb_wb_rd_q == c_rd)) ? wb_effective_data : rd_crd);
    wire [31:0] c_rs2_data = (c_rs2 == 5'd0) ? 32'b0 :
                              ((wb_gpr_write && (wb_wb_rd_q == c_rs2)) ? wb_effective_data : rd_crs2);
    wire [31:0] c_rs1p_data = (wb_gpr_write && (wb_wb_rd_q == c_rs1p)) ? wb_effective_data : rd_crs1p;
    wire [31:0] c_rs2p_data = (wb_gpr_write && (wb_wb_rd_q == c_rs2p)) ? wb_effective_data : rd_crs2p;
    wire [31:0] c_sp_data = (wb_gpr_write && (wb_wb_rd_q == 5'd2)) ? wb_effective_data : rd_sp;
    wire [31:0] c_rs2_mem_data = (c_rs2 == 5'd0) ? 32'b0 :
                                 ((wb_nonlocal_gpr_write && (wb_wb_rd_q == c_rs2)) ?
                                  wb_wb_data_q : rd_crs2);
    wire [31:0] c_rs1p_mem_data = (wb_nonlocal_gpr_write && (wb_wb_rd_q == c_rs1p)) ?
                                   wb_wb_data_q : rd_crs1p;
    wire [31:0] c_rs2p_mem_data = (wb_nonlocal_gpr_write && (wb_wb_rd_q == c_rs2p)) ?
                                   wb_wb_data_q : rd_crs2p;
    wire [31:0] c_sp_mem_data = (wb_nonlocal_gpr_write && (wb_wb_rd_q == 5'd2)) ?
                                 wb_wb_data_q : rd_sp;
    wire [4:0]  c_zcmp_r1s = c_sreg(idex_instr_half_q[9:7]);
    wire [4:0]  c_zcmp_r2s = c_sreg(idex_instr_half_q[4:2]);
    wire [31:0] c_zcmp_r1s_data = (wb_gpr_write && (wb_wb_rd_q == c_zcmp_r1s)) ? wb_effective_data : rd_zr1s;
    wire [31:0] c_zcmp_r2s_data = (wb_gpr_write && (wb_wb_rd_q == c_zcmp_r2s)) ? wb_effective_data : rd_zr2s;
    wire [31:0] c_a0_data = (wb_gpr_write && (wb_wb_rd_q == 5'd10)) ? wb_effective_data : rd_a0;
    wire [31:0] c_a1_data = (wb_gpr_write && (wb_wb_rd_q == 5'd11)) ? wb_effective_data : rd_a1;

    reg [31:0] commit_next_pc;
    reg        commit_wb_en;
    reg [4:0]  commit_wb_rd;
    reg [31:0] commit_wb_data;
    reg        commit_illegal;
    reg [31:0] commit_trap_cause;
    reg [31:0] commit_trap_value;
    reg        commit_redirect;
    reg        commit_bp_valid;
    reg        commit_bp_cond;
    reg        commit_bp_taken;
    reg        commit_mem_is_load;
    reg        commit_mem_is_store;
    reg        commit_mem_done;
    reg [2:0]  commit_load_funct3;
    reg        commit_stall;
    reg [31:0] commit_mem_addr;
    reg [31:0] commit_mem_wdata;
    reg [3:0]  commit_mem_wstrb;
    reg        commit_csr_en;
    reg        commit_csr_write_en;
    reg        commit_mret;
    reg        commit_dret;
    reg [11:0] commit_csr_addr;
    reg [31:0] commit_csr_write_data;
    reg [31:0] commit_csr_write_mask;
    reg [31:0] commit_csr_read_data;
    reg [31:0] commit_csr_imm_data;
    reg        commit_csr_valid;
    reg        branch_taken;
    reg [31:0] load_data;
    /* verilator lint_off UNUSEDSIGNAL */
    reg [63:0] mul_uu;   // compressed c.mul (only [31:0] used; OP muls use m32_alu)
    /* verilator lint_on UNUSEDSIGNAL */
    reg        commit_div_start;
    reg        commit_div_rem_op;
    reg        commit_div_quot_neg;
    reg        commit_div_rem_neg;
    reg [31:0] commit_div_lhs_abs;
    reg [31:0] commit_div_rhs_abs;
    reg        commit_zcmp_move;
    reg        commit_zcmp_first;
    reg        commit_zcmp_pushpop;
    reg        commit_zcmp_pushpop_capture;
    reg        commit_zcmt;
    reg        commit_minstret_skip;
    reg [31:0] zcmt_entry_addr;
    reg [1:0]  zcmp_pushpop_op;
    reg [1:0]  zcmp_pushpop_phase;
    reg [3:0]  zcmp_pushpop_index;
    reg [3:0]  zcmp_pushpop_num;
    reg [31:0] zcmp_pushpop_sp;
    reg [31:0] zcmp_pushpop_adj;
    reg [31:0] zcmp_pushpop_addr;
    reg [4:0]  zcmp_pushpop_rd;
    reg [31:0] zcmp_pushpop_rdata;
    reg        zcmp_pushpop_last_mem;

    localparam [1:0] ZCMP_PUSHP_OP_PUSH = 2'd0;
    localparam [1:0] ZCMP_PUSHP_OP_POP = 2'd1;
    localparam [1:0] ZCMP_PUSHP_OP_POPRETZ = 2'd2;
    localparam [1:0] ZCMP_PUSHP_OP_POPRET = 2'd3;
    localparam [1:0] ZCMP_PUSHP_PHASE_MEM = 2'd0;
    localparam [1:0] ZCMP_PUSHP_PHASE_SP = 2'd1;
    localparam [1:0] ZCMP_PUSHP_PHASE_A0 = 2'd2;

    function [4:0] c_sreg;
        input [2:0] enc;
        begin
            case (enc)
                3'd0: c_sreg = 5'd8;
                3'd1: c_sreg = 5'd9;
                3'd2: c_sreg = 5'd18;
                3'd3: c_sreg = 5'd19;
                3'd4: c_sreg = 5'd20;
                3'd5: c_sreg = 5'd21;
                3'd6: c_sreg = 5'd22;
                default: c_sreg = 5'd23;
            endcase
        end
    endfunction

    function [4:0] zcmp_pushpop_reg;
        input [3:0] index;
        begin
            case (index)
                4'd0: zcmp_pushpop_reg = 5'd1;
                4'd1: zcmp_pushpop_reg = 5'd8;
                4'd2: zcmp_pushpop_reg = 5'd9;
                4'd3: zcmp_pushpop_reg = 5'd18;
                4'd4: zcmp_pushpop_reg = 5'd19;
                4'd5: zcmp_pushpop_reg = 5'd20;
                4'd6: zcmp_pushpop_reg = 5'd21;
                4'd7: zcmp_pushpop_reg = 5'd22;
                4'd8: zcmp_pushpop_reg = 5'd23;
                4'd9: zcmp_pushpop_reg = 5'd24;
                4'd10: zcmp_pushpop_reg = 5'd25;
                4'd11: zcmp_pushpop_reg = 5'd26;
                default: zcmp_pushpop_reg = 5'd27;
            endcase
        end
    endfunction

    function [3:0] zcmp_pushpop_num_regs;
        input [3:0] rlist;
        begin
            case (rlist)
                4'd4: zcmp_pushpop_num_regs = 4'd1;
                4'd5: zcmp_pushpop_num_regs = 4'd2;
                4'd6: zcmp_pushpop_num_regs = 4'd3;
                4'd7: zcmp_pushpop_num_regs = 4'd4;
                4'd8: zcmp_pushpop_num_regs = 4'd5;
                4'd9: zcmp_pushpop_num_regs = 4'd6;
                4'd10: zcmp_pushpop_num_regs = 4'd7;
                4'd11: zcmp_pushpop_num_regs = 4'd8;
                4'd12: zcmp_pushpop_num_regs = 4'd9;
                4'd13: zcmp_pushpop_num_regs = 4'd10;
                4'd14: zcmp_pushpop_num_regs = 4'd11;
                4'd15: zcmp_pushpop_num_regs = 4'd13;
                default: zcmp_pushpop_num_regs = 4'd0;
            endcase
        end
    endfunction

    function [31:0] zcmp_pushpop_stack_base;
        input [3:0] num_regs;
        begin
            case (num_regs)
                4'd0: zcmp_pushpop_stack_base = 32'd0;
                4'd1, 4'd2, 4'd3, 4'd4: zcmp_pushpop_stack_base = 32'd16;
                4'd5, 4'd6, 4'd7, 4'd8: zcmp_pushpop_stack_base = 32'd32;
                4'd9, 4'd10, 4'd11, 4'd12: zcmp_pushpop_stack_base = 32'd48;
                default: zcmp_pushpop_stack_base = 32'd64;
            endcase
        end
    endfunction

    wire [31:0] misa_value = MISA_RV32IM | (ENABLE_RVC ? 32'h0000_0004 : 32'b0);
    // CSR WB entries are never local-memory-pending, so their bypass does not
    // need the memory-response-qualified wb_commit_valid term. This is both the
    // commit qualifier and the write-forwarding qualifier handed to m32_csr.
    wire wb_csr_write = wb_valid_q && !trap && !wb_trap_q && wb_csr_write_en_q;
    // Vectored trap entry offset (mtvec.mode==1) applies only to interrupts.
    wire [31:0] trap_vector_target = {csr_mtvec_q[31:2], 2'b00} +
                                     ((csr_mtvec_q[0] && wb_interrupt_q) ?
                                      {24'b0, wb_trap_cause_q[5:0], 2'b00} : 32'b0);
    wire debug_trigger_execute = (csr_tdata1_q[31:28] == 4'd2) && csr_tdata1_q[6] &&
                                 (csr_tdata1_q[15:12] == 4'd1) && csr_tdata1_q[2] &&
                                 !csr_tdata1_q[1] && !csr_tdata1_q[0] && !debug_mode_q;
    wire [31:0] debug_trigger_addr = csr_tdata2_q;
    wire [3:0] debug_trigger_match = csr_tdata1_q[10:7];
    wire debug_trigger_chain = csr_tdata1_q[11];
    wire debug_trigger1_execute = (csr_tdata1b_q[31:28] == 4'd2) && csr_tdata1b_q[6] &&
                                  (csr_tdata1b_q[15:12] == 4'd1) && csr_tdata1b_q[2] &&
                                  !csr_tdata1b_q[1] && !csr_tdata1b_q[0] && !debug_mode_q;
    wire [31:0] debug_trigger1_addr = csr_tdata2b_q;
    wire [3:0] debug_trigger1_match = csr_tdata1b_q[10:7];
    wire machine_software_pending = software_irq && csr_mstatus_view[3] && csr_mie_view[3];
    wire machine_timer_pending = timer_irq && csr_mstatus_view[3] && csr_mie_view[7];
    wire machine_external_pending = external_irq && csr_mstatus_view[3] && csr_mie_view[11];
    wire machine_interrupt_pending = machine_external_pending || machine_software_pending || machine_timer_pending;
    wire [31:0] machine_interrupt_cause = machine_external_pending ?
                                          CAUSE_MACHINE_EXTERNAL_INTERRUPT :
                                          machine_software_pending ?
                                          CAUSE_MACHINE_SOFTWARE_INTERRUPT :
                                          CAUSE_MACHINE_TIMER_INTERRUPT;
    wire idex_memory_op = idex_valid_q && !idex_compressed_q &&
                          ((opcode == 7'b0000011) || (opcode == 7'b0100011));
    wire machine_interrupt_take =
        machine_interrupt_pending &&
        !debug_mode_q &&
        (!debug_step_pending_q || csr_dcsr_view[11]) &&
        !zcmp_pushpop_busy_q &&
        !zcmt_busy_q &&
        !idex_memory_op;
    wire debug_execute_trigger0_raw_match =
        debug_trigger_execute && idex_valid_q &&
        trigger_addr_match(debug_trigger_match, idex_pc_q, debug_trigger_addr);
    wire debug_execute_trigger1_raw_match =
        debug_trigger1_execute && idex_valid_q &&
        trigger_addr_match(debug_trigger1_match, idex_pc_q, debug_trigger1_addr);
    wire debug_execute_trigger0_match =
        debug_execute_trigger0_raw_match &&
        (!debug_trigger_chain || debug_execute_trigger1_raw_match);
    wire debug_execute_trigger1_match =
        debug_execute_trigger1_raw_match &&
        (!debug_trigger_chain || debug_execute_trigger0_raw_match);
    wire debug_execute_trigger_match =
        debug_execute_trigger0_match || debug_execute_trigger1_match;
    wire debug_ebreak_match =
        csr_dcsr_view[15] && !debug_mode_q && idex_valid_q &&
        ((ENABLE_RVC && idex_compressed_q && (idex_instr_half_q == 16'h9002)) ||
         (!idex_compressed_q && (idex_instr_q == 32'h0010_0073)));
    // (UNOPTFLAT already waived from the operand-forwarding wires above through
    // the decode always block; this request-fire alias is inside that cone.)
    wire dmem_request_fire = dmem_valid && dmem_ready;
    wire ex_zcmp_first = idex_valid_q && commit_zcmp_move && commit_zcmp_first &&
                         !debug_execute_trigger_match && !debug_ebreak_match;
    wire ex_zcmp_pushpop_capture =
        idex_valid_q && commit_stall && commit_zcmp_pushpop && commit_zcmp_pushpop_capture &&
        !commit_illegal && !machine_interrupt_take &&
        !debug_execute_trigger_match && !debug_ebreak_match;
    wire ex_zcmt_pending = idex_valid_q && commit_zcmt && dmem_request_fire && !commit_mem_done &&
                           !commit_illegal && !machine_interrupt_take &&
                           !debug_execute_trigger_match && !debug_ebreak_match;
    wire wb_commit_valid = wb_valid_q && !trap &&
                           (!wb_local_mem_pending_q || dmem_resp_valid);
    wire wb_slot_available = !wb_valid_q || wb_commit_valid;
    wire ex_local_mem_overlap = idex_valid_q && dmem_is_dtcm && dmem_request_fire &&
                                !debug_mode_q && !commit_illegal &&
                                (commit_mem_is_load || commit_mem_is_store) &&
                                !commit_mem_done && !commit_zcmp_pushpop && !commit_zcmt;
    wire ex_mem_depends_on_wb_local_load =
        wb_valid_q && wb_local_mem_pending_q && !wb_mem_we_q &&
        (wb_wb_rd_q != 5'd0) &&
        ((!idex_compressed_q &&
          (((opcode == 7'b0000011) && (wb_wb_rd_q == rs1)) ||
           ((opcode == 7'b0100011) &&
            ((wb_wb_rd_q == rs1) || (wb_wb_rd_q == rs2))))) ||
         (idex_compressed_q &&
          ((wb_wb_rd_q == c_rd) || (wb_wb_rd_q == c_rs2) ||
           (wb_wb_rd_q == c_rs1p) || (wb_wb_rd_q == c_rs2p) ||
           (wb_wb_rd_q == 5'd2))));
    wire ex_stage_done = !commit_stall || ex_local_mem_overlap;
    wire ex_wb_capture = idex_valid_q && wb_slot_available &&
                         (ex_stage_done || ex_zcmp_first || ex_zcmp_pushpop_capture);
    wire ex_complete = idex_valid_q && wb_slot_available && ex_stage_done;
    wire ex_trap = ex_complete && (commit_illegal || machine_interrupt_take);
    wire ex_redirect_or_trap = ex_complete && (commit_mispredict || ex_trap);
    wire wb_redirect_or_trap = wb_commit_valid && wb_trap_q;
    wire debug_halt_drain = !debug_mode_q && debug_req;
    wire debug_halt_idle = !dmem_pending_q && !(wb_valid_q && wb_local_mem_pending_q) &&
                            !div_busy_q && !zcmp_move_busy_q &&
                            !zcmp_pushpop_busy_q && !zcmt_busy_q && !wb_valid_q;

    // Pipeline-flush triggers: the six mutually-exclusive events that abandon the
    // current pipeline contents and redirect the fetch PC (debug entry via
    // single-step, ebreak, execute trigger, or halt request; a breakpoint taken
    // while already in debug mode; and an ordinary exception/interrupt trap).
    // Defined once here so the sequential state machine and the multi-cycle
    // functional units (e.g. m32_divider) share a single source of truth.
    wire dbg_wb_local_stall = wb_valid_q && wb_local_mem_pending_q && !dmem_resp_valid;
    wire dbg_enter_step = !debug_mode_q && debug_step_pending_q && wb_commit_valid &&
                          !wb_interrupt_q && !dmem_pending_q && !wb_local_mem_pending_q &&
                          !div_busy_q && !zcmp_move_busy_q && !zcmp_pushpop_busy_q &&
                          !zcmt_busy_q;
    wire dbg_enter_ebreak = !debug_mode_q && debug_ebreak_match && !dmem_pending_q &&
                            !dbg_wb_local_stall && !div_busy_q && !zcmp_move_busy_q &&
                            !zcmp_pushpop_busy_q && !zcmt_busy_q;
    wire dbg_enter_trigger = !debug_mode_q && debug_execute_trigger_match && !dmem_pending_q &&
                             !dbg_wb_local_stall && !div_busy_q && !zcmp_move_busy_q &&
                             !zcmp_pushpop_busy_q && !zcmt_busy_q;
    wire dbg_enter_haltreq = !debug_mode_q && debug_req && debug_halt_idle;
    wire dbg_bp_in_debug = wb_commit_valid && wb_trap_q && debug_mode_q &&
                           (wb_trap_cause_q == CAUSE_BREAKPOINT);
    wire trap_enter = wb_commit_valid && wb_trap_q;
    wire pipeline_flush = dbg_enter_step || dbg_enter_ebreak || dbg_enter_trigger ||
                          dbg_enter_haltreq || dbg_bp_in_debug || trap_enter;

    // CSR-file event signals (consumed by m32_csr / u_csr). retire counter,
    // mret, and the debug-entry dpc/dcsr write are all events the CSR file
    // applies with the same priority the pipeline uses for its flush.
    wire csr_minstret_en = wb_commit_valid && !wb_trap_q &&
                           !wb_zcmp_first_q && !wb_minstret_skip_q;
    wire csr_mret_en = ex_complete && commit_mret;
    wire csr_dbg_entry_en = dbg_enter_step || dbg_enter_ebreak ||
                            dbg_enter_trigger || dbg_enter_haltreq;
    wire [2:0] csr_dbg_entry_cause = dbg_enter_step    ? 3'd4 :
                                     dbg_enter_ebreak  ? 3'd3 :
                                     dbg_enter_trigger ? 3'd2 : 3'd1;
    wire [31:0] csr_dbg_entry_dpc =
        dbg_enter_step ? (wb_trap_q ? (TRAP_TO_HANDLER ? trap_vector_target : wb_pc_q) : if_pc_q) :
        (dbg_enter_ebreak || dbg_enter_trigger) ? idex_pc_q :
        (idex_valid_q ? idex_pc_q : (ifetch_pending_q ? ifetch_pending_pc_q : if_pc_q));

    wire idex_can_accept = !debug_halt_drain && !wb_redirect_or_trap &&
                            !zcmp_pushpop_busy_q && !zcmt_busy_q &&
                            (!idex_valid_q || ex_complete);
    // Instruction fetch (PC, request/response, RVC realignment) lives in
    // m32_fetch (u_fetch, instantiated below). It presents a fetch packet that
    // the ID stage latches into ID/EX. Redirect targets:
    //   - flush: debug entry -> debug ROM; exception/interrupt -> trap target.
    //   - EX redirect/trap: the mispredicted / trapping instruction's target.
    wire [31:0] fetch_flush_pc = (csr_dbg_entry_en || dbg_bp_in_debug) ? DEBUG_ROM_ENTRY :
                                 (TRAP_TO_HANDLER ? trap_vector_target : wb_pc_q);
    wire [31:0] fetch_ex_target = ex_trap ? idex_pc_q : commit_next_pc;

    wire        fetch_response_fire;
    wire        fetch_instr_valid;
    wire        fetch_rvc_cross_start;
    wire [31:0] fetch_instr_pc;
    wire [31:0] fetch_instr_word;
    wire [15:0] fetch_instr_half;
    wire        fetch_instr_compressed;
    wire        fetch_instr_err;
    wire [31:0] fetch_instr_step;

    // Speculative branch prediction (see m32_branch_predict, u_bpred below). The
    // predictor is looked up combinationally with fetch_instr_pc and updated when
    // a branch/jump resolves in EX. Predict on any COMPLETE instruction: the low
    // half of a boundary-crossing 32-bit instruction (rvc_cross_start) is not yet
    // complete, so prediction is suppressed there and a cross-word branch is
    // predicted when its high half lands, like any other.
    wire        bpred_lookup_taken;
    wire [31:0] fetch_pred_target;
    /* verilator lint_off UNUSEDSIGNAL */
    wire        bpred_lookup_hit;   // exposed for observability; taken subsumes it
    /* verilator lint_on UNUSEDSIGNAL */
    wire fetch_pred_taken = bpred_lookup_taken && !fetch_rvc_cross_start;
    // Update the BTB/BHT when a branch/jump retires from EX (never during a
    // pipeline flush, which mirrors the original "normal path only" gating).
    wire bpred_update_en = ex_complete && commit_bp_valid && !pipeline_flush;

    m32_fetch #(
        .RESET_VECTOR (RESET_VECTOR),
        .ENABLE_RVC   (ENABLE_RVC)
    ) u_fetch (
        .clk                 (clk),
        .rst_n               (rst_n),
        .trap                (trap),
        .imem_addr           (imem_addr),
        .imem_valid          (imem_valid),
        .imem_ready          (imem_ready),
        .imem_rdata          (imem_rdata),
        .imem_resp_valid     (imem_resp_valid),
        .imem_resp_ready     (imem_resp_ready),
        .imem_resp_err       (imem_resp_err),
        .imem_redirect_valid (imem_redirect_valid),
        .imem_redirect_addr  (imem_redirect_addr),
        .can_accept          (idex_can_accept),
        .ex_redirect_or_trap (ex_redirect_or_trap),
        .ex_target           (fetch_ex_target),
        .flush_valid         (pipeline_flush),
        .flush_pc            (fetch_flush_pc),
        .pred_taken          (fetch_pred_taken),
        .pred_target         (fetch_pred_target),
        .response_fire       (fetch_response_fire),
        .instr_valid         (fetch_instr_valid),
        .rvc_cross_start     (fetch_rvc_cross_start),
        .instr_pc            (fetch_instr_pc),
        .instr_word          (fetch_instr_word),
        .instr_half          (fetch_instr_half),
        .instr_compressed    (fetch_instr_compressed),
        .instr_err           (fetch_instr_err),
        .instr_step          (fetch_instr_step),
        .if_pc_o             (if_pc_q),
        .ifetch_pending_o    (ifetch_pending_q),
        .ifetch_pending_pc_o (ifetch_pending_pc_q)
    );

    // ---- Architectural register file ----------------------------------------
    // Writeback commits a GPR result only on the normal (non-flush) retire path;
    // m32_regfile enforces x0 == 0. The Zcmp push/pop register is read via a
    // continuous address (not the decode always-block reg) so the combinational
    // read port is stable within a decode evaluation.
    wire regfile_we = !pipeline_flush && wb_commit_valid && !wb_trap_q && wb_wb_en_q;
    wire [4:0] zpop_rd_addr =
        zcmp_pushpop_reg(zcmp_pushpop_busy_q ? zcmp_pushpop_index_q : 4'd0);
    m32_regfile u_regfile (
        .clk      (clk),
        .rst_n    (rst_n),
        .we       (regfile_we),
        .waddr    (wb_wb_rd_q),
        .wdata    (wb_effective_data),
        .ra_rs1   (rs1),
        .ra_rs2   (rs2),
        .ra_crd   (c_rd),
        .ra_crs2  (c_rs2),
        .ra_crs1p (c_rs1p),
        .ra_crs2p (c_rs2p),
        .ra_zr1s  (c_zcmp_r1s),
        .ra_zr2s  (c_zcmp_r2s),
        .ra_zpop  (zpop_rd_addr),
        .rd_rs1   (rd_rs1),
        .rd_rs2   (rd_rs2),
        .rd_crd   (rd_crd),
        .rd_crs2  (rd_crs2),
        .rd_crs1p (rd_crs1p),
        .rd_crs2p (rd_crs2p),
        .rd_zr1s  (rd_zr1s),
        .rd_zr2s  (rd_zr2s),
        .rd_zpop  (rd_zpop),
        .rd_sp    (rd_sp),
        .rd_a0    (rd_a0),
        .rd_a1    (rd_a1)
    );

    assign debug_mode = debug_mode_q;
    // The core permits only one outstanding D-side operation and always has
    // storage for its response (EX for non-local, WB for overlapped local).
    // Never feed pending-state retirement back into response ready: doing so
    // can strand an AXI response when pending clears on the acceptance edge.
    assign dmem_resp_ready = 1'b1;

    // ---- RV32M sequential divide / remainder unit ---------------------------
    // The EX decode computes the operand magnitudes and sign bookkeeping into the
    // commit_div_* signals; this unit runs the multi-cycle long division and
    // reports busy/result back to the stall logic.
    m32_divider u_divider (
        .clk          (clk),
        .rst_n        (rst_n),
        .trap         (trap),
        .flush        (pipeline_flush),
        .consume      (ex_complete),
        .start        (commit_div_start),
        .rem_op       (commit_div_rem_op),
        .quot_neg     (commit_div_quot_neg),
        .rem_neg      (commit_div_rem_neg),
        .lhs_abs      (commit_div_lhs_abs),
        .rhs_abs      (commit_div_rhs_abs),
        .busy         (div_busy_q),
        .result_valid (div_result_valid_q),
        .result       (div_result_q)
    );

    // ---- Branch predictor (BTB + 2-bit BHT) ---------------------------------
    m32_branch_predict #(
        .INDEX_BITS (BTB_INDEX_BITS)
    ) u_bpred (
        .clk           (clk),
        .rst_n         (rst_n),
        .lookup_pc     (fetch_instr_pc),
        .lookup_hit    (bpred_lookup_hit),
        .lookup_taken  (bpred_lookup_taken),
        .lookup_target (fetch_pred_target),
        .update_en     (bpred_update_en),
        .update_pc     (idex_pc_q),
        .update_cond   (commit_bp_cond),
        .update_taken  (commit_bp_taken),
        .update_target (commit_next_pc)
    );

    // ---- Control and Status Register file -----------------------------------
    m32_csr #(
        .RESET_VECTOR (RESET_VECTOR)
    ) u_csr (
        .clk               (clk),
        .rst_n             (rst_n),
        .trap              (trap),
        .debug_mode        (debug_mode_q),
        .timer_irq         (timer_irq),
        .software_irq      (software_irq),
        .external_irq      (external_irq),
        .misa_value        (misa_value),
        // Read address is the instruction's CSR field directly (identical to
        // commit_csr_addr) so the read port does not appear to depend on the
        // decode always-block's own outputs -> no false combinational loop.
        .read_addr         (idex_instr_q[31:20]),
        .read_data         (csr_read_data),
        .read_valid        (csr_read_valid),
        .mstatus_view      (csr_mstatus_view),
        .mie_view          (csr_mie_view),
        .mtvec_q_o         (csr_mtvec_q),
        .jvt_view          (csr_jvt_view),
        .mepc_view         (csr_mepc_view),
        .mepc_q_o          (csr_mepc_q),
        .mcause_q_o        (csr_mcause_q),
        .dpc_view          (csr_dpc_view),
        .dpc_q_o           (csr_dpc_q),
        .dcsr_view         (csr_dcsr_view),
        .dcsr_q_o          (csr_dcsr_q),
        .tdata1_q_o        (csr_tdata1_q),
        .tdata2_q_o        (csr_tdata2_q),
        .tdata1b_q_o       (csr_tdata1b_q),
        .tdata2b_q_o       (csr_tdata2b_q),
        .wb_csr_write      (wb_csr_write),
        .wb_csr_addr       (wb_csr_addr_q),
        .wb_csr_write_data (wb_csr_write_data_q),
        .minstret_en       (csr_minstret_en),
        .dbg_entry_en      (csr_dbg_entry_en),
        .dbg_entry_dpc     (csr_dbg_entry_dpc),
        .dbg_entry_cause   (csr_dbg_entry_cause),
        .dbg_bp_in_debug   (dbg_bp_in_debug),
        .trap_enter        (trap_enter),
        .trap_epc          (wb_pc_q),
        .trap_cause        (wb_trap_cause_q),
        .trap_value        (wb_trap_value_q),
        .mret_en           (csr_mret_en)
    );

    // ---- Integer ALU (arith/logic/shift + multiply) -------------------------
    // Operand and op selection are pure functions of the instruction fields, so
    // the ALU never depends on the decode block's own outputs.
    localparam [3:0] ALU_ADD=4'd0, ALU_SUB=4'd1, ALU_SLL=4'd2, ALU_SLT=4'd3,
                     ALU_SLTU=4'd4, ALU_XOR=4'd5, ALU_SRL=4'd6, ALU_SRA=4'd7,
                     ALU_OR=4'd8, ALU_AND=4'd9, ALU_MUL=4'd10, ALU_MULH=4'd11,
                     ALU_MULHSU=4'd12, ALU_MULHU=4'd13;
    function [3:0] alu_op_decode;
        input        is_reg;   // 1 = OP (R-type), 0 = OP-IMM
        input [2:0]  f3;
        input [6:0]  f7;
        begin
            if (is_reg && (f7 == 7'b0000001)) begin
                case (f3)
                    3'b000:  alu_op_decode = ALU_MUL;
                    3'b001:  alu_op_decode = ALU_MULH;
                    3'b010:  alu_op_decode = ALU_MULHSU;
                    default: alu_op_decode = ALU_MULHU;   // 011 (1xx = div/rem)
                endcase
            end else begin
                case (f3)
                    3'b000:  alu_op_decode = (is_reg && f7[5]) ? ALU_SUB : ALU_ADD;
                    3'b001:  alu_op_decode = ALU_SLL;
                    3'b010:  alu_op_decode = ALU_SLT;
                    3'b011:  alu_op_decode = ALU_SLTU;
                    3'b100:  alu_op_decode = ALU_XOR;
                    3'b101:  alu_op_decode = f7[5] ? ALU_SRA : ALU_SRL;
                    3'b110:  alu_op_decode = ALU_OR;
                    default: alu_op_decode = ALU_AND;      // 111
                endcase
            end
        end
    endfunction
    wire        alu_src_reg = (opcode == 7'b0110011);          // OP vs OP-IMM
    wire [3:0]  alu_op_sel = alu_op_decode(alu_src_reg, funct3, funct7);
    wire [31:0] alu_operand_a = rs1_data;
    wire [31:0] alu_operand_b = alu_src_reg ? rs2_data : imm_i;
    wire [31:0] alu_y;
    m32_alu u_alu (
        .op (alu_op_sel),
        .a  (alu_operand_a),
        .b  (alu_operand_b),
        .y  (alu_y)
    );

    // ---- Load/Store datapath (byte-lane steering + alignment) ---------------
    // EX access for the base RV32 load/store path (compressed and Zc memory ops
    // still format inline pending the decoder rewrite). Address is base + the
    // right immediate; operands are continuous so the unit adds no real loop.
    wire        lsu_is_store = (opcode == 7'b0100011);
    wire [31:0] lsu_addr = rs1_mem_data + (lsu_is_store ? imm_s : imm_i);
    wire [31:0] lsu_load_data;
    wire [31:0] lsu_store_wdata;
    wire [3:0]  lsu_store_wstrb;
    wire        lsu_misaligned;
    m32_lsu u_lsu (
        .funct3      (funct3),
        .addr        (lsu_addr),
        .store_src   (rs2_mem_data),
        .mem_rdata   (dmem_rdata),
        .load_data   (lsu_load_data),
        .store_wdata (lsu_store_wdata),
        .store_wstrb (lsu_store_wstrb),
        .misaligned  (lsu_misaligned)
    );

    // WB-stage load extract for the overlap-forwarded local-memory load.
    /* verilator lint_off UNUSEDSIGNAL */
    wire [31:0] lsu_wb_store_wdata;
    wire [3:0]  lsu_wb_store_wstrb;
    wire        lsu_wb_misaligned;
    /* verilator lint_on UNUSEDSIGNAL */
    m32_lsu u_lsu_wb (
        .funct3      (wb_load_funct3_q),
        .addr        (wb_mem_addr_q),
        .store_src   (32'b0),
        .mem_rdata   (dmem_local_rdata),
        .load_data   (wb_load_result),
        .store_wdata (lsu_wb_store_wdata),
        .store_wstrb (lsu_wb_store_wstrb),
        .misaligned  (lsu_wb_misaligned)
    );

    function trigger_addr_match;
        input [3:0]  match;
        input [31:0] compare_value;
        input [31:0] tdata2_value;
        integer bit_index;
        reg [5:0] ignore_bits;
        reg found_zero;
        reg [31:0] ignore_mask;
        begin
            trigger_addr_match = 1'b0;
            if (match == 4'd0) begin
                trigger_addr_match = compare_value == tdata2_value;
            end else if (match == 4'd1) begin
                ignore_bits = 6'd0;
                found_zero = 1'b0;
                for (bit_index = 0; bit_index < 32; bit_index = bit_index + 1) begin
                    if (!found_zero && !tdata2_value[bit_index]) begin
                        ignore_bits = bit_index[5:0] + 6'd1;
                        found_zero = 1'b1;
                    end
                end
                if (found_zero && (ignore_bits < 6'd32)) begin
                    ignore_mask = (32'h0000_0001 << ignore_bits) - 32'd1;
                    trigger_addr_match =
                        (compare_value & ~ignore_mask) == (tdata2_value & ~ignore_mask);
                end
            end
        end
    endfunction

    always @* begin
        commit_next_pc = idex_pc_q + idex_pc_step_q;
        commit_wb_en = 1'b0;
        commit_wb_rd = rd;
        commit_wb_data = 32'b0;
        commit_illegal = 1'b0;
        commit_trap_cause = CAUSE_ILLEGAL_INSTR;
        commit_trap_value = 32'b0;
        commit_redirect = 1'b0;
        commit_bp_valid = 1'b0;
        commit_bp_cond = 1'b0;
        commit_bp_taken = 1'b0;
        commit_mem_is_load = 1'b0;
        commit_mem_is_store = 1'b0;
        commit_mem_done = 1'b0;
        commit_load_funct3 = funct3;
        commit_stall = 1'b0;
        commit_mem_addr = 32'b0;
        commit_mem_wdata = 32'b0;
        commit_mem_wstrb = 4'b0000;
        commit_csr_en = 1'b0;
        commit_csr_write_en = 1'b0;
        commit_mret = 1'b0;
        commit_dret = 1'b0;
        commit_csr_addr = idex_instr_q[31:20];
        commit_csr_write_data = 32'b0;
        commit_csr_write_mask = 32'b0;
        commit_csr_read_data = 32'b0;
        commit_csr_imm_data = {27'b0, rs1};
        commit_csr_valid = 1'b0;
        branch_taken = 1'b0;
        load_data = 32'b0;
        mul_uu = 64'b0;
        commit_div_start = 1'b0;
        commit_div_rem_op = 1'b0;
        commit_div_quot_neg = 1'b0;
        commit_div_rem_neg = 1'b0;
        commit_div_lhs_abs = 32'b0;
        commit_div_rhs_abs = 32'b0;
        commit_zcmp_move = 1'b0;
        commit_zcmp_first = 1'b0;
        commit_zcmp_pushpop = 1'b0;
        commit_zcmp_pushpop_capture = 1'b0;
        commit_zcmt = 1'b0;
        commit_minstret_skip = 1'b0;
        zcmt_entry_addr = 32'b0;
        zcmp_pushpop_op = zcmp_pushpop_busy_q ? zcmp_pushpop_op_q : ZCMP_PUSHP_OP_PUSH;
        zcmp_pushpop_phase = zcmp_pushpop_busy_q ? zcmp_pushpop_phase_q : ZCMP_PUSHP_PHASE_MEM;
        zcmp_pushpop_index = zcmp_pushpop_busy_q ? zcmp_pushpop_index_q : 4'd0;
        zcmp_pushpop_num = zcmp_pushpop_busy_q ?
                           zcmp_pushpop_num_q : zcmp_pushpop_num_regs(idex_instr_half_q[7:4]);
        zcmp_pushpop_sp = zcmp_pushpop_busy_q ? zcmp_pushpop_sp_q : c_sp_mem_data;
        zcmp_pushpop_adj = zcmp_pushpop_busy_q ?
                           zcmp_pushpop_adj_q :
                           (zcmp_pushpop_stack_base(zcmp_pushpop_num_regs(idex_instr_half_q[7:4])) +
                            {26'b0, idex_instr_half_q[3:2], 4'b0000});
        zcmp_pushpop_addr = 32'b0;
        zcmp_pushpop_rd = zcmp_pushpop_reg(zcmp_pushpop_index);
        zcmp_pushpop_rdata = ((wb_nonlocal_gpr_write && (wb_wb_rd_q == zcmp_pushpop_rd)) ?
                              wb_wb_data_q : rd_zpop);
        zcmp_pushpop_last_mem = (zcmp_pushpop_index == (zcmp_pushpop_num - 4'd1));

        dmem_valid = 1'b0;
        dmem_we = 1'b0;
        dmem_addr = 32'b0;
        dmem_wdata = 32'b0;
        dmem_wstrb = 4'b0000;

        if (idex_valid_q) begin
            if (machine_interrupt_take) begin
                commit_illegal = 1'b1;
                commit_trap_cause = machine_interrupt_cause;
            end else if (idex_instr_err_q) begin
                commit_illegal = 1'b1;
                commit_trap_cause = CAUSE_INSTR_ACCESS_FAULT;
            end else if (idex_compressed_q) begin
                if (((idex_instr_half_q[1:0] == 2'b00) &&
                     (idex_instr_half_q[15:13] == 3'b010)) ||
                    ((idex_instr_half_q[1:0] == 2'b10) &&
                     (idex_instr_half_q[15:13] == 3'b010))) begin
                    commit_load_funct3 = 3'b010;
                end else if ((idex_instr_half_q[1:0] == 2'b00) &&
                             (idex_instr_half_q[15:13] == 3'b100) &&
                             (idex_instr_half_q[12:10] == 3'b000)) begin
                    commit_load_funct3 = 3'b100;
                end else if ((idex_instr_half_q[1:0] == 2'b00) &&
                             (idex_instr_half_q[15:13] == 3'b100) &&
                             (idex_instr_half_q[12:10] == 3'b001)) begin
                    commit_load_funct3 = idex_instr_half_q[6] ? 3'b001 : 3'b101;
                end
                case (idex_instr_half_q[1:0])
                    2'b00: begin
                        case (idex_instr_half_q[15:13])
                            3'b000: begin
                                if (idex_instr_half_q[12:5] == 8'b0) begin
                                    commit_illegal = 1'b1;
                                end else begin
                                    commit_wb_en = 1'b1;
                                    commit_wb_rd = c_rs2p;
                                    commit_wb_data = c_sp_data + c_imm_addi4spn;
                                end
                            end
                            3'b010: begin
                                commit_mem_is_load = 1'b1;
                                commit_mem_addr = c_rs1p_mem_data + c_imm_lwsw;
                                dmem_valid = !dmem_pending_q;
                                dmem_addr = commit_mem_addr;
                                commit_mem_done = (dmem_pending_q || (dmem_request_fire && dmem_is_local)) && dmem_resp_valid;
                                if (commit_mem_addr[1:0] != 2'b00) begin
                                    commit_illegal = 1'b1;
                                    commit_trap_cause = CAUSE_LOAD_ADDR_MISALIGNED;
                                    commit_trap_value = commit_mem_addr;
                                    dmem_valid = 1'b0;
                                end else begin
                                    commit_wb_rd = c_rs2p;
                                    commit_wb_data = dmem_rdata;
                                    if (!commit_illegal) begin
                                        commit_stall = !commit_mem_done;
                                        commit_wb_en = commit_mem_done && !dmem_resp_err;
                                        if (commit_mem_done && dmem_resp_err) begin
                                            commit_illegal = 1'b1;
                                            commit_stall = 1'b0;
                                            commit_trap_cause = CAUSE_LOAD_ACCESS_FAULT;
                                            commit_trap_value = commit_mem_addr;
                                        end
                                    end
                                end
                            end
                            3'b100: begin
                                case (idex_instr_half_q[12:10])
                                    3'b000: begin
                                        commit_mem_is_load = 1'b1;
                                        commit_mem_addr = c_rs1p_mem_data + c_imm_zcb_b;
                                        dmem_valid = !dmem_pending_q;
                                        dmem_addr = commit_mem_addr;
                                        commit_mem_done = (dmem_pending_q || (dmem_request_fire && dmem_is_local)) && dmem_resp_valid;
                                        commit_wb_rd = c_rs2p;
                                        case (commit_mem_addr[1:0])
                                            2'b00: load_data = {24'b0, dmem_rdata[7:0]};
                                            2'b01: load_data = {24'b0, dmem_rdata[15:8]};
                                            2'b10: load_data = {24'b0, dmem_rdata[23:16]};
                                            default: load_data = {24'b0, dmem_rdata[31:24]};
                                        endcase
                                        if (!commit_illegal) begin
                                            commit_stall = !commit_mem_done;
                                            commit_wb_en = commit_mem_done && !dmem_resp_err;
                                            commit_wb_data = load_data;
                                            if (commit_mem_done && dmem_resp_err) begin
                                                commit_illegal = 1'b1;
                                                commit_stall = 1'b0;
                                                commit_trap_cause = CAUSE_LOAD_ACCESS_FAULT;
                                                commit_trap_value = commit_mem_addr;
                                            end
                                        end
                                    end
                                    3'b001: begin
                                        commit_mem_is_load = 1'b1;
                                        commit_mem_addr = c_rs1p_mem_data + c_imm_zcb_h;
                                        dmem_valid = !dmem_pending_q;
                                        dmem_addr = commit_mem_addr;
                                        commit_mem_done = (dmem_pending_q || (dmem_request_fire && dmem_is_local)) && dmem_resp_valid;
                                        if (commit_mem_addr[0]) begin
                                            commit_illegal = 1'b1;
                                            commit_trap_cause = CAUSE_LOAD_ADDR_MISALIGNED;
                                            commit_trap_value = commit_mem_addr;
                                            dmem_valid = 1'b0;
                                        end else begin
                                            commit_wb_rd = c_rs2p;
                                            if (idex_instr_half_q[6]) begin
                                                load_data = commit_mem_addr[1] ? {{16{dmem_rdata[31]}}, dmem_rdata[31:16]}
                                                                              : {{16{dmem_rdata[15]}}, dmem_rdata[15:0]};
                                            end else begin
                                                load_data = commit_mem_addr[1] ? {16'b0, dmem_rdata[31:16]}
                                                                              : {16'b0, dmem_rdata[15:0]};
                                            end
                                            if (!commit_illegal) begin
                                                commit_stall = !commit_mem_done;
                                                commit_wb_en = commit_mem_done && !dmem_resp_err;
                                                commit_wb_data = load_data;
                                                if (commit_mem_done && dmem_resp_err) begin
                                                    commit_illegal = 1'b1;
                                                    commit_stall = 1'b0;
                                                    commit_trap_cause = CAUSE_LOAD_ACCESS_FAULT;
                                                    commit_trap_value = commit_mem_addr;
                                                end
                                            end
                                        end
                                    end
                                    3'b010: begin
                                        commit_mem_is_store = 1'b1;
                                        commit_mem_addr = c_rs1p_mem_data + c_imm_zcb_b;
                                        dmem_valid = !dmem_pending_q;
                                        dmem_we = 1'b1;
                                        dmem_addr = commit_mem_addr;
                                        commit_mem_done = (dmem_pending_q || (dmem_request_fire && dmem_is_local)) && dmem_resp_valid;
                                        commit_mem_wdata = {4{c_rs2p_mem_data[7:0]}};
                                        commit_mem_wstrb = 4'b0001 << commit_mem_addr[1:0];
                                        dmem_wdata = commit_mem_wdata;
                                        dmem_wstrb = commit_mem_wstrb;
                                        if (!commit_illegal) begin
                                            commit_stall = !commit_mem_done;
                                            if (commit_mem_done && dmem_resp_err) begin
                                                commit_illegal = 1'b1;
                                                commit_stall = 1'b0;
                                                commit_trap_cause = CAUSE_STORE_ACCESS_FAULT;
                                                commit_trap_value = commit_mem_addr;
                                            end
                                        end
                                    end
                                    3'b011: begin
                                        if (idex_instr_half_q[6]) begin
                                            commit_illegal = 1'b1;
                                        end else begin
                                            commit_mem_is_store = 1'b1;
                                            commit_mem_addr = c_rs1p_mem_data + c_imm_zcb_h;
                                            dmem_valid = !dmem_pending_q;
                                            dmem_we = 1'b1;
                                            dmem_addr = commit_mem_addr;
                                            commit_mem_done = (dmem_pending_q || (dmem_request_fire && dmem_is_local)) && dmem_resp_valid;
                                            if (commit_mem_addr[0]) begin
                                                commit_illegal = 1'b1;
                                                commit_trap_cause = CAUSE_STORE_ADDR_MISALIGNED;
                                                commit_trap_value = commit_mem_addr;
                                                dmem_valid = 1'b0;
                                                dmem_we = 1'b0;
                                            end else begin
                                                commit_mem_wdata = {2{c_rs2p_mem_data[15:0]}};
                                                commit_mem_wstrb = commit_mem_addr[1] ? 4'b1100 : 4'b0011;
                                                dmem_wdata = commit_mem_wdata;
                                                dmem_wstrb = commit_mem_wstrb;
                                                if (!commit_illegal) begin
                                                    commit_stall = !commit_mem_done;
                                                    if (commit_mem_done && dmem_resp_err) begin
                                                        commit_illegal = 1'b1;
                                                        commit_stall = 1'b0;
                                                        commit_trap_cause = CAUSE_STORE_ACCESS_FAULT;
                                                        commit_trap_value = commit_mem_addr;
                                                    end
                                                end
                                            end
                                        end
                                    end
                                    default: commit_illegal = 1'b1;
                                endcase
                            end
                            3'b110: begin
                                commit_mem_is_store = 1'b1;
                                commit_mem_addr = c_rs1p_mem_data + c_imm_lwsw;
                                dmem_valid = !dmem_pending_q;
                                dmem_we = 1'b1;
                                dmem_addr = commit_mem_addr;
                                commit_mem_done = (dmem_pending_q || (dmem_request_fire && dmem_is_local)) && dmem_resp_valid;
                                if (commit_mem_addr[1:0] != 2'b00) begin
                                    commit_illegal = 1'b1;
                                    commit_trap_cause = CAUSE_STORE_ADDR_MISALIGNED;
                                    commit_trap_value = commit_mem_addr;
                                    dmem_valid = 1'b0;
                                    dmem_we = 1'b0;
                                end else begin
                                    commit_mem_wdata = c_rs2p_mem_data;
                                    commit_mem_wstrb = 4'b1111;
                                    dmem_wdata = commit_mem_wdata;
                                    dmem_wstrb = commit_mem_wstrb;
                                    if (!commit_illegal) begin
                                        commit_stall = !commit_mem_done;
                                        if (commit_mem_done && dmem_resp_err) begin
                                            commit_illegal = 1'b1;
                                            commit_stall = 1'b0;
                                            commit_trap_cause = CAUSE_STORE_ACCESS_FAULT;
                                            commit_trap_value = commit_mem_addr;
                                        end
                                    end
                                end
                            end
                            default: commit_illegal = 1'b1;
                        endcase
                    end
                    2'b01: begin
                        case (idex_instr_half_q[15:13])
                            3'b000: begin
                                commit_wb_en = (c_rd != 5'd0);
                                commit_wb_rd = c_rd;
                                commit_wb_data = c_rd_data + c_imm_i;
                            end
                            3'b010: begin
                                if (c_rd != 5'd0) begin
                                    commit_wb_en = 1'b1;
                                    commit_wb_rd = c_rd;
                                    commit_wb_data = c_imm_i;
                                end
                            end
                            3'b011: begin
                                if ((c_rd == 5'd2) && c_imm_ci_nonzero) begin
                                    commit_wb_en = 1'b1;
                                    commit_wb_rd = 5'd2;
                                    commit_wb_data = c_sp_data + c_imm_addi16sp;
                                end else if ((c_rd == 5'd2) ||
                                             ((c_rd != 5'd0) && !c_imm_ci_nonzero)) begin
                                    commit_illegal = 1'b1;
                                end else if (c_rd != 5'd0) begin
                                    commit_wb_en = 1'b1;
                                    commit_wb_rd = c_rd;
                                    commit_wb_data = c_imm_lui;
                                end
                            end
                            3'b001: begin
                                commit_wb_en = 1'b1;
                                commit_wb_rd = 5'd1;
                                commit_wb_data = idex_pc_q + 32'd2;
                                commit_next_pc = idex_pc_q + c_imm_j;
                                commit_redirect = 1'b1;
                                commit_bp_valid = 1'b1;
                                commit_bp_taken = 1'b1;
                            end
                            3'b101: begin
                                commit_next_pc = idex_pc_q + c_imm_j;
                                commit_redirect = 1'b1;
                                commit_bp_valid = 1'b1;
                                commit_bp_taken = 1'b1;
                            end
                            3'b110: begin
                                commit_bp_valid = 1'b1;
                                commit_bp_cond = 1'b1;
                                commit_bp_taken = (c_rs1p_data == 32'b0);
                                if (commit_bp_taken) begin
                                    commit_next_pc = idex_pc_q + c_imm_b;
                                    commit_redirect = 1'b1;
                                end
                            end
                            3'b111: begin
                                commit_bp_valid = 1'b1;
                                commit_bp_cond = 1'b1;
                                commit_bp_taken = (c_rs1p_data != 32'b0);
                                if (commit_bp_taken) begin
                                    commit_next_pc = idex_pc_q + c_imm_b;
                                    commit_redirect = 1'b1;
                                end
                            end
                            3'b100: begin
                                case (idex_instr_half_q[11:10])
                                    2'b00: begin
                                        commit_wb_en = 1'b1;
                                        commit_wb_rd = c_rs1p;
                                        commit_wb_data = c_rs1p_data >> c_shamt;
                                    end
                                    2'b01: begin
                                        commit_wb_en = 1'b1;
                                        commit_wb_rd = c_rs1p;
                                        commit_wb_data = $signed(c_rs1p_data) >>> c_shamt;
                                    end
                                    2'b10: begin
                                        commit_wb_en = 1'b1;
                                        commit_wb_rd = c_rs1p;
                                        commit_wb_data = c_rs1p_data & c_imm_i;
                                    end
                                    default: begin
                                        if (idex_instr_half_q[12] == 1'b0) begin
                                            commit_wb_en = 1'b1;
                                            commit_wb_rd = c_rs1p;
                                            case (idex_instr_half_q[6:5])
                                                2'b00: commit_wb_data = c_rs1p_data - c_rs2p_data;
                                                2'b01: commit_wb_data = c_rs1p_data ^ c_rs2p_data;
                                                2'b10: commit_wb_data = c_rs1p_data | c_rs2p_data;
                                                default: commit_wb_data = c_rs1p_data & c_rs2p_data;
                                            endcase
                                        end else begin
                                            commit_wb_rd = c_rs1p;
                                            case (idex_instr_half_q[6:5])
                                                2'b10: begin
                                                    commit_wb_en = 1'b1;
                                                    mul_uu = c_rs1p_data * c_rs2p_data;
                                                    commit_wb_data = mul_uu[31:0];
                                                end
                                                2'b11: begin
                                                    case (idex_instr_half_q[4:2])
                                                        3'b000: begin
                                                            commit_wb_en = 1'b1;
                                                            commit_wb_data = {24'b0, c_rs1p_data[7:0]};
                                                        end
                                                        3'b001: begin
                                                            commit_wb_en = 1'b1;
                                                            commit_wb_data = {{24{c_rs1p_data[7]}}, c_rs1p_data[7:0]};
                                                        end
                                                        3'b010: begin
                                                            commit_wb_en = 1'b1;
                                                            commit_wb_data = {16'b0, c_rs1p_data[15:0]};
                                                        end
                                                        3'b011: begin
                                                            commit_wb_en = 1'b1;
                                                            commit_wb_data = {{16{c_rs1p_data[15]}}, c_rs1p_data[15:0]};
                                                        end
                                                        3'b101: begin
                                                            commit_wb_en = 1'b1;
                                                            commit_wb_data = ~c_rs1p_data;
                                                        end
                                                        default: commit_illegal = 1'b1;
                                                    endcase
                                                end
                                                default: commit_illegal = 1'b1;
                                            endcase
                                        end
                                    end
                                endcase
                            end
                            default: commit_illegal = 1'b1;
                        endcase
                    end
                    2'b10: begin
                        case (idex_instr_half_q[15:13])
                            3'b000: begin
                                if (c_rd != 5'd0) begin
                                    commit_wb_en = 1'b1;
                                    commit_wb_rd = c_rd;
                                    commit_wb_data = c_rd_data << c_shamt;
                                end
                            end
                            3'b010: begin
                                if (c_rd == 5'd0) begin
                                    commit_illegal = 1'b1;
                                end else begin
                                    commit_mem_is_load = 1'b1;
                                    commit_mem_addr = c_sp_mem_data + c_imm_lwsp;
                                    dmem_valid = !dmem_pending_q;
                                    dmem_addr = commit_mem_addr;
                                    commit_mem_done = (dmem_pending_q || (dmem_request_fire && dmem_is_local)) && dmem_resp_valid;
                                    if (commit_mem_addr[1:0] != 2'b00) begin
                                        commit_illegal = 1'b1;
                                        commit_trap_cause = CAUSE_LOAD_ADDR_MISALIGNED;
                                        commit_trap_value = commit_mem_addr;
                                        dmem_valid = 1'b0;
                                    end else begin
                                        commit_wb_rd = c_rd;
                                        commit_wb_data = dmem_rdata;
                                        commit_stall = !commit_mem_done;
                                        commit_wb_en = commit_mem_done && !dmem_resp_err;
                                        if (commit_mem_done && dmem_resp_err) begin
                                            commit_illegal = 1'b1;
                                            commit_stall = 1'b0;
                                            commit_trap_cause = CAUSE_LOAD_ACCESS_FAULT;
                                            commit_trap_value = commit_mem_addr;
                                        end
                                    end
                                end
                            end
                            3'b100: begin
                                if (idex_instr_half_q[12] == 1'b0) begin
                                    if (c_rs2 == 5'd0) begin
                                        if (c_rd == 5'd0) begin
                                            commit_illegal = 1'b1;
                                        end else begin
                                            commit_next_pc = c_rd_data & 32'hffff_fffe;
                                            commit_redirect = 1'b1;
                                        end
                                    end else begin
                                        commit_wb_en = 1'b1;
                                        commit_wb_rd = c_rd;
                                        commit_wb_data = c_rs2_data;
                                    end
                                end else begin
                                    if (c_rs2 == 5'd0) begin
                                        if (c_rd == 5'd0) begin
                                            commit_illegal = 1'b1;
                                            commit_trap_cause = CAUSE_BREAKPOINT;
                                        end else begin
                                            commit_wb_en = 1'b1;
                                            commit_wb_rd = 5'd1;
                                            commit_wb_data = idex_pc_q + 32'd2;
                                            commit_next_pc = c_rd_data & 32'hffff_fffe;
                                            commit_redirect = 1'b1;
                                        end
                                    end else begin
                                        commit_wb_en = 1'b1;
                                        commit_wb_rd = c_rd;
                                        commit_wb_data = c_rd_data + c_rs2_data;
                                    end
                                end
                            end
                            3'b101: begin
                                case (idex_instr_half_q[12:8])
                                    5'b00000, 5'b00001, 5'b00010, 5'b00011,
                                    5'b00100, 5'b00101, 5'b00110, 5'b00111: begin
                                        if (idex_instr_half_q[12:10] != 3'b000) begin
                                            commit_illegal = 1'b1;
                                        end else begin
                                            commit_zcmt = 1'b1;
                                            commit_mem_is_load = 1'b1;
                                            zcmt_entry_addr = {csr_jvt_view[31:6], 6'b0} +
                                                              {22'b0, idex_instr_half_q[9:2], 2'b00};
                                            commit_mem_addr = zcmt_entry_addr;
                                            dmem_valid = !dmem_pending_q;
                                            dmem_addr = commit_mem_addr;
                                            commit_mem_done =
                                                (dmem_pending_q || (dmem_request_fire && dmem_is_local)) &&
                                                dmem_resp_valid;
                                            if (commit_mem_addr[1:0] != 2'b00) begin
                                                commit_illegal = 1'b1;
                                                commit_trap_cause = CAUSE_LOAD_ADDR_MISALIGNED;
                                                commit_trap_value = commit_mem_addr;
                                                dmem_valid = 1'b0;
                                            end else begin
                                                commit_stall = !commit_mem_done;
                                                commit_next_pc = dmem_rdata & 32'hffff_fffe;
                                                commit_redirect = commit_mem_done && !dmem_resp_err;
                                                if (idex_instr_half_q[9:7] != 3'b000) begin
                                                    commit_wb_en = commit_mem_done && !dmem_resp_err;
                                                    commit_wb_rd = 5'd1;
                                                    commit_wb_data = idex_pc_q + 32'd2;
                                                end
                                                if (commit_mem_done && dmem_resp_err) begin
                                                    commit_illegal = 1'b1;
                                                    commit_stall = 1'b0;
                                                    commit_trap_cause = CAUSE_LOAD_ACCESS_FAULT;
                                                    commit_trap_value = commit_mem_addr;
                                                end
                                            end
                                        end
                                    end
                                    5'b11000, 5'b11010, 5'b11100, 5'b11110: begin
                                        if (idex_instr_half_q[7:4] < 4'd4) begin
                                            commit_illegal = 1'b1;
                                        end else begin
                                            commit_zcmp_pushpop = 1'b1;
                                            if (!zcmp_pushpop_busy_q) begin
                                                case (idex_instr_half_q[12:8])
                                                    5'b11000: zcmp_pushpop_op = ZCMP_PUSHP_OP_PUSH;
                                                    5'b11010: zcmp_pushpop_op = ZCMP_PUSHP_OP_POP;
                                                    5'b11100: zcmp_pushpop_op = ZCMP_PUSHP_OP_POPRETZ;
                                                    default: zcmp_pushpop_op = ZCMP_PUSHP_OP_POPRET;
                                                endcase
                                            end

                                            case (zcmp_pushpop_phase)
                                                ZCMP_PUSHP_PHASE_MEM: begin
                                                    if (zcmp_pushpop_op == ZCMP_PUSHP_OP_PUSH) begin
                                                        commit_mem_is_store = 1'b1;
                                                        zcmp_pushpop_addr = zcmp_pushpop_sp -
                                                                            {26'b0,
                                                                             (zcmp_pushpop_num - zcmp_pushpop_index),
                                                                             2'b00};
                                                        commit_mem_addr = zcmp_pushpop_addr;
                                                        dmem_valid = !dmem_pending_q;
                                                        dmem_we = 1'b1;
                                                        dmem_addr = commit_mem_addr;
                                                        commit_mem_done =
                                                            (dmem_pending_q || (dmem_request_fire && dmem_is_local)) &&
                                                            dmem_resp_valid;
                                                        commit_mem_wdata = zcmp_pushpop_rdata;
                                                        commit_mem_wstrb = 4'b1111;
                                                        dmem_wdata = commit_mem_wdata;
                                                        dmem_wstrb = commit_mem_wstrb;
                                                        if (commit_mem_addr[1:0] != 2'b00) begin
                                                            commit_illegal = 1'b1;
                                                            commit_trap_cause = CAUSE_STORE_ADDR_MISALIGNED;
                                                            commit_trap_value = commit_mem_addr;
                                                            dmem_valid = 1'b0;
                                                            dmem_we = 1'b0;
                                                        end else begin
                                                            commit_stall = 1'b1;
                                                            commit_zcmp_pushpop_capture = commit_mem_done && !dmem_resp_err;
                                                            commit_minstret_skip = 1'b1;
                                                            if (commit_mem_done && dmem_resp_err) begin
                                                                commit_illegal = 1'b1;
                                                                commit_stall = 1'b0;
                                                                commit_zcmp_pushpop_capture = 1'b0;
                                                                commit_minstret_skip = 1'b0;
                                                                commit_trap_cause = CAUSE_STORE_ACCESS_FAULT;
                                                                commit_trap_value = commit_mem_addr;
                                                            end
                                                        end
                                                    end else begin
                                                        commit_mem_is_load = 1'b1;
                                                        zcmp_pushpop_addr = zcmp_pushpop_sp + zcmp_pushpop_adj -
                                                                            {26'b0,
                                                                             (zcmp_pushpop_num - zcmp_pushpop_index),
                                                                             2'b00};
                                                        commit_mem_addr = zcmp_pushpop_addr;
                                                        dmem_valid = !dmem_pending_q;
                                                        dmem_addr = commit_mem_addr;
                                                        commit_mem_done =
                                                            (dmem_pending_q || (dmem_request_fire && dmem_is_local)) &&
                                                            dmem_resp_valid;
                                                        if (commit_mem_addr[1:0] != 2'b00) begin
                                                            commit_illegal = 1'b1;
                                                            commit_trap_cause = CAUSE_LOAD_ADDR_MISALIGNED;
                                                            commit_trap_value = commit_mem_addr;
                                                            dmem_valid = 1'b0;
                                                        end else begin
                                                            commit_stall = 1'b1;
                                                            commit_wb_en = commit_mem_done && !dmem_resp_err;
                                                            commit_wb_rd = zcmp_pushpop_rd;
                                                            commit_wb_data = dmem_rdata;
                                                            commit_zcmp_pushpop_capture = commit_mem_done && !dmem_resp_err;
                                                            commit_minstret_skip = 1'b1;
                                                            if (commit_mem_done && dmem_resp_err) begin
                                                                commit_illegal = 1'b1;
                                                                commit_stall = 1'b0;
                                                                commit_zcmp_pushpop_capture = 1'b0;
                                                                commit_minstret_skip = 1'b0;
                                                                commit_trap_cause = CAUSE_LOAD_ACCESS_FAULT;
                                                                commit_trap_value = commit_mem_addr;
                                                            end
                                                        end
                                                    end
                                                end
                                                ZCMP_PUSHP_PHASE_SP: begin
                                                    commit_wb_en = 1'b1;
                                                    commit_wb_rd = 5'd2;
                                                    commit_wb_data = (zcmp_pushpop_op == ZCMP_PUSHP_OP_PUSH) ?
                                                                     (zcmp_pushpop_sp - zcmp_pushpop_adj) :
                                                                     (zcmp_pushpop_sp + zcmp_pushpop_adj);
                                                    commit_zcmp_pushpop_capture = 1'b1;
                                                    if (zcmp_pushpop_op == ZCMP_PUSHP_OP_POPRETZ) begin
                                                        commit_stall = 1'b1;
                                                        commit_minstret_skip = 1'b1;
                                                    end else begin
                                                        if (zcmp_pushpop_op == ZCMP_PUSHP_OP_POPRET) begin
                                                            commit_next_pc = zcmp_pushpop_ra_q & 32'hffff_fffe;
                                                            commit_redirect = 1'b1;
                                                        end
                                                    end
                                                end
                                                ZCMP_PUSHP_PHASE_A0: begin
                                                    commit_wb_en = 1'b1;
                                                    commit_wb_rd = 5'd10;
                                                    commit_wb_data = 32'b0;
                                                    commit_zcmp_pushpop_capture = 1'b1;
                                                    commit_next_pc = zcmp_pushpop_ra_q & 32'hffff_fffe;
                                                    commit_redirect = 1'b1;
                                                end
                                                default: commit_illegal = 1'b1;
                                            endcase
                                        end
                                    end
                                    default: begin
                                        if (idex_instr_half_q[12:10] != 3'b011) begin
                                            commit_illegal = 1'b1;
                                        end else if ((idex_instr_half_q[6:5] != 2'b01) &&
                                                     (idex_instr_half_q[6:5] != 2'b11)) begin
                                            commit_illegal = 1'b1;
                                        end else if (c_zcmp_r1s == c_zcmp_r2s) begin
                                            commit_illegal = 1'b1;
                                        end else begin
                                            commit_zcmp_move = 1'b1;
                                            if (!zcmp_move_busy_q) begin
                                                commit_zcmp_first = 1'b1;
                                                commit_stall = 1'b1;
                                                if (idex_instr_half_q[6:5] == 2'b01) begin
                                                    commit_wb_rd = c_zcmp_r1s;
                                                    commit_wb_data = c_a0_data;
                                                end else begin
                                                    commit_wb_rd = 5'd10;
                                                    commit_wb_data = c_zcmp_r1s_data;
                                                end
                                            end else begin
                                                if (idex_instr_half_q[6:5] == 2'b01) begin
                                                    commit_wb_rd = c_zcmp_r2s;
                                                    commit_wb_data = c_a1_data;
                                                end else begin
                                                    commit_wb_rd = 5'd11;
                                                    commit_wb_data = c_zcmp_r2s_data;
                                                end
                                            end
                                            commit_wb_en = 1'b1;
                                        end
                                    end
                                endcase
                            end
                            3'b110: begin
                                commit_mem_is_store = 1'b1;
                                commit_mem_addr = c_sp_mem_data + c_imm_swsp;
                                dmem_valid = !dmem_pending_q;
                                dmem_we = 1'b1;
                                dmem_addr = commit_mem_addr;
                                commit_mem_done = (dmem_pending_q || (dmem_request_fire && dmem_is_local)) && dmem_resp_valid;
                                if (commit_mem_addr[1:0] != 2'b00) begin
                                    commit_illegal = 1'b1;
                                    commit_trap_cause = CAUSE_STORE_ADDR_MISALIGNED;
                                    commit_trap_value = commit_mem_addr;
                                    dmem_valid = 1'b0;
                                    dmem_we = 1'b0;
                                end else begin
                                    commit_mem_wdata = c_rs2_mem_data;
                                    commit_mem_wstrb = 4'b1111;
                                    dmem_wdata = commit_mem_wdata;
                                    dmem_wstrb = commit_mem_wstrb;
                                    commit_stall = !commit_mem_done;
                                    if (commit_mem_done && dmem_resp_err) begin
                                        commit_illegal = 1'b1;
                                        commit_stall = 1'b0;
                                        commit_trap_cause = CAUSE_STORE_ACCESS_FAULT;
                                        commit_trap_value = commit_mem_addr;
                                    end
                                end
                            end
                            default: commit_illegal = 1'b1;
                        endcase
                    end
                    default: commit_illegal = 1'b1;
                endcase
            end else begin
                case (opcode)
                    7'b0110111: begin
                        commit_wb_en = 1'b1;
                        commit_wb_data = imm_u;
                    end

                    7'b0010111: begin
                        commit_wb_en = 1'b1;
                        commit_wb_data = idex_pc_q + imm_u;
                    end

                    7'b1101111: begin
                        commit_wb_en = 1'b1;
                        commit_wb_data = idex_pc_q + idex_pc_step_q;
                        commit_next_pc = idex_pc_q + imm_j;
                        commit_redirect = 1'b1;
                        commit_bp_valid = 1'b1;
                        commit_bp_taken = 1'b1;
                    end

                    7'b1100111: begin
                        if (funct3 == 3'b000) begin
                            commit_wb_en = 1'b1;
                            commit_wb_data = idex_pc_q + idex_pc_step_q;
                            commit_next_pc = (rs1_data + imm_i) & 32'hffff_fffe;
                            commit_redirect = 1'b1;
                        end else begin
                            commit_illegal = 1'b1;
                        end
                    end

                    7'b1100011: begin
                        case (funct3)
                            3'b000: branch_taken = (rs1_data == rs2_data);
                            3'b001: branch_taken = (rs1_data != rs2_data);
                            3'b100: branch_taken = ($signed(rs1_data) < $signed(rs2_data));
                            3'b101: branch_taken = ($signed(rs1_data) >= $signed(rs2_data));
                            3'b110: branch_taken = (rs1_data < rs2_data);
                            3'b111: branch_taken = (rs1_data >= rs2_data);
                            default: commit_illegal = 1'b1;
                        endcase
                        commit_bp_valid = !commit_illegal;
                        commit_bp_cond = !commit_illegal;
                        commit_bp_taken = branch_taken;
                        if (branch_taken) begin
                            commit_next_pc = idex_pc_q + imm_b;
                            commit_redirect = 1'b1;
                        end
                    end

                    7'b0000011: begin
                        // LOAD: address gen + m32_lsu (u_lsu) do the byte-lane
                        // extract; this block sequences the access and traps.
                        commit_mem_is_load = 1'b1;
                        commit_mem_addr = lsu_addr;
                        dmem_valid = !dmem_pending_q;
                        dmem_addr = commit_mem_addr;
                        commit_mem_done = (dmem_pending_q || (dmem_request_fire && dmem_is_local)) && dmem_resp_valid;

                        if ((funct3 == 3'b011) || (funct3 == 3'b110) || (funct3 == 3'b111)) begin
                            commit_illegal = 1'b1;   // reserved load width
                            dmem_valid = 1'b0;
                        end else if (lsu_misaligned) begin
                            commit_illegal = 1'b1;
                            commit_trap_cause = CAUSE_LOAD_ADDR_MISALIGNED;
                            commit_trap_value = commit_mem_addr;
                            dmem_valid = 1'b0;
                        end else begin
                            commit_stall = !commit_mem_done;
                            commit_wb_en = commit_mem_done && !dmem_resp_err;
                            commit_wb_data = lsu_load_data;
                            if (commit_mem_done && dmem_resp_err) begin
                                commit_illegal = 1'b1;
                                commit_stall = 1'b0;
                                commit_trap_cause = CAUSE_LOAD_ACCESS_FAULT;
                                commit_trap_value = commit_mem_addr;
                            end
                        end
                    end

                    7'b0100011: begin
                        // STORE: address gen + m32_lsu (u_lsu) build the write
                        // data + strobe; this block sequences the access and traps.
                        commit_mem_is_store = 1'b1;
                        commit_mem_addr = lsu_addr;
                        dmem_valid = !dmem_pending_q;
                        dmem_we = 1'b1;
                        dmem_addr = commit_mem_addr;
                        commit_mem_done = (dmem_pending_q || (dmem_request_fire && dmem_is_local)) && dmem_resp_valid;

                        if (funct3[2] || (funct3 == 3'b011)) begin
                            commit_illegal = 1'b1;   // reserved store width
                            dmem_valid = 1'b0;
                            dmem_we = 1'b0;
                        end else if (lsu_misaligned) begin
                            commit_illegal = 1'b1;
                            commit_trap_cause = CAUSE_STORE_ADDR_MISALIGNED;
                            commit_trap_value = commit_mem_addr;
                            dmem_valid = 1'b0;
                            dmem_we = 1'b0;
                        end else begin
                            commit_mem_wdata = lsu_store_wdata;
                            commit_mem_wstrb = lsu_store_wstrb;
                            dmem_wdata = commit_mem_wdata;
                            dmem_wstrb = commit_mem_wstrb;
                            commit_stall = !commit_mem_done;
                            if (commit_mem_done && dmem_resp_err) begin
                                commit_illegal = 1'b1;
                                commit_stall = 1'b0;
                                commit_trap_cause = CAUSE_STORE_ACCESS_FAULT;
                                commit_trap_value = commit_mem_addr;
                            end
                        end
                    end

                    7'b0001111: begin
                        if (!((funct3 == 3'b000) || (funct3 == 3'b001))) begin
                            commit_illegal = 1'b1;
                        end
                    end

                    7'b1110011: begin
                        if ((funct3 == 3'b000) && (idex_instr_q[31:20] == 12'h000)) begin
                            commit_illegal = 1'b1;
                            commit_trap_cause = CAUSE_ECALL_MMODE;
                        end else if ((funct3 == 3'b000) && (idex_instr_q[31:20] == 12'h001)) begin
                            commit_illegal = 1'b1;
                            commit_trap_cause = CAUSE_BREAKPOINT;
                        end else if ((funct3 == 3'b000) && (idex_instr_q[31:20] == 12'h302)) begin
                            if (idex_instr_q[19:7] == 13'b0) begin
                                commit_next_pc = csr_mepc_view;
                                commit_redirect = 1'b1;
                                commit_mret = 1'b1;
                            end else begin
                                commit_illegal = 1'b1;
                            end
                        end else if ((funct3 == 3'b000) && (idex_instr_q[31:20] == 12'h7b2)) begin
                            if ((idex_instr_q[19:7] == 13'b0) && debug_mode_q) begin
                                commit_next_pc = csr_dpc_view;
                                commit_redirect = 1'b1;
                                commit_dret = 1'b1;
                            end else begin
                                commit_illegal = 1'b1;
                            end
                        end else if ((funct3 == 3'b000) && (idex_instr_q[31:20] == 12'h105)) begin
                        end else begin
                            commit_csr_en = 1'b1;
                            commit_wb_en = 1'b1;
                            // Read value + legality come from m32_csr's read port
                            // (addressed combinationally by commit_csr_addr).
                            commit_csr_read_data = csr_read_data;
                            commit_csr_valid = csr_read_valid;

                            if (!commit_csr_valid) begin
                                commit_illegal = 1'b1;
                            end else begin
                                case (funct3)
                                    3'b001: begin
                                        commit_csr_write_en = (commit_csr_addr != CSR_MISA) &&
                                                              (commit_csr_addr != CSR_TINFO) &&
                                                              (commit_csr_addr != CSR_MHARTID);
                                        commit_csr_write_data = rs1_data;
                                    end
                                    3'b010: begin
                                        commit_csr_write_en = (rs1 != 5'd0) && (commit_csr_addr != CSR_MISA) &&
                                                              (commit_csr_addr != CSR_TINFO) &&
                                                              (commit_csr_addr != CSR_MHARTID);
                                        commit_csr_write_mask = rs1_data;
                                        commit_csr_write_data = commit_csr_read_data | commit_csr_write_mask;
                                    end
                                    3'b011: begin
                                        commit_csr_write_en = (rs1 != 5'd0) && (commit_csr_addr != CSR_MISA) &&
                                                              (commit_csr_addr != CSR_TINFO) &&
                                                              (commit_csr_addr != CSR_MHARTID);
                                        commit_csr_write_mask = rs1_data;
                                        commit_csr_write_data = commit_csr_read_data & ~commit_csr_write_mask;
                                    end
                                    3'b101: begin
                                        commit_csr_write_en = (commit_csr_addr != CSR_MISA) &&
                                                              (commit_csr_addr != CSR_TINFO) &&
                                                              (commit_csr_addr != CSR_MHARTID);
                                        commit_csr_write_data = commit_csr_imm_data;
                                    end
                                    3'b110: begin
                                        commit_csr_write_en = (rs1 != 5'd0) && (commit_csr_addr != CSR_MISA) &&
                                                              (commit_csr_addr != CSR_TINFO) &&
                                                              (commit_csr_addr != CSR_MHARTID);
                                        commit_csr_write_mask = commit_csr_imm_data;
                                        commit_csr_write_data = commit_csr_read_data | commit_csr_write_mask;
                                    end
                                    3'b111: begin
                                        commit_csr_write_en = (rs1 != 5'd0) && (commit_csr_addr != CSR_MISA) &&
                                                              (commit_csr_addr != CSR_TINFO) &&
                                                              (commit_csr_addr != CSR_MHARTID);
                                        commit_csr_write_mask = commit_csr_imm_data;
                                        commit_csr_write_data = commit_csr_read_data & ~commit_csr_write_mask;
                                    end
                                    default: begin
                                        commit_illegal = 1'b1;
                                        commit_csr_write_en = 1'b0;
                                    end
                                endcase
                                commit_wb_data = commit_csr_read_data;
                            end
                        end
                    end

                    7'b0010011: begin
                        // OP-IMM: result comes from the ALU (u_alu); this block
                        // only flags the illegal shift-immediate encodings.
                        commit_wb_en = 1'b1;
                        commit_wb_data = alu_y;
                        case (funct3)
                            3'b001: if (funct7 != 7'b0000000) commit_illegal = 1'b1;
                            3'b101: if ((funct7 != 7'b0000000) &&
                                        (funct7 != 7'b0100000)) commit_illegal = 1'b1;
                            default: begin end   // 000/010/011/100/110/111 are all legal
                        endcase
                    end

                    7'b0110011: begin
                        // OP: single-cycle results (add/sub/shift/logic/compare
                        // and the four multiplies) come from the ALU (u_alu). The
                        // divide/remainder ops (funct7=0000001, funct3=1xx) are
                        // multi-cycle and drive m32_divider instead.
                        commit_wb_en = 1'b1;
                        commit_wb_data = alu_y;
                        case ({funct7, funct3})
                            {7'b0000000, 3'b000}, {7'b0100000, 3'b000},
                            {7'b0000000, 3'b001}, {7'b0000000, 3'b010},
                            {7'b0000000, 3'b011}, {7'b0000000, 3'b100},
                            {7'b0000000, 3'b101}, {7'b0100000, 3'b101},
                            {7'b0000000, 3'b110}, {7'b0000000, 3'b111},
                            {7'b0000001, 3'b000}, {7'b0000001, 3'b001},
                            {7'b0000001, 3'b010}, {7'b0000001, 3'b011}: begin
                                // result already driven from alu_y above
                            end
                            {7'b0000001, 3'b100}: begin
                                if (rs2_data == 32'b0) begin
                                    commit_wb_data = 32'hffff_ffff;
                                end else if ((rs1_data == 32'h8000_0000) &&
                                             (rs2_data == 32'hffff_ffff)) begin
                                    commit_wb_data = 32'h8000_0000;
                                end else if (div_result_valid_q) begin
                                    commit_wb_data = div_result_q;
                                end else begin
                                    commit_wb_en = 1'b0;
                                    commit_stall = 1'b1;
                                    commit_div_start = !div_busy_q;
                                    commit_div_rem_op = 1'b0;
                                    commit_div_quot_neg = rs1_data[31] ^ rs2_data[31];
                                    commit_div_rem_neg = 1'b0;
                                    commit_div_lhs_abs = rs1_data[31] ? (~rs1_data + 32'd1) : rs1_data;
                                    commit_div_rhs_abs = rs2_data[31] ? (~rs2_data + 32'd1) : rs2_data;
                                end
                            end
                            {7'b0000001, 3'b101}: begin
                                if (rs2_data == 32'b0) begin
                                    commit_wb_data = 32'hffff_ffff;
                                end else if (div_result_valid_q) begin
                                    commit_wb_data = div_result_q;
                                end else begin
                                    commit_wb_en = 1'b0;
                                    commit_stall = 1'b1;
                                    commit_div_start = !div_busy_q;
                                    commit_div_rem_op = 1'b0;
                                    commit_div_quot_neg = 1'b0;
                                    commit_div_rem_neg = 1'b0;
                                    commit_div_lhs_abs = rs1_data;
                                    commit_div_rhs_abs = rs2_data;
                                end
                            end
                            {7'b0000001, 3'b110}: begin
                                if (rs2_data == 32'b0) begin
                                    commit_wb_data = rs1_data;
                                end else if ((rs1_data == 32'h8000_0000) &&
                                             (rs2_data == 32'hffff_ffff)) begin
                                    commit_wb_data = 32'b0;
                                end else if (div_result_valid_q) begin
                                    commit_wb_data = div_result_q;
                                end else begin
                                    commit_wb_en = 1'b0;
                                    commit_stall = 1'b1;
                                    commit_div_start = !div_busy_q;
                                    commit_div_rem_op = 1'b1;
                                    commit_div_quot_neg = 1'b0;
                                    commit_div_rem_neg = rs1_data[31];
                                    commit_div_lhs_abs = rs1_data[31] ? (~rs1_data + 32'd1) : rs1_data;
                                    commit_div_rhs_abs = rs2_data[31] ? (~rs2_data + 32'd1) : rs2_data;
                                end
                            end
                            {7'b0000001, 3'b111}: begin
                                if (rs2_data == 32'b0) begin
                                    commit_wb_data = rs1_data;
                                end else if (div_result_valid_q) begin
                                    commit_wb_data = div_result_q;
                                end else begin
                                    commit_wb_en = 1'b0;
                                    commit_stall = 1'b1;
                                    commit_div_start = !div_busy_q;
                                    commit_div_rem_op = 1'b1;
                                    commit_div_quot_neg = 1'b0;
                                    commit_div_rem_neg = 1'b0;
                                    commit_div_lhs_abs = rs1_data;
                                    commit_div_rhs_abs = rs2_data;
                                end
                            end
                            default: commit_illegal = 1'b1;
                        endcase
                    end

                    default: commit_illegal = 1'b1;
                endcase
            end

            if (commit_redirect &&
                (ENABLE_RVC ? (commit_next_pc[0] != 1'b0) : (commit_next_pc[1:0] != 2'b00))) begin
                commit_illegal = 1'b1;
                commit_trap_cause = CAUSE_INSTR_ADDR_MISALIGNED;
                commit_trap_value = commit_next_pc;
            end

            if (commit_illegal && (commit_trap_cause == CAUSE_ILLEGAL_INSTR) &&
                (commit_trap_value == 32'b0)) begin
                commit_trap_value = idex_instr_q;
            end
        end
        if (debug_execute_trigger_match || debug_ebreak_match) begin
            commit_stall = 1'b1;
        end

        // When WB is accepting an older local response, that response cannot
        // also complete a younger request issued by EX in the same cycle.
        // The younger local operation must become the next WB-pending entry.
        if (wb_valid_q && wb_local_mem_pending_q && dmem_resp_valid &&
            dmem_request_fire && (commit_mem_is_load || commit_mem_is_store)) begin
            commit_mem_done = 1'b0;
        end

        // A memory instruction whose address or store data depends on the WB
        // load waits until that load is written. This keeps request address,
        // alignment, and dmem_valid independent of response data while ALU
        // load-use operations still use the response-cycle forwarding path.
        if ((commit_mem_is_load || commit_mem_is_store) &&
            ex_mem_depends_on_wb_local_load) begin
            dmem_valid = 1'b0;
            dmem_we = 1'b0;
            commit_mem_done = 1'b0;
            commit_stall = 1'b1;
        end

        // A local response frees the sole WB memory slot in this cycle.  Until
        // then, suppress a younger memory request even though it may execute in
        // ID-EX alongside the older operation.
        if (wb_valid_q && wb_local_mem_pending_q && !dmem_resp_valid) begin
            dmem_valid = 1'b0;
            dmem_we = 1'b0;
        end

    end
    /* verilator lint_on UNOPTFLAT */

    wire [31:0] predicted_next_pc = idex_pred_taken_q ? idex_pred_target_q :
                                    (idex_pc_q + idex_pc_step_q);
    wire commit_mispredict = (commit_next_pc != predicted_next_pc);

    always @(posedge clk) begin
        if (!rst_n) begin
            // Instruction-fetch state resets inside m32_fetch (u_fetch).
            idex_valid_q <= 1'b0;
            idex_pc_q <= 32'b0;
            idex_instr_q <= 32'b0;
            idex_instr_half_q <= 16'b0;
            idex_compressed_q <= 1'b0;
            idex_pc_step_q <= 32'd4;
            idex_instr_err_q <= 1'b0;
            idex_pred_taken_q <= 1'b0;
            idex_pred_target_q <= 32'b0;
            wb_valid_q <= 1'b0;
            wb_pc_q <= 32'b0;
            wb_instr_q <= 32'b0;
            wb_trap_q <= 1'b0;
            wb_interrupt_q <= 1'b0;
            wb_trap_cause_q <= 32'b0;
            wb_trap_value_q <= 32'b0;
            wb_wb_en_q <= 1'b0;
            wb_wb_rd_q <= 5'b0;
            wb_wb_data_q <= 32'b0;
            wb_mem_valid_q <= 1'b0;
            wb_mem_we_q <= 1'b0;
            wb_mem_addr_q <= 32'b0;
            wb_mem_wdata_q <= 32'b0;
            wb_mem_wstrb_q <= 4'b0000;
            wb_csr_write_en_q <= 1'b0;
            wb_csr_addr_q <= 12'b0;
            wb_csr_write_data_q <= 32'b0;
            wb_zcmp_first_q <= 1'b0;
            wb_minstret_skip_q <= 1'b0;
            wb_local_mem_pending_q <= 1'b0;
            wb_load_funct3_q <= 3'b010;
            dmem_pending_q <= 1'b0;
            debug_step_pending_q <= 1'b0;
            debug_step_arm_q <= 1'b0;
            zcmp_move_busy_q <= 1'b0;
            zcmp_pushpop_busy_q <= 1'b0;
            zcmt_busy_q <= 1'b0;
            zcmp_pushpop_op_q <= ZCMP_PUSHP_OP_PUSH;
            zcmp_pushpop_phase_q <= ZCMP_PUSHP_PHASE_MEM;
            zcmp_pushpop_index_q <= 4'b0;
            zcmp_pushpop_num_q <= 4'b0;
            zcmp_pushpop_sp_q <= 32'b0;
            zcmp_pushpop_adj_q <= 32'b0;
            zcmp_pushpop_ra_q <= 32'b0;
            trap <= 1'b0;
            trap_pc <= 32'b0;
            trap_instr <= 32'b0;
            trap_cause <= 32'b0;
            retire_valid <= 1'b0;
            retire_pc <= 32'b0;
            retire_instr <= 32'b0;
            retire_wb_en <= 1'b0;
            retire_wb_rd <= 5'b0;
            retire_wb_data <= 32'b0;
            retire_mem_valid <= 1'b0;
            retire_mem_we <= 1'b0;
            retire_mem_addr <= 32'b0;
            retire_mem_wdata <= 32'b0;
            retire_mem_wstrb <= 4'b0000;
            retire_trap <= 1'b0;
            retire_trap_cause <= 32'b0;
            // CSR reset state lives in m32_csr; register file resets in
            // m32_regfile; only debug_mode_q stays here.
            debug_mode_q <= 1'b0;
        end else if (!trap) begin
            retire_valid <= wb_commit_valid && !wb_interrupt_q;
            retire_pc <= wb_pc_q;
            retire_instr <= wb_instr_q;
            retire_wb_en <= wb_commit_valid && !wb_trap_q && wb_wb_en_q && (wb_wb_rd_q != 5'd0);
            retire_wb_rd <= wb_wb_rd_q;
            retire_wb_data <= wb_effective_data;
            retire_mem_valid <= wb_commit_valid && !wb_trap_q && wb_mem_valid_q;
            retire_mem_we <= wb_commit_valid && !wb_trap_q && wb_mem_valid_q && wb_mem_we_q;
            retire_mem_addr <= (wb_commit_valid && !wb_trap_q && wb_mem_valid_q) ?
                               wb_mem_addr_q : 32'b0;
            retire_mem_wdata <= (wb_commit_valid && !wb_trap_q && wb_mem_valid_q && wb_mem_we_q) ?
                                wb_mem_wdata_q : 32'b0;
            retire_mem_wstrb <= (wb_commit_valid && !wb_trap_q && wb_mem_valid_q && wb_mem_we_q) ?
                                wb_mem_wstrb_q : 4'b0000;
            retire_trap <= wb_commit_valid && wb_trap_q && !wb_interrupt_q;
            retire_trap_cause <= (wb_commit_valid && wb_trap_q && !wb_interrupt_q) ?
                                 wb_trap_cause_q : 32'b0;

            if (dbg_enter_step) begin
                // dpc/dcsr are written by m32_csr via the dbg_entry_* event.
                debug_mode_q <= 1'b1;
                debug_step_pending_q <= 1'b0;
                debug_step_arm_q <= 1'b0;
                idex_valid_q <= 1'b0;
                wb_valid_q <= 1'b0;
                dmem_pending_q <= 1'b0;
                zcmp_move_busy_q <= 1'b0;
                zcmp_pushpop_busy_q <= 1'b0;
                zcmt_busy_q <= 1'b0;
                wb_zcmp_first_q <= 1'b0;
                wb_minstret_skip_q <= 1'b0;
            end else if (dbg_enter_ebreak) begin
                debug_mode_q <= 1'b1;
                debug_step_pending_q <= 1'b0;
                debug_step_arm_q <= 1'b0;
                idex_valid_q <= 1'b0;
                wb_valid_q <= 1'b0;
                dmem_pending_q <= 1'b0;
                zcmp_move_busy_q <= 1'b0;
                zcmp_pushpop_busy_q <= 1'b0;
                zcmt_busy_q <= 1'b0;
                wb_zcmp_first_q <= 1'b0;
                wb_minstret_skip_q <= 1'b0;
            end else if (dbg_enter_trigger) begin
                debug_mode_q <= 1'b1;
                debug_step_pending_q <= 1'b0;
                debug_step_arm_q <= 1'b0;
                idex_valid_q <= 1'b0;
                wb_valid_q <= 1'b0;
                dmem_pending_q <= 1'b0;
                zcmp_move_busy_q <= 1'b0;
                zcmp_pushpop_busy_q <= 1'b0;
                zcmt_busy_q <= 1'b0;
                wb_zcmp_first_q <= 1'b0;
                wb_minstret_skip_q <= 1'b0;
            end else if (dbg_enter_haltreq) begin
                debug_mode_q <= 1'b1;
                debug_step_pending_q <= 1'b0;
                debug_step_arm_q <= 1'b0;
                idex_valid_q <= 1'b0;
                wb_valid_q <= 1'b0;
                dmem_pending_q <= 1'b0;
                zcmp_move_busy_q <= 1'b0;
                zcmp_pushpop_busy_q <= 1'b0;
                zcmt_busy_q <= 1'b0;
                wb_zcmp_first_q <= 1'b0;
                wb_minstret_skip_q <= 1'b0;
            end else if (dbg_bp_in_debug) begin
                idex_valid_q <= 1'b0;
                wb_valid_q <= 1'b0;
                dmem_pending_q <= 1'b0;
                zcmp_move_busy_q <= 1'b0;
                zcmp_pushpop_busy_q <= 1'b0;
                zcmt_busy_q <= 1'b0;
                wb_zcmp_first_q <= 1'b0;
                wb_minstret_skip_q <= 1'b0;
            end else if (trap_enter) begin
                trap <= !TRAP_TO_HANDLER;
                trap_pc <= wb_pc_q;
                trap_instr <= wb_interrupt_q ? 32'b0 : wb_instr_q;
                trap_cause <= wb_trap_cause_q;
                // mepc/mcause/mtval/mstatus updated by m32_csr via trap_enter.
                idex_valid_q <= 1'b0;
                wb_valid_q <= 1'b0;
                dmem_pending_q <= 1'b0;
                zcmp_move_busy_q <= 1'b0;
                zcmp_pushpop_busy_q <= 1'b0;
                zcmt_busy_q <= 1'b0;
                wb_zcmp_first_q <= 1'b0;
                wb_minstret_skip_q <= 1'b0;
            end else begin
                // GPR writeback happens in m32_regfile (u_regfile), driven by
                // regfile_we below. minstret, the WB CSR-write case, and the mret
                // mstatus update live in m32_csr (minstret_en/wb_csr_write/mret_en).

                if (ex_complete && commit_dret) begin
                    debug_mode_q <= 1'b0;
                    debug_step_pending_q <= 1'b0;
                    debug_step_arm_q <= csr_dcsr_view[2];
                end

                if (ex_wb_capture) begin
                    wb_valid_q <= 1'b1;
                    wb_pc_q <= idex_pc_q;
                    wb_instr_q <= idex_instr_q;
                    wb_trap_q <= commit_illegal || machine_interrupt_take;
                    wb_interrupt_q <= machine_interrupt_take;
                    wb_trap_cause_q <= commit_trap_cause;
                    wb_trap_value_q <= commit_trap_value;
                    wb_wb_en_q <= !commit_illegal && !machine_interrupt_take &&
                                  (commit_wb_en || (ex_local_mem_overlap && commit_mem_is_load)) &&
                                  (commit_wb_rd != 5'd0);
                    wb_wb_rd_q <= commit_wb_rd;
                    wb_wb_data_q <= commit_wb_data;
                    wb_mem_valid_q <= !commit_illegal && !machine_interrupt_take &&
                                      (commit_mem_is_load || commit_mem_is_store) &&
                                      (commit_mem_done || ex_local_mem_overlap);
                    wb_mem_we_q <= !commit_illegal && !machine_interrupt_take &&
                                   (commit_mem_done || ex_local_mem_overlap) && commit_mem_is_store;
                    wb_mem_addr_q <= (!commit_illegal && !machine_interrupt_take &&
                                      (commit_mem_is_load || commit_mem_is_store) &&
                                      (commit_mem_done || ex_local_mem_overlap)) ?
                                     commit_mem_addr : 32'b0;
                    wb_mem_wdata_q <= (!commit_illegal && !machine_interrupt_take &&
                                       (commit_mem_done || ex_local_mem_overlap) && commit_mem_is_store) ?
                                      commit_mem_wdata : 32'b0;
                    wb_mem_wstrb_q <= (!commit_illegal && !machine_interrupt_take &&
                                       (commit_mem_done || ex_local_mem_overlap) && commit_mem_is_store) ?
                                      commit_mem_wstrb : 4'b0000;
                    wb_csr_write_en_q <= !commit_illegal && !machine_interrupt_take &&
                                         commit_csr_en && commit_csr_write_en;
                    wb_csr_addr_q <= commit_csr_addr;
                    wb_csr_write_data_q <= commit_csr_write_data;
                    wb_zcmp_first_q <= ex_zcmp_first;
                    wb_minstret_skip_q <= commit_minstret_skip;
                    wb_local_mem_pending_q <= ex_local_mem_overlap;
                    wb_load_funct3_q <= commit_load_funct3;
                end else if (wb_commit_valid) begin
                    wb_valid_q <= 1'b0;
                    wb_csr_write_en_q <= 1'b0;
                    wb_zcmp_first_q <= 1'b0;
                    wb_minstret_skip_q <= 1'b0;
                    wb_local_mem_pending_q <= 1'b0;
                end

                if (ex_zcmp_first) begin
                    zcmp_move_busy_q <= 1'b1;
                end else if (ex_complete && commit_zcmp_move) begin
                    zcmp_move_busy_q <= 1'b0;
                end

                if (ex_zcmt_pending) begin
                    zcmt_busy_q <= 1'b1;
                end else if (ex_complete && commit_zcmt) begin
                    zcmt_busy_q <= 1'b0;
                end

                if (ex_zcmp_pushpop_capture) begin
                    zcmp_pushpop_busy_q <= 1'b1;
                    zcmp_pushpop_op_q <= zcmp_pushpop_op;
                    zcmp_pushpop_num_q <= zcmp_pushpop_num;
                    zcmp_pushpop_sp_q <= zcmp_pushpop_sp;
                    zcmp_pushpop_adj_q <= zcmp_pushpop_adj;
                    if (zcmp_pushpop_phase == ZCMP_PUSHP_PHASE_MEM) begin
                        if ((zcmp_pushpop_op != ZCMP_PUSHP_OP_PUSH) &&
                            (zcmp_pushpop_index == 4'd0)) begin
                            zcmp_pushpop_ra_q <= dmem_rdata;
                        end
                        if (zcmp_pushpop_last_mem) begin
                            zcmp_pushpop_phase_q <= ZCMP_PUSHP_PHASE_SP;
                            zcmp_pushpop_index_q <= zcmp_pushpop_index;
                        end else begin
                            zcmp_pushpop_phase_q <= ZCMP_PUSHP_PHASE_MEM;
                            zcmp_pushpop_index_q <= zcmp_pushpop_index + 4'd1;
                        end
                    end else if (zcmp_pushpop_phase == ZCMP_PUSHP_PHASE_SP) begin
                        zcmp_pushpop_phase_q <= ZCMP_PUSHP_PHASE_A0;
                    end
                end else if (ex_complete && commit_zcmp_pushpop) begin
                    zcmp_pushpop_busy_q <= 1'b0;
                    zcmp_pushpop_phase_q <= ZCMP_PUSHP_PHASE_MEM;
                    zcmp_pushpop_index_q <= 4'b0;
                end else if (commit_zcmp_pushpop && (zcmp_pushpop_phase == ZCMP_PUSHP_PHASE_MEM) &&
                             dmem_request_fire && !commit_mem_done) begin
                    zcmp_pushpop_busy_q <= 1'b1;
                    zcmp_pushpop_op_q <= zcmp_pushpop_op;
                    zcmp_pushpop_phase_q <= ZCMP_PUSHP_PHASE_MEM;
                    zcmp_pushpop_index_q <= zcmp_pushpop_index;
                    zcmp_pushpop_num_q <= zcmp_pushpop_num;
                    zcmp_pushpop_sp_q <= zcmp_pushpop_sp;
                    zcmp_pushpop_adj_q <= zcmp_pushpop_adj;
                end

                if (debug_step_arm_q && wb_commit_valid) begin
                    debug_step_pending_q <= 1'b1;
                    debug_step_arm_q <= 1'b0;
                end

                // BTB/BHT update happens inside m32_branch_predict (u_bpred),
                // driven by bpred_update_en wired at instantiation.

                // ID stage: latch the fetch packet from m32_fetch into ID/EX.
                // (u_fetch owns the PC / pending / RVC-cross state and reacts to
                // the same redirect and flush signals on its own side.)
                if (ex_redirect_or_trap) begin
                    idex_valid_q <= 1'b0;
                end else if (fetch_response_fire) begin
                    // A cross-word low half (instr_valid=0) clears ID/EX; a
                    // complete instruction captures into it.
                    idex_valid_q <= fetch_instr_valid;
                    if (fetch_instr_valid) begin
                        idex_pc_q <= fetch_instr_pc;
                        idex_instr_q <= fetch_instr_word;
                        idex_instr_half_q <= fetch_instr_half;
                        idex_compressed_q <= fetch_instr_compressed;
                        idex_pc_step_q <= fetch_instr_step;
                        idex_instr_err_q <= fetch_instr_err;
                        idex_pred_taken_q <= fetch_pred_taken;
                        idex_pred_target_q <= fetch_pred_target;
                    end
                end else if (ex_complete) begin
                    idex_valid_q <= 1'b0;
                end

                if ((commit_mem_is_load || commit_mem_is_store) && dmem_request_fire &&
                    !commit_mem_done && !ex_local_mem_overlap) begin
                    dmem_pending_q <= 1'b1;
                end else if ((commit_mem_is_load || commit_mem_is_store) && commit_mem_done) begin
                    dmem_pending_q <= 1'b0;
                end

                // The RV32M divide/remainder state machine now lives in
                // m32_divider (u_divider); it advances from commit_div_start and
                // ex_complete/pipeline_flush wired at instantiation.
            end

        end else begin
            retire_valid <= 1'b0;
        end
    end
endmodule

`default_nettype wire
