`default_nettype none

// ============================================================================
// m32_branch_predict — Branch Target Buffer (BTB) + 2-bit saturating BHT
// ----------------------------------------------------------------------------
// A direct-mapped predictor that lets the fetch stage redirect *speculatively*
// on the same cycle a branch/jump instruction is fetched, instead of waiting
// for it to resolve in EX.  Each entry is tagged and carries a 2-bit saturating
// counter (the classic Smith predictor):
//
//     00 strong-not-taken   01 weak-not-taken   10 weak-taken   11 strong-taken
//                     <-- predict taken when MSB == 1 -->
//
//   * Lookup  (combinational): index/tag the entry with the instruction PC; a
//     tag hit with counter MSB set predicts "taken to lookup_target".
//   * Update  (on EX resolve): allocate/refresh the entry on a taken branch and
//     nudge the counter toward the observed direction.  Unconditional jumps jump
//     straight to strong-taken.  A not-taken conditional only weakens an existing
//     hit (it never allocates), so the BTB stays populated with real branches.
//
// Only the valid bits are reset; tag/target/counter are don't-care until a valid
// entry is written, which keeps the reset cheap.
// ============================================================================
module m32_branch_predict #(
    parameter integer INDEX_BITS = 6
) (
    input  wire        clk,
    input  wire        rst_n,

    // Lookup port (fetch stage) — purely combinational read.
    input  wire [31:0] lookup_pc,
    output wire        lookup_hit,
    output wire        lookup_taken,
    output wire [31:0] lookup_target,

    // Update port (EX stage, when a branch/jump resolves).
    input  wire        update_en,
    input  wire [31:0] update_pc,
    input  wire        update_cond,    // 1 = conditional branch, 0 = unconditional jump
    input  wire        update_taken,
    input  wire [31:0] update_target
);
    localparam integer ENTRIES  = (1 << INDEX_BITS);
    localparam integer TAG_BITS = 32 - INDEX_BITS - 1;

    reg                 valid_arr   [0:ENTRIES-1];
    reg [TAG_BITS-1:0]  tag_arr     [0:ENTRIES-1];
    reg [31:0]          target_arr  [0:ENTRIES-1];
    reg [1:0]           counter_arr [0:ENTRIES-1];

    // PC bit 0 is never part of an aligned index/tag.
    /* verilator lint_off UNUSEDSIGNAL */
    wire _unused_pc_lsb = lookup_pc[0] | update_pc[0];
    /* verilator lint_on UNUSEDSIGNAL */

    // ---- Lookup -------------------------------------------------------------
    wire [INDEX_BITS-1:0] l_index = lookup_pc[INDEX_BITS:1];
    wire [TAG_BITS-1:0]   l_tag   = lookup_pc[31:INDEX_BITS+1];
    assign lookup_hit    = valid_arr[l_index] && (tag_arr[l_index] == l_tag);
    assign lookup_taken  = lookup_hit && counter_arr[l_index][1];
    assign lookup_target = target_arr[l_index];

    // ---- Update -------------------------------------------------------------
    wire [INDEX_BITS-1:0] u_index = update_pc[INDEX_BITS:1];
    wire [TAG_BITS-1:0]   u_tag   = update_pc[31:INDEX_BITS+1];
    wire                  u_hit   = valid_arr[u_index] && (tag_arr[u_index] == u_tag);
    wire [1:0]            u_ctr   = counter_arr[u_index];

    integer bi;
    always @(posedge clk) begin
        if (!rst_n) begin
            for (bi = 0; bi < ENTRIES; bi = bi + 1) begin
                valid_arr[bi] <= 1'b0;
            end
        end else if (update_en) begin
            if (update_taken) begin
                valid_arr[u_index]  <= 1'b1;
                tag_arr[u_index]    <= u_tag;
                target_arr[u_index] <= update_target;
                if (!update_cond) begin
                    counter_arr[u_index] <= 2'd3;
                end else if (u_hit) begin
                    counter_arr[u_index] <= (u_ctr == 2'd3) ? 2'd3 : u_ctr + 2'd1;
                end else begin
                    counter_arr[u_index] <= 2'd2;
                end
            end else if (u_hit) begin
                counter_arr[u_index] <= (u_ctr == 2'd0) ? 2'd0 : u_ctr - 2'd1;
            end
        end
    end
endmodule

`default_nettype wire
