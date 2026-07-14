`default_nettype none

// ============================================================================
// m32_decoder — instruction field extraction + immediate generation
// ----------------------------------------------------------------------------
// The front half of instruction decode: it slices the register specifiers out
// of the instruction and reconstructs every immediate format the ISA defines.
// RISC-V scatters immediate bits across the instruction word (so the register
// fields always sit in fixed positions); this block gathers and sign-extends
// them into ready-to-use 32-bit values:
//
//   Base (RV32I):   I, S, B, U, J immediates.
//   Compressed (C / Zc): the CI/CIW/CL/CS/CB/CJ forms plus the Zcb byte/half
//   offsets and the CSS/CLWSP stack offsets.
//
// It is purely combinational and holds no opcode-level control decode — the
// opcode/funct fields it exports drive the execute/commit control in m32_core.
// `instr` is the full 32-bit instruction; `instr_half` is the low 16 bits used
// when the instruction is compressed.
// ============================================================================
module m32_decoder (
    input  wire [31:0] instr,
    input  wire [15:0] instr_half,

    // Base instruction fields.
    output wire [6:0]  opcode,
    output wire [4:0]  rd,
    output wire [2:0]  funct3,
    output wire [4:0]  rs1,
    output wire [4:0]  rs2,
    output wire [6:0]  funct7,

    // Compressed register specifiers.
    output wire [4:0]  c_rd,
    output wire [4:0]  c_rs2,
    output wire [4:0]  c_rs1p,
    output wire [4:0]  c_rs2p,
    output wire [4:0]  c_shamt,

    // Base immediates.
    output wire [31:0] imm_i,
    output wire [31:0] imm_s,
    output wire [31:0] imm_b,
    output wire [31:0] imm_u,
    output wire [31:0] imm_j,

    // Compressed immediates.
    output wire [31:0] c_imm_i,
    output wire [31:0] c_imm_lui,
    output wire [31:0] c_imm_addi4spn,
    output wire [31:0] c_imm_addi16sp,
    output wire        c_imm_ci_nonzero,
    output wire [31:0] c_imm_lwsw,
    output wire [31:0] c_imm_zcb_b,
    output wire [31:0] c_imm_zcb_h,
    output wire [31:0] c_imm_lwsp,
    output wire [31:0] c_imm_swsp,
    output wire [31:0] c_imm_j,
    output wire [31:0] c_imm_b
);
    // Bits [15:13] (compressed funct3) and [1:0] (quadrant) steer the opcode
    // decode in m32_core, not the field/immediate extraction here.
    /* verilator lint_off UNUSEDSIGNAL */
    wire [4:0] unused_half = {instr_half[15:13], instr_half[1:0]};
    /* verilator lint_on UNUSEDSIGNAL */

    assign opcode = instr[6:0];
    assign rd     = instr[11:7];
    assign funct3 = instr[14:12];
    assign rs1    = instr[19:15];
    assign rs2    = instr[24:20];
    assign funct7 = instr[31:25];

    assign c_rd    = instr_half[11:7];
    assign c_rs2   = instr_half[6:2];
    assign c_rs1p  = {2'b01, instr_half[9:7]};
    assign c_rs2p  = {2'b01, instr_half[4:2]};
    assign c_shamt = instr_half[6:2];

    assign imm_i = {{20{instr[31]}}, instr[31:20]};
    assign imm_s = {{20{instr[31]}}, instr[31:25], instr[11:7]};
    assign imm_b = {{19{instr[31]}}, instr[31], instr[7],
                    instr[30:25], instr[11:8], 1'b0};
    assign imm_u = {instr[31:12], 12'b0};
    assign imm_j = {{11{instr[31]}}, instr[31], instr[19:12],
                    instr[20], instr[30:21], 1'b0};

    assign c_imm_i = {{26{instr_half[12]}}, instr_half[12], instr_half[6:2]};
    assign c_imm_lui = {{14{instr_half[12]}}, instr_half[12], instr_half[6:2], 12'b0};
    assign c_imm_addi4spn = {22'b0, instr_half[10:7], instr_half[12:11],
                             instr_half[5], instr_half[6], 2'b00};
    assign c_imm_addi16sp = {{22{instr_half[12]}}, instr_half[12],
                             instr_half[4:3], instr_half[5],
                             instr_half[2], instr_half[6], 4'b0000};
    assign c_imm_ci_nonzero = |{instr_half[12], instr_half[6:2]};
    assign c_imm_lwsw = {25'b0, instr_half[5], instr_half[12:10], instr_half[6], 2'b00};
    assign c_imm_zcb_b = {30'b0, instr_half[5], instr_half[6]};
    assign c_imm_zcb_h = {30'b0, instr_half[5], 1'b0};
    assign c_imm_lwsp = {24'b0, instr_half[3:2], instr_half[12], instr_half[6:4], 2'b00};
    assign c_imm_swsp = {24'b0, instr_half[8:7], instr_half[12:9], 2'b00};
    assign c_imm_j = {{20{instr_half[12]}}, instr_half[12], instr_half[8],
                      instr_half[10:9], instr_half[6], instr_half[7],
                      instr_half[2], instr_half[11], instr_half[5:3], 1'b0};
    assign c_imm_b = {{23{instr_half[12]}}, instr_half[12], instr_half[6:5],
                      instr_half[2], instr_half[11:10], instr_half[4:3], 1'b0};
endmodule

`default_nettype wire
