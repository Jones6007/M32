`default_nettype none

module tb_m32_axi_read_arbiter_2x1;
    reg clk;
    reg rst_n;

    reg  [31:0] s0_axi_araddr;
    reg         s0_axi_arvalid;
    wire        s0_axi_arready;
    wire [31:0] s0_axi_rdata;
    wire [1:0]  s0_axi_rresp;
    wire        s0_axi_rvalid;
    reg         s0_axi_rready;

    reg  [31:0] s1_axi_araddr;
    reg         s1_axi_arvalid;
    wire        s1_axi_arready;
    wire [31:0] s1_axi_rdata;
    wire [1:0]  s1_axi_rresp;
    wire        s1_axi_rvalid;
    reg         s1_axi_rready;

    wire [31:0] m_axi_araddr;
    wire        m_axi_arvalid;
    reg         m_axi_arready;
    reg  [31:0] m_axi_rdata;
    reg  [1:0]  m_axi_rresp;
    reg         m_axi_rvalid;
    wire        m_axi_rready;

    m32_axi_read_arbiter_2x1 dut (
        .clk(clk),
        .rst_n(rst_n),
        .s0_axi_araddr(s0_axi_araddr),
        .s0_axi_arvalid(s0_axi_arvalid),
        .s0_axi_arready(s0_axi_arready),
        .s0_axi_rdata(s0_axi_rdata),
        .s0_axi_rresp(s0_axi_rresp),
        .s0_axi_rvalid(s0_axi_rvalid),
        .s0_axi_rready(s0_axi_rready),
        .s1_axi_araddr(s1_axi_araddr),
        .s1_axi_arvalid(s1_axi_arvalid),
        .s1_axi_arready(s1_axi_arready),
        .s1_axi_rdata(s1_axi_rdata),
        .s1_axi_rresp(s1_axi_rresp),
        .s1_axi_rvalid(s1_axi_rvalid),
        .s1_axi_rready(s1_axi_rready),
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

    task expect_master_ar;
        input [31:0] addr;
        begin
            #1;
            if (!m_axi_arvalid || (m_axi_araddr != addr)) begin
                $display("FAIL: expected master AR addr=0x%08x got valid=%0d addr=0x%08x",
                         addr, m_axi_arvalid, m_axi_araddr);
                $fatal(1);
            end
        end
    endtask

    task expect_s0_resp;
        input [31:0] data;
        input [1:0]  resp;
        begin
            #1;
            if (!s0_axi_rvalid || (s0_axi_rdata != data) || (s0_axi_rresp != resp) || s1_axi_rvalid) begin
                $display("FAIL: expected s0 resp data=0x%08x resp=%0d got s0v=%0d s1v=%0d data=0x%08x resp=%0d",
                         data, resp, s0_axi_rvalid, s1_axi_rvalid, s0_axi_rdata, s0_axi_rresp);
                $fatal(1);
            end
        end
    endtask

    task expect_s1_resp;
        input [31:0] data;
        input [1:0]  resp;
        begin
            #1;
            if (!s1_axi_rvalid || (s1_axi_rdata != data) || (s1_axi_rresp != resp) || s0_axi_rvalid) begin
                $display("FAIL: expected s1 resp data=0x%08x resp=%0d got s0v=%0d s1v=%0d data=0x%08x resp=%0d",
                         data, resp, s0_axi_rvalid, s1_axi_rvalid, s1_axi_rdata, s1_axi_rresp);
                $fatal(1);
            end
        end
    endtask

    initial begin
        s0_axi_araddr = 32'b0;
        s0_axi_arvalid = 1'b0;
        s0_axi_rready = 1'b1;
        s1_axi_araddr = 32'b0;
        s1_axi_arvalid = 1'b0;
        s1_axi_rready = 1'b1;
        m_axi_arready = 1'b1;
        m_axi_rdata = 32'b0;
        m_axi_rresp = 2'b00;
        m_axi_rvalid = 1'b0;

        rst_n = 1'b0;
        repeat (3) @(posedge clk);
        rst_n = 1'b1;

        @(negedge clk);
        s0_axi_arvalid = 1'b1;
        s0_axi_araddr = 32'h0000_0010;
        expect_master_ar(32'h0000_0010);
        if (!s0_axi_arready || s1_axi_arready) begin
            $display("FAIL: expected s0 AR accept");
            $fatal(1);
        end
        @(posedge clk);

        @(negedge clk);
        s0_axi_arvalid = 1'b0;
        s1_axi_arvalid = 1'b1;
        s1_axi_araddr = 32'h0000_0020;
        m_axi_rvalid = 1'b1;
        m_axi_rdata = 32'h1111_0000;
        m_axi_rresp = 2'b00;
        expect_s0_resp(32'h1111_0000, 2'b00);
        expect_master_ar(32'h0000_0020);
        if (!s1_axi_arready || !m_axi_rready) begin
            $display("FAIL: expected back-to-back s1 AR during s0 response");
            $fatal(1);
        end
        @(posedge clk);

        @(negedge clk);
        s1_axi_arvalid = 1'b0;
        m_axi_rdata = 32'h2222_0000;
        m_axi_rresp = 2'b10;
        s1_axi_rready = 1'b0;
        expect_s1_resp(32'h2222_0000, 2'b10);
        if (!m_axi_rready) begin
            $display("FAIL: stalled s1 response should be accepted into skid buffer");
            $fatal(1);
        end
        @(posedge clk);

        @(negedge clk);
        s0_axi_arvalid = 1'b1;
        s0_axi_araddr = 32'h0000_0030;
        m_axi_rvalid = 1'b0;
        expect_s1_resp(32'h2222_0000, 2'b10);
        expect_master_ar(32'h0000_0030);
        if (!s0_axi_arready) begin
            $display("FAIL: skid-buffered response should allow other master AR");
            $fatal(1);
        end
        @(posedge clk);

        @(negedge clk);
        s1_axi_rready = 1'b1;
        expect_s1_resp(32'h2222_0000, 2'b10);
        @(posedge clk);

        @(negedge clk);
        s0_axi_arvalid = 1'b1;
        s0_axi_araddr = 32'h0000_0040;
        s1_axi_arvalid = 1'b1;
        s1_axi_araddr = 32'h0000_0050;
        m_axi_rvalid = 1'b1;
        m_axi_rdata = 32'h3333_0000;
        m_axi_rresp = 2'b00;
        expect_s0_resp(32'h3333_0000, 2'b00);
        expect_master_ar(32'h0000_0050);
        if (!s1_axi_arready || s0_axi_arready) begin
            $display("FAIL: simultaneous request should alternate to s1");
            $fatal(1);
        end
        @(posedge clk);

        @(negedge clk);
        m_axi_arready = 1'b0;
        m_axi_rdata = 32'h4444_0000;
        expect_s1_resp(32'h4444_0000, 2'b00);
        if (s0_axi_arready || s1_axi_arready) begin
            $display("FAIL: master AR stall should block slave ARREADY");
            $fatal(1);
        end
        @(posedge clk);

        @(negedge clk);
        m_axi_arready = 1'b1;
        expect_master_ar(32'h0000_0040);
        if (!s0_axi_arready || s1_axi_arready) begin
            $display("FAIL: simultaneous request should alternate back to s0");
            $fatal(1);
        end
        @(posedge clk);

        @(negedge clk);
        s0_axi_arvalid = 1'b0;
        s1_axi_arvalid = 1'b0;
        m_axi_rvalid = 1'b0;
        $display("PASS: AXI read arbiter 2x1 back-to-back/stall/fairness smoke");
        $finish;
    end

    initial begin
        repeat (200) @(posedge clk);
        $display("FAIL: AXI read arbiter 2x1 timed out");
        $fatal(1);
    end
endmodule

`default_nettype wire
