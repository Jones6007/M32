`default_nettype none

module m32_uart_rx_serial #(
    parameter CLKS_PER_BIT = 1085
) (
    input  wire       clk,
    input  wire       rst_n,
    input  wire [15:0] clks_per_bit_i,
    input  wire       uart_rx,
    output reg        rx_valid,
    output reg [7:0]  rx_data,
    output reg        framing_error
);
    localparam [2:0] ST_IDLE = 3'd0;
    localparam [2:0] ST_START = 3'd1;
    localparam [2:0] ST_DATA = 3'd2;
    localparam [2:0] ST_STOP = 3'd3;

    reg [2:0]  state;
    reg [31:0] clk_count;
    reg [2:0]  bit_index;
    reg [7:0]  shifter;
    reg        rx_meta;
    reg        rx_sync;
    wire [31:0] effective_clks_per_bit = (clks_per_bit_i == 16'b0) ? CLKS_PER_BIT : {16'b0, clks_per_bit_i};
    wire [31:0] half_clks_per_bit = effective_clks_per_bit >> 1;

    always @(posedge clk) begin
        if (!rst_n) begin
            state <= ST_IDLE;
            clk_count <= 32'b0;
            bit_index <= 3'b0;
            shifter <= 8'b0;
            rx_meta <= 1'b1;
            rx_sync <= 1'b1;
            rx_valid <= 1'b0;
            rx_data <= 8'b0;
            framing_error <= 1'b0;
        end else begin
            rx_meta <= uart_rx;
            rx_sync <= rx_meta;
            rx_valid <= 1'b0;
            framing_error <= 1'b0;

            case (state)
                ST_IDLE: begin
                    clk_count <= 32'b0;
                    bit_index <= 3'b0;
                    if (!rx_sync) begin
                        state <= ST_START;
                    end
                end

                ST_START: begin
                    if (clk_count == (half_clks_per_bit - 32'd1)) begin
                        clk_count <= 32'b0;
                        if (!rx_sync) begin
                            state <= ST_DATA;
                        end else begin
                            state <= ST_IDLE;
                        end
                    end else begin
                        clk_count <= clk_count + 32'd1;
                    end
                end

                ST_DATA: begin
                    if (clk_count == (effective_clks_per_bit - 32'd1)) begin
                        clk_count <= 32'b0;
                        shifter[bit_index] <= rx_sync;
                        if (bit_index == 3'd7) begin
                            bit_index <= 3'b0;
                            state <= ST_STOP;
                        end else begin
                            bit_index <= bit_index + 3'd1;
                        end
                    end else begin
                        clk_count <= clk_count + 32'd1;
                    end
                end

                default: begin
                    if (clk_count == (effective_clks_per_bit - 32'd1)) begin
                        clk_count <= 32'b0;
                        rx_data <= shifter;
                        rx_valid <= rx_sync;
                        framing_error <= !rx_sync;
                        state <= ST_IDLE;
                    end else begin
                        clk_count <= clk_count + 32'd1;
                    end
                end
            endcase
        end
    end
endmodule

`default_nettype wire
