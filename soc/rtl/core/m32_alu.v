`default_nettype none

// ============================================================================
// m32_alu — integer ALU (RV32I arithmetic/logic/shift + RV32M multiply)
// ----------------------------------------------------------------------------
// A purely combinational datapath block: given an operation selector and two
// 32-bit operands it produces one 32-bit result.  It covers every single-cycle
// integer result in the core:
//
//   * RV32I:  ADD SUB SLL SLT SLTU XOR SRL SRA OR AND
//   * RV32M:  MUL (low 32) and MULH/MULHSU/MULHU (high 32 of the 64-bit product)
//
// The M-extension divide/remainder is *not* here — it is multi-cycle and lives
// in m32_divider.  Operand selection (register vs immediate vs shift amount)
// and the opcode->ALU_* mapping are done by the decode logic that drives this
// unit; the ALU itself is a pure function of (op, a, b).
// ============================================================================
module m32_alu (
    input  wire [3:0]  op,
    input  wire [31:0] a,
    input  wire [31:0] b,
    output reg  [31:0] y
);
    localparam [3:0] ALU_ADD    = 4'd0;
    localparam [3:0] ALU_SUB    = 4'd1;
    localparam [3:0] ALU_SLL    = 4'd2;
    localparam [3:0] ALU_SLT    = 4'd3;
    localparam [3:0] ALU_SLTU   = 4'd4;
    localparam [3:0] ALU_XOR    = 4'd5;
    localparam [3:0] ALU_SRL    = 4'd6;
    localparam [3:0] ALU_SRA    = 4'd7;
    localparam [3:0] ALU_OR     = 4'd8;
    localparam [3:0] ALU_AND    = 4'd9;
    localparam [3:0] ALU_MUL    = 4'd10;
    localparam [3:0] ALU_MULH   = 4'd11;
    localparam [3:0] ALU_MULHSU = 4'd12;
    localparam [3:0] ALU_MULHU  = 4'd13;

    // 64-bit products; only the requested half is selected into y (the signed
    // products only ever expose their high word, hence the unused-low waiver).
    /* verilator lint_off UNUSEDSIGNAL */
    wire signed [63:0] prod_ss = $signed({{32{a[31]}}, a}) * $signed({{32{b[31]}}, b});
    wire signed [63:0] prod_su = $signed({{32{a[31]}}, a}) * $signed({32'b0, b});
    /* verilator lint_on UNUSEDSIGNAL */
    wire        [63:0] prod_uu = a * b;

    always @* begin
        case (op)
            ALU_ADD:    y = a + b;
            ALU_SUB:    y = a - b;
            ALU_SLL:    y = a << b[4:0];
            ALU_SLT:    y = ($signed(a) < $signed(b)) ? 32'd1 : 32'd0;
            ALU_SLTU:   y = (a < b) ? 32'd1 : 32'd0;
            ALU_XOR:    y = a ^ b;
            ALU_SRL:    y = a >> b[4:0];
            ALU_SRA:    y = $signed(a) >>> b[4:0];
            ALU_OR:     y = a | b;
            ALU_AND:    y = a & b;
            ALU_MUL:    y = prod_uu[31:0];
            ALU_MULH:   y = prod_ss[63:32];
            ALU_MULHSU: y = prod_su[63:32];
            ALU_MULHU:  y = prod_uu[63:32];
            default:    y = a + b;
        endcase
    end
endmodule

`default_nettype wire
