`default_nettype none

module m32_ifetch_axi_adapter (
    input  wire        clk,
    input  wire        rst_n,

    input  wire        req_valid,
    output wire        req_ready,
    input  wire [31:0] req_addr,

    output wire        resp_valid,
    input  wire        resp_ready,
    output wire [31:0] resp_rdata,
    output wire        resp_err,

    output wire [31:0] m_axi_araddr,
    output wire        m_axi_arvalid,
    input  wire        m_axi_arready,
    input  wire [31:0] m_axi_rdata,
    input  wire [1:0]  m_axi_rresp,
    input  wire        m_axi_rvalid,
    output wire        m_axi_rready
);
    localparam [1:0] ST_IDLE = 2'd0;
    localparam [1:0] ST_READ_SEND = 2'd1;
    localparam [1:0] ST_READ_RESP = 2'd2;

    reg [1:0]  state;
    reg [31:0] hold_addr;

    wire read_resp_valid = (state == ST_READ_RESP) && m_axi_rvalid;
    wire response_done = resp_valid && resp_ready;
    wire can_start = (state == ST_IDLE) || response_done;
    wire start = req_valid && req_ready;
    wire held_read = (state == ST_READ_SEND);

    assign req_ready = can_start;

    assign resp_valid = read_resp_valid;
    assign resp_rdata = read_resp_valid ? m_axi_rdata : 32'b0;
    assign resp_err = read_resp_valid ? (m_axi_rresp != 2'b00) : 1'b0;

    assign m_axi_araddr = hold_addr;
    assign m_axi_arvalid = held_read;
    assign m_axi_rready = (state == ST_READ_RESP) && resp_ready;

    always @(posedge clk) begin
        if (!rst_n) begin
            state <= ST_IDLE;
            hold_addr <= 32'b0;
        end else begin
            case (state)
                ST_IDLE: begin
                    if (start) begin
                        state <= ST_READ_SEND;
                        hold_addr <= req_addr;
                    end
                end

                ST_READ_SEND: begin
                    if (m_axi_arready) begin
                        state <= ST_READ_RESP;
                    end
                end

                default: begin
                    if (response_done) begin
                        if (start) begin
                            state <= ST_READ_SEND;
                            hold_addr <= req_addr;
                        end else begin
                            state <= ST_IDLE;
                        end
                    end
                end
            endcase
        end
    end
endmodule

`default_nettype wire
