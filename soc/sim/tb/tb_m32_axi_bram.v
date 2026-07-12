`default_nettype none

module tb_m32_axi_bram;
    reg clk;
    reg rst_n;

    reg [31:0] s_axi_awaddr;
    reg        s_axi_awvalid;
    wire       s_axi_awready;
    reg [31:0] s_axi_wdata;
    reg [3:0]  s_axi_wstrb;
    reg        s_axi_wvalid;
    wire       s_axi_wready;
    wire [1:0] s_axi_bresp;
    wire       s_axi_bvalid;
    reg        s_axi_bready;
    reg [31:0] s_axi_araddr;
    reg        s_axi_arvalid;
    wire       s_axi_arready;
    wire [31:0] s_axi_rdata;
    wire [1:0]  s_axi_rresp;
    wire        s_axi_rvalid;
    reg         s_axi_rready;

    m32_axi_bram #(
        .MEM_WORDS(1024),
        .MEM_ADDR_MSB(11)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .s_axi_awaddr(s_axi_awaddr),
        .s_axi_awvalid(s_axi_awvalid),
        .s_axi_awready(s_axi_awready),
        .s_axi_wdata(s_axi_wdata),
        .s_axi_wstrb(s_axi_wstrb),
        .s_axi_wvalid(s_axi_wvalid),
        .s_axi_wready(s_axi_wready),
        .s_axi_bresp(s_axi_bresp),
        .s_axi_bvalid(s_axi_bvalid),
        .s_axi_bready(s_axi_bready),
        .s_axi_araddr(s_axi_araddr),
        .s_axi_arvalid(s_axi_arvalid),
        .s_axi_arready(s_axi_arready),
        .s_axi_rdata(s_axi_rdata),
        .s_axi_rresp(s_axi_rresp),
        .s_axi_rvalid(s_axi_rvalid),
        .s_axi_rready(s_axi_rready)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    task axi_read_expect;
        input [31:0] addr;
        input [31:0] expect_data;
        begin
            @(negedge clk);
            s_axi_araddr = addr;
            s_axi_arvalid = 1'b1;
            s_axi_rready = 1'b1;
            while (!s_axi_arready) @(negedge clk);
            @(posedge clk);
            @(negedge clk);
            s_axi_arvalid = 1'b0;
            while (!s_axi_rvalid) @(negedge clk);
            if ((s_axi_rresp != 2'b00) || (s_axi_rdata != expect_data)) begin
                $display("FAIL: BRAM read addr=0x%08x data=0x%08x resp=%0d",
                         addr, s_axi_rdata, s_axi_rresp);
                $fatal(1);
            end
            @(posedge clk);
            @(negedge clk);
            s_axi_rready = 1'b0;
        end
    endtask

    task axi_write_pair_back_to_back;
        input [31:0] addr0;
        input [31:0] data0;
        input [31:0] addr1;
        input [31:0] data1;
        begin
            @(negedge clk);
            s_axi_awaddr = addr0;
            s_axi_awvalid = 1'b1;
            s_axi_wdata = data0;
            s_axi_wstrb = 4'b1111;
            s_axi_wvalid = 1'b1;
            s_axi_bready = 1'b1;
            while (!(s_axi_awready && s_axi_wready)) @(negedge clk);
            @(posedge clk);

            @(negedge clk);
            if (!s_axi_bvalid || (s_axi_bresp != 2'b00)) begin
                $display("FAIL: BRAM write[0] BVALID=%0d BRESP=%0d", s_axi_bvalid, s_axi_bresp);
                $fatal(1);
            end
            s_axi_awaddr = addr1;
            s_axi_wdata = data1;
            if (!(s_axi_awready && s_axi_wready)) begin
                $display("FAIL: expected BRAM AWREADY/WREADY during BVALID/BREADY");
                $fatal(1);
            end
            @(posedge clk);

            @(negedge clk);
            if (!s_axi_bvalid || (s_axi_bresp != 2'b00)) begin
                $display("FAIL: BRAM write[1] BVALID=%0d BRESP=%0d", s_axi_bvalid, s_axi_bresp);
                $fatal(1);
            end
            s_axi_awvalid = 1'b0;
            s_axi_wvalid = 1'b0;
            @(posedge clk);
            @(negedge clk);
            s_axi_bready = 1'b0;
        end
    endtask

    initial begin
        repeat (120) @(posedge clk);
        $display("FAIL: AXI BRAM smoke timed out");
        $fatal(1);
    end

    initial begin
        s_axi_awaddr = 32'b0;
        s_axi_awvalid = 1'b0;
        s_axi_wdata = 32'b0;
        s_axi_wstrb = 4'b0000;
        s_axi_wvalid = 1'b0;
        s_axi_bready = 1'b0;
        s_axi_araddr = 32'b0;
        s_axi_arvalid = 1'b0;
        s_axi_rready = 1'b0;

        rst_n = 1'b0;
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        @(posedge clk);

        axi_write_pair_back_to_back(32'h0000_0040, 32'hcafe_0001,
                                    32'h0000_0044, 32'hcafe_0002);
        axi_read_expect(32'h0000_0040, 32'hcafe_0001);
        axi_read_expect(32'h0000_0044, 32'hcafe_0002);

        $display("PASS: AXI BRAM back-to-back write smoke");
        $finish;
    end
endmodule

`default_nettype wire
