`default_nettype none

module m32_lsu_axi_adapter (
    input  wire        clk,
    input  wire        rst_n,

    input  wire        req_valid,
    output wire        req_ready,
    input  wire        req_we,
    input  wire [31:0] req_addr,
    input  wire [31:0] req_wdata,
    input  wire [3:0]  req_wstrb,

    output wire        resp_valid,
    input  wire        resp_ready,
    output wire [31:0] resp_rdata,
    output wire        resp_err,

    output wire [31:0] m_axi_awaddr,
    output wire        m_axi_awvalid,
    input  wire        m_axi_awready,
    output wire [31:0] m_axi_wdata,
    output wire [3:0]  m_axi_wstrb,
    output wire        m_axi_wvalid,
    input  wire        m_axi_wready,
    input  wire [1:0]  m_axi_bresp,
    input  wire        m_axi_bvalid,
    output wire        m_axi_bready,
    output wire [31:0] m_axi_araddr,
    output wire        m_axi_arvalid,
    input  wire        m_axi_arready,
    input  wire [31:0] m_axi_rdata,
    input  wire [1:0]  m_axi_rresp,
    input  wire        m_axi_rvalid,
    output wire        m_axi_rready
);
    localparam [2:0] ST_IDLE = 3'd0;
    localparam [2:0] ST_WRITE_SEND = 3'd1;
    localparam [2:0] ST_WRITE_RESP = 3'd2;
    localparam [2:0] ST_READ_SEND = 3'd3;
    localparam [2:0] ST_READ_RESP = 3'd4;

    reg [2:0] state;
    reg [31:0] hold_addr;
    reg [31:0] hold_wdata;
    reg [3:0]  hold_wstrb;
    reg        aw_sent;
    reg        w_sent;

    wire write_resp_valid = (state == ST_WRITE_RESP) && m_axi_bvalid;
    wire read_resp_valid = (state == ST_READ_RESP) && m_axi_rvalid;
    wire response_done = resp_valid && resp_ready;
    wire can_start = (state == ST_IDLE);
    wire start = req_valid && req_ready;
    wire start_write = start && req_we;
    wire start_read = start && !req_we;

    wire held_write = (state == ST_WRITE_SEND);
    wire held_read = (state == ST_READ_SEND);
    wire write_aw_fire = m_axi_awvalid && m_axi_awready;
    wire write_w_fire = m_axi_wvalid && m_axi_wready;
    wire held_aw_done = aw_sent || write_aw_fire;
    wire held_w_done = w_sent || write_w_fire;

    assign req_ready = can_start;

    assign resp_valid = write_resp_valid || read_resp_valid;
    assign resp_rdata = read_resp_valid ? m_axi_rdata : 32'b0;
    assign resp_err = write_resp_valid ? (m_axi_bresp != 2'b00)
                    : read_resp_valid  ? (m_axi_rresp != 2'b00)
                    : 1'b0;

    assign m_axi_awaddr = hold_addr;
    assign m_axi_awvalid = held_write && !aw_sent;
    assign m_axi_wdata = hold_wdata;
    assign m_axi_wstrb = hold_wstrb;
    assign m_axi_wvalid = held_write && !w_sent;
    assign m_axi_bready = (state == ST_WRITE_RESP) && resp_ready;

    assign m_axi_araddr = hold_addr;
    assign m_axi_arvalid = held_read;
    assign m_axi_rready = (state == ST_READ_RESP) && resp_ready;

    always @(posedge clk) begin
        if (!rst_n) begin
            state <= ST_IDLE;
            hold_addr <= 32'b0;
            hold_wdata <= 32'b0;
            hold_wstrb <= 4'b0000;
            aw_sent <= 1'b0;
            w_sent <= 1'b0;
        end else begin
            case (state)
                ST_IDLE: begin
                    if (start_write) begin
                        state <= ST_WRITE_SEND;
                        hold_addr <= req_addr;
                        hold_wdata <= req_wdata;
                        hold_wstrb <= req_wstrb;
                        aw_sent <= 1'b0;
                        w_sent <= 1'b0;
                    end else if (start_read) begin
                        state <= ST_READ_SEND;
                        hold_addr <= req_addr;
                    end
                end

                ST_WRITE_SEND: begin
                    aw_sent <= held_aw_done;
                    w_sent <= held_w_done;
                    if (held_aw_done && held_w_done) begin
                        state <= ST_WRITE_RESP;
                        aw_sent <= 1'b0;
                        w_sent <= 1'b0;
                    end
                end

                ST_WRITE_RESP: begin
                    if (response_done) begin
                        state <= ST_IDLE;
                    end
                end

                ST_READ_SEND: begin
                    if (m_axi_arready) begin
                        state <= ST_READ_RESP;
                    end
                end

                default: begin
                    if (response_done) begin
                        state <= ST_IDLE;
                    end
                end
            endcase
        end
    end
endmodule

`default_nettype wire
