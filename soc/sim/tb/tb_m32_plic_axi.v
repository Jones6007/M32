`default_nettype none

module tb_m32_plic_axi;
    localparam [31:0] ADDR_PRIORITY1 = 32'h0000_0004;
    localparam [31:0] ADDR_PRIORITY5 = 32'h0000_0014;
    localparam [31:0] ADDR_PENDING   = 32'h0000_1000;
    localparam [31:0] ADDR_ENABLE    = 32'h0000_2000;
    localparam [31:0] ADDR_THRESHOLD = 32'h0020_0000;
    localparam [31:0] ADDR_CLAIM     = 32'h0020_0004;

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
    reg [31:1]  irq_sources;
    wire        external_irq;

    reg [31:0] data;

    m32_plic_axi dut (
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
        .irq_sources(irq_sources),
        .external_irq(external_irq)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    task axi_write;
        input [31:0] addr;
        input [31:0] write_data;
        begin
            @(negedge clk);
            s_axi_awaddr = addr;
            s_axi_awvalid = 1'b1;
            s_axi_wdata = write_data;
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
                $display("FAIL: PLIC write addr=0x%08x resp=%0d", addr, s_axi_bresp);
                $fatal(1);
            end
            @(posedge clk);
            @(negedge clk);
            s_axi_bready = 1'b0;
        end
    endtask

    task axi_read;
        input [31:0] addr;
        output [31:0] read_data;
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
                $display("FAIL: PLIC read addr=0x%08x resp=%0d", addr, s_axi_rresp);
                $fatal(1);
            end
            read_data = s_axi_rdata;
            @(posedge clk);
            @(negedge clk);
            s_axi_rready = 1'b0;
        end
    endtask

    task expect_irq;
        input expect_value;
        input [8 * 56 - 1:0] tag;
        begin
            @(posedge clk);
            #1;
            if (external_irq !== expect_value) begin
                $display("FAIL: %0s external_irq=%0d expect=%0d", tag, external_irq, expect_value);
                $fatal(1);
            end
        end
    endtask

    task expect_pending_bit;
        input [4:0] id;
        input expect_value;
        begin
            axi_read(ADDR_PENDING, data);
            if (data[id] !== expect_value) begin
                $display("FAIL: pending[%0d]=%0d expect=%0d data=0x%08x",
                         id, data[id], expect_value, data);
                $fatal(1);
            end
        end
    endtask

    task expect_claim;
        input [31:0] expect_id;
        begin
            axi_read(ADDR_CLAIM, data);
            $display("PLIC claim observed id=%0d", data);
            if (data != expect_id) begin
                $display("FAIL: claim id=%0d expect=%0d", data, expect_id);
                $fatal(1);
            end
        end
    endtask

    initial begin
        repeat (400) @(posedge clk);
        $display("FAIL: AXI PLIC smoke timed out");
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
        irq_sources = 31'b0;

        rst_n = 1'b0;
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        @(posedge clk);

        if (external_irq) begin
            $display("FAIL: PLIC external_irq asserted after reset");
            $fatal(1);
        end

        axi_write(ADDR_PRIORITY1, 32'd1);
        axi_write(ADDR_ENABLE, 32'h0000_0002);
        axi_write(ADDR_THRESHOLD, 32'd0);
        irq_sources[1] = 1'b1;
        expect_irq(1'b1, "case1 source1 raises");
        expect_pending_bit(5'd1, 1'b1);
        $display("PLIC case1 observed external_irq=1 pending[1]=1");

        expect_claim(32'd1);
        expect_irq(1'b0, "case2 claim clears");
        expect_pending_bit(5'd1, 1'b0);
        $display("PLIC case2 observed external_irq=0 pending[1]=0");

        expect_irq(1'b0, "case3 claimed source held high");
        expect_pending_bit(5'd1, 1'b0);
        $display("PLIC case3 observed held-high claimed source did not re-raise");

        axi_write(ADDR_CLAIM, 32'd1);
        expect_irq(1'b1, "case4 complete rearms held source");
        expect_claim(32'd1);
        $display("PLIC case4 observed complete reasserted and claim id=1");

        irq_sources[1] = 1'b0;
        axi_write(ADDR_CLAIM, 32'd1);
        expect_irq(1'b0, "case5 drop then complete");
        $display("PLIC case5 observed dropped source stayed low after complete");

        axi_write(ADDR_PRIORITY1, 32'd1);
        axi_write(ADDR_PRIORITY5, 32'd3);
        axi_write(ADDR_ENABLE, 32'h0000_0022);
        axi_write(ADDR_THRESHOLD, 32'd0);
        irq_sources[1] = 1'b1;
        irq_sources[5] = 1'b1;
        expect_irq(1'b1, "case6 different priorities");
        expect_claim(32'd5);
        expect_claim(32'd1);
        $display("PLIC case6 observed priority order claim ids 5 then 1");

        irq_sources[1] = 1'b0;
        irq_sources[5] = 1'b0;
        axi_write(ADDR_CLAIM, 32'd5);
        axi_write(ADDR_CLAIM, 32'd1);
        expect_irq(1'b0, "case6 cleanup");

        axi_write(ADDR_PRIORITY1, 32'd2);
        axi_write(ADDR_PRIORITY5, 32'd2);
        irq_sources[1] = 1'b1;
        irq_sources[5] = 1'b1;
        expect_irq(1'b1, "case6 equal priorities");
        expect_claim(32'd1);
        expect_claim(32'd5);
        $display("PLIC case6 observed equal-priority order claim ids 1 then 5");

        irq_sources[1] = 1'b0;
        irq_sources[5] = 1'b0;
        axi_write(ADDR_CLAIM, 32'd1);
        axi_write(ADDR_CLAIM, 32'd5);
        expect_irq(1'b0, "case7 cleanup");

        axi_write(ADDR_PRIORITY1, 32'd2);
        axi_write(ADDR_ENABLE, 32'h0000_0002);
        axi_write(ADDR_THRESHOLD, 32'd2);
        irq_sources[1] = 1'b1;
        expect_irq(1'b0, "case7 threshold masks");
        expect_pending_bit(5'd1, 1'b1);
        expect_claim(32'd0);
        $display("PLIC case7 observed threshold masked source: external_irq=0 claim id=0");

        $display("PASS: AXI PLIC smoke");
        $finish;
    end
endmodule

`default_nettype wire
