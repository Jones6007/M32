`default_nettype none

module m32_ifetch_prefetch_buffer #(
    parameter PREFETCH_FIFO_LIMIT = 2
) (
    input  wire        clk,
    input  wire        rst_n,

    input  wire        flush,

    input  wire        redirect_valid,
    input  wire [31:0] redirect_addr,

    input  wire        req_valid,
    output wire        req_ready,
    input  wire [31:0] req_addr,

    output wire        instr_valid,
    input  wire        instr_ready,
    output wire [31:0] instr_addr,
    output wire [31:0] instr_rdata,
    output wire        instr_err,

    output wire        mem_req_valid,
    input  wire        mem_req_ready,
    output wire [31:0] mem_req_addr,

    input  wire        mem_resp_valid,
    output wire        mem_resp_ready,
    input  wire [31:0] mem_resp_rdata,
    input  wire        mem_resp_err
);
    reg        demand_valid;
    reg [31:0] demand_addr;
    reg        fill_active;
    reg [31:0] fill_addr;
    reg        pending_valid;
    reg [31:0] pending_addr;
    reg        pending_discard;

    reg [1:0]  fifo_count;
    reg [31:0] fifo_addr0;
    reg [31:0] fifo_addr1;
    reg [31:0] fifo_rdata0;
    reg [31:0] fifo_rdata1;
    reg        fifo_err0;
    reg        fifo_err1;
    reg        replay_valid;
    reg [31:0] replay_addr;
    reg [31:0] replay_rdata;
    reg        replay_err;

    wire request_active = demand_valid || req_valid;
    wire [31:0] request_addr = demand_valid ? demand_addr : req_addr;
    /* verilator lint_off UNUSEDSIGNAL */
    wire [1:0] unused_request_addr_lsb = request_addr[1:0];
    /* verilator lint_on UNUSEDSIGNAL */
    // Instruction fetch is word-granular: two compressed (RVC) instructions
    // share one 32-bit word, so a fetch of PC+2 (the upper halfword) must hit
    // the word already fetched for PC. Match by word address (ignore bits[1:0])
    // and let the core select the correct halfword from imem_rdata; matching the
    // full byte address here would force a redundant re-fetch of the same word
    // on every upper-halfword instruction and stall compressed code.
    wire replay_hit = replay_valid && (replay_addr[31:2] == request_addr[31:2]);
    wire fifo_head_hit = (fifo_count != 2'd0) && (fifo_addr0[31:2] == request_addr[31:2]);
    wire fifo_hit = replay_hit || fifo_head_hit;
    wire pending_hit = pending_valid && !pending_discard && (pending_addr[31:2] == request_addr[31:2]);
    wire inflight_hit = pending_hit;
    wire hit_request = req_valid && !demand_valid && fifo_hit;
    wire inflight_request = req_valid && !demand_valid && !fifo_hit && inflight_hit;
    wire miss_request = req_valid && !demand_valid && !fifo_hit && !inflight_hit;
    wire response_bypass_hit = pending_valid && mem_resp_valid && !pending_discard &&
                               (pending_addr[31:2] == request_addr[31:2]);
    wire response_bypass_fire = !flush && response_bypass_hit && instr_ready;
    wire response_fire = instr_valid && instr_ready;
    wire fifo_pop = response_fire && fifo_head_hit && !replay_hit && !response_bypass_hit;
    wire request_fire = req_valid && req_ready;
    wire miss_fire = miss_request && request_fire;
    wire inflight_fire = inflight_request && request_fire && !response_bypass_fire;
    wire mem_response_fire = pending_valid && mem_resp_valid && mem_resp_ready;
    wire fifo_has_space = (fifo_count != 2'd2);
    wire pending_clears = pending_valid && mem_resp_valid && mem_resp_ready;
    wire can_issue_mem_req = !pending_valid || pending_clears;
    wire live_miss_mem_req = miss_request && can_issue_mem_req;
    wire redirect_fire = !flush && redirect_valid;
    wire live_redirect_mem_req = redirect_fire && can_issue_mem_req;
    wire prefetch_below_limit = (PREFETCH_FIFO_LIMIT >= 2) ? fifo_has_space :
                                (PREFETCH_FIFO_LIMIT == 1) ? (fifo_count == 2'd0) :
                                1'b0;
    wire queued_mem_req = fill_active && can_issue_mem_req && prefetch_below_limit;
    wire [31:0] queued_mem_addr = (pending_clears && !pending_discard) ? (pending_addr + 32'd4) :
                                  fill_addr;

    assign req_ready = !flush && ((hit_request && instr_ready) || inflight_request || miss_request);

    assign instr_valid = !flush && request_active && (fifo_hit || response_bypass_hit);
    assign instr_addr = response_bypass_hit ? pending_addr :
                        (replay_hit ? replay_addr : fifo_addr0);
    assign instr_rdata = response_bypass_hit ? mem_resp_rdata :
                         (replay_hit ? replay_rdata : fifo_rdata0);
    assign instr_err = response_bypass_hit ? mem_resp_err :
                       (replay_hit ? replay_err : fifo_err0);

    assign mem_req_valid = !flush && (live_miss_mem_req || live_redirect_mem_req || queued_mem_req);
    assign mem_req_addr = live_miss_mem_req ? req_addr
                        : live_redirect_mem_req ? redirect_addr
                        : queued_mem_addr;
    assign mem_resp_ready = !flush && pending_valid &&
                            (pending_discard || fifo_has_space || response_bypass_fire);

    always @(posedge clk) begin
        if (!rst_n) begin
            demand_valid <= 1'b0;
            demand_addr <= 32'b0;
            fill_active <= 1'b0;
            fill_addr <= 32'b0;
            pending_valid <= 1'b0;
            pending_addr <= 32'b0;
            pending_discard <= 1'b0;
            fifo_count <= 2'd0;
            fifo_addr0 <= 32'b0;
            fifo_addr1 <= 32'b0;
            fifo_rdata0 <= 32'b0;
            fifo_rdata1 <= 32'b0;
            fifo_err0 <= 1'b0;
            fifo_err1 <= 1'b0;
            replay_valid <= 1'b0;
            replay_addr <= 32'b0;
            replay_rdata <= 32'b0;
            replay_err <= 1'b0;
        end else if (flush) begin
            demand_valid <= 1'b0;
            fill_active <= 1'b0;
            pending_discard <= pending_valid;
            fifo_count <= 2'd0;
            replay_valid <= 1'b0;
        end else begin
            if (response_fire) begin
                demand_valid <= 1'b0;
                replay_valid <= 1'b1;
                replay_addr <= instr_addr;
                replay_rdata <= instr_rdata;
                replay_err <= instr_err;
                if (fifo_pop) begin
                    if (fifo_count == 2'd2) begin
                        fifo_addr0 <= fifo_addr1;
                        fifo_rdata0 <= fifo_rdata1;
                        fifo_err0 <= fifo_err1;
                        fifo_count <= 2'd1;
                    end else begin
                        fifo_count <= 2'd0;
                    end
                end
            end

            if (miss_fire) begin
                demand_valid <= 1'b1;
                demand_addr <= req_addr;
                fill_active <= 1'b1;
                fill_addr <= req_addr;
                pending_discard <= pending_valid;
                fifo_count <= 2'd0;
                replay_valid <= 1'b0;
            end

            if (inflight_fire) begin
                demand_valid <= 1'b1;
                demand_addr <= req_addr;
            end

            if (mem_response_fire) begin
                pending_valid <= 1'b0;
                pending_discard <= 1'b0;
                if (!pending_discard && !response_bypass_fire) begin
                    // A pop (fifo_pop) and this fill can fire in the same cycle.
                    // The response_fire block above already scheduled the pop, but
                    // both write fifo_count/fifo_addr* and the fill is later in this
                    // always block, so a naive fill would override the pop and leave
                    // the just-consumed word stuck at the head with the demanded word
                    // stranded in slot 1 -> a fetch bubble on the next new word.
                    // Net the simultaneous pop+fill explicitly: when popping from a
                    // single-entry FIFO, the filled word becomes the sole head.
                    if (fifo_pop && fifo_count == 2'd1) begin
                        fifo_addr0 <= pending_addr;
                        fifo_rdata0 <= mem_resp_rdata;
                        fifo_err0 <= mem_resp_err;
                        fifo_count <= 2'd1;
                    end else if (fifo_count == 2'd0) begin
                        fifo_addr0 <= pending_addr;
                        fifo_rdata0 <= mem_resp_rdata;
                        fifo_err0 <= mem_resp_err;
                        fifo_count <= 2'd1;
                    end else if (fifo_count == 2'd1) begin
                        fifo_addr1 <= pending_addr;
                        fifo_rdata1 <= mem_resp_rdata;
                        fifo_err1 <= mem_resp_err;
                        fifo_count <= 2'd2;
                    end
                    fill_addr <= pending_addr + 32'd4;
                    fill_active <= 1'b1;
                end
            end

            if (redirect_fire) begin
                fill_active <= 1'b1;
                fill_addr <= redirect_addr;
                fifo_count <= 2'd0;
                if (!live_redirect_mem_req) begin
                    // stale sequential fill still in flight and not clearing: drop its response
                    pending_discard <= pending_valid && !pending_clears;
                end
            end

            if (mem_req_valid && mem_req_ready) begin
                pending_valid <= 1'b1;
                pending_addr <= mem_req_addr;
                pending_discard <= miss_fire && !live_miss_mem_req;
            end
        end
    end
endmodule

`default_nettype wire
