`default_nettype none

module m32_axi_arbiter_2x1 (
    input  wire        clk,
    input  wire        rst_n,

    input  wire [31:0] s0_axi_awaddr,
    input  wire        s0_axi_awvalid,
    output wire        s0_axi_awready,
    input  wire [31:0] s0_axi_wdata,
    input  wire [3:0]  s0_axi_wstrb,
    input  wire        s0_axi_wvalid,
    output wire        s0_axi_wready,
    output wire [1:0]  s0_axi_bresp,
    output wire        s0_axi_bvalid,
    input  wire        s0_axi_bready,
    input  wire [31:0] s0_axi_araddr,
    input  wire        s0_axi_arvalid,
    output wire        s0_axi_arready,
    output wire [31:0] s0_axi_rdata,
    output wire [1:0]  s0_axi_rresp,
    output wire        s0_axi_rvalid,
    input  wire        s0_axi_rready,

    input  wire [31:0] s1_axi_awaddr,
    input  wire        s1_axi_awvalid,
    output wire        s1_axi_awready,
    input  wire [31:0] s1_axi_wdata,
    input  wire [3:0]  s1_axi_wstrb,
    input  wire        s1_axi_wvalid,
    output wire        s1_axi_wready,
    output wire [1:0]  s1_axi_bresp,
    output wire        s1_axi_bvalid,
    input  wire        s1_axi_bready,
    input  wire [31:0] s1_axi_araddr,
    input  wire        s1_axi_arvalid,
    output wire        s1_axi_arready,
    output wire [31:0] s1_axi_rdata,
    output wire [1:0]  s1_axi_rresp,
    output wire        s1_axi_rvalid,
    input  wire        s1_axi_rready,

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
    reg wr_busy;
    reg wr_sel;
    reg wr_last_grant;
    reg wr_aw_sent;
    reg wr_w_sent;
    reg [31:0] wr_addr_q;
    reg [31:0] wr_data_q;
    reg [3:0]  wr_strb_q;

    reg rd_busy;
    reg rd_sel;
    reg rd_last_grant;
    reg [31:0] rd_addr_q;

    wire s0_wr_req = s0_axi_awvalid && s0_axi_wvalid;
    wire s1_wr_req = s1_axi_awvalid && s1_axi_wvalid;
    wire choose_wr_s0 = s0_wr_req && (!s1_wr_req || wr_last_grant);
    wire choose_wr_s1 = s1_wr_req && (!s0_wr_req || !wr_last_grant);
    wire wr_start = !wr_busy && (choose_wr_s0 || choose_wr_s1);
    wire wr_start_sel = choose_wr_s1;
    wire wr_resp_done = wr_busy && m_axi_bvalid && m_axi_bready;

    wire s0_rd_req = s0_axi_arvalid;
    wire s1_rd_req = s1_axi_arvalid;
    wire choose_rd_s0 = s0_rd_req && (!s1_rd_req || rd_last_grant);
    wire choose_rd_s1 = s1_rd_req && (!s0_rd_req || !rd_last_grant);
    wire rd_start = !rd_busy && (choose_rd_s0 || choose_rd_s1) && m_axi_arready;
    wire rd_start_sel = choose_rd_s1;
    wire rd_resp_done = rd_busy && m_axi_rvalid && m_axi_rready;

    assign s0_axi_awready = !wr_busy && choose_wr_s0;
    assign s0_axi_wready = !wr_busy && choose_wr_s0;
    assign s1_axi_awready = !wr_busy && choose_wr_s1;
    assign s1_axi_wready = !wr_busy && choose_wr_s1;

    assign m_axi_awaddr = wr_busy ? wr_addr_q : (wr_start_sel ? s1_axi_awaddr : s0_axi_awaddr);
    assign m_axi_awvalid = wr_busy && !wr_aw_sent;
    assign m_axi_wdata = wr_busy ? wr_data_q : (wr_start_sel ? s1_axi_wdata : s0_axi_wdata);
    assign m_axi_wstrb = wr_busy ? wr_strb_q : (wr_start_sel ? s1_axi_wstrb : s0_axi_wstrb);
    assign m_axi_wvalid = wr_busy && !wr_w_sent;
    assign m_axi_bready = wr_busy && (wr_sel ? s1_axi_bready : s0_axi_bready);

    assign s0_axi_bvalid = wr_busy && !wr_sel && m_axi_bvalid;
    assign s0_axi_bresp = m_axi_bresp;
    assign s1_axi_bvalid = wr_busy && wr_sel && m_axi_bvalid;
    assign s1_axi_bresp = m_axi_bresp;

    assign s0_axi_arready = !rd_busy && choose_rd_s0 && m_axi_arready;
    assign s1_axi_arready = !rd_busy && choose_rd_s1 && m_axi_arready;
    assign m_axi_araddr = rd_busy ? rd_addr_q : (rd_start_sel ? s1_axi_araddr : s0_axi_araddr);
    assign m_axi_arvalid = !rd_busy && (choose_rd_s0 || choose_rd_s1);
    assign m_axi_rready = rd_busy && (rd_sel ? s1_axi_rready : s0_axi_rready);

    assign s0_axi_rvalid = rd_busy && !rd_sel && m_axi_rvalid;
    assign s0_axi_rdata = m_axi_rdata;
    assign s0_axi_rresp = m_axi_rresp;
    assign s1_axi_rvalid = rd_busy && rd_sel && m_axi_rvalid;
    assign s1_axi_rdata = m_axi_rdata;
    assign s1_axi_rresp = m_axi_rresp;

    always @(posedge clk) begin
        if (!rst_n) begin
            wr_busy <= 1'b0;
            wr_sel <= 1'b0;
            wr_last_grant <= 1'b1;
            wr_aw_sent <= 1'b0;
            wr_w_sent <= 1'b0;
            wr_addr_q <= 32'b0;
            wr_data_q <= 32'b0;
            wr_strb_q <= 4'b0000;
            rd_busy <= 1'b0;
            rd_sel <= 1'b0;
            rd_last_grant <= 1'b1;
            rd_addr_q <= 32'b0;
        end else begin
            if (wr_resp_done) begin
                wr_busy <= 1'b0;
            end
            if (wr_busy && !wr_aw_sent && m_axi_awready) begin
                wr_aw_sent <= 1'b1;
            end
            if (wr_busy && !wr_w_sent && m_axi_wready) begin
                wr_w_sent <= 1'b1;
            end
            if (wr_start) begin
                wr_busy <= 1'b1;
                wr_sel <= wr_start_sel;
                wr_last_grant <= wr_start_sel;
                wr_aw_sent <= 1'b0;
                wr_w_sent <= 1'b0;
                wr_addr_q <= wr_start_sel ? s1_axi_awaddr : s0_axi_awaddr;
                wr_data_q <= wr_start_sel ? s1_axi_wdata : s0_axi_wdata;
                wr_strb_q <= wr_start_sel ? s1_axi_wstrb : s0_axi_wstrb;
            end

            if (rd_resp_done) begin
                rd_busy <= 1'b0;
            end
            if (rd_start) begin
                rd_busy <= 1'b1;
                rd_sel <= rd_start_sel;
                rd_last_grant <= rd_start_sel;
                rd_addr_q <= rd_start_sel ? s1_axi_araddr : s0_axi_araddr;
            end
        end
    end
endmodule

`default_nettype wire
