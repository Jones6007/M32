`default_nettype none

module tb_m32_axi_subsystem;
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

    wire [31:0] m0_axi_awaddr;
    wire        m0_axi_awvalid;
    wire        m0_axi_awready;
    wire [31:0] m0_axi_wdata;
    wire [3:0]  m0_axi_wstrb;
    wire        m0_axi_wvalid;
    wire        m0_axi_wready;
    wire [1:0]  m0_axi_bresp;
    wire        m0_axi_bvalid;
    wire        m0_axi_bready;
    wire [31:0] m0_axi_araddr;
    wire        m0_axi_arvalid;
    wire        m0_axi_arready;
    wire [31:0] m0_axi_rdata;
    wire [1:0]  m0_axi_rresp;
    wire        m0_axi_rvalid;
    wire        m0_axi_rready;

    wire [31:0] m1_axi_awaddr;
    wire        m1_axi_awvalid;
    wire        m1_axi_awready;
    wire [31:0] m1_axi_wdata;
    wire [3:0]  m1_axi_wstrb;
    wire        m1_axi_wvalid;
    wire        m1_axi_wready;
    wire [1:0]  m1_axi_bresp;
    wire        m1_axi_bvalid;
    wire        m1_axi_bready;
    wire [31:0] m1_axi_araddr;
    wire        m1_axi_arvalid;
    wire        m1_axi_arready;
    wire [31:0] m1_axi_rdata;
    wire [1:0]  m1_axi_rresp;
    wire        m1_axi_rvalid;
    wire        m1_axi_rready;

    wire        tx_valid;
    wire [7:0]  tx_data;
    wire        unused_uart_irq;
    wire [15:0] unused_uart_clks_per_bit;
    integer tx_count;
    reg [31:0] read_value;
    reg [1:0]  resp_value;

    m32_axi_interconnect_2x1 dut (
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
        .m0_axi_awaddr(m0_axi_awaddr),
        .m0_axi_awvalid(m0_axi_awvalid),
        .m0_axi_awready(m0_axi_awready),
        .m0_axi_wdata(m0_axi_wdata),
        .m0_axi_wstrb(m0_axi_wstrb),
        .m0_axi_wvalid(m0_axi_wvalid),
        .m0_axi_wready(m0_axi_wready),
        .m0_axi_bresp(m0_axi_bresp),
        .m0_axi_bvalid(m0_axi_bvalid),
        .m0_axi_bready(m0_axi_bready),
        .m0_axi_araddr(m0_axi_araddr),
        .m0_axi_arvalid(m0_axi_arvalid),
        .m0_axi_arready(m0_axi_arready),
        .m0_axi_rdata(m0_axi_rdata),
        .m0_axi_rresp(m0_axi_rresp),
        .m0_axi_rvalid(m0_axi_rvalid),
        .m0_axi_rready(m0_axi_rready),
        .m1_axi_awaddr(m1_axi_awaddr),
        .m1_axi_awvalid(m1_axi_awvalid),
        .m1_axi_awready(m1_axi_awready),
        .m1_axi_wdata(m1_axi_wdata),
        .m1_axi_wstrb(m1_axi_wstrb),
        .m1_axi_wvalid(m1_axi_wvalid),
        .m1_axi_wready(m1_axi_wready),
        .m1_axi_bresp(m1_axi_bresp),
        .m1_axi_bvalid(m1_axi_bvalid),
        .m1_axi_bready(m1_axi_bready),
        .m1_axi_araddr(m1_axi_araddr),
        .m1_axi_arvalid(m1_axi_arvalid),
        .m1_axi_arready(m1_axi_arready),
        .m1_axi_rdata(m1_axi_rdata),
        .m1_axi_rresp(m1_axi_rresp),
        .m1_axi_rvalid(m1_axi_rvalid),
        .m1_axi_rready(m1_axi_rready)
    );

    m32_axi_bram #(
        .MEM_WORDS(1024),
        .MEM_ADDR_MSB(11)
    ) bram (
        .clk(clk),
        .rst_n(rst_n),
        .s_axi_awaddr(m0_axi_awaddr),
        .s_axi_awvalid(m0_axi_awvalid),
        .s_axi_awready(m0_axi_awready),
        .s_axi_wdata(m0_axi_wdata),
        .s_axi_wstrb(m0_axi_wstrb),
        .s_axi_wvalid(m0_axi_wvalid),
        .s_axi_wready(m0_axi_wready),
        .s_axi_bresp(m0_axi_bresp),
        .s_axi_bvalid(m0_axi_bvalid),
        .s_axi_bready(m0_axi_bready),
        .s_axi_araddr(m0_axi_araddr),
        .s_axi_arvalid(m0_axi_arvalid),
        .s_axi_arready(m0_axi_arready),
        .s_axi_rdata(m0_axi_rdata),
        .s_axi_rresp(m0_axi_rresp),
        .s_axi_rvalid(m0_axi_rvalid),
        .s_axi_rready(m0_axi_rready)
    );

    m32_uart_axi uart (
        .clk(clk),
        .rst_n(rst_n),
        .s_axi_awaddr(m1_axi_awaddr),
        .s_axi_awvalid(m1_axi_awvalid),
        .s_axi_awready(m1_axi_awready),
        .s_axi_wdata(m1_axi_wdata),
        .s_axi_wstrb(m1_axi_wstrb),
        .s_axi_wvalid(m1_axi_wvalid),
        .s_axi_wready(m1_axi_wready),
        .s_axi_bresp(m1_axi_bresp),
        .s_axi_bvalid(m1_axi_bvalid),
        .s_axi_bready(m1_axi_bready),
        .s_axi_araddr(m1_axi_araddr),
        .s_axi_arvalid(m1_axi_arvalid),
        .s_axi_arready(m1_axi_arready),
        .s_axi_rdata(m1_axi_rdata),
        .s_axi_rresp(m1_axi_rresp),
        .s_axi_rvalid(m1_axi_rvalid),
        .s_axi_rready(m1_axi_rready),
        .rx_valid(1'b0),
        .rx_data(8'b0),
        .rx_error(1'b0),
        .tx_ready(1'b1),
        .tx_valid(tx_valid),
        .tx_data(tx_data),
        .irq(unused_uart_irq),
        .clks_per_bit(unused_uart_clks_per_bit)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    task axi_write_split_w_first;
        input [31:0] addr;
        input [31:0] data;
        input [3:0] strb;
        output [1:0] resp;
        begin
            @(negedge clk);
            s_axi_wdata = data;
            s_axi_wstrb = strb;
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
                $display("FAIL: subsystem expected BVALID while BREADY stalled");
                $fatal(1);
            end
            resp = s_axi_bresp;
            @(negedge clk);
            s_axi_bready = 1'b1;
            while (!s_axi_bvalid) @(negedge clk);
            @(posedge clk);
            @(negedge clk);
            s_axi_bready = 1'b0;
        end
    endtask

    task axi_write_together;
        input [31:0] addr;
        input [31:0] data;
        input [3:0] strb;
        output [1:0] resp;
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
            resp = s_axi_bresp;
            @(posedge clk);
            @(negedge clk);
            s_axi_bready = 1'b0;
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
            while (!s_axi_bvalid) @(negedge clk);
            if (s_axi_bresp != 2'b00) begin
                $display("FAIL: subsystem back-to-back write[0] BRESP=%0d", s_axi_bresp);
                $fatal(1);
            end
            s_axi_awaddr = addr1;
            s_axi_wdata = data1;
            if (!(s_axi_awready && s_axi_wready)) begin
                $display("FAIL: expected subsystem AWREADY/WREADY during BVALID/BREADY");
                $fatal(1);
            end
            @(posedge clk);

            @(negedge clk);
            while (!s_axi_bvalid) @(negedge clk);
            if (s_axi_bresp != 2'b00) begin
                $display("FAIL: subsystem back-to-back write[1] BRESP=%0d", s_axi_bresp);
                $fatal(1);
            end
            s_axi_awvalid = 1'b0;
            s_axi_wvalid = 1'b0;
            @(posedge clk);
            @(negedge clk);
            s_axi_bready = 1'b0;
        end
    endtask

    task axi_read;
        input [31:0] addr;
        output [31:0] data;
        output [1:0] resp;
        begin
            @(negedge clk);
            s_axi_araddr = addr;
            s_axi_arvalid = 1'b1;
            while (!s_axi_arready) @(negedge clk);
            @(posedge clk);
            @(negedge clk);
            s_axi_arvalid = 1'b0;
            s_axi_rready = 1'b0;
            repeat (2) @(posedge clk);
            if (!s_axi_rvalid) begin
                $display("FAIL: subsystem expected RVALID while RREADY stalled");
                $fatal(1);
            end
            data = s_axi_rdata;
            resp = s_axi_rresp;
            @(negedge clk);
            s_axi_rready = 1'b1;
            @(posedge clk);
            @(negedge clk);
            s_axi_rready = 1'b0;
        end
    endtask

    task axi_read_pair_back_to_back;
        input [31:0] addr0;
        input [31:0] addr1;
        input [31:0] expect0;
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
                $display("FAIL: back-to-back read[0] data=0x%08x resp=%0d valid=%0d",
                         s_axi_rdata, s_axi_rresp, s_axi_rvalid);
                $fatal(1);
            end
            s_axi_araddr = addr1;
            if (!s_axi_arready) begin
                $display("FAIL: expected ARREADY during RVALID/RREADY for back-to-back read");
                $fatal(1);
            end
            @(posedge clk);

            @(negedge clk);
            if (!s_axi_rvalid || (s_axi_rresp != 2'b00) || (s_axi_rdata != expect1)) begin
                $display("FAIL: back-to-back read[1] data=0x%08x resp=%0d valid=%0d",
                         s_axi_rdata, s_axi_rresp, s_axi_rvalid);
                $fatal(1);
            end
            s_axi_arvalid = 1'b0;
            @(posedge clk);
            @(negedge clk);
            s_axi_rready = 1'b0;
        end
    endtask

    always @(posedge clk) begin
        if (rst_n && tx_valid) begin
            if ((tx_count != 0) || (tx_data != "Z")) begin
                $display("FAIL: unexpected subsystem UART tx count=%0d data=%c", tx_count, tx_data);
                $fatal(1);
            end
            tx_count <= tx_count + 1;
        end
    end

    initial begin
        repeat (400) @(posedge clk);
        $display("FAIL: AXI subsystem smoke timed out");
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
        tx_count = 0;
        read_value = 32'b0;
        resp_value = 2'b00;

        rst_n = 1'b0;
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        @(posedge clk);

        axi_write_split_w_first(32'h0000_0020, 32'hdead_beef, 4'b1111, resp_value);
        if (resp_value != 2'b00) begin
            $display("FAIL: BRAM full write BRESP=%0d", resp_value);
            $fatal(1);
        end
        axi_write_together(32'h0000_0020, 32'h0000_aa00, 4'b0010, resp_value);
        if (resp_value != 2'b00) begin
            $display("FAIL: BRAM byte write BRESP=%0d", resp_value);
            $fatal(1);
        end
        axi_read(32'h0000_0020, read_value, resp_value);
        if ((resp_value != 2'b00) || (read_value != 32'hdead_aaef)) begin
            $display("FAIL: BRAM read data=0x%08x resp=%0d", read_value, resp_value);
            $fatal(1);
        end

        axi_write_together(32'h0000_0024, 32'h1111_2222, 4'b1111, resp_value);
        if (resp_value != 2'b00) begin
            $display("FAIL: BRAM b2b seed write[0] BRESP=%0d", resp_value);
            $fatal(1);
        end
        axi_write_together(32'h0000_0028, 32'h3333_4444, 4'b1111, resp_value);
        if (resp_value != 2'b00) begin
            $display("FAIL: BRAM b2b seed write[1] BRESP=%0d", resp_value);
            $fatal(1);
        end
        axi_read_pair_back_to_back(32'h0000_0024, 32'h0000_0028, 32'h1111_2222, 32'h3333_4444);

        axi_write_pair_back_to_back(32'h0000_002c, 32'h5555_6666,
                                    32'h0000_0030, 32'h7777_8888);
        axi_read(32'h0000_002c, read_value, resp_value);
        if ((resp_value != 2'b00) || (read_value != 32'h5555_6666)) begin
            $display("FAIL: subsystem b2b write readback[0] data=0x%08x resp=%0d",
                     read_value, resp_value);
            $fatal(1);
        end
        axi_read(32'h0000_0030, read_value, resp_value);
        if ((resp_value != 2'b00) || (read_value != 32'h7777_8888)) begin
            $display("FAIL: subsystem b2b write readback[1] data=0x%08x resp=%0d",
                     read_value, resp_value);
            $fatal(1);
        end

        axi_write_together(32'h1000_0000, 32'h0000_005a, 4'b0001, resp_value);
        if (resp_value != 2'b00) begin
            $display("FAIL: UART write BRESP=%0d", resp_value);
            $fatal(1);
        end
        repeat (2) @(posedge clk);
        if (tx_count != 1) begin
            $display("FAIL: subsystem UART tx_count=%0d", tx_count);
            $fatal(1);
        end

        axi_read(32'h2000_0000, read_value, resp_value);
        if ((resp_value != 2'b11) || (read_value != 32'b0)) begin
            $display("FAIL: unmapped read data=0x%08x resp=%0d", read_value, resp_value);
            $fatal(1);
        end
        axi_write_together(32'h2000_0000, 32'h1234_5678, 4'b1111, resp_value);
        if (resp_value != 2'b11) begin
            $display("FAIL: unmapped write BRESP=%0d", resp_value);
            $fatal(1);
        end

        $display("PASS: AXI BRAM/UART interconnect smoke");
        $finish;
    end
endmodule

`default_nettype wire
