`default_nettype none

module m32_uart_axi (
    input  wire        clk,
    input  wire        rst_n,

    input  wire [31:0] s_axi_awaddr,
    input  wire        s_axi_awvalid,
    output wire        s_axi_awready,

    input  wire [31:0] s_axi_wdata,
    input  wire [3:0]  s_axi_wstrb,
    input  wire        s_axi_wvalid,
    output wire        s_axi_wready,

    output reg  [1:0]  s_axi_bresp,
    output reg         s_axi_bvalid,
    input  wire        s_axi_bready,

    /* verilator lint_off UNUSEDSIGNAL */
    input  wire [31:0] s_axi_araddr,
    /* verilator lint_on UNUSEDSIGNAL */
    input  wire        s_axi_arvalid,
    output wire        s_axi_arready,

    output reg  [31:0] s_axi_rdata,
    output reg  [1:0]  s_axi_rresp,
    output reg         s_axi_rvalid,
    input  wire        s_axi_rready,

    input  wire        rx_valid,
    input  wire [7:0]  rx_data,
    input  wire        rx_error,
    input  wire        tx_ready,
    output wire        tx_valid,
    output wire [7:0]  tx_data,

    output wire        irq,
    output wire [15:0] clks_per_bit
);
    localparam [1:0] AXI_RESP_OKAY = 2'b00;

    reg        aw_hold_valid;
    reg [31:0] aw_hold_addr;
    reg        w_hold_valid;
    reg [31:0] w_hold_data;
    reg [3:0]  w_hold_strb;

    wire write_busy = s_axi_bvalid || (aw_hold_valid && w_hold_valid);
    wire aw_accept = s_axi_awvalid && s_axi_awready;
    wire w_accept = s_axi_wvalid && s_axi_wready;
    wire write_fire = (aw_hold_valid || aw_accept) && (w_hold_valid || w_accept) && !s_axi_bvalid;
    /* verilator lint_off UNUSEDSIGNAL */
    wire [31:0] write_addr = aw_hold_valid ? aw_hold_addr : s_axi_awaddr;
    /* verilator lint_on UNUSEDSIGNAL */
    wire [31:0] write_data = w_hold_valid ? w_hold_data : s_axi_wdata;
    wire [3:0]  write_strb = w_hold_valid ? w_hold_strb : s_axi_wstrb;
    wire read_accept = s_axi_arvalid && s_axi_arready;

    wire [31:0] uart_rdata;

    assign s_axi_awready = !write_busy && !aw_hold_valid;
    assign s_axi_wready = !write_busy && !w_hold_valid;
    assign s_axi_arready = !s_axi_rvalid;

    m32_uart16550 uart (
        .clk(clk),
        .rst_n(rst_n),
        .mmio_valid(write_fire || read_accept),
        .mmio_we(write_fire),
        .mmio_wstrb(write_strb),
        .mmio_addr(write_fire ? write_addr[4:0] : s_axi_araddr[4:0]),
        .mmio_wdata(write_data),
        .mmio_rdata(uart_rdata),
        .rx_valid(rx_valid),
        .rx_data(rx_data),
        .rx_error(rx_error),
        .tx_ready(tx_ready),
        .tx_valid(tx_valid),
        .tx_data(tx_data),
        .irq(irq),
        .clks_per_bit(clks_per_bit)
    );

    always @(posedge clk) begin
        if (!rst_n) begin
            aw_hold_valid <= 1'b0;
            aw_hold_addr <= 32'b0;
            w_hold_valid <= 1'b0;
            w_hold_data <= 32'b0;
            w_hold_strb <= 4'b0000;
            s_axi_bresp <= AXI_RESP_OKAY;
            s_axi_bvalid <= 1'b0;
            s_axi_rdata <= 32'b0;
            s_axi_rresp <= AXI_RESP_OKAY;
            s_axi_rvalid <= 1'b0;
        end else begin
            if (s_axi_bvalid && s_axi_bready) begin
                s_axi_bvalid <= 1'b0;
            end

            if (s_axi_rvalid && s_axi_rready) begin
                s_axi_rvalid <= 1'b0;
            end

            if (aw_accept && !write_fire) begin
                aw_hold_valid <= 1'b1;
                aw_hold_addr <= s_axi_awaddr;
            end
            if (w_accept && !write_fire) begin
                w_hold_valid <= 1'b1;
                w_hold_data <= s_axi_wdata;
                w_hold_strb <= s_axi_wstrb;
            end

            if (write_fire) begin
                aw_hold_valid <= 1'b0;
                w_hold_valid <= 1'b0;
                s_axi_bresp <= AXI_RESP_OKAY;
                s_axi_bvalid <= 1'b1;
            end

            if (read_accept) begin
                s_axi_rdata <= uart_rdata;
                s_axi_rresp <= AXI_RESP_OKAY;
                s_axi_rvalid <= 1'b1;
            end
        end
    end
endmodule

`default_nettype wire
