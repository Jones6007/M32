`default_nettype none

module tb_m32_axi_rom;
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
    reg [31:0]  if_addr;
    wire [31:0] if_rdata;

    m32_axi_rom #(
        .MEM_WORDS(1024),
        .MEM_ADDR_MSB(11)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .if_addr(if_addr),
        .if_rdata(if_rdata),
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

    task axi_read_pair_back_to_back;
        input [31:0] addr0;
        input [31:0] expect0;
        input [31:0] addr1;
        input [31:0] expect1;
        begin
            @(negedge clk);
            s_axi_araddr = addr0;
            s_axi_arvalid = 1'b1;
            s_axi_rready = 1'b1;
            while (!s_axi_arready) @(negedge clk);
            @(posedge clk);

            @(negedge clk);
            if (!s_axi_rvalid || (s_axi_rresp != 2'b00) || (s_axi_rdata != expect0)) begin
                $display("FAIL: ROM read[0] data=0x%08x resp=%0d valid=%0d",
                         s_axi_rdata, s_axi_rresp, s_axi_rvalid);
                $fatal(1);
            end
            s_axi_araddr = addr1;
            if (!s_axi_arready) begin
                $display("FAIL: expected ROM ARREADY during RVALID/RREADY");
                $fatal(1);
            end
            @(posedge clk);

            @(negedge clk);
            if (!s_axi_rvalid || (s_axi_rresp != 2'b00) || (s_axi_rdata != expect1)) begin
                $display("FAIL: ROM read[1] data=0x%08x resp=%0d valid=%0d",
                         s_axi_rdata, s_axi_rresp, s_axi_rvalid);
                $fatal(1);
            end
            s_axi_arvalid = 1'b0;
            @(posedge clk);
            @(negedge clk);
            s_axi_rready = 1'b0;
        end
    endtask

    task axi_read_stall;
        input [31:0] addr;
        input [31:0] expect_data;
        begin
            @(negedge clk);
            s_axi_araddr = addr;
            s_axi_arvalid = 1'b1;
            s_axi_rready = 1'b0;
            while (!s_axi_arready) @(negedge clk);
            @(posedge clk);
            @(negedge clk);
            s_axi_arvalid = 1'b0;
            while (!s_axi_rvalid) @(negedge clk);
            if (s_axi_arready) begin
                $display("FAIL: ROM accepted read while R channel stalled");
                $fatal(1);
            end
            repeat (2) @(posedge clk);
            if (!s_axi_rvalid || (s_axi_rdata != expect_data)) begin
                $display("FAIL: ROM stalled read changed data=0x%08x valid=%0d",
                         s_axi_rdata, s_axi_rvalid);
                $fatal(1);
            end
            @(negedge clk);
            s_axi_rready = 1'b1;
            @(posedge clk);
            @(negedge clk);
            s_axi_rready = 1'b0;
        end
    endtask

    task axi_write_expect_slverr;
        input [31:0] addr;
        input [31:0] data;
        begin
            @(negedge clk);
            s_axi_awaddr = addr;
            s_axi_awvalid = 1'b1;
            s_axi_wdata = data;
            s_axi_wstrb = 4'b1111;
            s_axi_wvalid = 1'b1;
            s_axi_bready = 1'b1;
            while (!(s_axi_awready && s_axi_wready)) @(negedge clk);
            @(posedge clk);
            @(negedge clk);
            s_axi_awvalid = 1'b0;
            s_axi_wvalid = 1'b0;
            while (!s_axi_bvalid) @(negedge clk);
            if (s_axi_bresp != 2'b10) begin
                $display("FAIL: ROM write expected SLVERR, got %0d", s_axi_bresp);
                $fatal(1);
            end
            @(posedge clk);
            @(negedge clk);
            s_axi_bready = 1'b0;
        end
    endtask

    initial begin
        repeat (140) @(posedge clk);
        $display("FAIL: AXI ROM smoke timed out");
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
        if_addr = 32'b0;

        dut.mem[10'h010] = 32'h1122_3344;
        dut.mem[10'h011] = 32'h5566_7788;
        dut.mem[10'h012] = 32'h99aa_bbcc;
        if_addr = 32'h0000_0040;

        rst_n = 1'b0;
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        @(posedge clk);
        if (if_rdata != 32'h1122_3344) begin
            $display("FAIL: ROM instruction port data=0x%08x", if_rdata);
            $fatal(1);
        end

        axi_read_pair_back_to_back(32'h0000_0040, 32'h1122_3344,
                                   32'h0000_0044, 32'h5566_7788);
        axi_read_stall(32'h0000_0048, 32'h99aa_bbcc);
        axi_write_expect_slverr(32'h0000_0040, 32'hdead_beef);
        axi_read_pair_back_to_back(32'h0000_0040, 32'h1122_3344,
                                   32'h0000_0044, 32'h5566_7788);

        $display("PASS: AXI ROM back-to-back read/read-only smoke");
        $finish;
    end
endmodule

`default_nettype wire
