`default_nettype none

// ============================================================================
// m32_fetch — instruction fetch (PC, request/response, RVC realignment)
// ----------------------------------------------------------------------------
// Owns the front end: the fetch PC, the single outstanding-request tracker, and
// the state needed to reassemble a 32-bit instruction that straddles a 4-byte
// fetch word when the C extension is enabled.  It drives the instruction-memory
// port and presents a decoded *fetch packet* (pc, word, compressed half, size,
// error, and effective PC step) to the ID stage in the parent, which latches it
// into the ID/EX registers when it accepts.
//
// PC redirection has a fixed priority (matching the pipeline's flush order):
//   reset  >  trap-freeze  >  debug/trap flush  >  EX redirect/trap  >  the
//   predicted or sequential next PC on a normal fetch response.
//
// RVC boundary crossing: if a fetch response lands with a 32-bit instruction
// starting in the upper half-word (resp_pc[1] set, low bits == 2'b11), the low
// half is stashed and the PC advances by 2; the next response supplies the high
// half and the full instruction is presented then.  Branch prediction is done
// in the parent (needs the BTB) and fed back in as pred_taken/pred_target.
// ============================================================================
module m32_fetch #(
    parameter [31:0] RESET_VECTOR = 32'h8000_0000,
    parameter        ENABLE_RVC   = 1'b0
) (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        trap,

    // Instruction-memory port.
    output wire [31:0] imem_addr,
    output wire        imem_valid,
    input  wire        imem_ready,
    input  wire [31:0] imem_rdata,
    input  wire        imem_resp_valid,
    output wire        imem_resp_ready,
    input  wire        imem_resp_err,
    output wire        imem_redirect_valid,
    output wire [31:0] imem_redirect_addr,

    // Pipeline backpressure / redirect.
    input  wire        can_accept,           // ID stage can take a new instruction
    input  wire        ex_redirect_or_trap,
    input  wire [31:0] ex_target,
    input  wire        flush_valid,          // debug/trap entry
    input  wire [31:0] flush_pc,

    // Branch prediction (looked up in the parent from instr_pc).
    input  wire        pred_taken,
    input  wire [31:0] pred_target,

    // Fetch packet to the ID stage.
    output wire        response_fire,
    output wire        instr_valid,          // complete instruction available now
    output wire        rvc_cross_start,      // this response is the low half only
    output wire [31:0] instr_pc,
    output wire [31:0] instr_word,
    output wire [15:0] instr_half,
    output wire        instr_compressed,
    output wire        instr_err,
    output wire [31:0] instr_step,

    // IF state exposed for dpc capture and testbench probes.
    output wire [31:0] if_pc_o,
    output wire        ifetch_pending_o,
    output wire [31:0] ifetch_pending_pc_o
);
    reg [31:0] if_pc_q;
    reg        ifetch_pending_q;
    reg [31:0] ifetch_pending_pc_q;
    reg        if_rvc_cross_pending_q;
    reg [31:0] if_rvc_cross_pc_q;
    reg [15:0] if_rvc_cross_low_half_q;
    reg        if_rvc_cross_err_q;

    // The PC whose fetch response is landing this cycle (the outstanding request
    // if one is pending, otherwise the current PC).
    wire [31:0] resp_pc = ifetch_pending_q ? ifetch_pending_pc_q : if_pc_q;
    wire [15:0] first_half = resp_pc[1] ? imem_rdata[31:16] : imem_rdata[15:0];

    assign imem_addr = if_pc_q;
    assign imem_valid = rst_n && !trap && !ifetch_pending_q &&
                        can_accept && !ex_redirect_or_trap;
    assign imem_resp_ready = rst_n && !trap && can_accept && !ex_redirect_or_trap;
    wire request_fire = imem_valid && imem_ready;
    assign response_fire = imem_resp_valid && imem_resp_ready;

    assign rvc_cross_start = ENABLE_RVC && response_fire && !imem_resp_err &&
                             !if_rvc_cross_pending_q && resp_pc[1] &&
                             (first_half[1:0] == 2'b11);
    assign instr_compressed = ENABLE_RVC && !if_rvc_cross_pending_q &&
                              (first_half[1:0] != 2'b11);
    assign instr_word = if_rvc_cross_pending_q ?
                        {imem_rdata[15:0], if_rvc_cross_low_half_q} :
                        (instr_compressed ? {16'b0, first_half} : imem_rdata);
    assign instr_half = if_rvc_cross_pending_q ? if_rvc_cross_low_half_q : first_half;
    assign instr_err = if_rvc_cross_pending_q ? (if_rvc_cross_err_q || imem_resp_err) :
                                                imem_resp_err;
    wire [31:0] pc_step = instr_compressed ? 32'd2 : 32'd4;
    // For a boundary-crossing 32-bit instruction the real PC is the low-half PC.
    assign instr_pc = if_rvc_cross_pending_q ? if_rvc_cross_pc_q : resp_pc;
    assign instr_step = if_rvc_cross_pending_q ? 32'd4 : pc_step;
    assign instr_valid = response_fire && !rvc_cross_start;

    assign imem_redirect_valid = response_fire && pred_taken;
    assign imem_redirect_addr = pred_target;

    assign if_pc_o = if_pc_q;
    assign ifetch_pending_o = ifetch_pending_q;
    assign ifetch_pending_pc_o = ifetch_pending_pc_q;

    always @(posedge clk) begin
        if (!rst_n) begin
            if_pc_q <= RESET_VECTOR;
            ifetch_pending_q <= 1'b0;
            ifetch_pending_pc_q <= 32'b0;
            if_rvc_cross_pending_q <= 1'b0;
            if_rvc_cross_pc_q <= 32'b0;
            if_rvc_cross_low_half_q <= 16'b0;
            if_rvc_cross_err_q <= 1'b0;
        end else if (trap) begin
            // Core halted on a fatal trap: hold the front end.
        end else if (flush_valid) begin
            if_pc_q <= flush_pc;
            ifetch_pending_q <= 1'b0;
            if_rvc_cross_pending_q <= 1'b0;
        end else if (ex_redirect_or_trap) begin
            if_pc_q <= ex_target;
            ifetch_pending_q <= 1'b0;
            if_rvc_cross_pending_q <= 1'b0;
        end else begin
            if (request_fire && !response_fire) begin
                ifetch_pending_q <= 1'b1;
                ifetch_pending_pc_q <= if_pc_q;
            end
            if (response_fire) begin
                ifetch_pending_q <= 1'b0;
                if (rvc_cross_start) begin
                    if_rvc_cross_pending_q <= 1'b1;
                    if_rvc_cross_pc_q <= resp_pc;
                    if_rvc_cross_low_half_q <= imem_rdata[31:16];
                    if_rvc_cross_err_q <= imem_resp_err;
                    if_pc_q <= resp_pc + 32'd2;
                end else begin
                    if_rvc_cross_pending_q <= 1'b0;
                    if_pc_q <= pred_taken ? pred_target : (instr_pc + instr_step);
                end
            end
        end
    end
endmodule

`default_nettype wire
