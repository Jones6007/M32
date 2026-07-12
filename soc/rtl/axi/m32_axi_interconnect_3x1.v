`default_nettype none

module m32_axi_interconnect_3x1 #(
    parameter [31:0] SLAVE0_BASE = 32'h0000_0000,
    parameter [31:0] SLAVE0_MASK = 32'hffff_e000,
    parameter [31:0] SLAVE1_BASE = 32'h0001_0000,
    parameter [31:0] SLAVE1_MASK = 32'hffff_0000,
    parameter [31:0] SLAVE2_BASE = 32'h1000_0000,
    parameter [31:0] SLAVE2_MASK = 32'hffff_f000
) (
    input  wire        clk,
    input  wire        rst_n,

    input  wire [31:0] s_axi_awaddr,
    input  wire        s_axi_awvalid,
    output wire        s_axi_awready,
    input  wire [31:0] s_axi_wdata,
    input  wire [3:0]  s_axi_wstrb,
    input  wire        s_axi_wvalid,
    output wire        s_axi_wready,
    output wire [1:0]  s_axi_bresp,
    output wire        s_axi_bvalid,
    input  wire        s_axi_bready,
    input  wire [31:0] s_axi_araddr,
    input  wire        s_axi_arvalid,
    output wire        s_axi_arready,
    output wire [31:0] s_axi_rdata,
    output wire [1:0]  s_axi_rresp,
    output wire        s_axi_rvalid,
    input  wire        s_axi_rready,

    output wire [31:0] m0_axi_awaddr,
    output wire        m0_axi_awvalid,
    input  wire        m0_axi_awready,
    output wire [31:0] m0_axi_wdata,
    output wire [3:0]  m0_axi_wstrb,
    output wire        m0_axi_wvalid,
    input  wire        m0_axi_wready,
    input  wire [1:0]  m0_axi_bresp,
    input  wire        m0_axi_bvalid,
    output wire        m0_axi_bready,
    output wire [31:0] m0_axi_araddr,
    output wire        m0_axi_arvalid,
    input  wire        m0_axi_arready,
    input  wire [31:0] m0_axi_rdata,
    input  wire [1:0]  m0_axi_rresp,
    input  wire        m0_axi_rvalid,
    output wire        m0_axi_rready,

    output wire [31:0] m1_axi_awaddr,
    output wire        m1_axi_awvalid,
    input  wire        m1_axi_awready,
    output wire [31:0] m1_axi_wdata,
    output wire [3:0]  m1_axi_wstrb,
    output wire        m1_axi_wvalid,
    input  wire        m1_axi_wready,
    input  wire [1:0]  m1_axi_bresp,
    input  wire        m1_axi_bvalid,
    output wire        m1_axi_bready,
    output wire [31:0] m1_axi_araddr,
    output wire        m1_axi_arvalid,
    input  wire        m1_axi_arready,
    input  wire [31:0] m1_axi_rdata,
    input  wire [1:0]  m1_axi_rresp,
    input  wire        m1_axi_rvalid,
    output wire        m1_axi_rready,

    output wire [31:0] m2_axi_awaddr,
    output wire        m2_axi_awvalid,
    input  wire        m2_axi_awready,
    output wire [31:0] m2_axi_wdata,
    output wire [3:0]  m2_axi_wstrb,
    output wire        m2_axi_wvalid,
    input  wire        m2_axi_wready,
    input  wire [1:0]  m2_axi_bresp,
    input  wire        m2_axi_bvalid,
    output wire        m2_axi_bready,
    output wire [31:0] m2_axi_araddr,
    output wire        m2_axi_arvalid,
    input  wire        m2_axi_arready,
    input  wire [31:0] m2_axi_rdata,
    input  wire [1:0]  m2_axi_rresp,
    input  wire        m2_axi_rvalid,
    output wire        m2_axi_rready
);
    localparam [1:0] AXI_RESP_DECERR = 2'b11;
    localparam [1:0] WR_IDLE = 2'd0;
    localparam [1:0] WR_SEND = 2'd1;
    localparam [1:0] WR_RESP = 2'd2;
    localparam [1:0] WR_ERR = 2'd3;
    localparam [1:0] RD_IDLE = 2'd0;
    localparam [1:0] RD_RESP = 2'd1;
    localparam [1:0] RD_ERR = 2'd2;
    localparam [1:0] SEL0 = 2'd0;
    localparam [1:0] SEL1 = 2'd1;
    localparam [1:0] SEL2 = 2'd2;

    reg [1:0] wr_state;
    reg [1:0] rd_state;
    reg       aw_hold_valid;
    reg [31:0] aw_hold_addr;
    reg       w_hold_valid;
    reg [31:0] w_hold_data;
    reg [3:0]  w_hold_strb;
    reg [1:0] wr_sel;
    reg       wr_aw_sent;
    reg       wr_w_sent;
    reg [1:0] rd_sel;

    wire aw_accept = s_axi_awvalid && s_axi_awready;
    wire w_accept = s_axi_wvalid && s_axi_wready;
    wire have_aw = aw_hold_valid || aw_accept;
    wire have_w = w_hold_valid || w_accept;
    wire [31:0] write_addr = aw_hold_valid ? aw_hold_addr : s_axi_awaddr;
    wire [31:0] write_data = w_hold_valid ? w_hold_data : s_axi_wdata;
    wire [3:0] write_strb = w_hold_valid ? w_hold_strb : s_axi_wstrb;
    wire write_match_slave0 = ((write_addr & SLAVE0_MASK) == SLAVE0_BASE);
    wire write_match_slave1 = ((write_addr & SLAVE1_MASK) == SLAVE1_BASE);
    wire write_match_slave2 = ((write_addr & SLAVE2_MASK) == SLAVE2_BASE);
    wire write_to_slave0 = write_match_slave0;
    wire write_to_slave1 = !write_match_slave0 && write_match_slave1;
    wire write_to_slave2 = !write_match_slave0 && !write_match_slave1 && write_match_slave2;
    wire write_mapped = write_to_slave0 || write_to_slave1 || write_to_slave2;
    wire [1:0] write_sel = write_to_slave0 ? SEL0 : write_to_slave1 ? SEL1 : SEL2;
    wire write_done = s_axi_bvalid && s_axi_bready;
    wire write_can_accept = (wr_state == WR_IDLE) || write_done;
    wire write_start = write_can_accept && have_aw && have_w;

    wire read_match_slave0 = ((s_axi_araddr & SLAVE0_MASK) == SLAVE0_BASE);
    wire read_match_slave1 = ((s_axi_araddr & SLAVE1_MASK) == SLAVE1_BASE);
    wire read_match_slave2 = ((s_axi_araddr & SLAVE2_MASK) == SLAVE2_BASE);
    wire read_to_slave0 = read_match_slave0;
    wire read_to_slave1 = !read_match_slave0 && read_match_slave1;
    wire read_to_slave2 = !read_match_slave0 && !read_match_slave1 && read_match_slave2;
    wire read_mapped = read_to_slave0 || read_to_slave1 || read_to_slave2;
    wire [1:0] read_sel = read_to_slave0 ? SEL0 : read_to_slave1 ? SEL1 : SEL2;
    wire read_target_arready = read_to_slave0 ? m0_axi_arready
                              : read_to_slave1 ? m1_axi_arready
                              : m2_axi_arready;
    wire read_done = s_axi_rvalid && s_axi_rready;
    wire read_can_accept = (rd_state == RD_IDLE) || read_done;
    wire ar_accept = s_axi_arvalid && s_axi_arready;

    wire m0_wr_target = (wr_state == WR_SEND) && (wr_sel == SEL0);
    wire m1_wr_target = (wr_state == WR_SEND) && (wr_sel == SEL1);
    wire m2_wr_target = (wr_state == WR_SEND) && (wr_sel == SEL2);

    wire wr_target_awready = (wr_sel == SEL0) ? m0_axi_awready
                            : (wr_sel == SEL1) ? m1_axi_awready
                            : m2_axi_awready;
    wire wr_target_wready = (wr_sel == SEL0) ? m0_axi_wready
                           : (wr_sel == SEL1) ? m1_axi_wready
                           : m2_axi_wready;
    wire wr_target_bvalid = (wr_sel == SEL0) ? m0_axi_bvalid
                           : (wr_sel == SEL1) ? m1_axi_bvalid
                           : m2_axi_bvalid;
    wire [1:0] wr_target_bresp = (wr_sel == SEL0) ? m0_axi_bresp
                                : (wr_sel == SEL1) ? m1_axi_bresp
                                : m2_axi_bresp;
    wire rd_target_rvalid = (rd_sel == SEL0) ? m0_axi_rvalid
                           : (rd_sel == SEL1) ? m1_axi_rvalid
                           : m2_axi_rvalid;
    wire [1:0] rd_target_rresp = (rd_sel == SEL0) ? m0_axi_rresp
                                : (rd_sel == SEL1) ? m1_axi_rresp
                                : m2_axi_rresp;
    wire [31:0] rd_target_rdata = (rd_sel == SEL0) ? m0_axi_rdata
                                  : (rd_sel == SEL1) ? m1_axi_rdata
                                  : m2_axi_rdata;

    assign s_axi_awready = write_can_accept && !aw_hold_valid;
    assign s_axi_wready = write_can_accept && !w_hold_valid;
    assign s_axi_bvalid = (wr_state == WR_ERR) || ((wr_state == WR_RESP) && wr_target_bvalid);
    assign s_axi_bresp = (wr_state == WR_ERR) ? AXI_RESP_DECERR : wr_target_bresp;
    assign s_axi_arready = read_can_accept && (!read_mapped || read_target_arready);
    assign s_axi_rvalid = (rd_state == RD_ERR) || ((rd_state == RD_RESP) && rd_target_rvalid);
    assign s_axi_rresp = (rd_state == RD_ERR) ? AXI_RESP_DECERR : rd_target_rresp;
    assign s_axi_rdata = (rd_state == RD_ERR) ? 32'b0 : rd_target_rdata;

    assign m0_axi_awaddr = aw_hold_addr;
    assign m0_axi_awvalid = m0_wr_target && !wr_aw_sent;
    assign m0_axi_wdata = w_hold_data;
    assign m0_axi_wstrb = w_hold_strb;
    assign m0_axi_wvalid = m0_wr_target && !wr_w_sent;
    assign m0_axi_bready = (wr_state == WR_RESP) && (wr_sel == SEL0) && s_axi_bready;
    assign m0_axi_araddr = s_axi_araddr;
    assign m0_axi_arvalid = read_can_accept && s_axi_arvalid && read_to_slave0;
    assign m0_axi_rready = (rd_state == RD_RESP) && (rd_sel == SEL0) && s_axi_rready;

    assign m1_axi_awaddr = aw_hold_addr;
    assign m1_axi_awvalid = m1_wr_target && !wr_aw_sent;
    assign m1_axi_wdata = w_hold_data;
    assign m1_axi_wstrb = w_hold_strb;
    assign m1_axi_wvalid = m1_wr_target && !wr_w_sent;
    assign m1_axi_bready = (wr_state == WR_RESP) && (wr_sel == SEL1) && s_axi_bready;
    assign m1_axi_araddr = s_axi_araddr;
    assign m1_axi_arvalid = read_can_accept && s_axi_arvalid && read_to_slave1;
    assign m1_axi_rready = (rd_state == RD_RESP) && (rd_sel == SEL1) && s_axi_rready;

    assign m2_axi_awaddr = aw_hold_addr;
    assign m2_axi_awvalid = m2_wr_target && !wr_aw_sent;
    assign m2_axi_wdata = w_hold_data;
    assign m2_axi_wstrb = w_hold_strb;
    assign m2_axi_wvalid = m2_wr_target && !wr_w_sent;
    assign m2_axi_bready = (wr_state == WR_RESP) && (wr_sel == SEL2) && s_axi_bready;
    assign m2_axi_araddr = s_axi_araddr;
    assign m2_axi_arvalid = read_can_accept && s_axi_arvalid && read_to_slave2;
    assign m2_axi_rready = (rd_state == RD_RESP) && (rd_sel == SEL2) && s_axi_rready;

    always @(posedge clk) begin
        if (!rst_n) begin
            wr_state <= WR_IDLE;
            rd_state <= RD_IDLE;
            aw_hold_valid <= 1'b0;
            aw_hold_addr <= 32'b0;
            w_hold_valid <= 1'b0;
            w_hold_data <= 32'b0;
            w_hold_strb <= 4'b0000;
            wr_sel <= SEL0;
            wr_aw_sent <= 1'b0;
            wr_w_sent <= 1'b0;
            rd_sel <= SEL0;
        end else begin
            if (aw_accept) begin
                aw_hold_valid <= 1'b1;
                aw_hold_addr <= s_axi_awaddr;
            end
            if (w_accept) begin
                w_hold_valid <= 1'b1;
                w_hold_data <= s_axi_wdata;
                w_hold_strb <= s_axi_wstrb;
            end

            case (wr_state)
                WR_IDLE: begin
                    if (write_start) begin
                        aw_hold_valid <= write_mapped;
                        aw_hold_addr <= write_addr;
                        w_hold_valid <= write_mapped;
                        w_hold_data <= write_data;
                        w_hold_strb <= write_strb;
                        wr_sel <= write_sel;
                        wr_aw_sent <= 1'b0;
                        wr_w_sent <= 1'b0;
                        wr_state <= write_mapped ? WR_SEND : WR_ERR;
                    end
                end

                WR_SEND: begin
                    if (!wr_aw_sent && wr_target_awready) begin
                        wr_aw_sent <= 1'b1;
                    end
                    if (!wr_w_sent && wr_target_wready) begin
                        wr_w_sent <= 1'b1;
                    end
                    if ((wr_aw_sent || wr_target_awready) && (wr_w_sent || wr_target_wready)) begin
                        wr_state <= WR_RESP;
                        aw_hold_valid <= 1'b0;
                        w_hold_valid <= 1'b0;
                    end
                end

                WR_RESP: begin
                    if (write_done) begin
                        if (write_start) begin
                            aw_hold_valid <= write_mapped;
                            aw_hold_addr <= write_addr;
                            w_hold_valid <= write_mapped;
                            w_hold_data <= write_data;
                            w_hold_strb <= write_strb;
                            wr_sel <= write_sel;
                            wr_aw_sent <= 1'b0;
                            wr_w_sent <= 1'b0;
                            wr_state <= write_mapped ? WR_SEND : WR_ERR;
                        end else begin
                            wr_state <= WR_IDLE;
                        end
                    end
                end

                default: begin
                    if (write_done) begin
                        if (write_start) begin
                            aw_hold_valid <= write_mapped;
                            aw_hold_addr <= write_addr;
                            w_hold_valid <= write_mapped;
                            w_hold_data <= write_data;
                            w_hold_strb <= write_strb;
                            wr_sel <= write_sel;
                            wr_aw_sent <= 1'b0;
                            wr_w_sent <= 1'b0;
                            wr_state <= write_mapped ? WR_SEND : WR_ERR;
                        end else begin
                            wr_state <= WR_IDLE;
                        end
                    end
                end
            endcase

            case (rd_state)
                RD_IDLE: begin
                    if (ar_accept) begin
                        rd_sel <= read_sel;
                        rd_state <= read_mapped ? RD_RESP : RD_ERR;
                    end
                end

                RD_RESP: begin
                    if (read_done) begin
                        if (ar_accept) begin
                            rd_sel <= read_sel;
                            rd_state <= read_mapped ? RD_RESP : RD_ERR;
                        end else begin
                            rd_state <= RD_IDLE;
                        end
                    end
                end

                default: begin
                    if (read_done) begin
                        if (ar_accept) begin
                            rd_sel <= read_sel;
                            rd_state <= read_mapped ? RD_RESP : RD_ERR;
                        end else begin
                            rd_state <= RD_IDLE;
                        end
                    end
                end
            endcase
        end
    end
endmodule

`default_nettype wire
