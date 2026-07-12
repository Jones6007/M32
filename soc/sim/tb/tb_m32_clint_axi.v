`default_nettype none

module tb_m32_clint_axi;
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
    wire        timer_irq;
    wire        software_irq;

    m32_clint_axi dut (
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
        .s_axi_rready(s_axi_rready),
        .timer_irq(timer_irq),
        .software_irq(software_irq)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    task axi_write;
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
            if (s_axi_bresp != 2'b00) begin
                $display("FAIL: CLINT write addr=0x%08x resp=%0d", addr, s_axi_bresp);
                $fatal(1);
            end
            @(posedge clk);
            @(negedge clk);
            s_axi_bready = 1'b0;
        end
    endtask

    task axi_read;
        input [31:0] addr;
        output [31:0] data;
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
            if (s_axi_rresp != 2'b00) begin
                $display("FAIL: CLINT read addr=0x%08x resp=%0d", addr, s_axi_rresp);
                $fatal(1);
            end
            data = s_axi_rdata;
            @(posedge clk);
            @(negedge clk);
            s_axi_rready = 1'b0;
        end
    endtask

    task axi_read_expect;
        input [31:0] addr;
        input [31:0] expect_data;
        reg [31:0] data;
        begin
            axi_read(addr, data);
            if (data != expect_data) begin
                $display("FAIL: CLINT read addr=0x%08x data=0x%08x expect=0x%08x",
                         addr, data, expect_data);
                $fatal(1);
            end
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
                $display("FAIL: CLINT write[0] BVALID=%0d BRESP=%0d", s_axi_bvalid, s_axi_bresp);
                $fatal(1);
            end
            s_axi_awaddr = addr1;
            s_axi_wdata = data1;
            if (!(s_axi_awready && s_axi_wready)) begin
                $display("FAIL: expected CLINT AWREADY/WREADY during BVALID/BREADY");
                $fatal(1);
            end
            @(posedge clk);

            @(negedge clk);
            if (!s_axi_bvalid || (s_axi_bresp != 2'b00)) begin
                $display("FAIL: CLINT write[1] BVALID=%0d BRESP=%0d", s_axi_bvalid, s_axi_bresp);
                $fatal(1);
            end
            s_axi_awvalid = 1'b0;
            s_axi_wvalid = 1'b0;
            @(posedge clk);
            @(negedge clk);
            s_axi_bready = 1'b0;
        end
    endtask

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
                $display("FAIL: CLINT read[0] data=0x%08x expect=0x%08x valid=%0d resp=%0d",
                         s_axi_rdata, expect0, s_axi_rvalid, s_axi_rresp);
                $fatal(1);
            end
            s_axi_araddr = addr1;
            if (!s_axi_arready) begin
                $display("FAIL: expected CLINT ARREADY during RVALID/RREADY");
                $fatal(1);
            end
            @(posedge clk);

            @(negedge clk);
            if (!s_axi_rvalid || (s_axi_rresp != 2'b00) || (s_axi_rdata != expect1)) begin
                $display("FAIL: CLINT read[1] data=0x%08x expect=0x%08x valid=%0d resp=%0d",
                         s_axi_rdata, expect1, s_axi_rvalid, s_axi_rresp);
                $fatal(1);
            end
            s_axi_arvalid = 1'b0;
            @(posedge clk);
            @(negedge clk);
            s_axi_rready = 1'b0;
        end
    endtask

    initial begin
        repeat (160) @(posedge clk);
        $display("FAIL: AXI CLINT smoke timed out");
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

        if (timer_irq || software_irq) begin
            $display("FAIL: CLINT IRQs asserted after reset timer=%0d software=%0d",
                     timer_irq, software_irq);
            $fatal(1);
        end

        axi_write(32'h0000_bff8, 32'h0000_0000);
        axi_write(32'h0000_bffc, 32'h0000_0000);
        axi_write_pair_back_to_back(32'h0000_4000, 32'h0000_0010,
                                    32'h0000_4004, 32'h0000_0000);
        if (timer_irq) begin
            $display("FAIL: timer_irq asserted before programmed compare");
            $fatal(1);
        end
        while (!timer_irq) @(posedge clk);

        axi_write(32'h0000_4000, 32'hffff_ffff);
        axi_write(32'h0000_4004, 32'hffff_ffff);
        @(posedge clk);
        if (timer_irq) begin
            $display("FAIL: timer_irq stayed asserted after moving compare to max");
            $fatal(1);
        end

        axi_write(32'h0000_bff8, 32'h1234_5678);
        axi_write(32'h0000_bffc, 32'h0000_0001);
        axi_read_expect(32'h0000_bffc, 32'h0000_0001);

        axi_write_pair_back_to_back(32'h0000_0000, 32'h0000_0001,
                                    32'h0000_0000, 32'h0000_0000);
        if (software_irq) begin
            $display("FAIL: software_irq did not clear after back-to-back msip writes");
            $fatal(1);
        end
        axi_read_pair_back_to_back(32'h0000_4000, 32'hffff_ffff,
                                   32'h0000_4004, 32'hffff_ffff);

        $display("PASS: AXI CLINT smoke");
        $finish;
    end
endmodule

`default_nettype wire
