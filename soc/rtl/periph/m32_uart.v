`default_nettype none

module m32_uart (
    input  wire        clk,
    input  wire        rst_n,

    input  wire        mmio_valid,
    input  wire        mmio_we,
    /* verilator lint_off UNUSEDSIGNAL */
    input  wire [3:0]  mmio_wstrb,
    input  wire [3:0]  mmio_addr,
    input  wire [31:0] mmio_wdata,
    /* verilator lint_on UNUSEDSIGNAL */
    output reg  [31:0] mmio_rdata,

    input  wire        rx_valid,
    input  wire [7:0]  rx_data,
    input  wire        rx_error,
    input  wire        tx_ready,
    output reg         tx_valid,
    output reg  [7:0]  tx_data
);
    localparam [3:0] REG_TXDATA = 4'h0;
    localparam [3:0] REG_STATUS = 4'h4;
    localparam [3:0] REG_RXDATA = 4'h8;

    reg       rx_hold_valid;
    reg [7:0] rx_hold_data;
    reg       rx_overflow;
    reg       rx_framing_error;

    always @* begin
        case (mmio_addr)
            REG_STATUS: mmio_rdata = {28'b0, rx_framing_error, rx_overflow, rx_hold_valid, tx_ready};
            REG_RXDATA: mmio_rdata = {24'b0, rx_hold_data};
            default:    mmio_rdata = 32'h0000_0000;
        endcase
    end

    always @(posedge clk) begin
        if (!rst_n) begin
            rx_hold_valid <= 1'b0;
            rx_hold_data <= 8'b0;
            rx_overflow <= 1'b0;
            rx_framing_error <= 1'b0;
            tx_valid <= 1'b0;
            tx_data <= 8'b0;
        end else begin
            tx_valid <= 1'b0;
            if (rx_valid) begin
                if (rx_hold_valid) begin
                    rx_overflow <= 1'b1;
                end else begin
                    rx_hold_valid <= 1'b1;
                    rx_hold_data <= rx_data;
                end
                if (rx_error) begin
                    rx_framing_error <= 1'b1;
                end
            end

            if (mmio_valid && !mmio_we && (mmio_addr == REG_RXDATA)) begin
                rx_hold_valid <= 1'b0;
                rx_overflow <= 1'b0;
                rx_framing_error <= 1'b0;
            end

            if (mmio_valid && mmio_we && (mmio_addr == REG_TXDATA) && mmio_wstrb[0] && tx_ready) begin
                tx_valid <= 1'b1;
                tx_data <= mmio_wdata[7:0];
            end
        end
    end
endmodule

`default_nettype wire
