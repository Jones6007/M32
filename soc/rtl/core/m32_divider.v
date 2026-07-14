`default_nettype none

// ============================================================================
// m32_divider — RV32M sequential divide / remainder unit
// ----------------------------------------------------------------------------
// Implements the four RV32M division instructions (DIV, DIVU, REM, REMU) with a
// radix-4 (2 bits per cycle) non-restoring-style long division.  The core feeds
// the unit the *unsigned magnitudes* of the operands together with the sign
// bookkeeping it precomputed (see the RV32M spec's signed-division rules), so
// this block only deals with unsigned arithmetic plus a final negate.
//
// Timing / handshake:
//   * start    : pulse (one cycle) to load a fresh division.  The core only
//                asserts it while !busy, so a start is never dropped.
//   * busy     : high from the cycle after `start` until the quotient/remainder
//                is ready.  A 32-bit divide needs 16 radix-4 steps.
//   * result_valid : high for exactly the cycles the result sits waiting to be
//                consumed by the EX stage.  `consume` (EX completion) clears it.
//   * flush    : trap / debug entry abandons the in-flight op (busy+valid drop).
//   * trap     : once the core has latched a fatal trap it freezes; hold state.
//
// The EX stage stalls (commit_stall) on a divide until `result_valid`, at which
// point it muxes `result` into the writeback and completes, pulsing `consume`.
// ============================================================================
module m32_divider (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        trap,        // core latched a fatal trap: freeze all state
    input  wire        flush,       // trap / debug entry: abandon in-flight op
    input  wire        consume,     // EX consumed the result this cycle
    input  wire        start,       // begin a new division (only pulsed when !busy)
    input  wire        rem_op,      // 1 = remainder result, 0 = quotient result
    input  wire        quot_neg,    // negate the quotient before returning
    input  wire        rem_neg,     // negate the remainder before returning
    input  wire [31:0] lhs_abs,     // |dividend|
    input  wire [31:0] rhs_abs,     // |divisor|
    output wire        busy,
    output wire        result_valid,
    output wire [31:0] result
);
    reg        busy_q;
    reg        result_valid_q;
    reg        rem_op_q;
    reg        quot_neg_q;
    reg        rem_neg_q;
    reg [4:0]  count_q;
    reg [31:0] dividend_shift_q;
    reg [31:0] divisor_q;
    // quotient_q[31:30] and remainder_q[33:32] are shifted out before use; the
    // extra width keeps the radix-4 step arithmetic uniform.
    /* verilator lint_off UNUSEDSIGNAL */
    reg [31:0] quotient_q;
    reg [33:0] remainder_q;
    /* verilator lint_on UNUSEDSIGNAL */
    reg [31:0] result_q;

    // ---- Combinational radix-4 step -----------------------------------------
    // Shift the two most-significant dividend bits into the running remainder,
    // then pick the largest quotient digit d in {0,1,2,3} with d*divisor <= rem.
    reg [33:0] remainder_shift;
    reg [33:0] divisor_1x;
    reg [33:0] divisor_2x;
    reg [33:0] divisor_3x;
    reg [1:0]  digit;
    reg [33:0] remainder_next;
    reg [31:0] quotient_next;
    reg [31:0] raw_result;
    reg [31:0] signed_result;
    always @* begin
        remainder_shift = {remainder_q[31:0], dividend_shift_q[31:30]};
        divisor_1x = {2'b00, divisor_q};
        divisor_2x = {1'b0, divisor_q, 1'b0};
        divisor_3x = {2'b00, divisor_q} + {1'b0, divisor_q, 1'b0};
        digit = 2'b00;
        remainder_next = remainder_shift;
        if (remainder_shift >= divisor_3x) begin
            digit = 2'd3;
            remainder_next = remainder_shift - divisor_3x;
        end else if (remainder_shift >= divisor_2x) begin
            digit = 2'd2;
            remainder_next = remainder_shift - divisor_2x;
        end else if (remainder_shift >= divisor_1x) begin
            digit = 2'd1;
            remainder_next = remainder_shift - divisor_1x;
        end
        quotient_next = {quotient_q[29:0], digit};
        raw_result = rem_op_q ? remainder_next[31:0] : quotient_next;
        if (rem_op_q) begin
            signed_result = rem_neg_q ? (~raw_result + 32'd1) : raw_result;
        end else begin
            signed_result = quot_neg_q ? (~raw_result + 32'd1) : raw_result;
        end
    end
    /* verilator lint_off UNUSEDSIGNAL */
    wire [1:0] unused_remainder_hi = remainder_next[33:32];
    /* verilator lint_on UNUSEDSIGNAL */

    // ---- Sequential control -------------------------------------------------
    always @(posedge clk) begin
        if (!rst_n) begin
            busy_q <= 1'b0;
            result_valid_q <= 1'b0;
            rem_op_q <= 1'b0;
            quot_neg_q <= 1'b0;
            rem_neg_q <= 1'b0;
            count_q <= 5'b0;
            dividend_shift_q <= 32'b0;
            divisor_q <= 32'b0;
            quotient_q <= 32'b0;
            remainder_q <= 34'b0;
            result_q <= 32'b0;
        end else if (trap) begin
            // Core is halted on a fatal trap: hold everything.
        end else if (flush) begin
            busy_q <= 1'b0;
            result_valid_q <= 1'b0;
        end else if (consume) begin
            result_valid_q <= 1'b0;
        end else if (busy_q) begin
            remainder_q <= remainder_next;
            quotient_q <= quotient_next;
            dividend_shift_q <= {dividend_shift_q[29:0], 2'b00};
            if (count_q == 5'd15) begin
                busy_q <= 1'b0;
                result_valid_q <= 1'b1;
                count_q <= 5'b0;
                result_q <= signed_result;
            end else begin
                count_q <= count_q + 5'd1;
            end
        end else if (start) begin
            busy_q <= 1'b1;
            result_valid_q <= 1'b0;
            rem_op_q <= rem_op;
            quot_neg_q <= quot_neg;
            rem_neg_q <= rem_neg;
            count_q <= 5'b0;
            dividend_shift_q <= lhs_abs;
            divisor_q <= rhs_abs;
            quotient_q <= 32'b0;
            remainder_q <= 34'b0;
        end
    end

    assign busy = busy_q;
    assign result_valid = result_valid_q;
    assign result = result_q;
endmodule

`default_nettype wire
