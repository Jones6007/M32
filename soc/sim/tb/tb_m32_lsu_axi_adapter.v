`default_nettype none

module tb_m32_lsu_axi_adapter;
    reg clk;
    reg rst_n;

    reg        req_valid;
    wire       req_ready;
    reg        req_we;
    reg [31:0] req_addr;
    reg [31:0] req_wdata;
    reg [3:0]  req_wstrb;
    wire       resp_valid;
    reg        resp_ready;
    wire [31:0] resp_rdata;
    wire       resp_err;

    wire [31:0] m_axi_awaddr;
    wire        m_axi_awvalid;
    wire        m_axi_awready;
    wire [31:0] m_axi_wdata;
    wire [3:0]  m_axi_wstrb;
    wire        m_axi_wvalid;
    wire        m_axi_wready;
    wire [1:0]  m_axi_bresp;
    wire        m_axi_bvalid;
    wire        m_axi_bready;
    wire [31:0] m_axi_araddr;
    wire        m_axi_arvalid;
    wire        m_axi_arready;
    wire [31:0] m_axi_rdata;
    wire [1:0]  m_axi_rresp;
    wire        m_axi_rvalid;
    wire        m_axi_rready;

    m32_lsu_axi_adapter dut (
        .clk(clk),
        .rst_n(rst_n),
        .req_valid(req_valid),
        .req_ready(req_ready),
        .req_we(req_we),
        .req_addr(req_addr),
        .req_wdata(req_wdata),
        .req_wstrb(req_wstrb),
        .resp_valid(resp_valid),
        .resp_ready(resp_ready),
        .resp_rdata(resp_rdata),
        .resp_err(resp_err),
        .m_axi_awaddr(m_axi_awaddr),
        .m_axi_awvalid(m_axi_awvalid),
        .m_axi_awready(m_axi_awready),
        .m_axi_wdata(m_axi_wdata),
        .m_axi_wstrb(m_axi_wstrb),
        .m_axi_wvalid(m_axi_wvalid),
        .m_axi_wready(m_axi_wready),
        .m_axi_bresp(m_axi_bresp),
        .m_axi_bvalid(m_axi_bvalid),
        .m_axi_bready(m_axi_bready),
        .m_axi_araddr(m_axi_araddr),
        .m_axi_arvalid(m_axi_arvalid),
        .m_axi_arready(m_axi_arready),
        .m_axi_rdata(m_axi_rdata),
        .m_axi_rresp(m_axi_rresp),
        .m_axi_rvalid(m_axi_rvalid),
        .m_axi_rready(m_axi_rready)
    );

    m32_axi_bram #(
        .MEM_WORDS(1024),
        .MEM_ADDR_MSB(11)
    ) bram (
        .clk(clk),
        .rst_n(rst_n),
        .s_axi_awaddr(m_axi_awaddr),
        .s_axi_awvalid(m_axi_awvalid),
        .s_axi_awready(m_axi_awready),
        .s_axi_wdata(m_axi_wdata),
        .s_axi_wstrb(m_axi_wstrb),
        .s_axi_wvalid(m_axi_wvalid),
        .s_axi_wready(m_axi_wready),
        .s_axi_bresp(m_axi_bresp),
        .s_axi_bvalid(m_axi_bvalid),
        .s_axi_bready(m_axi_bready),
        .s_axi_araddr(m_axi_araddr),
        .s_axi_arvalid(m_axi_arvalid),
        .s_axi_arready(m_axi_arready),
        .s_axi_rdata(m_axi_rdata),
        .s_axi_rresp(m_axi_rresp),
        .s_axi_rvalid(m_axi_rvalid),
        .s_axi_rready(m_axi_rready)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    task issue_store_pair;
        input [31:0] addr0;
        input [31:0] data0;
        input [31:0] addr1;
        input [31:0] data1;
        begin
            @(negedge clk);
            req_we = 1'b1;
            req_addr = addr0;
            req_wdata = data0;
            req_wstrb = 4'b1111;
            req_valid = 1'b1;
            resp_ready = 1'b1;
            while (!req_ready) @(negedge clk);
            @(posedge clk);

            @(negedge clk);
            while (!resp_valid) @(negedge clk);
            if (resp_err) begin
                $display("FAIL: LSU store[0] response error");
                $fatal(1);
            end
            req_addr = addr1;
            req_wdata = data1;
            while (!req_ready) @(negedge clk);
            @(posedge clk);

            @(negedge clk);
            while (!resp_valid) @(negedge clk);
            if (resp_err) begin
                $display("FAIL: LSU store[1] response error");
                $fatal(1);
            end
            req_valid = 1'b0;
            @(posedge clk);
            @(negedge clk);
            resp_ready = 1'b0;
        end
    endtask

    task issue_load_pair;
        input [31:0] addr0;
        input [31:0] expect0;
        input [31:0] addr1;
        input [31:0] expect1;
        begin
            @(negedge clk);
            req_we = 1'b0;
            req_addr = addr0;
            req_wdata = 32'b0;
            req_wstrb = 4'b0000;
            req_valid = 1'b1;
            resp_ready = 1'b1;
            while (!req_ready) @(negedge clk);
            @(posedge clk);

            @(negedge clk);
            while (!resp_valid) @(negedge clk);
            if (resp_err || (resp_rdata != expect0)) begin
                $display("FAIL: LSU load[0] data=0x%08x err=%0d", resp_rdata, resp_err);
                $fatal(1);
            end
            req_addr = addr1;
            while (!req_ready) @(negedge clk);
            @(posedge clk);

            @(negedge clk);
            while (!resp_valid) @(negedge clk);
            if (resp_err || (resp_rdata != expect1)) begin
                $display("FAIL: LSU load[1] data=0x%08x err=%0d", resp_rdata, resp_err);
                $fatal(1);
            end
            req_valid = 1'b0;
            @(posedge clk);
            @(negedge clk);
            resp_ready = 1'b0;
        end
    endtask

    initial begin
        repeat (160) @(posedge clk);
        $display("FAIL: LSU AXI adapter smoke timed out");
        $fatal(1);
    end

    initial begin
        req_valid = 1'b0;
        req_we = 1'b0;
        req_addr = 32'b0;
        req_wdata = 32'b0;
        req_wstrb = 4'b0000;
        resp_ready = 1'b0;

        rst_n = 1'b0;
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        @(posedge clk);

        issue_store_pair(32'h0000_0080, 32'h1357_2468,
                         32'h0000_0084, 32'h2468_1357);
        issue_load_pair(32'h0000_0080, 32'h1357_2468,
                        32'h0000_0084, 32'h2468_1357);

        $display("PASS: LSU AXI adapter load/store smoke");
        $finish;
    end
endmodule

`default_nettype wire
