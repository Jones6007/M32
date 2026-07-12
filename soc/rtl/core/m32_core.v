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
    localparam integer BTB_ENTRIES = (1 << BTB_INDEX_BITS);
    localparam integer BTB_TAG_BITS = 32 - BTB_INDEX_BITS - 1;

    localparam [11:0] CSR_JVT = 12'h017;
    localparam [11:0] CSR_MSTATUS = 12'h300;
    localparam [11:0] CSR_MISA = 12'h301;
    localparam [11:0] CSR_MIE = 12'h304;
    localparam [11:0] CSR_MTVEC = 12'h305;
    localparam [11:0] CSR_MSCRATCH = 12'h340;
    localparam [11:0] CSR_MEPC = 12'h341;
    localparam [11:0] CSR_MCAUSE = 12'h342;
    localparam [11:0] CSR_MTVAL = 12'h343;
    localparam [11:0] CSR_MIP = 12'h344;
    localparam [11:0] CSR_MHARTID = 12'hf14;
    localparam [11:0] CSR_MCYCLE = 12'hb00;
    localparam [11:0] CSR_MINSTRET = 12'hb02;
    localparam [11:0] CSR_MCYCLEH = 12'hb80;
    localparam [11:0] CSR_MINSTRETH = 12'hb82;
    localparam [11:0] CSR_TSELECT = 12'h7a0;
    localparam [11:0] CSR_TDATA1 = 12'h7a1;
    localparam [11:0] CSR_TDATA2 = 12'h7a2;
    localparam [11:0] CSR_TINFO = 12'h7a4;
    localparam [11:0] CSR_DCSR = 12'h7b0;
    localparam [11:0] CSR_DPC = 12'h7b1;
    localparam [11:0] CSR_DSCRATCH0 = 12'h7b2;
    localparam [11:0] CSR_DSCRATCH1 = 12'h7b3;
    localparam [31:0] DEBUG_ROM_ENTRY = 32'h0000_0800;

    reg [31:0] regs [0:31];
    reg                    btb_valid   [0:BTB_ENTRIES-1];
    reg [BTB_TAG_BITS-1:0] btb_tag     [0:BTB_ENTRIES-1];
    reg [31:0]             btb_target  [0:BTB_ENTRIES-1];
    reg [1:0]              btb_counter [0:BTB_ENTRIES-1];

    reg [31:0] if_pc_q;
    reg        ifetch_pending_q;
    reg [31:0] ifetch_pending_pc_q;
    reg        if_rvc_cross_pending_q;
    reg [31:0] if_rvc_cross_pc_q;
    reg [15:0] if_rvc_cross_low_half_q;
    reg        if_rvc_cross_err_q;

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

    /* verilator lint_off UNUSEDSIGNAL */
    reg        div_busy_q;
    reg        div_result_valid_q;
    reg        div_rem_op_q;
    reg        div_quot_neg_q;
    reg        div_rem_neg_q;
    reg [4:0]  div_count_q;
    reg [31:0] div_dividend_shift_q;
    reg [31:0] div_divisor_q;
    reg [31:0] div_quotient_q;
    reg [33:0] div_remainder_q;
    reg [31:0] div_result_q;
    /* verilator lint_on UNUSEDSIGNAL */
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

    reg [31:0] csr_mstatus_q;
    reg [31:0] csr_mie_q;
    reg [31:0] csr_mtvec_q;
    reg [31:0] csr_jvt_q;
    reg [31:0] csr_mscratch_q;
    reg [31:0] csr_mepc_q;
    reg [31:0] csr_mcause_q;
    reg [31:0] csr_mtval_q;
    reg [31:0] csr_mip_q;
    reg [63:0] csr_mcycle_q;
    reg [63:0] csr_minstret_q;
    reg [31:0] csr_dcsr_q;
    reg [31:0] csr_dpc_q;
    reg [31:0] csr_dscratch0_q;
    reg [31:0] csr_dscratch1_q;
    reg [31:0] csr_tselect_q;
    reg [31:0] csr_tdata1_q;
    reg [31:0] csr_tdata2_q;
    reg [31:0] csr_tdata1b_q;
    reg [31:0] csr_tdata2b_q;
    reg        debug_mode_q;

    wire [6:0] opcode = idex_instr_q[6:0];
    wire [4:0] rd = idex_instr_q[11:7];
    wire [2:0] funct3 = idex_instr_q[14:12];
    wire [4:0] rs1 = idex_instr_q[19:15];
    wire [4:0] rs2 = idex_instr_q[24:20];
    wire [6:0] funct7 = idex_instr_q[31:25];

    function [31:0] load_result;
        input [31:0] data;
        input [1:0] lane;
        input [2:0] load_funct3;
        begin
            case (load_funct3)
                3'b000: begin
                    case (lane)
                        2'b00: load_result = {{24{data[7]}}, data[7:0]};
                        2'b01: load_result = {{24{data[15]}}, data[15:8]};
                        2'b10: load_result = {{24{data[23]}}, data[23:16]};
                        default: load_result = {{24{data[31]}}, data[31:24]};
                    endcase
                end
                3'b001: load_result = lane[1] ? {{16{data[31]}}, data[31:16]} :
                                                {{16{data[15]}}, data[15:0]};
                3'b100: begin
                    case (lane)
                        2'b00: load_result = {24'b0, data[7:0]};
                        2'b01: load_result = {24'b0, data[15:8]};
                        2'b10: load_result = {24'b0, data[23:16]};
                        default: load_result = {24'b0, data[31:24]};
                    endcase
                end
                3'b101: load_result = lane[1] ? {16'b0, data[31:16]} : {16'b0, data[15:0]};
                default: load_result = data;
            endcase
        end
    endfunction

    wire [31:0] wb_load_result = load_result(dmem_local_rdata, wb_mem_addr_q[1:0], wb_load_funct3_q);
    wire [31:0] wb_effective_data = wb_local_mem_pending_q && !wb_mem_we_q ?
                                     wb_load_result : wb_wb_data_q;
    // A WB-local load can forward the registered local-memory data bus while
    // it waits. Completion remains gated by wb_commit_valid; deliberately do
    // not qualify operand data with dmem_resp_valid, because response-valid is
    // allowed to be combinational in core-level environments and must never
    // feed back into request issue.
    wire wb_gpr_write = wb_valid_q && !wb_trap_q && wb_wb_en_q && (wb_wb_rd_q != 5'd0);
    wire [31:0] rs1_data = (rs1 == 5'd0) ? 32'b0 :
                            ((wb_gpr_write && (wb_wb_rd_q == rs1)) ? wb_effective_data : regs[rs1]);
    wire [31:0] rs2_data = (rs2 == 5'd0) ? 32'b0 :
                            ((wb_gpr_write && (wb_wb_rd_q == rs2)) ? wb_effective_data : regs[rs2]);
    wire wb_nonlocal_gpr_write = wb_gpr_write && !wb_local_mem_pending_q;
    wire [31:0] rs1_mem_data = (rs1 == 5'd0) ? 32'b0 :
                                ((wb_nonlocal_gpr_write && (wb_wb_rd_q == rs1)) ?
                                 wb_wb_data_q : regs[rs1]);
    wire [31:0] rs2_mem_data = (rs2 == 5'd0) ? 32'b0 :
                                ((wb_nonlocal_gpr_write && (wb_wb_rd_q == rs2)) ?
                                 wb_wb_data_q : regs[rs2]);

    wire [31:0] imm_i = {{20{idex_instr_q[31]}}, idex_instr_q[31:20]};
    wire [31:0] imm_s = {{20{idex_instr_q[31]}}, idex_instr_q[31:25], idex_instr_q[11:7]};
    wire [31:0] imm_b = {{19{idex_instr_q[31]}}, idex_instr_q[31], idex_instr_q[7],
                         idex_instr_q[30:25], idex_instr_q[11:8], 1'b0};
    wire [31:0] imm_u = {idex_instr_q[31:12], 12'b0};
    wire [31:0] imm_j = {{11{idex_instr_q[31]}}, idex_instr_q[31], idex_instr_q[19:12],
                         idex_instr_q[20], idex_instr_q[30:21], 1'b0};
    wire [4:0]  c_rd = idex_instr_half_q[11:7];
    wire [4:0]  c_rs2 = idex_instr_half_q[6:2];
    wire [4:0]  c_rs1p = {2'b01, idex_instr_half_q[9:7]};
    wire [4:0]  c_rs2p = {2'b01, idex_instr_half_q[4:2]};
    wire [31:0] c_imm_i = {{26{idex_instr_half_q[12]}}, idex_instr_half_q[12], idex_instr_half_q[6:2]};
    wire [31:0] c_imm_lui = {{14{idex_instr_half_q[12]}}, idex_instr_half_q[12], idex_instr_half_q[6:2], 12'b0};
    wire [31:0] c_imm_addi4spn = {22'b0, idex_instr_half_q[10:7], idex_instr_half_q[12:11],
                                  idex_instr_half_q[5], idex_instr_half_q[6], 2'b00};
    wire [31:0] c_imm_addi16sp = {{22{idex_instr_half_q[12]}}, idex_instr_half_q[12],
                                  idex_instr_half_q[4:3], idex_instr_half_q[5],
                                  idex_instr_half_q[2], idex_instr_half_q[6], 4'b0000};
    wire        c_imm_ci_nonzero = |{idex_instr_half_q[12], idex_instr_half_q[6:2]};
    wire [31:0] c_imm_lwsw = {25'b0, idex_instr_half_q[5], idex_instr_half_q[12:10], idex_instr_half_q[6], 2'b00};
    wire [31:0] c_imm_zcb_b = {30'b0, idex_instr_half_q[5], idex_instr_half_q[6]};
    wire [31:0] c_imm_zcb_h = {30'b0, idex_instr_half_q[5], 1'b0};
    wire [31:0] c_imm_lwsp = {24'b0, idex_instr_half_q[3:2], idex_instr_half_q[12], idex_instr_half_q[6:4], 2'b00};
    wire [31:0] c_imm_swsp = {24'b0, idex_instr_half_q[8:7], idex_instr_half_q[12:9], 2'b00};
    wire [4:0]  c_shamt = idex_instr_half_q[6:2];
    wire [31:0] c_imm_j = {{20{idex_instr_half_q[12]}}, idex_instr_half_q[12], idex_instr_half_q[8],
                           idex_instr_half_q[10:9], idex_instr_half_q[6], idex_instr_half_q[7],
                           idex_instr_half_q[2], idex_instr_half_q[11], idex_instr_half_q[5:3], 1'b0};
    wire [31:0] c_imm_b = {{23{idex_instr_half_q[12]}}, idex_instr_half_q[12], idex_instr_half_q[6:5],
                           idex_instr_half_q[2], idex_instr_half_q[11:10], idex_instr_half_q[4:3], 1'b0};
    wire [31:0] c_rd_data = (c_rd == 5'd0) ? 32'b0 :
                             ((wb_gpr_write && (wb_wb_rd_q == c_rd)) ? wb_effective_data : regs[c_rd]);
    wire [31:0] c_rs2_data = (c_rs2 == 5'd0) ? 32'b0 :
                              ((wb_gpr_write && (wb_wb_rd_q == c_rs2)) ? wb_effective_data : regs[c_rs2]);
    wire [31:0] c_rs1p_data = (wb_gpr_write && (wb_wb_rd_q == c_rs1p)) ? wb_effective_data : regs[c_rs1p];
    wire [31:0] c_rs2p_data = (wb_gpr_write && (wb_wb_rd_q == c_rs2p)) ? wb_effective_data : regs[c_rs2p];
    wire [31:0] c_sp_data = (wb_gpr_write && (wb_wb_rd_q == 5'd2)) ? wb_effective_data : regs[5'd2];
    wire [31:0] c_rs2_mem_data = (c_rs2 == 5'd0) ? 32'b0 :
                                 ((wb_nonlocal_gpr_write && (wb_wb_rd_q == c_rs2)) ?
                                  wb_wb_data_q : regs[c_rs2]);
    wire [31:0] c_rs1p_mem_data = (wb_nonlocal_gpr_write && (wb_wb_rd_q == c_rs1p)) ?
                                   wb_wb_data_q : regs[c_rs1p];
    wire [31:0] c_rs2p_mem_data = (wb_nonlocal_gpr_write && (wb_wb_rd_q == c_rs2p)) ?
                                   wb_wb_data_q : regs[c_rs2p];
    wire [31:0] c_sp_mem_data = (wb_nonlocal_gpr_write && (wb_wb_rd_q == 5'd2)) ?
                                 wb_wb_data_q : regs[5'd2];
    wire [4:0]  c_zcmp_r1s = c_sreg(idex_instr_half_q[9:7]);
    wire [4:0]  c_zcmp_r2s = c_sreg(idex_instr_half_q[4:2]);
    wire [31:0] c_zcmp_r1s_data = (wb_gpr_write && (wb_wb_rd_q == c_zcmp_r1s)) ? wb_effective_data : regs[c_zcmp_r1s];
    wire [31:0] c_zcmp_r2s_data = (wb_gpr_write && (wb_wb_rd_q == c_zcmp_r2s)) ? wb_effective_data : regs[c_zcmp_r2s];
    wire [31:0] c_a0_data = (wb_gpr_write && (wb_wb_rd_q == 5'd10)) ? wb_effective_data : regs[5'd10];
    wire [31:0] c_a1_data = (wb_gpr_write && (wb_wb_rd_q == 5'd11)) ? wb_effective_data : regs[5'd11];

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
    reg [63:0] mul_uu;
    /* verilator lint_off UNUSEDSIGNAL */
    reg signed [63:0] mul_ss;
    reg signed [63:0] mul_su;
    /* verilator lint_on UNUSEDSIGNAL */
    reg        commit_div_start;
    reg        commit_div_rem_op;
    reg        commit_div_quot_neg;
    reg        commit_div_rem_neg;
    reg [31:0] commit_div_lhs_abs;
    reg [31:0] commit_div_rhs_abs;
    reg [33:0] div_step_remainder_shift;
    reg [33:0] div_step_divisor_1x;
    reg [33:0] div_step_divisor_2x;
    reg [33:0] div_step_divisor_3x;
    reg [1:0]  div_step_digit;
    reg [33:0] div_step_remainder_next;
    reg [31:0] div_step_quotient_next;
    reg [31:0] div_step_raw_result;
    reg [31:0] div_step_signed_result;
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
    // need the memory-response-qualified wb_commit_valid term.
    wire wb_csr_write = wb_valid_q && !trap && !wb_trap_q && wb_csr_write_en_q;
    wire [31:0] csr_mstatus_view = (wb_csr_write && (wb_csr_addr_q == CSR_MSTATUS)) ? wb_csr_write_data_q : csr_mstatus_q;
    wire [31:0] csr_mie_view = (wb_csr_write && (wb_csr_addr_q == CSR_MIE)) ? wb_csr_write_data_q : csr_mie_q;
    wire [31:0] csr_mtvec_view = (wb_csr_write && (wb_csr_addr_q == CSR_MTVEC)) ?
                                 {wb_csr_write_data_q[31:2], 1'b0, wb_csr_write_data_q[0]} :
                                 csr_mtvec_q;
    wire [31:0] csr_jvt_view = (wb_csr_write && (wb_csr_addr_q == CSR_JVT)) ? wb_csr_write_data_q : csr_jvt_q;
    wire [31:0] csr_mscratch_view = (wb_csr_write && (wb_csr_addr_q == CSR_MSCRATCH)) ? wb_csr_write_data_q : csr_mscratch_q;
    wire [31:0] csr_mepc_view = (wb_csr_write && (wb_csr_addr_q == CSR_MEPC)) ? {wb_csr_write_data_q[31:1], 1'b0} : csr_mepc_q;
    wire [31:0] csr_mcause_view = (wb_csr_write && (wb_csr_addr_q == CSR_MCAUSE)) ? wb_csr_write_data_q : csr_mcause_q;
    wire [31:0] csr_mtval_view = (wb_csr_write && (wb_csr_addr_q == CSR_MTVAL)) ? wb_csr_write_data_q : csr_mtval_q;
    wire [31:0] csr_mip_base_view = (wb_csr_write && (wb_csr_addr_q == CSR_MIP)) ? wb_csr_write_data_q : csr_mip_q;
    wire [31:0] csr_mip_irq_bits = {20'b0, external_irq, 3'b0, timer_irq, 3'b000, software_irq, 3'b000};
    wire [31:0] csr_mip_view = csr_mip_base_view | csr_mip_irq_bits;
    wire [31:0] trap_vector_target = {csr_mtvec_q[31:2], 2'b00} +
                                     ((csr_mtvec_q[0] && wb_interrupt_q) ?
                                      {24'b0, wb_trap_cause_q[5:0], 2'b00} : 32'b0);
    wire [63:0] csr_mcycle_view =
        (wb_csr_write && (wb_csr_addr_q == CSR_MCYCLE)) ? {csr_mcycle_q[63:32], wb_csr_write_data_q} :
        (wb_csr_write && (wb_csr_addr_q == CSR_MCYCLEH)) ? {wb_csr_write_data_q, csr_mcycle_q[31:0]} :
        csr_mcycle_q;
    wire [63:0] csr_minstret_view =
        (wb_csr_write && (wb_csr_addr_q == CSR_MINSTRET)) ? {csr_minstret_q[63:32], wb_csr_write_data_q} :
        (wb_csr_write && (wb_csr_addr_q == CSR_MINSTRETH)) ? {wb_csr_write_data_q, csr_minstret_q[31:0]} :
        csr_minstret_q;
    wire [31:0] csr_dcsr_view = (wb_csr_write && (wb_csr_addr_q == CSR_DCSR)) ?
                                {4'd4, wb_csr_write_data_q[27:0]} : csr_dcsr_q;
    wire [31:0] csr_dpc_view = (wb_csr_write && (wb_csr_addr_q == CSR_DPC)) ?
                               {wb_csr_write_data_q[31:1], 1'b0} : csr_dpc_q;
    wire [31:0] csr_dscratch0_view = (wb_csr_write && (wb_csr_addr_q == CSR_DSCRATCH0)) ?
                                     wb_csr_write_data_q : csr_dscratch0_q;
    wire [31:0] csr_dscratch1_view = (wb_csr_write && (wb_csr_addr_q == CSR_DSCRATCH1)) ?
                                     wb_csr_write_data_q : csr_dscratch1_q;
    wire [31:0] csr_tselect_view = (wb_csr_write && (wb_csr_addr_q == CSR_TSELECT)) ?
                                   {31'b0, wb_csr_write_data_q[0]} : csr_tselect_q;
    wire [31:0] csr_tdata1_selected_view = csr_tselect_view[0] ? csr_tdata1b_q : csr_tdata1_q;
    wire [31:0] csr_tdata2_selected_view = csr_tselect_view[0] ? csr_tdata2b_q : csr_tdata2_q;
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
    // The lint model flattens zero-latency test memories into an apparent
    // dmem_valid/address -> response -> unified decode -> dmem_valid/address
    // cycle. Every request operand in the decode uses *_mem_data, which
    // excludes the WB response, so no synthesizable response-to-request cycle
    // exists. Scope the unavoidable waiver from the fire alias through its
    // single combinational decode consumer.
    /* verilator lint_off UNOPTFLAT */
    wire dmem_request_fire = dmem_valid && dmem_ready;
    wire imem_request_fire = imem_valid && imem_ready;
    wire imem_response_fire = imem_resp_valid && imem_resp_ready;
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
    wire idex_can_accept = !debug_halt_drain && !wb_redirect_or_trap &&
                            !zcmp_pushpop_busy_q && !zcmt_busy_q &&
                            (!idex_valid_q || ex_complete);
    wire fetch_can_accept = rst_n && !trap && idex_can_accept && !ex_redirect_or_trap;
    wire [31:0] fetch_resp_pc = ifetch_pending_q ? ifetch_pending_pc_q : if_pc_q;
    wire [15:0] fetch_first_half = fetch_resp_pc[1] ? imem_rdata[31:16] : imem_rdata[15:0];
    wire fetch_rvc_cross_start = ENABLE_RVC && imem_response_fire && !imem_resp_err &&
                                 !if_rvc_cross_pending_q && fetch_resp_pc[1] &&
                                 (fetch_first_half[1:0] == 2'b11);
    wire fetch_instr_compressed = ENABLE_RVC && !if_rvc_cross_pending_q &&
                                  (fetch_first_half[1:0] != 2'b11);
    wire [31:0] fetch_instr_word = if_rvc_cross_pending_q ?
                                   {imem_rdata[15:0], if_rvc_cross_low_half_q} :
                                   (fetch_instr_compressed ? {16'b0, fetch_first_half} : imem_rdata);
    wire [15:0] fetch_instr_half = if_rvc_cross_pending_q ? if_rvc_cross_low_half_q : fetch_first_half;
    wire fetch_instr_err = if_rvc_cross_pending_q ? (if_rvc_cross_err_q || imem_resp_err) : imem_resp_err;
    wire [31:0] fetch_pc_step = fetch_instr_compressed ? 32'd2 : 32'd4;
    // Index the predictor by the instruction's own PC. For a 32-bit instruction
    // that crosses a word boundary the real PC is if_rvc_cross_pc_q (the low half),
    // not fetch_resp_pc (which points at the high-half word on the completion cycle).
    wire [31:0] fetch_instr_pc = if_rvc_cross_pending_q ? if_rvc_cross_pc_q : fetch_resp_pc;
    /* verilator lint_off UNUSEDSIGNAL */
    wire unused_fetch_instr_pc_lsb = fetch_instr_pc[0];
    /* verilator lint_on UNUSEDSIGNAL */
    wire [BTB_INDEX_BITS-1:0] fetch_btb_index = fetch_instr_pc[BTB_INDEX_BITS:1];
    wire [BTB_TAG_BITS-1:0]   fetch_btb_tag = fetch_instr_pc[31:BTB_INDEX_BITS+1];
    wire fetch_btb_hit = btb_valid[fetch_btb_index] &&
                         (btb_tag[fetch_btb_index] == fetch_btb_tag);
    // Predict on any COMPLETE instruction being consumed. fetch_rvc_cross_start is
    // the low half of a cross instruction (not yet complete) and requires
    // !if_rvc_cross_pending_q, so it is false on the cross-completion cycle -> a
    // cross-word branch is predicted when its high half lands, like any other.
    wire fetch_pred_taken = fetch_btb_hit && btb_counter[fetch_btb_index][1] &&
                            !fetch_rvc_cross_start;
    wire [31:0] fetch_pred_target = btb_target[fetch_btb_index];

    wire [BTB_INDEX_BITS-1:0] upd_index = idex_pc_q[BTB_INDEX_BITS:1];
    wire [BTB_TAG_BITS-1:0]   upd_tag = idex_pc_q[31:BTB_INDEX_BITS+1];
    wire upd_hit = btb_valid[upd_index] && (btb_tag[upd_index] == upd_tag);
    wire [1:0] upd_ctr = btb_counter[upd_index];

    assign imem_addr = if_pc_q;
    assign debug_mode = debug_mode_q;
    assign imem_valid = rst_n && !trap && !ifetch_pending_q &&
                        idex_can_accept && !ex_redirect_or_trap;
    assign imem_resp_ready = fetch_can_accept;
    assign imem_redirect_valid = imem_response_fire && fetch_pred_taken;
    assign imem_redirect_addr = fetch_pred_target;
    // The core permits only one outstanding D-side operation and always has
    // storage for its response (EX for non-local, WB for overlapped local).
    // Never feed pending-state retirement back into response ready: doing so
    // can strand an AXI response when pending clears on the acceptance edge.
    assign dmem_resp_ready = 1'b1;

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

    function [31:0] trigger_mcontrol_warl;
        input [31:0] value;
        begin
            trigger_mcontrol_warl = (value & 32'h0ff7_fffc) | 32'h2000_0000;
        end
    endfunction

    integer i;
    integer bi;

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
        mul_ss = 64'sb0;
        mul_su = 64'sb0;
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
                              wb_wb_data_q : regs[zcmp_pushpop_rd]);
        zcmp_pushpop_last_mem = (zcmp_pushpop_index == (zcmp_pushpop_num - 4'd1));
        div_step_remainder_shift = {div_remainder_q[31:0], div_dividend_shift_q[31:30]};
        div_step_divisor_1x = {2'b00, div_divisor_q};
        div_step_divisor_2x = {1'b0, div_divisor_q, 1'b0};
        div_step_divisor_3x = {2'b00, div_divisor_q} + {1'b0, div_divisor_q, 1'b0};
        div_step_digit = 2'b00;
        div_step_remainder_next = div_step_remainder_shift;
        if (div_step_remainder_shift >= div_step_divisor_3x) begin
            div_step_digit = 2'd3;
            div_step_remainder_next = div_step_remainder_shift - div_step_divisor_3x;
        end else if (div_step_remainder_shift >= div_step_divisor_2x) begin
            div_step_digit = 2'd2;
            div_step_remainder_next = div_step_remainder_shift - div_step_divisor_2x;
        end else if (div_step_remainder_shift >= div_step_divisor_1x) begin
            div_step_digit = 2'd1;
            div_step_remainder_next = div_step_remainder_shift - div_step_divisor_1x;
        end
        div_step_quotient_next = {div_quotient_q[29:0], div_step_digit};
        div_step_raw_result = div_rem_op_q ? div_step_remainder_next[31:0] : div_step_quotient_next;
        if (div_rem_op_q) begin
            div_step_signed_result = div_rem_neg_q ? (~div_step_raw_result + 32'd1) : div_step_raw_result;
        end else begin
            div_step_signed_result = div_quot_neg_q ? (~div_step_raw_result + 32'd1) : div_step_raw_result;
        end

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
                        commit_mem_is_load = 1'b1;
                        commit_mem_addr = rs1_mem_data + imm_i;
                        dmem_valid = !dmem_pending_q;
                        dmem_addr = commit_mem_addr;
                        commit_mem_done = (dmem_pending_q || (dmem_request_fire && dmem_is_local)) && dmem_resp_valid;

                        case (funct3)
                            3'b000: begin
                                case (commit_mem_addr[1:0])
                                    2'b00: load_data = {{24{dmem_rdata[7]}}, dmem_rdata[7:0]};
                                    2'b01: load_data = {{24{dmem_rdata[15]}}, dmem_rdata[15:8]};
                                    2'b10: load_data = {{24{dmem_rdata[23]}}, dmem_rdata[23:16]};
                                    default: load_data = {{24{dmem_rdata[31]}}, dmem_rdata[31:24]};
                                endcase
                            end
                            3'b001: begin
                                if (commit_mem_addr[0]) begin
                                    commit_illegal = 1'b1;
                                    commit_trap_cause = CAUSE_LOAD_ADDR_MISALIGNED;
                                    commit_trap_value = commit_mem_addr;
                                    dmem_valid = 1'b0;
                                end else begin
                                    load_data = commit_mem_addr[1] ? {{16{dmem_rdata[31]}}, dmem_rdata[31:16]}
                                                                  : {{16{dmem_rdata[15]}}, dmem_rdata[15:0]};
                                end
                            end
                            3'b010: begin
                                if (commit_mem_addr[1:0] != 2'b00) begin
                                    commit_illegal = 1'b1;
                                    commit_trap_cause = CAUSE_LOAD_ADDR_MISALIGNED;
                                    commit_trap_value = commit_mem_addr;
                                    dmem_valid = 1'b0;
                                end else begin
                                    load_data = dmem_rdata;
                                end
                            end
                            3'b100: begin
                                case (commit_mem_addr[1:0])
                                    2'b00: load_data = {24'b0, dmem_rdata[7:0]};
                                    2'b01: load_data = {24'b0, dmem_rdata[15:8]};
                                    2'b10: load_data = {24'b0, dmem_rdata[23:16]};
                                    default: load_data = {24'b0, dmem_rdata[31:24]};
                                endcase
                            end
                            3'b101: begin
                                if (commit_mem_addr[0]) begin
                                    commit_illegal = 1'b1;
                                    commit_trap_cause = CAUSE_LOAD_ADDR_MISALIGNED;
                                    commit_trap_value = commit_mem_addr;
                                    dmem_valid = 1'b0;
                                end else begin
                                    load_data = commit_mem_addr[1] ? {16'b0, dmem_rdata[31:16]}
                                                                  : {16'b0, dmem_rdata[15:0]};
                                end
                            end
                            default: begin
                                commit_illegal = 1'b1;
                                dmem_valid = 1'b0;
                            end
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

                    7'b0100011: begin
                        commit_mem_is_store = 1'b1;
                        commit_mem_addr = rs1_mem_data + imm_s;
                        dmem_valid = !dmem_pending_q;
                        dmem_we = 1'b1;
                        dmem_addr = commit_mem_addr;
                        commit_mem_done = (dmem_pending_q || (dmem_request_fire && dmem_is_local)) && dmem_resp_valid;

                        case (funct3)
                            3'b000: begin
                                commit_mem_wdata = {4{rs2_mem_data[7:0]}};
                                commit_mem_wstrb = 4'b0001 << commit_mem_addr[1:0];
                            end
                            3'b001: begin
                                if (commit_mem_addr[0]) begin
                                    commit_illegal = 1'b1;
                                    commit_trap_cause = CAUSE_STORE_ADDR_MISALIGNED;
                                    commit_trap_value = commit_mem_addr;
                                    dmem_valid = 1'b0;
                                    dmem_we = 1'b0;
                                end else begin
                                    commit_mem_wdata = {2{rs2_mem_data[15:0]}};
                                    commit_mem_wstrb = commit_mem_addr[1] ? 4'b1100 : 4'b0011;
                                end
                            end
                            3'b010: begin
                                if (commit_mem_addr[1:0] != 2'b00) begin
                                    commit_illegal = 1'b1;
                                    commit_trap_cause = CAUSE_STORE_ADDR_MISALIGNED;
                                    commit_trap_value = commit_mem_addr;
                                    dmem_valid = 1'b0;
                                    dmem_we = 1'b0;
                                end else begin
                                    commit_mem_wdata = rs2_mem_data;
                                    commit_mem_wstrb = 4'b1111;
                                end
                            end
                            default: begin
                                commit_illegal = 1'b1;
                                dmem_valid = 1'b0;
                                dmem_we = 1'b0;
                            end
                        endcase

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
                            case (commit_csr_addr)
                                CSR_MSTATUS: commit_csr_read_data = csr_mstatus_view;
                                CSR_MISA: commit_csr_read_data = misa_value;
                                CSR_MIE: commit_csr_read_data = csr_mie_view;
                                CSR_MTVEC: commit_csr_read_data = csr_mtvec_view;
                                CSR_JVT: commit_csr_read_data = csr_jvt_view;
                                CSR_MSCRATCH: commit_csr_read_data = csr_mscratch_view;
                                CSR_MEPC: commit_csr_read_data = csr_mepc_view;
                                CSR_MCAUSE: commit_csr_read_data = csr_mcause_view;
                                CSR_MTVAL: commit_csr_read_data = csr_mtval_view;
                                CSR_MIP: commit_csr_read_data = csr_mip_view;
                                CSR_MHARTID: commit_csr_read_data = 32'b0;
                                CSR_MCYCLE: commit_csr_read_data = csr_mcycle_view[31:0];
                                CSR_MINSTRET: commit_csr_read_data = csr_minstret_view[31:0];
                                CSR_MCYCLEH: commit_csr_read_data = csr_mcycle_view[63:32];
                                CSR_MINSTRETH: commit_csr_read_data = csr_minstret_view[63:32];
                                CSR_DCSR: commit_csr_read_data = csr_dcsr_view;
                                CSR_DPC: commit_csr_read_data = csr_dpc_view;
                                CSR_DSCRATCH0: commit_csr_read_data = csr_dscratch0_view;
                                CSR_DSCRATCH1: commit_csr_read_data = csr_dscratch1_view;
                                CSR_TSELECT: commit_csr_read_data = csr_tselect_view;
                                CSR_TDATA1: commit_csr_read_data = csr_tdata1_selected_view;
                                CSR_TDATA2: commit_csr_read_data = csr_tdata2_selected_view;
                                CSR_TINFO: commit_csr_read_data = 32'h0000_0004;
                                default: commit_csr_read_data = 32'b0;
                            endcase
                            case (commit_csr_addr)
                                CSR_MSTATUS, CSR_MIE, CSR_MTVEC, CSR_MSCRATCH,
                                CSR_JVT,
                                CSR_MEPC, CSR_MCAUSE, CSR_MTVAL, CSR_MIP,
                                CSR_MCYCLE, CSR_MINSTRET, CSR_MCYCLEH, CSR_MINSTRETH,
                                CSR_MISA, CSR_MHARTID: commit_csr_valid = 1'b1;
                                CSR_DCSR, CSR_DPC, CSR_DSCRATCH0, CSR_DSCRATCH1:
                                    commit_csr_valid = debug_mode_q;
                                CSR_TSELECT, CSR_TDATA1, CSR_TDATA2, CSR_TINFO:
                                    commit_csr_valid = 1'b1;
                                default: commit_csr_valid = 1'b0;
                            endcase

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
                        commit_wb_en = 1'b1;
                        case (funct3)
                            3'b000: commit_wb_data = rs1_data + imm_i;
                            3'b010: commit_wb_data = ($signed(rs1_data) < $signed(imm_i)) ? 32'd1 : 32'd0;
                            3'b011: commit_wb_data = (rs1_data < imm_i) ? 32'd1 : 32'd0;
                            3'b100: commit_wb_data = rs1_data ^ imm_i;
                            3'b110: commit_wb_data = rs1_data | imm_i;
                            3'b111: commit_wb_data = rs1_data & imm_i;
                            3'b001: begin
                                if (funct7 == 7'b0000000) begin
                                    commit_wb_data = rs1_data << idex_instr_q[24:20];
                                end else begin
                                    commit_illegal = 1'b1;
                                end
                            end
                            3'b101: begin
                                if (funct7 == 7'b0000000) begin
                                    commit_wb_data = rs1_data >> idex_instr_q[24:20];
                                end else if (funct7 == 7'b0100000) begin
                                    commit_wb_data = $signed(rs1_data) >>> idex_instr_q[24:20];
                                end else begin
                                    commit_illegal = 1'b1;
                                end
                            end
                            default: commit_illegal = 1'b1;
                        endcase
                    end

                    7'b0110011: begin
                        commit_wb_en = 1'b1;
                        case ({funct7, funct3})
                            {7'b0000000, 3'b000}: commit_wb_data = rs1_data + rs2_data;
                            {7'b0100000, 3'b000}: commit_wb_data = rs1_data - rs2_data;
                            {7'b0000000, 3'b001}: commit_wb_data = rs1_data << rs2_data[4:0];
                            {7'b0000000, 3'b010}: commit_wb_data = ($signed(rs1_data) < $signed(rs2_data)) ? 32'd1 : 32'd0;
                            {7'b0000000, 3'b011}: commit_wb_data = (rs1_data < rs2_data) ? 32'd1 : 32'd0;
                            {7'b0000000, 3'b100}: commit_wb_data = rs1_data ^ rs2_data;
                            {7'b0000000, 3'b101}: commit_wb_data = rs1_data >> rs2_data[4:0];
                            {7'b0100000, 3'b101}: commit_wb_data = $signed(rs1_data) >>> rs2_data[4:0];
                            {7'b0000000, 3'b110}: commit_wb_data = rs1_data | rs2_data;
                            {7'b0000000, 3'b111}: commit_wb_data = rs1_data & rs2_data;
                            {7'b0000001, 3'b000}: begin
                                mul_uu = rs1_data * rs2_data;
                                commit_wb_data = mul_uu[31:0];
                            end
                            {7'b0000001, 3'b001}: begin
                                mul_ss = $signed(rs1_data) * $signed(rs2_data);
                                commit_wb_data = mul_ss[63:32];
                            end
                            {7'b0000001, 3'b010}: begin
                                mul_su = $signed({{32{rs1_data[31]}}, rs1_data}) *
                                         $signed({32'b0, rs2_data});
                                commit_wb_data = mul_su[63:32];
                            end
                            {7'b0000001, 3'b011}: begin
                                mul_uu = rs1_data * rs2_data;
                                commit_wb_data = mul_uu[63:32];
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
            if_pc_q <= RESET_VECTOR;
            ifetch_pending_q <= 1'b0;
            ifetch_pending_pc_q <= 32'b0;
            if_rvc_cross_pending_q <= 1'b0;
            if_rvc_cross_pc_q <= 32'b0;
            if_rvc_cross_low_half_q <= 16'b0;
            if_rvc_cross_err_q <= 1'b0;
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
            div_busy_q <= 1'b0;
            div_result_valid_q <= 1'b0;
            div_rem_op_q <= 1'b0;
            div_quot_neg_q <= 1'b0;
            div_rem_neg_q <= 1'b0;
            div_count_q <= 5'b0;
            div_dividend_shift_q <= 32'b0;
            div_divisor_q <= 32'b0;
            div_quotient_q <= 32'b0;
            div_remainder_q <= 34'b0;
            div_result_q <= 32'b0;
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
            csr_mstatus_q <= 32'h0000_1800;
            csr_mie_q <= 32'b0;
            csr_mtvec_q <= RESET_VECTOR;
            csr_jvt_q <= 32'b0;
            csr_mscratch_q <= 32'b0;
            csr_mepc_q <= 32'b0;
            csr_mcause_q <= 32'b0;
            csr_mtval_q <= 32'b0;
            csr_mip_q <= 32'b0;
            csr_mcycle_q <= 64'b0;
            csr_minstret_q <= 64'b0;
            csr_dcsr_q <= 32'h4000_0003;
            csr_dpc_q <= 32'b0;
            csr_dscratch0_q <= 32'b0;
            csr_dscratch1_q <= 32'b0;
            csr_tselect_q <= 32'b0;
            csr_tdata1_q <= 32'h2000_0040;
            csr_tdata2_q <= 32'b0;
            csr_tdata1b_q <= 32'h2000_0040;
            csr_tdata2b_q <= 32'b0;
            debug_mode_q <= 1'b0;
            for (i = 0; i < 32; i = i + 1) begin
                regs[i] <= 32'b0;
            end
            for (bi = 0; bi < BTB_ENTRIES; bi = bi + 1) begin
                btb_valid[bi] <= 1'b0;
            end
        end else if (!trap) begin
            csr_mcycle_q <= csr_mcycle_q + 64'd1;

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

            if (!debug_mode_q && debug_step_pending_q && wb_commit_valid && !wb_interrupt_q &&
                !dmem_pending_q && !wb_local_mem_pending_q && !div_busy_q &&
                !zcmp_move_busy_q && !zcmp_pushpop_busy_q &&
                !zcmt_busy_q) begin
                csr_dpc_q <= wb_trap_q ?
                             (TRAP_TO_HANDLER ? trap_vector_target : wb_pc_q) :
                             if_pc_q;
                csr_dcsr_q[8:6] <= 3'd4;
                csr_dcsr_q[1:0] <= 2'b11;
                debug_mode_q <= 1'b1;
                debug_step_pending_q <= 1'b0;
                debug_step_arm_q <= 1'b0;
                if_pc_q <= DEBUG_ROM_ENTRY;
                idex_valid_q <= 1'b0;
                wb_valid_q <= 1'b0;
                ifetch_pending_q <= 1'b0;
                if_rvc_cross_pending_q <= 1'b0;
                dmem_pending_q <= 1'b0;
                div_busy_q <= 1'b0;
                div_result_valid_q <= 1'b0;
                zcmp_move_busy_q <= 1'b0;
                zcmp_pushpop_busy_q <= 1'b0;
                zcmt_busy_q <= 1'b0;
                wb_zcmp_first_q <= 1'b0;
                wb_minstret_skip_q <= 1'b0;
            end else if (!debug_mode_q && debug_ebreak_match && !dmem_pending_q &&
                         !(wb_valid_q && wb_local_mem_pending_q && !dmem_resp_valid) && !div_busy_q &&
                         !zcmp_move_busy_q && !zcmp_pushpop_busy_q && !zcmt_busy_q) begin
                csr_dpc_q <= idex_pc_q;
                csr_dcsr_q[8:6] <= 3'd3;
                csr_dcsr_q[1:0] <= 2'b11;
                debug_mode_q <= 1'b1;
                debug_step_pending_q <= 1'b0;
                debug_step_arm_q <= 1'b0;
                if_pc_q <= DEBUG_ROM_ENTRY;
                idex_valid_q <= 1'b0;
                wb_valid_q <= 1'b0;
                ifetch_pending_q <= 1'b0;
                if_rvc_cross_pending_q <= 1'b0;
                dmem_pending_q <= 1'b0;
                div_busy_q <= 1'b0;
                div_result_valid_q <= 1'b0;
                zcmp_move_busy_q <= 1'b0;
                zcmp_pushpop_busy_q <= 1'b0;
                zcmt_busy_q <= 1'b0;
                wb_zcmp_first_q <= 1'b0;
                wb_minstret_skip_q <= 1'b0;
            end else if (!debug_mode_q && debug_execute_trigger_match && !dmem_pending_q &&
                         !(wb_valid_q && wb_local_mem_pending_q && !dmem_resp_valid) && !div_busy_q &&
                         !zcmp_move_busy_q && !zcmp_pushpop_busy_q && !zcmt_busy_q) begin
                csr_dpc_q <= idex_pc_q;
                csr_dcsr_q[8:6] <= 3'd2;
                csr_dcsr_q[1:0] <= 2'b11;
                debug_mode_q <= 1'b1;
                debug_step_pending_q <= 1'b0;
                debug_step_arm_q <= 1'b0;
                if_pc_q <= DEBUG_ROM_ENTRY;
                idex_valid_q <= 1'b0;
                wb_valid_q <= 1'b0;
                ifetch_pending_q <= 1'b0;
                if_rvc_cross_pending_q <= 1'b0;
                dmem_pending_q <= 1'b0;
                div_busy_q <= 1'b0;
                div_result_valid_q <= 1'b0;
                zcmp_move_busy_q <= 1'b0;
                zcmp_pushpop_busy_q <= 1'b0;
                zcmt_busy_q <= 1'b0;
                wb_zcmp_first_q <= 1'b0;
                wb_minstret_skip_q <= 1'b0;
            end else if (!debug_mode_q && debug_req && debug_halt_idle) begin
                csr_dpc_q <= idex_valid_q ? idex_pc_q :
                             (ifetch_pending_q ? ifetch_pending_pc_q : if_pc_q);
                csr_dcsr_q[8:6] <= 3'd1;
                csr_dcsr_q[1:0] <= 2'b11;
                debug_mode_q <= 1'b1;
                debug_step_pending_q <= 1'b0;
                debug_step_arm_q <= 1'b0;
                if_pc_q <= DEBUG_ROM_ENTRY;
                idex_valid_q <= 1'b0;
                wb_valid_q <= 1'b0;
                ifetch_pending_q <= 1'b0;
                if_rvc_cross_pending_q <= 1'b0;
                dmem_pending_q <= 1'b0;
                div_busy_q <= 1'b0;
                div_result_valid_q <= 1'b0;
                zcmp_move_busy_q <= 1'b0;
                zcmp_pushpop_busy_q <= 1'b0;
                zcmt_busy_q <= 1'b0;
                wb_zcmp_first_q <= 1'b0;
                wb_minstret_skip_q <= 1'b0;
            end else if (wb_commit_valid && wb_trap_q && debug_mode_q &&
                         (wb_trap_cause_q == CAUSE_BREAKPOINT)) begin
                idex_valid_q <= 1'b0;
                wb_valid_q <= 1'b0;
                ifetch_pending_q <= 1'b0;
                if_rvc_cross_pending_q <= 1'b0;
                dmem_pending_q <= 1'b0;
                div_busy_q <= 1'b0;
                div_result_valid_q <= 1'b0;
                zcmp_move_busy_q <= 1'b0;
                zcmp_pushpop_busy_q <= 1'b0;
                zcmt_busy_q <= 1'b0;
                wb_zcmp_first_q <= 1'b0;
                wb_minstret_skip_q <= 1'b0;
                if_pc_q <= DEBUG_ROM_ENTRY;
            end else if (wb_commit_valid && wb_trap_q) begin
                trap <= !TRAP_TO_HANDLER;
                trap_pc <= wb_pc_q;
                trap_instr <= wb_interrupt_q ? 32'b0 : wb_instr_q;
                trap_cause <= wb_trap_cause_q;
                csr_mepc_q <= wb_pc_q;
                csr_mcause_q <= wb_trap_cause_q;
                csr_mtval_q <= wb_trap_value_q;
                csr_mstatus_q <= {csr_mstatus_q[31:13], 2'b11, csr_mstatus_q[10:8],
                                  csr_mstatus_q[3], csr_mstatus_q[6:4],
                                  1'b0, csr_mstatus_q[2:0]};
                idex_valid_q <= 1'b0;
                wb_valid_q <= 1'b0;
                ifetch_pending_q <= 1'b0;
                if_rvc_cross_pending_q <= 1'b0;
                dmem_pending_q <= 1'b0;
                div_busy_q <= 1'b0;
                div_result_valid_q <= 1'b0;
                zcmp_move_busy_q <= 1'b0;
                zcmp_pushpop_busy_q <= 1'b0;
                zcmt_busy_q <= 1'b0;
                wb_zcmp_first_q <= 1'b0;
                wb_minstret_skip_q <= 1'b0;
                if_pc_q <= TRAP_TO_HANDLER ? trap_vector_target : wb_pc_q;
            end else begin
                if (wb_commit_valid && !wb_trap_q) begin
                    if (!wb_zcmp_first_q && !wb_minstret_skip_q) begin
                        csr_minstret_q <= csr_minstret_q + 64'd1;
                    end
                    if (wb_wb_en_q && (wb_wb_rd_q != 5'd0)) begin
                        regs[wb_wb_rd_q] <= wb_effective_data;
                    end
                    if (wb_csr_write_en_q) begin
                        case (wb_csr_addr_q)
                            CSR_MSTATUS: csr_mstatus_q <= wb_csr_write_data_q;
                            CSR_MIE: csr_mie_q <= wb_csr_write_data_q;
                            CSR_MTVEC: csr_mtvec_q <= {wb_csr_write_data_q[31:2], 1'b0,
                                                      wb_csr_write_data_q[0]};
                            CSR_JVT: csr_jvt_q <= wb_csr_write_data_q;
                            CSR_MSCRATCH: csr_mscratch_q <= wb_csr_write_data_q;
                            CSR_MEPC: csr_mepc_q <= {wb_csr_write_data_q[31:1], 1'b0};
                            CSR_MCAUSE: csr_mcause_q <= wb_csr_write_data_q;
                            CSR_MTVAL: csr_mtval_q <= wb_csr_write_data_q;
                            CSR_MIP: csr_mip_q <= wb_csr_write_data_q;
                            CSR_MCYCLE: csr_mcycle_q[31:0] <= wb_csr_write_data_q;
                            CSR_MCYCLEH: csr_mcycle_q[63:32] <= wb_csr_write_data_q;
                            CSR_MINSTRET: csr_minstret_q[31:0] <= wb_csr_write_data_q;
                            CSR_MINSTRETH: csr_minstret_q[63:32] <= wb_csr_write_data_q;
                            CSR_DCSR: csr_dcsr_q <= {4'd4, wb_csr_write_data_q[27:0]};
                            CSR_DPC: csr_dpc_q <= {wb_csr_write_data_q[31:1], 1'b0};
                            CSR_DSCRATCH0: csr_dscratch0_q <= wb_csr_write_data_q;
                            CSR_DSCRATCH1: csr_dscratch1_q <= wb_csr_write_data_q;
                            CSR_TSELECT: csr_tselect_q <= {31'b0, wb_csr_write_data_q[0]};
                            CSR_TDATA1: begin
                                if (csr_tselect_q[0]) begin
                                    csr_tdata1b_q <= trigger_mcontrol_warl(wb_csr_write_data_q);
                                end else begin
                                    csr_tdata1_q <= trigger_mcontrol_warl(wb_csr_write_data_q);
                                end
                            end
                            CSR_TDATA2: begin
                                if (csr_tselect_q[0]) begin
                                    csr_tdata2b_q <= {wb_csr_write_data_q[31:1], 1'b0};
                                end else begin
                                    csr_tdata2_q <= {wb_csr_write_data_q[31:1], 1'b0};
                                end
                            end
                            default: begin
                            end
                        endcase
                    end
                end

                if (ex_complete && commit_mret) begin
                    csr_mstatus_q <= {csr_mstatus_view[31:13], 2'b00, csr_mstatus_view[10:8],
                                      1'b1, csr_mstatus_view[6:4],
                                      csr_mstatus_view[7], csr_mstatus_view[2:0]};
                end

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

                if (ex_complete && commit_bp_valid) begin
                    if (commit_bp_taken) begin
                        btb_valid[upd_index] <= 1'b1;
                        btb_tag[upd_index] <= upd_tag;
                        btb_target[upd_index] <= commit_next_pc;
                        if (!commit_bp_cond) begin
                            btb_counter[upd_index] <= 2'd3;
                        end else if (upd_hit) begin
                            btb_counter[upd_index] <= (upd_ctr == 2'd3) ? 2'd3 : upd_ctr + 2'd1;
                        end else begin
                            btb_counter[upd_index] <= 2'd2;
                        end
                    end else if (upd_hit) begin
                        btb_counter[upd_index] <= (upd_ctr == 2'd0) ? 2'd0 : upd_ctr - 2'd1;
                    end
                end

                if (ex_redirect_or_trap) begin
                    if_pc_q <= ex_trap ? idex_pc_q : commit_next_pc;
                    ifetch_pending_q <= 1'b0;
                    if_rvc_cross_pending_q <= 1'b0;
                    idex_valid_q <= 1'b0;
                end else begin
                    if (imem_request_fire && !imem_response_fire) begin
                        ifetch_pending_q <= 1'b1;
                        ifetch_pending_pc_q <= if_pc_q;
                    end

                    if (imem_response_fire) begin
                        ifetch_pending_q <= 1'b0;
                        if (ifetch_pending_q) begin
                            ifetch_pending_q <= 1'b0;
                        end
                        if (fetch_rvc_cross_start) begin
                            idex_valid_q <= 1'b0;
                            if_rvc_cross_pending_q <= 1'b1;
                            if_rvc_cross_pc_q <= fetch_resp_pc;
                            if_rvc_cross_low_half_q <= imem_rdata[31:16];
                            if_rvc_cross_err_q <= imem_resp_err;
                            if_pc_q <= fetch_resp_pc + 32'd2;
                        end else begin
                            idex_valid_q <= 1'b1;
                            idex_pc_q <= if_rvc_cross_pending_q ? if_rvc_cross_pc_q : fetch_resp_pc;
                            idex_instr_q <= fetch_instr_word;
                            idex_instr_half_q <= fetch_instr_half;
                            idex_compressed_q <= fetch_instr_compressed;
                            idex_pc_step_q <= if_rvc_cross_pending_q ? 32'd4 : fetch_pc_step;
                            idex_instr_err_q <= fetch_instr_err;
                            idex_pred_taken_q <= fetch_pred_taken;
                            idex_pred_target_q <= fetch_pred_target;
                            if_rvc_cross_pending_q <= 1'b0;
                            if (fetch_pred_taken) begin
                                if_pc_q <= fetch_pred_target;
                            end else begin
                                if_pc_q <= (if_rvc_cross_pending_q ? if_rvc_cross_pc_q : fetch_resp_pc) +
                                           (if_rvc_cross_pending_q ? 32'd4 : fetch_pc_step);
                            end
                        end
                    end else if (ex_complete) begin
                        idex_valid_q <= 1'b0;
                    end
                end

                if ((commit_mem_is_load || commit_mem_is_store) && dmem_request_fire &&
                    !commit_mem_done && !ex_local_mem_overlap) begin
                    dmem_pending_q <= 1'b1;
                end else if ((commit_mem_is_load || commit_mem_is_store) && commit_mem_done) begin
                    dmem_pending_q <= 1'b0;
                end

                if (ex_complete) begin
                    div_result_valid_q <= 1'b0;
                end else if (div_busy_q) begin
                    div_remainder_q <= div_step_remainder_next;
                    div_quotient_q <= div_step_quotient_next;
                    div_dividend_shift_q <= {div_dividend_shift_q[29:0], 2'b00};
                    if (div_count_q == 5'd15) begin
                        div_busy_q <= 1'b0;
                        div_result_valid_q <= 1'b1;
                        div_count_q <= 5'b0;
                        div_result_q <= div_step_signed_result;
                    end else begin
                        div_count_q <= div_count_q + 5'd1;
                    end
                end else if (commit_div_start) begin
                    div_busy_q <= 1'b1;
                    div_result_valid_q <= 1'b0;
                    div_rem_op_q <= commit_div_rem_op;
                    div_quot_neg_q <= commit_div_quot_neg;
                    div_rem_neg_q <= commit_div_rem_neg;
                    div_count_q <= 5'b0;
                    div_dividend_shift_q <= commit_div_lhs_abs;
                    div_divisor_q <= commit_div_rhs_abs;
                    div_quotient_q <= 32'b0;
                    div_remainder_q <= 34'b0;
                end
            end

            regs[0] <= 32'b0;

        end else begin
            retire_valid <= 1'b0;
        end
    end
endmodule

`default_nettype wire
