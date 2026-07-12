`default_nettype none

module m32_axi_read_arbiter_2x1 (
    input  wire        clk,
    input  wire        rst_n,

    input  wire [31:0] s0_axi_araddr,
    input  wire        s0_axi_arvalid,
    output wire        s0_axi_arready,
    output wire [31:0] s0_axi_rdata,
    output wire [1:0]  s0_axi_rresp,
    output wire        s0_axi_rvalid,
    input  wire        s0_axi_rready,

    input  wire [31:0] s1_axi_araddr,
    input  wire        s1_axi_arvalid,
    output wire        s1_axi_arready,
    output wire [31:0] s1_axi_rdata,
    output wire [1:0]  s1_axi_rresp,
    output wire        s1_axi_rvalid,
    input  wire        s1_axi_rready,

    output wire [31:0] m_axi_araddr,
    output wire        m_axi_arvalid,
    input  wire        m_axi_arready,
    input  wire [31:0] m_axi_rdata,
    input  wire [1:0]  m_axi_rresp,
    input  wire        m_axi_rvalid,
    output wire        m_axi_rready
);
    reg outstanding;
    reg grant_sel;
    reg last_grant;

    reg        s0_skid_valid;
    reg [31:0] s0_skid_rdata;
    reg [1:0]  s0_skid_rresp;
    reg        s1_skid_valid;
    reg [31:0] s1_skid_rdata;
    reg [1:0]  s1_skid_rresp;

    wire current_rready = grant_sel ? (s1_axi_rready || !s1_skid_valid)
                                    : (s0_axi_rready || !s0_skid_valid);
    wire response_done = outstanding && m_axi_rvalid && current_rready;
    wire can_accept = !outstanding || response_done;
    wire s0_can_request = s0_axi_arvalid && !s0_skid_valid;
    wire s1_can_request = s1_axi_arvalid && !s1_skid_valid;
    wire choose_s0 = s0_can_request && (!s1_can_request || last_grant);
    wire choose_s1 = s1_can_request && (!s0_can_request || !last_grant);
    wire selected_s1 = choose_s1;
    wire selected_valid = choose_s0 || choose_s1;
    wire ar_accept = can_accept && selected_valid && m_axi_arready;
    wire s0_live_rvalid = outstanding && !grant_sel && m_axi_rvalid;
    wire s1_live_rvalid = outstanding && grant_sel && m_axi_rvalid;

    assign s0_axi_arready = can_accept && choose_s0 && m_axi_arready;
    assign s1_axi_arready = can_accept && choose_s1 && m_axi_arready;

    assign s0_axi_rdata = s0_skid_valid ? s0_skid_rdata : m_axi_rdata;
    assign s0_axi_rresp = s0_skid_valid ? s0_skid_rresp : m_axi_rresp;
    assign s0_axi_rvalid = s0_skid_valid || s0_live_rvalid;
    assign s1_axi_rdata = s1_skid_valid ? s1_skid_rdata : m_axi_rdata;
    assign s1_axi_rresp = s1_skid_valid ? s1_skid_rresp : m_axi_rresp;
    assign s1_axi_rvalid = s1_skid_valid || s1_live_rvalid;

    assign m_axi_araddr = selected_s1 ? s1_axi_araddr : s0_axi_araddr;
    assign m_axi_arvalid = can_accept && selected_valid;
    assign m_axi_rready = outstanding && current_rready;

    always @(posedge clk) begin
        if (!rst_n) begin
            outstanding <= 1'b0;
            grant_sel <= 1'b0;
            last_grant <= 1'b1;
            s0_skid_valid <= 1'b0;
            s0_skid_rdata <= 32'b0;
            s0_skid_rresp <= 2'b00;
            s1_skid_valid <= 1'b0;
            s1_skid_rdata <= 32'b0;
            s1_skid_rresp <= 2'b00;
        end else begin
            if (s0_skid_valid && s0_axi_rready) begin
                s0_skid_valid <= 1'b0;
            end
            if (s1_skid_valid && s1_axi_rready) begin
                s1_skid_valid <= 1'b0;
            end

            if (response_done && !grant_sel && !s0_axi_rready) begin
                s0_skid_valid <= 1'b1;
                s0_skid_rdata <= m_axi_rdata;
                s0_skid_rresp <= m_axi_rresp;
            end
            if (response_done && grant_sel && !s1_axi_rready) begin
                s1_skid_valid <= 1'b1;
                s1_skid_rdata <= m_axi_rdata;
                s1_skid_rresp <= m_axi_rresp;
            end

            if (response_done && !ar_accept) begin
                outstanding <= 1'b0;
            end

            if (ar_accept) begin
                outstanding <= 1'b1;
                grant_sel <= selected_s1;
                last_grant <= selected_s1;
            end
        end
    end
endmodule

`default_nettype wire
