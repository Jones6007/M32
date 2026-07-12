`default_nettype none

module tb_m32_ifetch_axi_adapter;
    reg clk;
    reg rst_n;

    reg        req_valid;
    wire       req_ready;
    reg [31:0] req_addr;
    wire       resp_valid;
    reg        resp_ready;
    wire [31:0] resp_rdata;
    wire       resp_err;

    wire [31:0] m_axi_araddr;
    wire        m_axi_arvalid;
    reg         m_axi_arready;
    reg  [31:0] m_axi_rdata;
    reg  [1:0]  m_axi_rresp;
    reg         m_axi_rvalid;
    wire        m_axi_rready;

    m32_ifetch_axi_adapter dut (
        .clk(clk),
        .rst_n(rst_n),
        .req_valid(req_valid),
        .req_ready(req_ready),
        .req_addr(req_addr),
        .resp_valid(resp_valid),
        .resp_ready(resp_ready),
        .resp_rdata(resp_rdata),
        .resp_err(resp_err),
        .m_axi_araddr(m_axi_araddr),
        .m_axi_arvalid(m_axi_arvalid),
        .m_axi_arready(m_axi_arready),
        .m_axi_rdata(m_axi_rdata),
        .m_axi_rresp(m_axi_rresp),
        .m_axi_rvalid(m_axi_rvalid),
        .m_axi_rready(m_axi_rready)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    task expect_ar;
        input [31:0] addr;
        begin
            #1;
            if (!m_axi_arvalid || (m_axi_araddr != addr)) begin
                $display("FAIL: expected AR addr=0x%08x got valid=%0d addr=0x%08x",
                         addr, m_axi_arvalid, m_axi_araddr);
                $fatal(1);
            end
        end
    endtask

    task expect_resp;
        input [31:0] data;
        input        err;
        begin
            #1;
            if (!resp_valid || (resp_rdata != data) || (resp_err != err)) begin
                $display("FAIL: expected resp data=0x%08x err=%0d got valid=%0d data=0x%08x err=%0d",
                         data, err, resp_valid, resp_rdata, resp_err);
                $fatal(1);
            end
        end
    endtask

    initial begin
        req_valid = 1'b0;
        req_addr = 32'b0;
        resp_ready = 1'b1;
        m_axi_arready = 1'b1;
        m_axi_rdata = 32'b0;
        m_axi_rresp = 2'b00;
        m_axi_rvalid = 1'b0;

        rst_n = 1'b0;
        repeat (3) @(posedge clk);
        rst_n = 1'b1;

        @(negedge clk);
        req_valid = 1'b1;
        req_addr = 32'h0000_0040;
        if (!req_ready) begin
            $display("FAIL: adapter not ready from idle");
            $fatal(1);
        end
        if (m_axi_arvalid) begin
            $display("FAIL: adapter should capture before issuing AR");
            $fatal(1);
        end
        @(posedge clk);

        @(negedge clk);
        expect_ar(32'h0000_0040);
        @(posedge clk);

        @(negedge clk);
        m_axi_rvalid = 1'b1;
        m_axi_rdata = 32'h1111_2222;
        m_axi_rresp = 2'b00;
        req_addr = 32'h0000_0044;
        expect_resp(32'h1111_2222, 1'b0);
        if (!req_ready) begin
            $display("FAIL: expected req_ready during accepted response");
            $fatal(1);
        end
        if (m_axi_arvalid) begin
            $display("FAIL: adapter should not issue next AR during response");
            $fatal(1);
        end
        @(posedge clk);

        @(negedge clk);
        m_axi_rvalid = 1'b0;
        expect_ar(32'h0000_0044);
        @(posedge clk);

        @(negedge clk);
        m_axi_rvalid = 1'b1;
        m_axi_rdata = 32'h3333_4444;
        m_axi_rresp = 2'b00;
        req_valid = 1'b0;
        expect_resp(32'h3333_4444, 1'b0);
        @(posedge clk);

        @(negedge clk);
        m_axi_rvalid = 1'b0;
        req_valid = 1'b1;
        req_addr = 32'h0000_0080;
        m_axi_arready = 1'b0;
        if (!req_ready || m_axi_arvalid) begin
            $display("FAIL: stalled request should be captured before AR");
            $fatal(1);
        end
        @(posedge clk);

        @(negedge clk);
        req_valid = 1'b0;
        req_addr = 32'h0000_00cc;
        expect_ar(32'h0000_0080);
        @(posedge clk);

        @(negedge clk);
        expect_ar(32'h0000_0080);
        m_axi_arready = 1'b1;
        @(posedge clk);

        @(negedge clk);
        m_axi_rvalid = 1'b1;
        m_axi_rdata = 32'haaaa_5555;
        m_axi_rresp = 2'b10;
        resp_ready = 1'b0;
        expect_resp(32'haaaa_5555, 1'b1);
        if (req_ready || m_axi_rready) begin
            $display("FAIL: response stall should block new req and RREADY");
            $fatal(1);
        end
        @(posedge clk);

        @(negedge clk);
        resp_ready = 1'b1;
        req_valid = 1'b1;
        req_addr = 32'h0000_0100;
        expect_resp(32'haaaa_5555, 1'b1);
        if (!req_ready || !m_axi_rready) begin
            $display("FAIL: response release should assert req_ready and RREADY");
            $fatal(1);
        end
        if (m_axi_arvalid) begin
            $display("FAIL: adapter should not issue next AR during response release");
            $fatal(1);
        end
        @(posedge clk);

        @(negedge clk);
        m_axi_rvalid = 1'b0;
        expect_ar(32'h0000_0100);
        @(posedge clk);

        @(negedge clk);
        m_axi_rvalid = 1'b1;
        m_axi_rdata = 32'hface_cafe;
        m_axi_rresp = 2'b00;
        req_valid = 1'b0;
        expect_resp(32'hface_cafe, 1'b0);
        @(posedge clk);

        @(negedge clk);
        $display("PASS: ifetch AXI adapter back-to-back/stall/error smoke");
        $finish;
    end

    initial begin
        repeat (160) @(posedge clk);
        $display("FAIL: ifetch AXI adapter timed out");
        $fatal(1);
    end
endmodule

`default_nettype wire
