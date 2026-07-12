`default_nettype none

module m32_ifetch_buffer (
    input  wire        clk,
    input  wire        rst_n,

    input  wire        flush,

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
    reg        pending_valid;
    reg [31:0] pending_addr;
    reg        hold_valid;
    reg [31:0] hold_addr;
    reg [31:0] hold_rdata;
    reg        hold_err;

    wire response_fire = pending_valid && mem_resp_valid && mem_resp_ready;
    wire held_response_fire = hold_valid && instr_ready;
    wire output_busy_next = (hold_valid && !held_response_fire) ||
                            (response_fire && !instr_ready);
    wire can_replace_pending = !pending_valid || response_fire;
    wire request_fire = req_valid && req_ready;

    assign req_ready = !flush && can_replace_pending && !output_busy_next && mem_req_ready;

    assign mem_req_valid = req_valid && req_ready;
    assign mem_req_addr = req_addr;
    assign mem_resp_ready = !flush && pending_valid && (!hold_valid || instr_ready);

    assign instr_valid = hold_valid || response_fire;
    assign instr_addr = hold_valid ? hold_addr : pending_addr;
    assign instr_rdata = hold_valid ? hold_rdata : mem_resp_rdata;
    assign instr_err = hold_valid ? hold_err : mem_resp_err;

    always @(posedge clk) begin
        if (!rst_n) begin
            pending_valid <= 1'b0;
            pending_addr <= 32'b0;
            hold_valid <= 1'b0;
            hold_addr <= 32'b0;
            hold_rdata <= 32'b0;
            hold_err <= 1'b0;
        end else if (flush) begin
            pending_valid <= 1'b0;
            hold_valid <= 1'b0;
        end else begin
            if (held_response_fire) begin
                hold_valid <= 1'b0;
            end

            if (response_fire) begin
                pending_valid <= 1'b0;
                if (!instr_ready) begin
                    hold_valid <= 1'b1;
                    hold_addr <= pending_addr;
                    hold_rdata <= mem_resp_rdata;
                    hold_err <= mem_resp_err;
                end
            end

            if (request_fire) begin
                pending_valid <= 1'b1;
                pending_addr <= req_addr;
            end
        end
    end
endmodule

`default_nettype wire
