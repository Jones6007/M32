`default_nettype none

module tb_m32_gpio_axi;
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
    reg [7:0]  gpio_in;
    wire [7:0] gpio_out;
    wire [7:0] gpio_oe;
    wire        sim_pass_valid;
    wire [31:0] sim_pass_value;

    reg [31:0] read_value;
    reg        saw_pass;
    reg [31:0] pass_val;

    m32_gpio_axi #(
        .GPIO_WIDTH(8)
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
        .s_axi_rready(s_axi_rready),
        .gpio_in(gpio_in),
        .gpio_out(gpio_out),
        .gpio_oe(gpio_oe),
        .sim_pass_valid(sim_pass_valid),
        .sim_pass_value(sim_pass_value)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    // Capture the scratch-register pass/fail pulse (offset 0x10).
    always @(posedge clk) begin
        if (!rst_n) begin
            saw_pass <= 1'b0;
            pass_val <= 32'b0;
        end else if (sim_pass_valid) begin
            saw_pass <= 1'b1;
            pass_val <= sim_pass_value;
        end
    end

    task axi_write_together;
        input [31:0] addr;
        input [31:0] data;
        input [3:0]  strb;
        begin
            @(negedge clk);
            s_axi_awaddr = addr;
            s_axi_awvalid = 1'b1;
            s_axi_wdata = data;
            s_axi_wstrb = strb;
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

    task axi_write_split_aw_first;
        input [31:0] addr;
        input [31:0] data;
        input [3:0]  strb;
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
            s_axi_wstrb = strb;
            s_axi_wvalid = 1'b1;
            while (!s_axi_wready) @(negedge clk);
            @(posedge clk);
            @(negedge clk);
            s_axi_wvalid = 1'b0;
            s_axi_bready = 1'b1;
            while (!s_axi_bvalid) @(negedge clk);
            if (s_axi_bresp != 2'b00) begin
                $display("FAIL: split write BRESP %0d", s_axi_bresp);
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
            while (!s_axi_arready) @(negedge clk);
            @(posedge clk);
            @(negedge clk);
            s_axi_arvalid = 1'b0;
            s_axi_rready = 1'b1;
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

    initial begin
        repeat (200) @(posedge clk);
        $display("FAIL: AXI GPIO smoke timed out");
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
        gpio_in = 8'h00;
        read_value = 32'b0;
        saw_pass = 1'b0;
        pass_val = 32'b0;

        rst_n = 1'b0;
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        @(posedge clk);

        axi_write_together(32'h0000_0000, 32'h0000_00a5, 4'b0001);
        if (gpio_out != 8'ha5) begin
            $display("FAIL: gpio_out=%02x", gpio_out);
            $fatal(1);
        end
        axi_read(32'h0000_0000, read_value);
        if (read_value != 32'h0000_00a5) begin
            $display("FAIL: output readback=%08x", read_value);
            $fatal(1);
        end

        axi_write_split_aw_first(32'h0000_0004, 32'h0000_00ff, 4'b0001);
        if (gpio_oe != 8'hff) begin
            $display("FAIL: gpio_oe=%02x", gpio_oe);
            $fatal(1);
        end

        gpio_in = 8'h3c;
        repeat (3) @(posedge clk);
        axi_read(32'h0000_0008, read_value);
        if (read_value != 32'h0000_003c) begin
            $display("FAIL: input read=%08x", read_value);
            $fatal(1);
        end

        axi_write_together(32'h0000_0000, 32'h0000_5a00, 4'b0010);
        axi_read(32'h0000_0000, read_value);
        if (read_value != 32'h0000_5aa5) begin
            $display("FAIL: byte strobe readback=%08x", read_value);
            $fatal(1);
        end

        // sim pass/fail scratch register at offset 0x10: writing pulses
        // sim_pass_valid and latches the value; it also reads back.
        axi_write_together(32'h0000_0010, 32'hdead_beef, 4'b1111);
        if (!saw_pass || pass_val != 32'hdead_beef) begin
            $display("FAIL: scratch pass pulse saw=%0d val=%08x", saw_pass, pass_val);
            $fatal(1);
        end
        axi_read(32'h0000_0010, read_value);
        if (read_value != 32'hdead_beef) begin
            $display("FAIL: scratch readback=%08x", read_value);
            $fatal(1);
        end

        $display("PASS: AXI GPIO output/oe/input/scratch smoke");
        $finish;
    end
endmodule

`default_nettype wire
