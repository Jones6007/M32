`default_nettype none

module tb_m32_uart_axi;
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
    reg         rx_valid;
    reg [7:0]   rx_data;
    reg         rx_error;
    wire        tx_valid;
    wire [7:0]  tx_data;
    wire        irq;
    wire [15:0] clks_per_bit;

    integer tx_count;
    reg [31:0] status_value;
    reg [31:0] rx_value;

    m32_uart_axi dut (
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
        .rx_valid(rx_valid),
        .rx_data(rx_data),
        .rx_error(rx_error),
        .tx_ready(1'b1),
        .tx_valid(tx_valid),
        .tx_data(tx_data),
        .irq(irq),
        .clks_per_bit(clks_per_bit)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

	    task axi_write_split_w_first;
	        input [31:0] addr;
	        input [31:0] data;
	        begin
	            @(negedge clk);
	            s_axi_wdata = data;
	            s_axi_wstrb = 4'b0001;
	            s_axi_wvalid = 1'b1;
	            while (!s_axi_wready) @(negedge clk);
	            @(posedge clk);
	            @(negedge clk);
	            s_axi_wvalid = 1'b0;
	            repeat (2) @(posedge clk);
	            @(negedge clk);
	            s_axi_awaddr = addr;
	            s_axi_awvalid = 1'b1;
	            while (!s_axi_awready) @(negedge clk);
	            @(posedge clk);
	            @(negedge clk);
	            s_axi_awvalid = 1'b0;
	            s_axi_bready = 1'b0;
	            repeat (2) @(posedge clk);
            if (!s_axi_bvalid) begin
	                $display("FAIL: expected BVALID while BREADY stalled");
	                $fatal(1);
	            end
	            @(negedge clk);
	            s_axi_bready = 1'b1;
	            while (!s_axi_bvalid) @(negedge clk);
	            if (s_axi_bresp != 2'b00) begin
	                $display("FAIL: write BRESP %0d", s_axi_bresp);
	                $fatal(1);
	            end
	            @(posedge clk);
	            @(negedge clk);
	            s_axi_bready = 1'b0;
	        end
	    endtask

	    task axi_write_split_aw_first;
	        input [31:0] addr;
	        input [31:0] data;
	        begin
	            @(negedge clk);
	            s_axi_awaddr = addr;
	            s_axi_awvalid = 1'b1;
	            while (!s_axi_awready) @(negedge clk);
	            @(posedge clk);
	            @(negedge clk);
	            s_axi_awvalid = 1'b0;
	            repeat (2) @(posedge clk);
	            @(negedge clk);
	            s_axi_wdata = data;
	            s_axi_wstrb = 4'b0001;
	            s_axi_wvalid = 1'b1;
	            while (!s_axi_wready) @(negedge clk);
	            @(posedge clk);
	            @(negedge clk);
	            s_axi_wvalid = 1'b0;
	            s_axi_bready = 1'b1;
	            while (!s_axi_bvalid) @(negedge clk);
	            if (s_axi_bresp != 2'b00) begin
	                $display("FAIL: write BRESP %0d", s_axi_bresp);
	                $fatal(1);
	            end
	            @(posedge clk);
	            @(negedge clk);
	            s_axi_bready = 1'b0;
	        end
	    endtask

	    task axi_write_together;
	        input [31:0] addr;
	        input [31:0] data;
	        begin
	            @(negedge clk);
	            s_axi_awaddr = addr;
	            s_axi_awvalid = 1'b1;
	            s_axi_wdata = data;
	            s_axi_wstrb = 4'b0001;
	            s_axi_wvalid = 1'b1;
	            while (!(s_axi_awready && s_axi_wready)) @(negedge clk);
	            @(posedge clk);
	            @(negedge clk);
	            s_axi_awvalid = 1'b0;
	            s_axi_wvalid = 1'b0;
	            s_axi_bready = 1'b1;
	            while (!s_axi_bvalid) @(negedge clk);
	            if (s_axi_bresp != 2'b00) begin
	                $display("FAIL: write BRESP %0d", s_axi_bresp);
	                $fatal(1);
	            end
	            @(posedge clk);
	            @(negedge clk);
	            s_axi_bready = 1'b0;
	        end
	    endtask

	    task axi_read_status_stall;
	        output [31:0] data;
	        begin
	            @(negedge clk);
	            s_axi_araddr = 32'h0000_0014;
	            s_axi_arvalid = 1'b1;
	            while (!s_axi_arready) @(negedge clk);
	            @(posedge clk);
	            @(negedge clk);
	            s_axi_arvalid = 1'b0;
	            s_axi_rready = 1'b0;
	            repeat (2) @(posedge clk);
            if (!s_axi_rvalid) begin
                $display("FAIL: expected RVALID while RREADY stalled");
                $fatal(1);
            end
            data = s_axi_rdata;
            if (s_axi_rresp != 2'b00) begin
	                $display("FAIL: read RRESP %0d", s_axi_rresp);
	                $fatal(1);
	            end
	            @(negedge clk);
	            s_axi_rready = 1'b1;
	            @(posedge clk);
	            @(negedge clk);
	            s_axi_rready = 1'b0;
	        end
	    endtask

    task axi_read_together;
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
            data = s_axi_rdata;
            if (s_axi_rresp != 2'b00) begin
                $display("FAIL: read RRESP %0d", s_axi_rresp);
                $fatal(1);
            end
            @(posedge clk);
            @(negedge clk);
            s_axi_rready = 1'b0;
        end
    endtask

    always @(posedge clk) begin
        if (rst_n && tx_valid) begin
            case (tx_count)
                0: if (tx_data != "A") begin $display("FAIL: tx[0]=%c", tx_data); $fatal(1); end
                1: if (tx_data != "B") begin $display("FAIL: tx[1]=%c", tx_data); $fatal(1); end
                2: if (tx_data != "C") begin $display("FAIL: tx[2]=%c", tx_data); $fatal(1); end
                default: begin $display("FAIL: extra tx=%c", tx_data); $fatal(1); end
            endcase
            tx_count <= tx_count + 1;
        end
    end

	    initial begin
	        repeat (200) @(posedge clk);
	        $display("FAIL: AXI UART smoke timed out");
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
        rx_valid = 1'b0;
        rx_data = 8'b0;
        rx_error = 1'b0;
        tx_count = 0;
        status_value = 32'b0;
        rx_value = 32'b0;

        rst_n = 1'b0;
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        @(posedge clk);

        axi_write_split_w_first(32'h0000_0000, 32'h0000_0041);
        axi_write_split_aw_first(32'h0000_0000, 32'h0000_0042);
        axi_write_together(32'h0000_0000, 32'h0000_0043);
        axi_read_status_stall(status_value);

        if (status_value[7:0] != 8'h60) begin
            $display("FAIL: status=0x%08x", status_value);
            $fatal(1);
        end
        if (clks_per_bit != 16'd432) begin
            $display("FAIL: clks_per_bit=%0d", clks_per_bit);
            $fatal(1);
        end

        @(negedge clk);
        rx_data = 8'h5a;
        rx_valid = 1'b1;
        @(posedge clk);
        @(negedge clk);
        rx_valid = 1'b0;

        axi_read_together(32'h0000_0014, status_value);
        if (status_value[7:0] != 8'h61) begin
            $display("FAIL: rx status=0x%08x", status_value);
            $fatal(1);
        end
        axi_read_together(32'h0000_0000, rx_value);
        if (rx_value != 32'h0000_005a) begin
            $display("FAIL: rx data=0x%08x", rx_value);
            $fatal(1);
        end
        axi_read_together(32'h0000_0014, status_value);
        if (status_value[7:0] != 8'h60) begin
            $display("FAIL: post-rx status=0x%08x", status_value);
            $fatal(1);
        end
        if (tx_count != 3) begin
            $display("FAIL: tx_count=%0d", tx_count);
            $fatal(1);
        end

        $display("PASS: AXI UART split/stall/back-to-back smoke");
        $finish;
    end
endmodule

`default_nettype wire
