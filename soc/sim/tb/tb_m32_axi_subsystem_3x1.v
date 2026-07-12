`default_nettype none

module tb_m32_axi_subsystem_3x1;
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

    wire [31:0] rom_axi_awaddr;
    wire        rom_axi_awvalid;
    wire        rom_axi_awready;
    wire [31:0] rom_axi_wdata;
    wire [3:0]  rom_axi_wstrb;
    wire        rom_axi_wvalid;
    wire        rom_axi_wready;
    wire [1:0]  rom_axi_bresp;
    wire        rom_axi_bvalid;
    wire        rom_axi_bready;
    wire [31:0] rom_axi_araddr;
    wire        rom_axi_arvalid;
    wire        rom_axi_arready;
    wire [31:0] rom_axi_rdata;
    wire [1:0]  rom_axi_rresp;
    wire        rom_axi_rvalid;
    wire        rom_axi_rready;

    wire [31:0] bram_axi_awaddr;
    wire        bram_axi_awvalid;
    wire        bram_axi_awready;
    wire [31:0] bram_axi_wdata;
    wire [3:0]  bram_axi_wstrb;
    wire        bram_axi_wvalid;
    wire        bram_axi_wready;
    wire [1:0]  bram_axi_bresp;
    wire        bram_axi_bvalid;
    wire        bram_axi_bready;
    wire [31:0] bram_axi_araddr;
    wire        bram_axi_arvalid;
    wire        bram_axi_arready;
    wire [31:0] bram_axi_rdata;
    wire [1:0]  bram_axi_rresp;
    wire        bram_axi_rvalid;
    wire        bram_axi_rready;

    wire [31:0] uart_axi_awaddr;
    wire        uart_axi_awvalid;
    wire        uart_axi_awready;
    wire [31:0] uart_axi_wdata;
    wire [3:0]  uart_axi_wstrb;
    wire        uart_axi_wvalid;
    wire        uart_axi_wready;
    wire [1:0]  uart_axi_bresp;
    wire        uart_axi_bvalid;
    wire        uart_axi_bready;
    wire [31:0] uart_axi_araddr;
    wire        uart_axi_arvalid;
    wire        uart_axi_arready;
    wire [31:0] uart_axi_rdata;
    wire [1:0]  uart_axi_rresp;
    wire        uart_axi_rvalid;
    wire        uart_axi_rready;
    /* verilator lint_off UNUSEDSIGNAL */
    wire [31:0] unused_rom_if_rdata;
    /* verilator lint_on UNUSEDSIGNAL */

    wire        tx_valid;
    wire [7:0]  tx_data;
    wire        unused_uart_irq;
    wire [15:0] unused_uart_clks_per_bit;
    integer tx_count;
    reg [31:0] read_value;
    reg [1:0]  resp_value;

    m32_axi_interconnect_3x1 dut (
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
        .m0_axi_awaddr(rom_axi_awaddr),
        .m0_axi_awvalid(rom_axi_awvalid),
        .m0_axi_awready(rom_axi_awready),
        .m0_axi_wdata(rom_axi_wdata),
        .m0_axi_wstrb(rom_axi_wstrb),
        .m0_axi_wvalid(rom_axi_wvalid),
        .m0_axi_wready(rom_axi_wready),
        .m0_axi_bresp(rom_axi_bresp),
        .m0_axi_bvalid(rom_axi_bvalid),
        .m0_axi_bready(rom_axi_bready),
        .m0_axi_araddr(rom_axi_araddr),
        .m0_axi_arvalid(rom_axi_arvalid),
        .m0_axi_arready(rom_axi_arready),
        .m0_axi_rdata(rom_axi_rdata),
        .m0_axi_rresp(rom_axi_rresp),
        .m0_axi_rvalid(rom_axi_rvalid),
        .m0_axi_rready(rom_axi_rready),
        .m1_axi_awaddr(bram_axi_awaddr),
        .m1_axi_awvalid(bram_axi_awvalid),
        .m1_axi_awready(bram_axi_awready),
        .m1_axi_wdata(bram_axi_wdata),
        .m1_axi_wstrb(bram_axi_wstrb),
        .m1_axi_wvalid(bram_axi_wvalid),
        .m1_axi_wready(bram_axi_wready),
        .m1_axi_bresp(bram_axi_bresp),
        .m1_axi_bvalid(bram_axi_bvalid),
        .m1_axi_bready(bram_axi_bready),
        .m1_axi_araddr(bram_axi_araddr),
        .m1_axi_arvalid(bram_axi_arvalid),
        .m1_axi_arready(bram_axi_arready),
        .m1_axi_rdata(bram_axi_rdata),
        .m1_axi_rresp(bram_axi_rresp),
        .m1_axi_rvalid(bram_axi_rvalid),
        .m1_axi_rready(bram_axi_rready),
        .m2_axi_awaddr(uart_axi_awaddr),
        .m2_axi_awvalid(uart_axi_awvalid),
        .m2_axi_awready(uart_axi_awready),
        .m2_axi_wdata(uart_axi_wdata),
        .m2_axi_wstrb(uart_axi_wstrb),
        .m2_axi_wvalid(uart_axi_wvalid),
        .m2_axi_wready(uart_axi_wready),
        .m2_axi_bresp(uart_axi_bresp),
        .m2_axi_bvalid(uart_axi_bvalid),
        .m2_axi_bready(uart_axi_bready),
        .m2_axi_araddr(uart_axi_araddr),
        .m2_axi_arvalid(uart_axi_arvalid),
        .m2_axi_arready(uart_axi_arready),
        .m2_axi_rdata(uart_axi_rdata),
        .m2_axi_rresp(uart_axi_rresp),
        .m2_axi_rvalid(uart_axi_rvalid),
        .m2_axi_rready(uart_axi_rready)
    );

    m32_axi_rom #(
        .MEM_WORDS(2048),
        .MEM_ADDR_MSB(12)
    ) rom (
        .clk(clk),
        .rst_n(rst_n),
        .if_addr(32'b0),
        .if_rdata(unused_rom_if_rdata),
        .s_axi_awaddr(rom_axi_awaddr),
        .s_axi_awvalid(rom_axi_awvalid),
        .s_axi_awready(rom_axi_awready),
        .s_axi_wdata(rom_axi_wdata),
        .s_axi_wstrb(rom_axi_wstrb),
        .s_axi_wvalid(rom_axi_wvalid),
        .s_axi_wready(rom_axi_wready),
        .s_axi_bresp(rom_axi_bresp),
        .s_axi_bvalid(rom_axi_bvalid),
        .s_axi_bready(rom_axi_bready),
        .s_axi_araddr(rom_axi_araddr),
        .s_axi_arvalid(rom_axi_arvalid),
        .s_axi_arready(rom_axi_arready),
        .s_axi_rdata(rom_axi_rdata),
        .s_axi_rresp(rom_axi_rresp),
        .s_axi_rvalid(rom_axi_rvalid),
        .s_axi_rready(rom_axi_rready)
    );

    m32_axi_bram #(
        .MEM_WORDS(1024),
        .MEM_ADDR_MSB(11)
    ) bram (
        .clk(clk),
        .rst_n(rst_n),
        .s_axi_awaddr(bram_axi_awaddr),
        .s_axi_awvalid(bram_axi_awvalid),
        .s_axi_awready(bram_axi_awready),
        .s_axi_wdata(bram_axi_wdata),
        .s_axi_wstrb(bram_axi_wstrb),
        .s_axi_wvalid(bram_axi_wvalid),
        .s_axi_wready(bram_axi_wready),
        .s_axi_bresp(bram_axi_bresp),
        .s_axi_bvalid(bram_axi_bvalid),
        .s_axi_bready(bram_axi_bready),
        .s_axi_araddr(bram_axi_araddr),
        .s_axi_arvalid(bram_axi_arvalid),
        .s_axi_arready(bram_axi_arready),
        .s_axi_rdata(bram_axi_rdata),
        .s_axi_rresp(bram_axi_rresp),
        .s_axi_rvalid(bram_axi_rvalid),
        .s_axi_rready(bram_axi_rready)
    );

    m32_uart_axi uart (
        .clk(clk),
        .rst_n(rst_n),
        .s_axi_awaddr(uart_axi_awaddr),
        .s_axi_awvalid(uart_axi_awvalid),
        .s_axi_awready(uart_axi_awready),
        .s_axi_wdata(uart_axi_wdata),
        .s_axi_wstrb(uart_axi_wstrb),
        .s_axi_wvalid(uart_axi_wvalid),
        .s_axi_wready(uart_axi_wready),
        .s_axi_bresp(uart_axi_bresp),
        .s_axi_bvalid(uart_axi_bvalid),
        .s_axi_bready(uart_axi_bready),
        .s_axi_araddr(uart_axi_araddr),
        .s_axi_arvalid(uart_axi_arvalid),
        .s_axi_arready(uart_axi_arready),
        .s_axi_rdata(uart_axi_rdata),
        .s_axi_rresp(uart_axi_rresp),
        .s_axi_rvalid(uart_axi_rvalid),
        .s_axi_rready(uart_axi_rready),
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

    task axi_write;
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
            s_axi_bready = 1'b1;
            while (!(s_axi_awready && s_axi_wready)) @(negedge clk);
            @(posedge clk);
            @(negedge clk);
            s_axi_awvalid = 1'b0;
            s_axi_wvalid = 1'b0;
            while (!s_axi_bvalid) @(negedge clk);
            resp = s_axi_bresp;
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
            s_axi_rready = 1'b1;
            while (!s_axi_arready) @(negedge clk);
            @(posedge clk);
            @(negedge clk);
            s_axi_arvalid = 1'b0;
            while (!s_axi_rvalid) @(negedge clk);
            data = s_axi_rdata;
            resp = s_axi_rresp;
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
                $display("FAIL: 3x1 read[0] data=0x%08x resp=%0d valid=%0d",
                         s_axi_rdata, s_axi_rresp, s_axi_rvalid);
                $fatal(1);
            end
            s_axi_araddr = addr1;
            if (!s_axi_arready) begin
                $display("FAIL: expected 3x1 ARREADY during RVALID/RREADY");
                $fatal(1);
            end
            @(posedge clk);

            @(negedge clk);
            if (!s_axi_rvalid || (s_axi_rresp != 2'b00) || (s_axi_rdata != expect1)) begin
                $display("FAIL: 3x1 read[1] data=0x%08x resp=%0d valid=%0d",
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
            if ((tx_count != 0) || (tx_data != "Y")) begin
                $display("FAIL: unexpected 3x1 UART tx count=%0d data=%c", tx_count, tx_data);
                $fatal(1);
            end
            tx_count <= tx_count + 1;
        end
    end

    initial begin
        repeat (500) @(posedge clk);
        $display("FAIL: AXI 3x1 subsystem smoke timed out");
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

        rom.mem[11'h000] = 32'h1111_2222;
        rom.mem[11'h001] = 32'h3333_4444;

        rst_n = 1'b0;
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        @(posedge clk);

        axi_read_pair_back_to_back(32'h0000_0000, 32'h0000_0004,
                                   32'h1111_2222, 32'h3333_4444);
        axi_write(32'h0000_0000, 32'hffff_ffff, 4'b1111, resp_value);
        if (resp_value != 2'b10) begin
            $display("FAIL: ROM write expected SLVERR, got %0d", resp_value);
            $fatal(1);
        end
        axi_read(32'h0000_0000, read_value, resp_value);
        if ((resp_value != 2'b00) || (read_value != 32'h1111_2222)) begin
            $display("FAIL: ROM readback data=0x%08x resp=%0d", read_value, resp_value);
            $fatal(1);
        end

        axi_write(32'h0001_0020, 32'ha5a5_5a5a, 4'b1111, resp_value);
        if (resp_value != 2'b00) begin
            $display("FAIL: BRAM write BRESP=%0d", resp_value);
            $fatal(1);
        end
        axi_read(32'h0001_0020, read_value, resp_value);
        if ((resp_value != 2'b00) || (read_value != 32'ha5a5_5a5a)) begin
            $display("FAIL: BRAM read data=0x%08x resp=%0d", read_value, resp_value);
            $fatal(1);
        end

        axi_write(32'h1000_0000, 32'h0000_0059, 4'b0001, resp_value);
        if (resp_value != 2'b00) begin
            $display("FAIL: UART write BRESP=%0d", resp_value);
            $fatal(1);
        end
        repeat (2) @(posedge clk);
        if (tx_count != 1) begin
            $display("FAIL: 3x1 UART tx_count=%0d", tx_count);
            $fatal(1);
        end

        axi_read(32'h2000_0000, read_value, resp_value);
        if ((resp_value != 2'b11) || (read_value != 32'b0)) begin
            $display("FAIL: unmapped read data=0x%08x resp=%0d", read_value, resp_value);
            $fatal(1);
        end
        axi_write(32'h2000_0000, 32'h1234_5678, 4'b1111, resp_value);
        if (resp_value != 2'b11) begin
            $display("FAIL: unmapped write BRESP=%0d", resp_value);
            $fatal(1);
        end

        $display("PASS: AXI ROM/BRAM/UART 3x1 interconnect smoke");
        $finish;
    end
endmodule

`default_nettype wire
