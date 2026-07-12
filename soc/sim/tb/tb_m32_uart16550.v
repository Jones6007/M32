`default_nettype none

module tb_m32_uart16550;
    reg clk;
    reg rst_n;
    reg mmio_valid;
    reg mmio_we;
    reg [3:0] mmio_wstrb;
    reg [4:0] mmio_addr;
    reg [31:0] mmio_wdata;
    wire [31:0] mmio_rdata;
    reg rx_valid;
    reg [7:0] rx_data;
    reg rx_error;
    reg tx_ready;
    wire tx_valid;
    wire [7:0] tx_data;
    wire irq;
    wire [15:0] clks_per_bit;

    integer i;
    integer tx_seen;
    reg tx_check_abc;
    reg [31:0] rdata;
    reg irq_before_iir;

    m32_uart16550 dut (
        .clk(clk),
        .rst_n(rst_n),
        .mmio_valid(mmio_valid),
        .mmio_we(mmio_we),
        .mmio_wstrb(mmio_wstrb),
        .mmio_addr(mmio_addr),
        .mmio_wdata(mmio_wdata),
        .mmio_rdata(mmio_rdata),
        .rx_valid(rx_valid),
        .rx_data(rx_data),
        .rx_error(rx_error),
        .tx_ready(tx_ready),
        .tx_valid(tx_valid),
        .tx_data(tx_data),
        .irq(irq),
        .clks_per_bit(clks_per_bit)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    task mmio_write8;
        input [4:0] addr;
        input [7:0] data;
        begin
            @(negedge clk);
            mmio_addr = addr;
            mmio_wdata = {24'b0, data};
            mmio_wstrb = 4'b0001;
            mmio_we = 1'b1;
            mmio_valid = 1'b1;
            @(posedge clk);
            @(negedge clk);
            mmio_valid = 1'b0;
            mmio_we = 1'b0;
            mmio_wstrb = 4'b0000;
            mmio_wdata = 32'b0;
        end
    endtask

    task mmio_read32;
        input [4:0] addr;
        output [31:0] data;
        begin
            @(negedge clk);
            mmio_addr = addr;
            mmio_we = 1'b0;
            mmio_valid = 1'b1;
            #1 data = mmio_rdata;
            @(posedge clk);
            @(negedge clk);
            mmio_valid = 1'b0;
        end
    endtask

    task push_rx;
        input [7:0] data;
        input err;
        begin
            @(negedge clk);
            rx_data = data;
            rx_error = err;
            rx_valid = 1'b1;
            @(posedge clk);
            @(negedge clk);
            rx_valid = 1'b0;
            rx_error = 1'b0;
            rx_data = 8'b0;
        end
    endtask

    task expect_iir;
        input [2:0] id;
        input pending;
        begin
            irq_before_iir = irq;
            mmio_read32(5'h08, rdata);
            if (pending && ((rdata[0] != 1'b0) || (rdata[3:1] != id))) begin
                $display("FAIL: expected IIR id=%0b pending, got 0x%02x ier=0x%01x rx_count=%0d trigger=%0d",
                         id, rdata[7:0], dut.ier, dut.rx_count, dut.trigger_level);
                $fatal(1);
            end
            if (!pending && (rdata[0] != 1'b1)) begin
                $display("FAIL: expected no IIR pending, got 0x%02x", rdata[7:0]);
                $fatal(1);
            end
            if (irq_before_iir != pending) begin
                $display("FAIL: irq_before_iir=%0b pending=%0b IIR=0x%02x", irq_before_iir, pending, rdata[7:0]);
                $fatal(1);
            end
        end
    endtask

    task expect_lsr_mask;
        input [7:0] mask;
        input [7:0] value;
        begin
            mmio_read32(5'h14, rdata);
            if ((rdata[7:0] & mask) != value) begin
                $display("FAIL: LSR mask=0x%02x expected=0x%02x got=0x%02x", mask, value, rdata[7:0]);
                $fatal(1);
            end
        end
    endtask

    always @(posedge clk) begin
        if (rst_n && tx_valid && tx_check_abc) begin
            case (tx_seen)
                0: if (tx_data != 8'h41) begin $display("FAIL: tx[0]=0x%02x", tx_data); $fatal(1); end
                1: if (tx_data != 8'h42) begin $display("FAIL: tx[1]=0x%02x", tx_data); $fatal(1); end
                2: if (tx_data != 8'h43) begin $display("FAIL: tx[2]=0x%02x", tx_data); $fatal(1); end
                default: begin $display("FAIL: extra checked tx=0x%02x", tx_data); $fatal(1); end
            endcase
            tx_seen <= tx_seen + 1;
        end
    end

    initial begin
        repeat (6000) @(posedge clk);
        $display("FAIL: UART16550 test timed out");
        $fatal(1);
    end

    initial begin
        rst_n = 1'b0;
        mmio_valid = 1'b0;
        mmio_we = 1'b0;
        mmio_wstrb = 4'b0000;
        mmio_addr = 5'b0;
        mmio_wdata = 32'b0;
        rx_valid = 1'b0;
        rx_data = 8'b0;
        rx_error = 1'b0;
        tx_ready = 1'b1;
        tx_check_abc = 1'b0;
        tx_seen = 0;
        rdata = 32'b0;
        irq_before_iir = 1'b0;

        repeat (4) @(posedge clk);
        rst_n = 1'b1;
        @(posedge clk);

        mmio_write8(5'h0c, 8'h80);
        mmio_write8(5'h00, 8'd27);
        mmio_write8(5'h04, 8'd0);
        mmio_read32(5'h00, rdata);
        if (rdata[7:0] != 8'd27) begin $display("FAIL: DLL=0x%02x", rdata[7:0]); $fatal(1); end
        mmio_read32(5'h04, rdata);
        if (rdata[7:0] != 8'd0) begin $display("FAIL: DLM=0x%02x", rdata[7:0]); $fatal(1); end
        if (clks_per_bit != 16'd432) begin
            $display("FAIL: clks_per_bit=%0d", clks_per_bit);
            $fatal(1);
        end
        $display("INFO: clks_per_bit=%0d", clks_per_bit);
        mmio_write8(5'h00, 8'd1);
        mmio_write8(5'h0c, 8'h03);
        if (clks_per_bit != 16'd16) begin $display("FAIL: fast clks_per_bit=%0d", clks_per_bit); $fatal(1); end

        tx_ready = 1'b0;
        mmio_write8(5'h08, 8'b0100_0111);
        for (i = 0; i < 16; i = i + 1) begin
            mmio_write8(5'h00, i[7:0]);
        end
        expect_lsr_mask(8'b0110_0000, 8'b0000_0000);
        tx_ready = 1'b1;
        repeat (20) @(posedge clk);
        expect_lsr_mask(8'b0110_0000, 8'b0110_0000);

        tx_seen = 0;
        tx_check_abc = 1'b1;
        mmio_write8(5'h08, 8'b1100_0110);
        mmio_write8(5'h00, 8'h41);
        mmio_write8(5'h00, 8'h42);
        mmio_write8(5'h00, 8'h43);
        repeat (8) @(posedge clk);
        if (tx_seen != 3) begin $display("FAIL: tx_seen=%0d", tx_seen); $fatal(1); end
        tx_check_abc = 1'b0;

        mmio_write8(5'h08, 8'b0100_0111);
        mmio_write8(5'h04, 8'b0000_0001);
        push_rx(8'h11, 1'b0);
        push_rx(8'h22, 1'b0);
        push_rx(8'h33, 1'b0);
        expect_iir(3'b000, 1'b0);
        push_rx(8'h44, 1'b0);
        expect_iir(3'b010, 1'b1);
        mmio_read32(5'h00, rdata);
        if (rdata[7:0] != 8'h11) begin $display("FAIL: RBR0=0x%02x", rdata[7:0]); $fatal(1); end
        expect_iir(3'b000, 1'b0);
        mmio_read32(5'h00, rdata);
        if (rdata[7:0] != 8'h22) begin $display("FAIL: RBR1=0x%02x", rdata[7:0]); $fatal(1); end
        mmio_read32(5'h00, rdata);
        if (rdata[7:0] != 8'h33) begin $display("FAIL: RBR2=0x%02x", rdata[7:0]); $fatal(1); end
        mmio_read32(5'h00, rdata);
        if (rdata[7:0] != 8'h44) begin $display("FAIL: RBR3=0x%02x", rdata[7:0]); $fatal(1); end
        expect_lsr_mask(8'b0000_0001, 8'b0000_0000);

        push_rx(8'h55, 1'b0);
        repeat (700) @(posedge clk);
        expect_iir(3'b110, 1'b1);
        mmio_read32(5'h00, rdata);
        if (rdata[7:0] != 8'h55) begin $display("FAIL: timeout RBR=0x%02x", rdata[7:0]); $fatal(1); end
        expect_iir(3'b000, 1'b0);

        mmio_write8(5'h04, 8'b0000_0101);
        for (i = 0; i < 17; i = i + 1) begin
            push_rx(i[7:0], 1'b0);
        end
        expect_iir(3'b011, 1'b1);
        mmio_read32(5'h14, rdata);
        if ((rdata[7:0] & 8'b0000_0010) == 8'b0) begin
            $display("FAIL: expected LSR.OE got 0x%02x", rdata[7:0]);
            $fatal(1);
        end
        expect_iir(3'b010, 1'b1);
        mmio_write8(5'h08, 8'b1100_0110);

        mmio_write8(5'h04, 8'b0000_0111);
        mmio_write8(5'h08, 8'b0100_0111);
        push_rx(8'haa, 1'b1);
        push_rx(8'hbb, 1'b0);
        push_rx(8'hcc, 1'b0);
        push_rx(8'hdd, 1'b0);
        expect_iir(3'b011, 1'b1);
        mmio_read32(5'h14, rdata);
        if ((rdata[7:0] & 8'b1000_1000) != 8'b1000_1000) begin
            $display("FAIL: expected LSR FE/FIFOERR got 0x%02x", rdata[7:0]);
            $fatal(1);
        end
        expect_iir(3'b010, 1'b1);
        mmio_read32(5'h00, rdata);
        if (rdata[7:0] != 8'haa) begin $display("FAIL: priority RBR=0x%02x", rdata[7:0]); $fatal(1); end
        repeat (700) @(posedge clk);
        expect_iir(3'b110, 1'b1);
        mmio_read32(5'h00, rdata);
        mmio_read32(5'h00, rdata);
        mmio_read32(5'h00, rdata);
        expect_iir(3'b001, 1'b1);
        expect_iir(3'b000, 1'b0);

        mmio_write8(5'h08, 8'b1100_0111);
        mmio_write8(5'h10, 8'b0001_0000);
        mmio_write8(5'h00, 8'h5a);
        repeat (4) @(posedge clk);
        mmio_read32(5'h00, rdata);
        if (rdata[7:0] != 8'h5a) begin
            $display("FAIL: loopback RBR=0x%02x", rdata[7:0]);
            $fatal(1);
        end

        $display("PASS: UART16550 DLAB/FCR/TX/RX/timeout/overrun/priority/loopback");
        $finish;
    end
endmodule

`default_nettype wire
