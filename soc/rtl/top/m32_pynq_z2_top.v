`default_nettype none

module m32_pynq_z2_top #(
    parameter [1023:0] ROM_INIT_FILE = 0,
    parameter [1023:0] ITCM_INIT_FILE = 0,
    parameter [1023:0] DTCM_INIT_FILE = 0,
    parameter [1023:0] BRAM_INIT_FILE = 0,
    parameter ENABLE_DEBUG = 1'b0
) (
    input  wire       sysclk,
    input  wire [3:0] btn,
    input  wire [1:0] sw,
    output wire [3:0] led,
    output wire       uart_tx,
    input  wire       uart_rx,
    output wire       spi_cs_no,
    inout  wire       spi_mosi_o,
    inout  wire       spi_miso_i,
    output wire       spi_sck_o,
    output wire       flash_rst_no,
    inout  wire       flash_wp_no,
    inout  wire       flash_hold_no,
    input  wire       jtag_tms,
    input  wire       jtag_tdi,
    output wire       jtag_tdo,
    input  wire       jtag_tck
);
    localparam integer SOC_CLK_HZ = 50000000;
    localparam integer UART_BAUD = 115200;
    localparam integer UART_CLKS_PER_BIT = SOC_CLK_HZ / UART_BAUD;

    reg [2:0] rst_sync;
    wire rst_n = rst_sync[2];
    wire clk_50m;
    wire clk_locked;
    wire soc_uart_tx_valid;
    wire [7:0] soc_uart_tx_data;
    wire [15:0] soc_uart_clks_per_bit;
    wire [7:0] gpio_in;
    wire [7:0] gpio_out;
    wire [7:0] gpio_oe;
    wire soc_uart_rx_valid;
    wire [7:0] soc_uart_rx_data;
    wire soc_uart_rx_error;
    wire uart_tx_ready;
    wire uart_tx_overflow;
    wire [3:0] spi_dq_o;
    wire [3:0] spi_dq_oe;
    wire [3:0] spi_dq_i;
    wire sim_pass_valid;
    wire [31:0] sim_pass_value;
    wire trap;
    wire [31:0] trap_pc;
    wire [31:0] trap_instr;
    wire [31:0] trap_cause;
    wire unused_uart_tx_ready = uart_tx_ready;
    wire unused_uart_tx_overflow = uart_tx_overflow;
    wire unused_sim_pass_valid = sim_pass_valid;
    wire [31:0] unused_sim_pass_value = sim_pass_value;
    wire unused_trap = trap;
    wire [31:0] unused_trap_pc = trap_pc;
    wire [31:0] unused_trap_instr = trap_instr;
    wire [31:0] unused_trap_cause = trap_cause;
    /* verilator lint_on UNUSEDSIGNAL */

    assign gpio_in = {2'b00, btn, sw};
    assign led = gpio_oe[3:0] & gpio_out[3:0];

    m32_pynq_z2_clock clock_gen (
        .clk_in(sysclk),
        .rst(btn[0]),
        .clk_50m(clk_50m),
        .locked(clk_locked)
    );

    always @(posedge clk_50m) begin
        if (btn[0] || !clk_locked) begin
            rst_sync <= 3'b000;
        end else begin
            rst_sync <= {rst_sync[1:0], 1'b1};
        end
    end

    m32_soc_axi_top #(
        .GPIO_WIDTH(8),
        .ROM_INIT_FILE(ROM_INIT_FILE),
        .ITCM_INIT_FILE(ITCM_INIT_FILE),
        .DTCM_INIT_FILE(DTCM_INIT_FILE),
        .BRAM_INIT_FILE(BRAM_INIT_FILE),
        .ENABLE_DEBUG(ENABLE_DEBUG)
    ) soc (
        .clk(clk_50m),
        .rst_n(rst_n),
        .uart_tx_valid(soc_uart_tx_valid),
        .uart_tx_data(soc_uart_tx_data),
        .uart_tx_ready(uart_tx_ready),
        .uart_rx_valid(soc_uart_rx_valid),
        .uart_rx_data(soc_uart_rx_data),
        .uart_rx_error(soc_uart_rx_error),
        .uart_clks_per_bit(soc_uart_clks_per_bit),
        .gpio_in(gpio_in),
        .gpio_out(gpio_out),
        .gpio_oe(gpio_oe),
        .sim_pass_valid(sim_pass_valid),
        .sim_pass_value(sim_pass_value),
        .trap(trap),
        .trap_pc(trap_pc),
        .trap_instr(trap_instr),
        .trap_cause(trap_cause),
        .spi_cs_no(spi_cs_no),
        .spi_dq_o(spi_dq_o),
        .spi_dq_oe(spi_dq_oe),
        .spi_dq_i(spi_dq_i),
        .spi_sck_o(spi_sck_o),
        .flash_rst_no(flash_rst_no),
        .jtag_tck(jtag_tck),
        .jtag_tms(jtag_tms),
        .jtag_tdi(jtag_tdi),
        .jtag_tdo(jtag_tdo)
    );

`ifdef SYNTHESIS
    IOBUF spi_dq0_iobuf (
        .I(spi_dq_o[0]),
        .O(spi_dq_i[0]),
        .T(!spi_dq_oe[0]),
        .IO(spi_mosi_o)
    );

    IOBUF spi_dq1_iobuf (
        .I(spi_dq_o[1]),
        .O(spi_dq_i[1]),
        .T(!spi_dq_oe[1]),
        .IO(spi_miso_i)
    );

    IOBUF spi_dq2_iobuf (
        .I(spi_dq_o[2]),
        .O(spi_dq_i[2]),
        .T(!spi_dq_oe[2]),
        .IO(flash_wp_no)
    );

    IOBUF spi_dq3_iobuf (
        .I(spi_dq_o[3]),
        .O(spi_dq_i[3]),
        .T(!spi_dq_oe[3]),
        .IO(flash_hold_no)
    );
`else
    assign spi_mosi_o = spi_dq_oe[0] ? spi_dq_o[0] : 1'bz;
    assign spi_miso_i = spi_dq_oe[1] ? spi_dq_o[1] : 1'bz;
    assign flash_wp_no = spi_dq_oe[2] ? spi_dq_o[2] : 1'bz;
    assign flash_hold_no = spi_dq_oe[3] ? spi_dq_o[3] : 1'bz;
    assign spi_dq_i = {flash_hold_no, flash_wp_no, spi_miso_i, spi_mosi_o};
`endif

    m32_uart_tx_serial #(
        .CLKS_PER_BIT(UART_CLKS_PER_BIT),
        .FIFO_DEPTH(16),
        .FIFO_ADDR_WIDTH(4)
    ) uart_tx_phy (
        .clk(clk_50m),
        .rst_n(rst_n),
        .clks_per_bit_i(soc_uart_clks_per_bit),
        .tx_valid(soc_uart_tx_valid),
        .tx_data(soc_uart_tx_data),
        .tx_ready(uart_tx_ready),
        .uart_tx(uart_tx),
        .overflow(uart_tx_overflow)
    );

    m32_uart_rx_serial #(
        .CLKS_PER_BIT(UART_CLKS_PER_BIT)
    ) uart_rx_phy (
        .clk(clk_50m),
        .rst_n(rst_n),
        .clks_per_bit_i(soc_uart_clks_per_bit),
        .uart_rx(uart_rx),
        .rx_valid(soc_uart_rx_valid),
        .rx_data(soc_uart_rx_data),
        .framing_error(soc_uart_rx_error)
    );
endmodule

`default_nettype wire
