`default_nettype none

module m32_uart_tx_serial #(
    parameter CLKS_PER_BIT = 1085,
    parameter FIFO_DEPTH = 16,
    parameter FIFO_ADDR_WIDTH = 4
) (
    input  wire       clk,
    input  wire       rst_n,
    input  wire [15:0] clks_per_bit_i,
    input  wire       tx_valid,
    input  wire [7:0] tx_data,
    output wire       tx_ready,
    output reg        uart_tx,
    output reg        overflow
);
    localparam [2:0] ST_IDLE = 3'd0;
    localparam [2:0] ST_START = 3'd1;
    localparam [2:0] ST_DATA = 3'd2;
    localparam [2:0] ST_STOP = 3'd3;
    localparam [FIFO_ADDR_WIDTH:0] FIFO_DEPTH_COUNT = FIFO_DEPTH;

    reg [7:0] fifo [0:FIFO_DEPTH-1];
    reg [FIFO_ADDR_WIDTH-1:0] rd_ptr;
    reg [FIFO_ADDR_WIDTH-1:0] wr_ptr;
    reg [FIFO_ADDR_WIDTH:0] fifo_count;
    reg [2:0] state;
    reg [31:0] clk_count;
    reg [2:0] bit_index;
    reg [7:0] shifter;
    wire [31:0] effective_clks_per_bit = (clks_per_bit_i == 16'b0) ? CLKS_PER_BIT : {16'b0, clks_per_bit_i};

    wire fifo_empty = (fifo_count == {FIFO_ADDR_WIDTH+1{1'b0}});
    wire fifo_full = (fifo_count == FIFO_DEPTH_COUNT);
    wire push = tx_valid && !fifo_full;
    wire pop = (state == ST_IDLE) && !fifo_empty;

    assign tx_ready = !fifo_full;

    always @(posedge clk) begin
        if (!rst_n) begin
            rd_ptr <= {FIFO_ADDR_WIDTH{1'b0}};
            wr_ptr <= {FIFO_ADDR_WIDTH{1'b0}};
            fifo_count <= {FIFO_ADDR_WIDTH+1{1'b0}};
            state <= ST_IDLE;
            clk_count <= 32'b0;
            bit_index <= 3'b0;
            shifter <= 8'b0;
            uart_tx <= 1'b1;
            overflow <= 1'b0;
        end else begin
            if (tx_valid && fifo_full) begin
                overflow <= 1'b1;
            end

            if (push) begin
                fifo[wr_ptr] <= tx_data;
                wr_ptr <= wr_ptr + {{(FIFO_ADDR_WIDTH-1){1'b0}}, 1'b1};
            end

            case ({push, pop})
                2'b10: fifo_count <= fifo_count + {{FIFO_ADDR_WIDTH{1'b0}}, 1'b1};
                2'b01: fifo_count <= fifo_count - {{FIFO_ADDR_WIDTH{1'b0}}, 1'b1};
                default: begin end
            endcase

            case (state)
                ST_IDLE: begin
                    uart_tx <= 1'b1;
                    clk_count <= 32'b0;
                    bit_index <= 3'b0;
                    if (!fifo_empty) begin
                        shifter <= fifo[rd_ptr];
                        rd_ptr <= rd_ptr + {{(FIFO_ADDR_WIDTH-1){1'b0}}, 1'b1};
                        state <= ST_START;
                    end
                end

                ST_START: begin
                    uart_tx <= 1'b0;
                    if (clk_count == (effective_clks_per_bit - 32'd1)) begin
                        clk_count <= 32'b0;
                        state <= ST_DATA;
                    end else begin
                        clk_count <= clk_count + 32'd1;
                    end
                end

                ST_DATA: begin
                    uart_tx <= shifter[bit_index];
                    if (clk_count == (effective_clks_per_bit - 32'd1)) begin
                        clk_count <= 32'b0;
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
                    uart_tx <= 1'b1;
                    if (clk_count == (effective_clks_per_bit - 32'd1)) begin
                        clk_count <= 32'b0;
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
