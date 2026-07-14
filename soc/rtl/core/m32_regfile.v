`default_nettype none

// ============================================================================
// m32_regfile — 32 x 32-bit integer register file (x0..x31)
// ----------------------------------------------------------------------------
// The architectural general-purpose registers with a single synchronous write
// port and x0 hardwired to zero.  Reads are asynchronous.
//
// This core evaluates a 32-bit instruction's operands *and* every compressed
// operand candidate in parallel before the opcode selects, so it needs many
// source registers in the same cycle.  The register file therefore exposes a
// set of named combinational read ports (plus the fixed sp/a0/a1 reads the Zc
// extension needs); the core's write-forwarding network layers the in-flight WB
// result on top of these raw reads.  Each read is a direct array index, which
// every simulator handles identically (a packed-bus part-select does not).
//
// Write: `we` with `waddr != 0` stores `wdata`; x0 is forced to zero each cycle.
// ============================================================================
module m32_regfile (
    input  wire        clk,
    input  wire        rst_n,

    // Write port (writeback stage).
    input  wire        we,
    input  wire [4:0]  waddr,
    input  wire [31:0] wdata,

    // Variable read ports (source-register operands).
    input  wire [4:0]  ra_rs1,
    input  wire [4:0]  ra_rs2,
    input  wire [4:0]  ra_crd,
    input  wire [4:0]  ra_crs2,
    input  wire [4:0]  ra_crs1p,
    input  wire [4:0]  ra_crs2p,
    input  wire [4:0]  ra_zr1s,
    input  wire [4:0]  ra_zr2s,
    input  wire [4:0]  ra_zpop,
    output wire [31:0] rd_rs1,
    output wire [31:0] rd_rs2,
    output wire [31:0] rd_crd,
    output wire [31:0] rd_crs2,
    output wire [31:0] rd_crs1p,
    output wire [31:0] rd_crs2p,
    output wire [31:0] rd_zr1s,
    output wire [31:0] rd_zr2s,
    output wire [31:0] rd_zpop,

    // Fixed read ports used by the Zc extension (sp/a0/a1).
    output wire [31:0] rd_sp,
    output wire [31:0] rd_a0,
    output wire [31:0] rd_a1
);
    reg [31:0] regs [0:31];

    integer i;
    always @(posedge clk) begin
        if (!rst_n) begin
            for (i = 0; i < 32; i = i + 1) begin
                regs[i] <= 32'b0;
            end
        end else begin
            if (we && (waddr != 5'd0)) begin
                regs[waddr] <= wdata;
            end
            regs[0] <= 32'b0;   // x0 is hardwired to zero
        end
    end

    assign rd_rs1   = regs[ra_rs1];
    assign rd_rs2   = regs[ra_rs2];
    assign rd_crd   = regs[ra_crd];
    assign rd_crs2  = regs[ra_crs2];
    assign rd_crs1p = regs[ra_crs1p];
    assign rd_crs2p = regs[ra_crs2p];
    assign rd_zr1s  = regs[ra_zr1s];
    assign rd_zr2s  = regs[ra_zr2s];
    assign rd_zpop  = regs[ra_zpop];
    assign rd_sp    = regs[5'd2];
    assign rd_a0    = regs[5'd10];
    assign rd_a1    = regs[5'd11];
endmodule

`default_nettype wire
