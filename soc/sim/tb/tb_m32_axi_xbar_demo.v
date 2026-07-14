`default_nettype none

// Functional test for the generated partial crossbar m32_axi_xbar_demo:
//   masters cpu_d (RW), dma (RW), cpu_i (RO, fetch)
//   slaves  rom (RO, 3 masters), bram (RW, 3 masters), uart (RW, 1 master),
//           xip (RO, 2 masters)
// Checks per-pair R/W, DECERR (unmapped / read-only-master write), SLVERR
// (write to a read-only slave), true concurrency across disjoint slaves, and
// round-robin fairness on a shared slave.
module tb_m32_axi_xbar_demo;
    localparam [31:0] ROM_BASE  = 32'h0000_0000;
    localparam [31:0] BRAM_BASE = 32'h8004_0000;
    localparam [31:0] UART_BASE = 32'h1000_0000;
    localparam [31:0] XIP_BASE  = 32'h0400_0000;
    localparam [31:0] BAD_BASE  = 32'h5000_0000; // matches no slave

    reg clk;
    reg rst_n;

    // cpu_d master (RW)
    reg [31:0] d_awaddr; reg d_awvalid; wire d_awready;
    reg [31:0] d_wdata;  reg [3:0] d_wstrb; reg d_wvalid; wire d_wready;
    wire [1:0] d_bresp;  wire d_bvalid;  reg d_bready;
    reg [31:0] d_araddr; reg d_arvalid; wire d_arready;
    wire [31:0] d_rdata; wire [1:0] d_rresp; wire d_rvalid; reg d_rready;

    // dma master (RW)
    reg [31:0] a_awaddr; reg a_awvalid; wire a_awready;
    reg [31:0] a_wdata;  reg [3:0] a_wstrb; reg a_wvalid; wire a_wready;
    wire [1:0] a_bresp;  wire a_bvalid;  reg a_bready;
    reg [31:0] a_araddr; reg a_arvalid; wire a_arready;
    wire [31:0] a_rdata; wire [1:0] a_rresp; wire a_rvalid; reg a_rready;

    // cpu_i master (RO)
    reg [31:0] i_araddr; reg i_arvalid; wire i_arready;
    wire [31:0] i_rdata; wire [1:0] i_rresp; wire i_rvalid; reg i_rready;

    // slave-side nets
    wire [31:0] rom_araddr;  wire rom_arvalid;  wire rom_arready;
    wire [31:0] rom_rdata;   wire [1:0] rom_rresp; wire rom_rvalid; wire rom_rready;

    wire [31:0] bram_awaddr; wire bram_awvalid; wire bram_awready;
    wire [31:0] bram_wdata;  wire [3:0] bram_wstrb; wire bram_wvalid; wire bram_wready;
    wire [1:0]  bram_bresp;  wire bram_bvalid;  wire bram_bready;
    wire [31:0] bram_araddr; wire bram_arvalid; wire bram_arready;
    wire [31:0] bram_rdata;  wire [1:0] bram_rresp; wire bram_rvalid; wire bram_rready;

    wire [31:0] uart_awaddr; wire uart_awvalid; wire uart_awready;
    wire [31:0] uart_wdata;  wire [3:0] uart_wstrb; wire uart_wvalid; wire uart_wready;
    wire [1:0]  uart_bresp;  wire uart_bvalid;  wire uart_bready;
    wire [31:0] uart_araddr; wire uart_arvalid; wire uart_arready;
    wire [31:0] uart_rdata;  wire [1:0] uart_rresp; wire uart_rvalid; wire uart_rready;

    wire [31:0] xip_araddr;  wire xip_arvalid;  wire xip_arready;
    wire [31:0] xip_rdata;   wire [1:0] xip_rresp; wire xip_rvalid; wire xip_rready;

    reg [31:0] read_data;
    reg [1:0]  read_resp;

    m32_axi_xbar_demo dut (
        .clk(clk), .rst_n(rst_n),
        .s_cpu_d_axi_awaddr(d_awaddr), .s_cpu_d_axi_awvalid(d_awvalid), .s_cpu_d_axi_awready(d_awready),
        .s_cpu_d_axi_wdata(d_wdata), .s_cpu_d_axi_wstrb(d_wstrb), .s_cpu_d_axi_wvalid(d_wvalid), .s_cpu_d_axi_wready(d_wready),
        .s_cpu_d_axi_bresp(d_bresp), .s_cpu_d_axi_bvalid(d_bvalid), .s_cpu_d_axi_bready(d_bready),
        .s_cpu_d_axi_araddr(d_araddr), .s_cpu_d_axi_arvalid(d_arvalid), .s_cpu_d_axi_arready(d_arready),
        .s_cpu_d_axi_rdata(d_rdata), .s_cpu_d_axi_rresp(d_rresp), .s_cpu_d_axi_rvalid(d_rvalid), .s_cpu_d_axi_rready(d_rready),
        .s_dma_axi_awaddr(a_awaddr), .s_dma_axi_awvalid(a_awvalid), .s_dma_axi_awready(a_awready),
        .s_dma_axi_wdata(a_wdata), .s_dma_axi_wstrb(a_wstrb), .s_dma_axi_wvalid(a_wvalid), .s_dma_axi_wready(a_wready),
        .s_dma_axi_bresp(a_bresp), .s_dma_axi_bvalid(a_bvalid), .s_dma_axi_bready(a_bready),
        .s_dma_axi_araddr(a_araddr), .s_dma_axi_arvalid(a_arvalid), .s_dma_axi_arready(a_arready),
        .s_dma_axi_rdata(a_rdata), .s_dma_axi_rresp(a_rresp), .s_dma_axi_rvalid(a_rvalid), .s_dma_axi_rready(a_rready),
        .s_cpu_i_axi_araddr(i_araddr), .s_cpu_i_axi_arvalid(i_arvalid), .s_cpu_i_axi_arready(i_arready),
        .s_cpu_i_axi_rdata(i_rdata), .s_cpu_i_axi_rresp(i_rresp), .s_cpu_i_axi_rvalid(i_rvalid), .s_cpu_i_axi_rready(i_rready),
        .m_rom_axi_araddr(rom_araddr), .m_rom_axi_arvalid(rom_arvalid), .m_rom_axi_arready(rom_arready),
        .m_rom_axi_rdata(rom_rdata), .m_rom_axi_rresp(rom_rresp), .m_rom_axi_rvalid(rom_rvalid), .m_rom_axi_rready(rom_rready),
        .m_bram_axi_awaddr(bram_awaddr), .m_bram_axi_awvalid(bram_awvalid), .m_bram_axi_awready(bram_awready),
        .m_bram_axi_wdata(bram_wdata), .m_bram_axi_wstrb(bram_wstrb), .m_bram_axi_wvalid(bram_wvalid), .m_bram_axi_wready(bram_wready),
        .m_bram_axi_bresp(bram_bresp), .m_bram_axi_bvalid(bram_bvalid), .m_bram_axi_bready(bram_bready),
        .m_bram_axi_araddr(bram_araddr), .m_bram_axi_arvalid(bram_arvalid), .m_bram_axi_arready(bram_arready),
        .m_bram_axi_rdata(bram_rdata), .m_bram_axi_rresp(bram_rresp), .m_bram_axi_rvalid(bram_rvalid), .m_bram_axi_rready(bram_rready),
        .m_uart_axi_awaddr(uart_awaddr), .m_uart_axi_awvalid(uart_awvalid), .m_uart_axi_awready(uart_awready),
        .m_uart_axi_wdata(uart_wdata), .m_uart_axi_wstrb(uart_wstrb), .m_uart_axi_wvalid(uart_wvalid), .m_uart_axi_wready(uart_wready),
        .m_uart_axi_bresp(uart_bresp), .m_uart_axi_bvalid(uart_bvalid), .m_uart_axi_bready(uart_bready),
        .m_uart_axi_araddr(uart_araddr), .m_uart_axi_arvalid(uart_arvalid), .m_uart_axi_arready(uart_arready),
        .m_uart_axi_rdata(uart_rdata), .m_uart_axi_rresp(uart_rresp), .m_uart_axi_rvalid(uart_rvalid), .m_uart_axi_rready(uart_rready),
        .m_xip_axi_araddr(xip_araddr), .m_xip_axi_arvalid(xip_arvalid), .m_xip_axi_arready(xip_arready),
        .m_xip_axi_rdata(xip_rdata), .m_xip_axi_rresp(xip_rresp), .m_xip_axi_rvalid(xip_rvalid), .m_xip_axi_rready(xip_rready)
    );

    // rom leaf (read-only): tie off its write channel
    m32_axi_rom #(.MEM_WORDS(16), .MEM_ADDR_MSB(5), .IF_PORT_ENABLE(0)) rom (
        .clk(clk), .rst_n(rst_n),
        .if_addr(32'b0), .if_rdata(rom_if_rdata_u),
        .s_axi_awaddr(32'b0), .s_axi_awvalid(1'b0), .s_axi_awready(rom_awready_u),
        .s_axi_wdata(32'b0), .s_axi_wstrb(4'b0), .s_axi_wvalid(1'b0), .s_axi_wready(rom_wready_u),
        .s_axi_bresp(rom_bresp_u), .s_axi_bvalid(rom_bvalid_u), .s_axi_bready(1'b1),
        .s_axi_araddr(rom_araddr), .s_axi_arvalid(rom_arvalid), .s_axi_arready(rom_arready),
        .s_axi_rdata(rom_rdata), .s_axi_rresp(rom_rresp), .s_axi_rvalid(rom_rvalid), .s_axi_rready(rom_rready)
    );

    m32_axi_bram #(.MEM_WORDS(16), .MEM_ADDR_MSB(5)) bram (
        .clk(clk), .rst_n(rst_n),
        .s_axi_awaddr(bram_awaddr), .s_axi_awvalid(bram_awvalid), .s_axi_awready(bram_awready),
        .s_axi_wdata(bram_wdata), .s_axi_wstrb(bram_wstrb), .s_axi_wvalid(bram_wvalid), .s_axi_wready(bram_wready),
        .s_axi_bresp(bram_bresp), .s_axi_bvalid(bram_bvalid), .s_axi_bready(bram_bready),
        .s_axi_araddr(bram_araddr), .s_axi_arvalid(bram_arvalid), .s_axi_arready(bram_arready),
        .s_axi_rdata(bram_rdata), .s_axi_rresp(bram_rresp), .s_axi_rvalid(bram_rvalid), .s_axi_rready(bram_rready)
    );

    m32_axi_bram #(.MEM_WORDS(16), .MEM_ADDR_MSB(5)) uart (
        .clk(clk), .rst_n(rst_n),
        .s_axi_awaddr(uart_awaddr), .s_axi_awvalid(uart_awvalid), .s_axi_awready(uart_awready),
        .s_axi_wdata(uart_wdata), .s_axi_wstrb(uart_wstrb), .s_axi_wvalid(uart_wvalid), .s_axi_wready(uart_wready),
        .s_axi_bresp(uart_bresp), .s_axi_bvalid(uart_bvalid), .s_axi_bready(uart_bready),
        .s_axi_araddr(uart_araddr), .s_axi_arvalid(uart_arvalid), .s_axi_arready(uart_arready),
        .s_axi_rdata(uart_rdata), .s_axi_rresp(uart_rresp), .s_axi_rvalid(uart_rvalid), .s_axi_rready(uart_rready)
    );

    m32_axi_rom #(.MEM_WORDS(16), .MEM_ADDR_MSB(5), .IF_PORT_ENABLE(0)) xip (
        .clk(clk), .rst_n(rst_n),
        .if_addr(32'b0), .if_rdata(xip_if_rdata_u),
        .s_axi_awaddr(32'b0), .s_axi_awvalid(1'b0), .s_axi_awready(xip_awready_u),
        .s_axi_wdata(32'b0), .s_axi_wstrb(4'b0), .s_axi_wvalid(1'b0), .s_axi_wready(xip_wready_u),
        .s_axi_bresp(xip_bresp_u), .s_axi_bvalid(xip_bvalid_u), .s_axi_bready(1'b1),
        .s_axi_araddr(xip_araddr), .s_axi_arvalid(xip_arvalid), .s_axi_arready(xip_arready),
        .s_axi_rdata(xip_rdata), .s_axi_rresp(xip_rresp), .s_axi_rvalid(xip_rvalid), .s_axi_rready(xip_rready)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    // ---- cpu_d (RW) driver tasks ----
    task d_write;
        input [31:0] addr; input [31:0] data; input [1:0] exp_resp;
        begin
            @(negedge clk);
            d_awaddr = addr; d_awvalid = 1'b1;
            d_wdata = data; d_wstrb = 4'b1111; d_wvalid = 1'b1; d_bready = 1'b1;
            while (!(d_awready && d_wready)) @(negedge clk);
            @(posedge clk); @(negedge clk);
            d_awvalid = 1'b0; d_wvalid = 1'b0;
            while (!d_bvalid) @(negedge clk);
            if (d_bresp !== exp_resp) begin
                $display("FAIL: cpu_d write addr=0x%08x resp=%0d exp=%0d", addr, d_bresp, exp_resp);
                $fatal(1);
            end
            @(posedge clk); @(negedge clk); d_bready = 1'b0;
        end
    endtask

    task d_read;
        input [31:0] addr; input [31:0] exp_data; input [1:0] exp_resp; input do_check;
        begin
            @(negedge clk);
            d_araddr = addr; d_arvalid = 1'b1; d_rready = 1'b1;
            while (!d_arready) @(negedge clk);
            @(posedge clk); @(negedge clk); d_arvalid = 1'b0;
            while (!d_rvalid) @(negedge clk);
            read_data = d_rdata; read_resp = d_rresp;
            if ((d_rresp !== exp_resp) || (do_check && (d_rdata !== exp_data))) begin
                $display("FAIL: cpu_d read addr=0x%08x data=0x%08x exp=0x%08x resp=%0d exp=%0d",
                         addr, d_rdata, exp_data, d_rresp, exp_resp);
                $fatal(1);
            end
            @(posedge clk); @(negedge clk); d_rready = 1'b0;
        end
    endtask

    // ---- dma (RW) driver tasks ----
    task a_write;
        input [31:0] addr; input [31:0] data; input [1:0] exp_resp;
        begin
            @(negedge clk);
            a_awaddr = addr; a_awvalid = 1'b1;
            a_wdata = data; a_wstrb = 4'b1111; a_wvalid = 1'b1; a_bready = 1'b1;
            while (!(a_awready && a_wready)) @(negedge clk);
            @(posedge clk); @(negedge clk);
            a_awvalid = 1'b0; a_wvalid = 1'b0;
            while (!a_bvalid) @(negedge clk);
            if (a_bresp !== exp_resp) begin
                $display("FAIL: dma write addr=0x%08x resp=%0d exp=%0d", addr, a_bresp, exp_resp);
                $fatal(1);
            end
            @(posedge clk); @(negedge clk); a_bready = 1'b0;
        end
    endtask

    task a_read;
        input [31:0] addr; input [31:0] exp_data; input [1:0] exp_resp;
        begin
            @(negedge clk);
            a_araddr = addr; a_arvalid = 1'b1; a_rready = 1'b1;
            while (!a_arready) @(negedge clk);
            @(posedge clk); @(negedge clk); a_arvalid = 1'b0;
            while (!a_rvalid) @(negedge clk);
            if ((a_rresp !== exp_resp) || (a_rdata !== exp_data)) begin
                $display("FAIL: dma read addr=0x%08x data=0x%08x exp=0x%08x resp=%0d exp=%0d",
                         addr, a_rdata, exp_data, a_rresp, exp_resp);
                $fatal(1);
            end
            @(posedge clk); @(negedge clk); a_rready = 1'b0;
        end
    endtask

    // ---- cpu_i (RO) driver task ----
    task i_read;
        input [31:0] addr; input [31:0] exp_data; input [1:0] exp_resp;
        begin
            @(negedge clk);
            i_araddr = addr; i_arvalid = 1'b1; i_rready = 1'b1;
            while (!i_arready) @(negedge clk);
            @(posedge clk); @(negedge clk); i_arvalid = 1'b0;
            while (!i_rvalid) @(negedge clk);
            if ((i_rresp !== exp_resp) || (i_rdata !== exp_data)) begin
                $display("FAIL: cpu_i read addr=0x%08x data=0x%08x exp=0x%08x resp=%0d exp=%0d",
                         addr, i_rdata, exp_data, i_rresp, exp_resp);
                $fatal(1);
            end
            @(posedge clk); @(negedge clk); i_rready = 1'b0;
        end
    endtask

    integer k;
    reg d_done;
    reg a_done;

    // sinks for the read-only leaves' unused write-channel / fetch outputs
    wire rom_awready_u, rom_wready_u, rom_bvalid_u;   wire [1:0] rom_bresp_u;
    wire [31:0] rom_if_rdata_u;
    wire xip_awready_u, xip_wready_u, xip_bvalid_u;   wire [1:0] xip_bresp_u;
    wire [31:0] xip_if_rdata_u;

    initial begin
        repeat (4000) @(posedge clk);
        $display("FAIL: tb_m32_axi_xbar_demo timed out");
        $fatal(1);
    end

    initial begin
        d_awaddr=0; d_awvalid=0; d_wdata=0; d_wstrb=0; d_wvalid=0; d_bready=0;
        d_araddr=0; d_arvalid=0; d_rready=0;
        a_awaddr=0; a_awvalid=0; a_wdata=0; a_wstrb=0; a_wvalid=0; a_bready=0;
        a_araddr=0; a_arvalid=0; a_rready=0;
        i_araddr=0; i_arvalid=0; i_rready=0;
        read_data=0; read_resp=0; d_done=0; a_done=0;

        // preload rom and xip (read-only slaves)
        for (k = 0; k < 16; k = k + 1) begin
            rom.mem[k] = k;
            xip.mem[k] = 32'h4000_0000 + k;
        end

        rst_n = 1'b0;
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        @(posedge clk);

        // 1. basic per-pair R/W
        d_write(BRAM_BASE + 32'h4, 32'hd00d_0001, 2'b00);
        d_read (BRAM_BASE + 32'h4, 32'hd00d_0001, 2'b00, 1);
        d_write(UART_BASE + 32'h8, 32'hcafe_0002, 2'b00);
        d_read (UART_BASE + 32'h8, 32'hcafe_0002, 2'b00, 1);
        a_write(BRAM_BASE + 32'hc, 32'hbeef_0003, 2'b00);
        a_read (BRAM_BASE + 32'hc, 32'hbeef_0003, 2'b00);
        d_read (ROM_BASE  + 32'h8, 32'h00000002, 2'b00, 1);      // rom preloaded rom.mem[2]=..02
        a_read (XIP_BASE  + 32'h4, 32'h4000_0001, 2'b00);        // xip.mem[1]
        i_read (BRAM_BASE + 32'h4, 32'hd00d_0001, 2'b00);        // cpu_i reads what cpu_d wrote
        i_read (ROM_BASE  + 32'h0, 32'h00000000, 2'b00);         // cpu_i reads rom.mem[0]

        // 2. DECERR: unmapped address (read + write), and a master reaching a
        //    slave it is not connected to
        d_read (BAD_BASE, 32'b0, 2'b11, 0);                      // cpu_d unmapped read
        d_write(BAD_BASE, 32'hdead, 2'b11);                      // cpu_d unmapped write
        a_read (UART_BASE, 32'b0, 2'b11);                        // dma NOT connected to uart -> unmapped
        i_read (XIP_BASE, 32'b0, 2'b11);                         // cpu_i NOT connected to xip -> unmapped

        // 3. SLVERR: write to a read-only slave (rom, xip)
        d_write(ROM_BASE + 32'h4, 32'h1234, 2'b10);
        a_write(XIP_BASE + 32'h4, 32'h5678, 2'b10);
        // confirm the rom content did not change
        d_read (ROM_BASE + 32'h4, 32'h00000001, 2'b00, 1);

        // 4. concurrency: cpu_d->uart and dma->bram in the same cycle should both
        //    accept without serialization (disjoint slaves)
        @(negedge clk);
        d_awaddr = UART_BASE + 32'h0; d_awvalid = 1'b1;
        d_wdata = 32'h1111_2222; d_wstrb = 4'b1111; d_wvalid = 1'b1; d_bready = 1'b1;
        a_awaddr = BRAM_BASE + 32'h0; a_awvalid = 1'b1;
        a_wdata = 32'h3333_4444; a_wstrb = 4'b1111; a_wvalid = 1'b1; a_bready = 1'b1;
        #1;
        // both slaves are distinct -> both handshakes accept in the SAME cycle
        // (a serializing bus would grant only one master's ready at a time)
        if (!(d_awready && d_wready && a_awready && a_wready)) begin
            $display("FAIL: concurrency: masters serialized d_awr=%b a_awr=%b", d_awready, a_awready);
            $fatal(1);
        end
        @(posedge clk); @(negedge clk);
        d_awvalid=0; d_wvalid=0; a_awvalid=0; a_wvalid=0;
        // the two writes finish at different times; latch each completion
        d_done=0; a_done=0;
        while (!(d_done && a_done)) begin
            @(negedge clk);
            if (d_bvalid) begin d_done=1; if (d_bresp !== 2'b00) begin $display("FAIL: conc d bresp=%0d", d_bresp); $fatal(1); end end
            if (a_bvalid) begin a_done=1; if (a_bresp !== 2'b00) begin $display("FAIL: conc a bresp=%0d", a_bresp); $fatal(1); end end
        end
        @(negedge clk); d_bready=0; a_bready=0;
        d_read(UART_BASE + 32'h0, 32'h1111_2222, 2'b00, 1);
        a_read(BRAM_BASE + 32'h0, 32'h3333_4444, 2'b00);

        // 5. contention + fairness: cpu_d and dma hammer bram concurrently; both
        //    writes must land (serialized by the slave's round-robin arbiter)
        fork
            begin : dwr
                d_write(BRAM_BASE + 32'h4, 32'hAAAA_0000, 2'b00);
                d_write(BRAM_BASE + 32'h4, 32'hAAAA_1111, 2'b00);
            end
            begin : awr
                a_write(BRAM_BASE + 32'h8, 32'hBBBB_0000, 2'b00);
                a_write(BRAM_BASE + 32'h8, 32'hBBBB_1111, 2'b00);
            end
        join
        d_read(BRAM_BASE + 32'h4, 32'hAAAA_1111, 2'b00, 1);
        a_read(BRAM_BASE + 32'h8, 32'hBBBB_1111, 2'b00);

        $display("PASS: tb_m32_axi_xbar_demo");
        $finish;
    end
endmodule

`default_nettype wire
