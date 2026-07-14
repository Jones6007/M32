`default_nettype none
`include "rtl/m32_memory_map.vh"

module m32_soc_axi_top #(
    parameter ROM_WORDS = 2048,
    parameter ROM_ADDR_MSB = 12,
    parameter TCM_WORDS = 4096,
    parameter TCM_ADDR_MSB = 13,
    parameter BRAM_WORDS = 65536,
    parameter BRAM_ADDR_MSB = 17,
    parameter GPIO_WIDTH = 8,
    parameter [1023:0] ROM_INIT_FILE = 0,
    parameter [1023:0] ITCM_INIT_FILE = 0,
    parameter [1023:0] DTCM_INIT_FILE = 0,
    parameter [1023:0] BRAM_INIT_FILE = 0,
    parameter ENABLE_DEBUG = 1'b0,
    parameter ENABLE_RVC = 1'b1
) (
    input  wire       clk,
    input  wire       rst_n,

    output wire       uart_tx_valid,
    output wire [7:0] uart_tx_data,
    input  wire       uart_tx_ready,
    input  wire       uart_rx_valid,
    input  wire [7:0] uart_rx_data,
    input  wire       uart_rx_error,
    output wire [15:0] uart_clks_per_bit,
    input  wire [GPIO_WIDTH-1:0] gpio_in,
    output wire [GPIO_WIDTH-1:0] gpio_out,
    output wire [GPIO_WIDTH-1:0] gpio_oe,
    output wire       sim_pass_valid,
    output wire [31:0] sim_pass_value,
    output wire       trap,
    output wire [31:0] trap_pc,
    output wire [31:0] trap_instr,
    output wire [31:0] trap_cause,
    output wire       spi_cs_no,
    output wire [3:0] spi_dq_o,
    output wire [3:0] spi_dq_oe,
    input  wire [3:0] spi_dq_i,
    output wire       spi_sck_o,
    output wire       flash_rst_no,
    input  wire       jtag_tck,
    input  wire       jtag_tms,
    input  wire       jtag_tdi,
    output wire       jtag_tdo
);
    localparam [31:0] RESET_VECTOR = 32'h8000_0000;
    localparam [31:0] UART_BASE = 32'h1000_0000;
    localparam [31:0] UART_MASK = 32'hffff_f000;
    localparam [31:0] GPIO_BASE = 32'h1000_1000;
    localparam [31:0] GPIO_MASK = 32'hffff_f000;
    localparam [31:0] SPI_BASE = 32'h1000_2000;
    localparam [31:0] SPI_MASK = 32'hffff_f000;
    localparam [31:0] SPI_XIP_BASE = 32'h2000_0000;
    localparam [31:0] PERIPH_BASE = 32'h1000_0000;
    localparam [31:0] PERIPH_MASK = 32'hffff_c000;
    localparam [31:0] CLINT_BASE = 32'h0200_0000;
    localparam [31:0] CLINT_MASK = 32'hffff_0000;
    localparam [31:0] SYSCTRL_BASE = 32'h0000_0000;
    localparam [31:0] SYSCTRL_MASK = 32'hf000_0000;
    localparam [31:0] PLIC_BASE = 32'h0c00_0000;
    localparam [31:0] PLIC_MASK = 32'hff00_0000;

    // Interrupt nets (peripherals -> cluster)
    wire        timer_irq;
    wire        software_irq;

    // Data-memory observation (cluster outputs; read by sim_pass block + TBs)
    wire        dmem_valid;
    wire        dmem_we;
    wire [31:0] dmem_addr;
    wire [31:0] dmem_wdata;
    wire        dmem_ready;
    wire        dmem_resp_ready;
    wire        dmem_resp_valid;
    wire        dmem_resp_err;

    // Data AXI master: cluster -> crossbar s_data_axi_*
    wire [31:0] core_axi_awaddr;
    wire        core_axi_awvalid;
    wire        core_axi_awready;
    wire [31:0] core_axi_wdata;
    wire [3:0]  core_axi_wstrb;
    wire        core_axi_wvalid;
    wire        core_axi_wready;
    wire [1:0]  core_axi_bresp;
    wire        core_axi_bvalid;
    wire        core_axi_bready;
    wire [31:0] core_axi_araddr;
    wire        core_axi_arvalid;
    wire        core_axi_arready;
    wire [31:0] core_axi_rdata;
    wire [1:0]  core_axi_rresp;
    wire        core_axi_rvalid;
    wire        core_axi_rready;

    // Debug AXI master: cluster -> crossbar s_debug_axi_*
    wire [31:0] dbg_axi_awaddr;
    wire        dbg_axi_awvalid;
    wire        dbg_axi_awready;
    wire [31:0] dbg_axi_wdata;
    wire [3:0]  dbg_axi_wstrb;
    wire        dbg_axi_wvalid;
    wire        dbg_axi_wready;
    wire [1:0]  dbg_axi_bresp;
    wire        dbg_axi_bvalid;
    wire        dbg_axi_bready;
    wire [31:0] dbg_axi_araddr;
    wire        dbg_axi_arvalid;
    wire        dbg_axi_arready;
    wire [31:0] dbg_axi_rdata;
    wire [1:0]  dbg_axi_rresp;
    wire        dbg_axi_rvalid;
    wire        dbg_axi_rready;

    wire [31:0] sysctrl_axi_awaddr;
    wire        sysctrl_axi_awvalid;
    wire        sysctrl_axi_awready;
    wire [31:0] sysctrl_axi_wdata;
    wire [3:0]  sysctrl_axi_wstrb;
    wire        sysctrl_axi_wvalid;
    wire        sysctrl_axi_wready;
    wire [1:0]  sysctrl_axi_bresp;
    wire        sysctrl_axi_bvalid;
    wire        sysctrl_axi_bready;
    wire [31:0] sysctrl_axi_araddr;
    wire        sysctrl_axi_arvalid;
    wire        sysctrl_axi_arready;
    wire [31:0] sysctrl_axi_rdata;
    wire [1:0]  sysctrl_axi_rresp;
    wire        sysctrl_axi_rvalid;
    wire        sysctrl_axi_rready;

    wire [31:0] sysctrl_rest_axi_awaddr;
    wire        sysctrl_rest_axi_awvalid;
    wire        sysctrl_rest_axi_awready;
    wire [31:0] sysctrl_rest_axi_wdata;
    wire [3:0]  sysctrl_rest_axi_wstrb;
    wire        sysctrl_rest_axi_wvalid;
    wire        sysctrl_rest_axi_wready;
    wire [1:0]  sysctrl_rest_axi_bresp;
    wire        sysctrl_rest_axi_bvalid;
    wire        sysctrl_rest_axi_bready;
    wire [31:0] sysctrl_rest_axi_araddr;
    wire        sysctrl_rest_axi_arvalid;
    wire        sysctrl_rest_axi_arready;
    wire [31:0] sysctrl_rest_axi_rdata;
    wire [1:0]  sysctrl_rest_axi_rresp;
    wire        sysctrl_rest_axi_rvalid;
    wire        sysctrl_rest_axi_rready;

    /* verilator lint_off UNUSEDSIGNAL */
    wire        unused_rom_axi_awready;
    wire        unused_rom_axi_wready;
    wire [1:0]  unused_rom_axi_bresp;
    wire        unused_rom_axi_bvalid;
    wire [31:0] unused_sys_axi_awaddr;
    wire        unused_sys_axi_awvalid;
    wire [31:0] unused_sys_axi_wdata;
    wire [3:0]  unused_sys_axi_wstrb;
    wire        unused_sys_axi_wvalid;
    wire        unused_sys_axi_bready;
    wire [31:0] unused_sys_axi_araddr;
    wire        unused_sys_axi_arvalid;
    wire        unused_sys_axi_rready;
    /* verilator lint_on UNUSEDSIGNAL */

    wire [31:0] slow_axi_awaddr;
    wire        slow_axi_awvalid;
    wire        slow_axi_awready;
    wire [31:0] slow_axi_wdata;
    wire [3:0]  slow_axi_wstrb;
    wire        slow_axi_wvalid;
    wire        slow_axi_wready;
    wire [1:0]  slow_axi_bresp;
    wire        slow_axi_bvalid;
    wire        slow_axi_bready;
    wire [31:0] slow_axi_araddr;
    wire        slow_axi_arvalid;
    wire        slow_axi_arready;
    wire [31:0] slow_axi_rdata;
    wire [1:0]  slow_axi_rresp;
    wire        slow_axi_rvalid;
    wire        slow_axi_rready;

    wire [31:0] spi_xip_axi_awaddr;
    wire        spi_xip_axi_awvalid;
    wire        spi_xip_axi_awready;
    wire [31:0] spi_xip_axi_wdata;
    wire [3:0]  spi_xip_axi_wstrb;
    wire        spi_xip_axi_wvalid;
    wire        spi_xip_axi_wready;
    wire [1:0]  spi_xip_axi_bresp;
    wire        spi_xip_axi_bvalid;
    wire        spi_xip_axi_bready;
    wire [31:0] spi_xip_axi_araddr;
    wire        spi_xip_axi_arvalid;
    wire        spi_xip_axi_arready;
    wire [31:0] spi_xip_axi_rdata;
    wire [1:0]  spi_xip_axi_rresp;
    wire        spi_xip_axi_rvalid;
    wire        spi_xip_axi_rready;

    wire [31:0] clint_axi_awaddr;
    wire        clint_axi_awvalid;
    wire        clint_axi_awready;
    wire [31:0] clint_axi_wdata;
    wire [3:0]  clint_axi_wstrb;
    wire        clint_axi_wvalid;
    wire        clint_axi_wready;
    wire [1:0]  clint_axi_bresp;
    wire        clint_axi_bvalid;
    wire        clint_axi_bready;
    wire [31:0] clint_axi_araddr;
    wire        clint_axi_arvalid;
    wire        clint_axi_arready;
    wire [31:0] clint_axi_rdata;
    wire [1:0]  clint_axi_rresp;
    wire        clint_axi_rvalid;
    wire        clint_axi_rready;

    wire [31:0] plic_axi_awaddr;
    wire        plic_axi_awvalid;
    wire        plic_axi_awready;
    wire [31:0] plic_axi_wdata;
    wire [3:0]  plic_axi_wstrb;
    wire        plic_axi_wvalid;
    wire        plic_axi_wready;
    wire [1:0]  plic_axi_bresp;
    wire        plic_axi_bvalid;
    wire        plic_axi_bready;
    wire [31:0] plic_axi_araddr;
    wire        plic_axi_arvalid;
    wire        plic_axi_arready;
    wire [31:0] plic_axi_rdata;
    wire [1:0]  plic_axi_rresp;
    wire        plic_axi_rvalid;
    wire        plic_axi_rready;

    /* verilator lint_off UNUSEDSIGNAL */
    wire [31:0] unused_plic_rest_axi_awaddr;
    wire        unused_plic_rest_axi_awvalid;
    wire [31:0] unused_plic_rest_axi_wdata;
    wire [3:0]  unused_plic_rest_axi_wstrb;
    wire        unused_plic_rest_axi_wvalid;
    wire        unused_plic_rest_axi_bready;
    wire [31:0] unused_plic_rest_axi_araddr;
    wire        unused_plic_rest_axi_arvalid;
    wire        unused_plic_rest_axi_rready;
    /* verilator lint_on UNUSEDSIGNAL */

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
    wire        uart_irq;
    wire        external_irq;

    wire [31:0] periph_axi_awaddr;
    wire        periph_axi_awvalid;
    wire        periph_axi_awready;
    wire [31:0] periph_axi_wdata;
    wire [3:0]  periph_axi_wstrb;
    wire        periph_axi_wvalid;
    wire        periph_axi_wready;
    wire [1:0]  periph_axi_bresp;
    wire        periph_axi_bvalid;
    wire        periph_axi_bready;
    wire [31:0] periph_axi_araddr;
    wire        periph_axi_arvalid;
    wire        periph_axi_arready;
    wire [31:0] periph_axi_rdata;
    wire [1:0]  periph_axi_rresp;
    wire        periph_axi_rvalid;
    wire        periph_axi_rready;

    wire [31:0] periph_rest_axi_awaddr;
    wire        periph_rest_axi_awvalid;
    wire        periph_rest_axi_awready;
    wire [31:0] periph_rest_axi_wdata;
    wire [3:0]  periph_rest_axi_wstrb;
    wire        periph_rest_axi_wvalid;
    wire        periph_rest_axi_wready;
    wire [1:0]  periph_rest_axi_bresp;
    wire        periph_rest_axi_bvalid;
    wire        periph_rest_axi_bready;
    wire [31:0] periph_rest_axi_araddr;
    wire        periph_rest_axi_arvalid;
    wire        periph_rest_axi_arready;
    wire [31:0] periph_rest_axi_rdata;
    wire [1:0]  periph_rest_axi_rresp;
    wire        periph_rest_axi_rvalid;
    wire        periph_rest_axi_rready;

    wire [31:0] gpio_axi_awaddr;
    wire        gpio_axi_awvalid;
    wire        gpio_axi_awready;
    wire [31:0] gpio_axi_wdata;
    wire [3:0]  gpio_axi_wstrb;
    wire        gpio_axi_wvalid;
    wire        gpio_axi_wready;
    wire [1:0]  gpio_axi_bresp;
    wire        gpio_axi_bvalid;
    wire        gpio_axi_bready;
    wire [31:0] gpio_axi_araddr;
    wire        gpio_axi_arvalid;
    wire        gpio_axi_arready;
    wire [31:0] gpio_axi_rdata;
    wire [1:0]  gpio_axi_rresp;
    wire        gpio_axi_rvalid;
    wire        gpio_axi_rready;

    wire [31:0] spi_axi_awaddr;
    wire        spi_axi_awvalid;
    wire        spi_axi_awready;
    wire [31:0] spi_axi_wdata;
    wire [3:0]  spi_axi_wstrb;
    wire        spi_axi_wvalid;
    wire        spi_axi_wready;
    wire [1:0]  spi_axi_bresp;
    wire        spi_axi_bvalid;
    wire        spi_axi_bready;
    wire [31:0] spi_axi_araddr;
    wire        spi_axi_arvalid;
    wire        spi_axi_arready;
    wire [31:0] spi_axi_rdata;
    wire [1:0]  spi_axi_rresp;
    wire        spi_axi_rvalid;
    wire        spi_axi_rready;

    // Instruction-fetch AXI master: cluster -> crossbar s_ifetch_axi_*
    wire [31:0] ifetch_axi_araddr;
    wire        ifetch_axi_arvalid;
    wire        ifetch_axi_arready;
    wire [31:0] ifetch_axi_rdata;
    wire [1:0]  ifetch_axi_rresp;
    wire        ifetch_axi_rvalid;
    wire        ifetch_axi_rready;

    // Core reset (computed inside the cluster, consumed by the SoC fabric)
    wire        soc_rst_n;

    /* verilator lint_off UNUSEDSIGNAL */
    wire [31:0] unused_boot_rom_if_rdata;
    /* verilator lint_on UNUSEDSIGNAL */

    m32_core_cluster #(
        .RESET_VECTOR(RESET_VECTOR),
        .ENABLE_RVC(ENABLE_RVC),
        .ENABLE_DEBUG(ENABLE_DEBUG),
        .TCM_WORDS(TCM_WORDS),
        .TCM_ADDR_MSB(TCM_ADDR_MSB),
        .ITCM_INIT_FILE(ITCM_INIT_FILE),
        .DTCM_INIT_FILE(DTCM_INIT_FILE)
    ) u_cluster (
        .clk(clk),
        .rst_n(rst_n),
        .timer_irq(timer_irq),
        .software_irq(software_irq),
        .external_irq(external_irq),
        .jtag_tck(jtag_tck),
        .jtag_tms(jtag_tms),
        .jtag_tdi(jtag_tdi),
        .jtag_tdo(jtag_tdo),
        .soc_rst_n(soc_rst_n),
        .trap(trap),
        .trap_pc(trap_pc),
        .trap_instr(trap_instr),
        .trap_cause(trap_cause),
        .dmem_valid(dmem_valid),
        .dmem_we(dmem_we),
        .dmem_addr(dmem_addr),
        .dmem_wdata(dmem_wdata),
        .dmem_ready(dmem_ready),
        .dmem_resp_ready(dmem_resp_ready),
        .dmem_resp_valid(dmem_resp_valid),
        .dmem_resp_err(dmem_resp_err),
        .m_ifetch_axi_araddr(ifetch_axi_araddr),
        .m_ifetch_axi_arvalid(ifetch_axi_arvalid),
        .m_ifetch_axi_arready(ifetch_axi_arready),
        .m_ifetch_axi_rdata(ifetch_axi_rdata),
        .m_ifetch_axi_rresp(ifetch_axi_rresp),
        .m_ifetch_axi_rvalid(ifetch_axi_rvalid),
        .m_ifetch_axi_rready(ifetch_axi_rready),
        .m_data_axi_awaddr(core_axi_awaddr),
        .m_data_axi_awvalid(core_axi_awvalid),
        .m_data_axi_awready(core_axi_awready),
        .m_data_axi_wdata(core_axi_wdata),
        .m_data_axi_wstrb(core_axi_wstrb),
        .m_data_axi_wvalid(core_axi_wvalid),
        .m_data_axi_wready(core_axi_wready),
        .m_data_axi_bresp(core_axi_bresp),
        .m_data_axi_bvalid(core_axi_bvalid),
        .m_data_axi_bready(core_axi_bready),
        .m_data_axi_araddr(core_axi_araddr),
        .m_data_axi_arvalid(core_axi_arvalid),
        .m_data_axi_arready(core_axi_arready),
        .m_data_axi_rdata(core_axi_rdata),
        .m_data_axi_rresp(core_axi_rresp),
        .m_data_axi_rvalid(core_axi_rvalid),
        .m_data_axi_rready(core_axi_rready),
        .m_debug_axi_awaddr(dbg_axi_awaddr),
        .m_debug_axi_awvalid(dbg_axi_awvalid),
        .m_debug_axi_awready(dbg_axi_awready),
        .m_debug_axi_wdata(dbg_axi_wdata),
        .m_debug_axi_wstrb(dbg_axi_wstrb),
        .m_debug_axi_wvalid(dbg_axi_wvalid),
        .m_debug_axi_wready(dbg_axi_wready),
        .m_debug_axi_bresp(dbg_axi_bresp),
        .m_debug_axi_bvalid(dbg_axi_bvalid),
        .m_debug_axi_bready(dbg_axi_bready),
        .m_debug_axi_araddr(dbg_axi_araddr),
        .m_debug_axi_arvalid(dbg_axi_arvalid),
        .m_debug_axi_arready(dbg_axi_arready),
        .m_debug_axi_rdata(dbg_axi_rdata),
        .m_debug_axi_rresp(dbg_axi_rresp),
        .m_debug_axi_rvalid(dbg_axi_rvalid),
        .m_debug_axi_rready(dbg_axi_rready)
    );

    m32_axi_bus_xbar u_bus_xbar (
        .clk(clk),
        .rst_n(soc_rst_n),
        .s_ifetch_axi_araddr(ifetch_axi_araddr),
        .s_ifetch_axi_arvalid(ifetch_axi_arvalid),
        .s_ifetch_axi_arready(ifetch_axi_arready),
        .s_ifetch_axi_rdata(ifetch_axi_rdata),
        .s_ifetch_axi_rresp(ifetch_axi_rresp),
        .s_ifetch_axi_rvalid(ifetch_axi_rvalid),
        .s_ifetch_axi_rready(ifetch_axi_rready),
        .s_data_axi_awaddr(core_axi_awaddr),
        .s_data_axi_awvalid(core_axi_awvalid),
        .s_data_axi_awready(core_axi_awready),
        .s_data_axi_wdata(core_axi_wdata),
        .s_data_axi_wstrb(core_axi_wstrb),
        .s_data_axi_wvalid(core_axi_wvalid),
        .s_data_axi_wready(core_axi_wready),
        .s_data_axi_bresp(core_axi_bresp),
        .s_data_axi_bvalid(core_axi_bvalid),
        .s_data_axi_bready(core_axi_bready),
        .s_data_axi_araddr(core_axi_araddr),
        .s_data_axi_arvalid(core_axi_arvalid),
        .s_data_axi_arready(core_axi_arready),
        .s_data_axi_rdata(core_axi_rdata),
        .s_data_axi_rresp(core_axi_rresp),
        .s_data_axi_rvalid(core_axi_rvalid),
        .s_data_axi_rready(core_axi_rready),
        .s_debug_axi_awaddr(dbg_axi_awaddr),
        .s_debug_axi_awvalid(dbg_axi_awvalid),
        .s_debug_axi_awready(dbg_axi_awready),
        .s_debug_axi_wdata(dbg_axi_wdata),
        .s_debug_axi_wstrb(dbg_axi_wstrb),
        .s_debug_axi_wvalid(dbg_axi_wvalid),
        .s_debug_axi_wready(dbg_axi_wready),
        .s_debug_axi_bresp(dbg_axi_bresp),
        .s_debug_axi_bvalid(dbg_axi_bvalid),
        .s_debug_axi_bready(dbg_axi_bready),
        .s_debug_axi_araddr(dbg_axi_araddr),
        .s_debug_axi_arvalid(dbg_axi_arvalid),
        .s_debug_axi_arready(dbg_axi_arready),
        .s_debug_axi_rdata(dbg_axi_rdata),
        .s_debug_axi_rresp(dbg_axi_rresp),
        .s_debug_axi_rvalid(dbg_axi_rvalid),
        .s_debug_axi_rready(dbg_axi_rready),
        .m_rom_axi_araddr(rom_axi_araddr),
        .m_rom_axi_arvalid(rom_axi_arvalid),
        .m_rom_axi_arready(rom_axi_arready),
        .m_rom_axi_rdata(rom_axi_rdata),
        .m_rom_axi_rresp(rom_axi_rresp),
        .m_rom_axi_rvalid(rom_axi_rvalid),
        .m_rom_axi_rready(rom_axi_rready),
        .m_bram_axi_awaddr(bram_axi_awaddr),
        .m_bram_axi_awvalid(bram_axi_awvalid),
        .m_bram_axi_awready(bram_axi_awready),
        .m_bram_axi_wdata(bram_axi_wdata),
        .m_bram_axi_wstrb(bram_axi_wstrb),
        .m_bram_axi_wvalid(bram_axi_wvalid),
        .m_bram_axi_wready(bram_axi_wready),
        .m_bram_axi_bresp(bram_axi_bresp),
        .m_bram_axi_bvalid(bram_axi_bvalid),
        .m_bram_axi_bready(bram_axi_bready),
        .m_bram_axi_araddr(bram_axi_araddr),
        .m_bram_axi_arvalid(bram_axi_arvalid),
        .m_bram_axi_arready(bram_axi_arready),
        .m_bram_axi_rdata(bram_axi_rdata),
        .m_bram_axi_rresp(bram_axi_rresp),
        .m_bram_axi_rvalid(bram_axi_rvalid),
        .m_bram_axi_rready(bram_axi_rready),
        .m_xip_axi_awaddr(spi_xip_axi_awaddr),
        .m_xip_axi_awvalid(spi_xip_axi_awvalid),
        .m_xip_axi_awready(spi_xip_axi_awready),
        .m_xip_axi_wdata(spi_xip_axi_wdata),
        .m_xip_axi_wstrb(spi_xip_axi_wstrb),
        .m_xip_axi_wvalid(spi_xip_axi_wvalid),
        .m_xip_axi_wready(spi_xip_axi_wready),
        .m_xip_axi_bresp(spi_xip_axi_bresp),
        .m_xip_axi_bvalid(spi_xip_axi_bvalid),
        .m_xip_axi_bready(spi_xip_axi_bready),
        .m_xip_axi_araddr(spi_xip_axi_araddr),
        .m_xip_axi_arvalid(spi_xip_axi_arvalid),
        .m_xip_axi_arready(spi_xip_axi_arready),
        .m_xip_axi_rdata(spi_xip_axi_rdata),
        .m_xip_axi_rresp(spi_xip_axi_rresp),
        .m_xip_axi_rvalid(spi_xip_axi_rvalid),
        .m_xip_axi_rready(spi_xip_axi_rready),
        .m_slow_axi_awaddr(slow_axi_awaddr),
        .m_slow_axi_awvalid(slow_axi_awvalid),
        .m_slow_axi_awready(slow_axi_awready),
        .m_slow_axi_wdata(slow_axi_wdata),
        .m_slow_axi_wstrb(slow_axi_wstrb),
        .m_slow_axi_wvalid(slow_axi_wvalid),
        .m_slow_axi_wready(slow_axi_wready),
        .m_slow_axi_bresp(slow_axi_bresp),
        .m_slow_axi_bvalid(slow_axi_bvalid),
        .m_slow_axi_bready(slow_axi_bready),
        .m_slow_axi_araddr(slow_axi_araddr),
        .m_slow_axi_arvalid(slow_axi_arvalid),
        .m_slow_axi_arready(slow_axi_arready),
        .m_slow_axi_rdata(slow_axi_rdata),
        .m_slow_axi_rresp(slow_axi_rresp),
        .m_slow_axi_rvalid(slow_axi_rvalid),
        .m_slow_axi_rready(slow_axi_rready)
    );

    m32_axi_interconnect_3x1 #(
        .SLAVE0_BASE(SYSCTRL_BASE),
        .SLAVE0_MASK(SYSCTRL_MASK),
        .SLAVE1_BASE(PERIPH_BASE),
        .SLAVE1_MASK(PERIPH_MASK),
        .SLAVE2_BASE(32'h0000_0000),
        .SLAVE2_MASK(32'h0000_0000)
    ) axi_bus_decode (
        .clk(clk),
        .rst_n(soc_rst_n),
        .s_axi_awaddr(slow_axi_awaddr),
        .s_axi_awvalid(slow_axi_awvalid),
        .s_axi_awready(slow_axi_awready),
        .s_axi_wdata(slow_axi_wdata),
        .s_axi_wstrb(slow_axi_wstrb),
        .s_axi_wvalid(slow_axi_wvalid),
        .s_axi_wready(slow_axi_wready),
        .s_axi_bresp(slow_axi_bresp),
        .s_axi_bvalid(slow_axi_bvalid),
        .s_axi_bready(slow_axi_bready),
        .s_axi_araddr(slow_axi_araddr),
        .s_axi_arvalid(slow_axi_arvalid),
        .s_axi_arready(slow_axi_arready),
        .s_axi_rdata(slow_axi_rdata),
        .s_axi_rresp(slow_axi_rresp),
        .s_axi_rvalid(slow_axi_rvalid),
        .s_axi_rready(slow_axi_rready),
        .m0_axi_awaddr(sysctrl_axi_awaddr),
        .m0_axi_awvalid(sysctrl_axi_awvalid),
        .m0_axi_awready(sysctrl_axi_awready),
        .m0_axi_wdata(sysctrl_axi_wdata),
        .m0_axi_wstrb(sysctrl_axi_wstrb),
        .m0_axi_wvalid(sysctrl_axi_wvalid),
        .m0_axi_wready(sysctrl_axi_wready),
        .m0_axi_bresp(sysctrl_axi_bresp),
        .m0_axi_bvalid(sysctrl_axi_bvalid),
        .m0_axi_bready(sysctrl_axi_bready),
        .m0_axi_araddr(sysctrl_axi_araddr),
        .m0_axi_arvalid(sysctrl_axi_arvalid),
        .m0_axi_arready(sysctrl_axi_arready),
        .m0_axi_rdata(sysctrl_axi_rdata),
        .m0_axi_rresp(sysctrl_axi_rresp),
        .m0_axi_rvalid(sysctrl_axi_rvalid),
        .m0_axi_rready(sysctrl_axi_rready),
        .m1_axi_awaddr(periph_axi_awaddr),
        .m1_axi_awvalid(periph_axi_awvalid),
        .m1_axi_awready(periph_axi_awready),
        .m1_axi_wdata(periph_axi_wdata),
        .m1_axi_wstrb(periph_axi_wstrb),
        .m1_axi_wvalid(periph_axi_wvalid),
        .m1_axi_wready(periph_axi_wready),
        .m1_axi_bresp(periph_axi_bresp),
        .m1_axi_bvalid(periph_axi_bvalid),
        .m1_axi_bready(periph_axi_bready),
        .m1_axi_araddr(periph_axi_araddr),
        .m1_axi_arvalid(periph_axi_arvalid),
        .m1_axi_arready(periph_axi_arready),
        .m1_axi_rdata(periph_axi_rdata),
        .m1_axi_rresp(periph_axi_rresp),
        .m1_axi_rvalid(periph_axi_rvalid),
        .m1_axi_rready(periph_axi_rready),
        .m2_axi_awaddr(unused_sys_axi_awaddr),
        .m2_axi_awvalid(unused_sys_axi_awvalid),
        .m2_axi_awready(1'b1),
        .m2_axi_wdata(unused_sys_axi_wdata),
        .m2_axi_wstrb(unused_sys_axi_wstrb),
        .m2_axi_wvalid(unused_sys_axi_wvalid),
        .m2_axi_wready(1'b1),
        .m2_axi_bresp(2'b11),
        .m2_axi_bvalid(1'b1),
        .m2_axi_bready(unused_sys_axi_bready),
        .m2_axi_araddr(unused_sys_axi_araddr),
        .m2_axi_arvalid(unused_sys_axi_arvalid),
        .m2_axi_arready(1'b1),
        .m2_axi_rdata(32'b0),
        .m2_axi_rresp(2'b11),
        .m2_axi_rvalid(1'b1),
        .m2_axi_rready(unused_sys_axi_rready)
    );

    m32_axi_interconnect_2x1 #(
        .SLAVE0_BASE(CLINT_BASE),
        .SLAVE0_MASK(CLINT_MASK),
        .SLAVE1_BASE(32'h0000_0000),
        .SLAVE1_MASK(32'h0000_0000)
    ) axi_sysctrl_decode (
        .clk(clk),
        .rst_n(soc_rst_n),
        .s_axi_awaddr(sysctrl_axi_awaddr),
        .s_axi_awvalid(sysctrl_axi_awvalid),
        .s_axi_awready(sysctrl_axi_awready),
        .s_axi_wdata(sysctrl_axi_wdata),
        .s_axi_wstrb(sysctrl_axi_wstrb),
        .s_axi_wvalid(sysctrl_axi_wvalid),
        .s_axi_wready(sysctrl_axi_wready),
        .s_axi_bresp(sysctrl_axi_bresp),
        .s_axi_bvalid(sysctrl_axi_bvalid),
        .s_axi_bready(sysctrl_axi_bready),
        .s_axi_araddr(sysctrl_axi_araddr),
        .s_axi_arvalid(sysctrl_axi_arvalid),
        .s_axi_arready(sysctrl_axi_arready),
        .s_axi_rdata(sysctrl_axi_rdata),
        .s_axi_rresp(sysctrl_axi_rresp),
        .s_axi_rvalid(sysctrl_axi_rvalid),
        .s_axi_rready(sysctrl_axi_rready),
        .m0_axi_awaddr(clint_axi_awaddr),
        .m0_axi_awvalid(clint_axi_awvalid),
        .m0_axi_awready(clint_axi_awready),
        .m0_axi_wdata(clint_axi_wdata),
        .m0_axi_wstrb(clint_axi_wstrb),
        .m0_axi_wvalid(clint_axi_wvalid),
        .m0_axi_wready(clint_axi_wready),
        .m0_axi_bresp(clint_axi_bresp),
        .m0_axi_bvalid(clint_axi_bvalid),
        .m0_axi_bready(clint_axi_bready),
        .m0_axi_araddr(clint_axi_araddr),
        .m0_axi_arvalid(clint_axi_arvalid),
        .m0_axi_arready(clint_axi_arready),
        .m0_axi_rdata(clint_axi_rdata),
        .m0_axi_rresp(clint_axi_rresp),
        .m0_axi_rvalid(clint_axi_rvalid),
        .m0_axi_rready(clint_axi_rready),
        .m1_axi_awaddr(sysctrl_rest_axi_awaddr),
        .m1_axi_awvalid(sysctrl_rest_axi_awvalid),
        .m1_axi_awready(sysctrl_rest_axi_awready),
        .m1_axi_wdata(sysctrl_rest_axi_wdata),
        .m1_axi_wstrb(sysctrl_rest_axi_wstrb),
        .m1_axi_wvalid(sysctrl_rest_axi_wvalid),
        .m1_axi_wready(sysctrl_rest_axi_wready),
        .m1_axi_bresp(sysctrl_rest_axi_bresp),
        .m1_axi_bvalid(sysctrl_rest_axi_bvalid),
        .m1_axi_bready(sysctrl_rest_axi_bready),
        .m1_axi_araddr(sysctrl_rest_axi_araddr),
        .m1_axi_arvalid(sysctrl_rest_axi_arvalid),
        .m1_axi_arready(sysctrl_rest_axi_arready),
        .m1_axi_rdata(sysctrl_rest_axi_rdata),
        .m1_axi_rresp(sysctrl_rest_axi_rresp),
        .m1_axi_rvalid(sysctrl_rest_axi_rvalid),
        .m1_axi_rready(sysctrl_rest_axi_rready)
    );

    m32_axi_interconnect_2x1 #(
        .SLAVE0_BASE(PLIC_BASE),
        .SLAVE0_MASK(PLIC_MASK),
        .SLAVE1_BASE(32'hffff_ffff),
        .SLAVE1_MASK(32'hffff_ffff)
    ) axi_plic_decode (
        .clk(clk),
        .rst_n(soc_rst_n),
        .s_axi_awaddr(sysctrl_rest_axi_awaddr),
        .s_axi_awvalid(sysctrl_rest_axi_awvalid),
        .s_axi_awready(sysctrl_rest_axi_awready),
        .s_axi_wdata(sysctrl_rest_axi_wdata),
        .s_axi_wstrb(sysctrl_rest_axi_wstrb),
        .s_axi_wvalid(sysctrl_rest_axi_wvalid),
        .s_axi_wready(sysctrl_rest_axi_wready),
        .s_axi_bresp(sysctrl_rest_axi_bresp),
        .s_axi_bvalid(sysctrl_rest_axi_bvalid),
        .s_axi_bready(sysctrl_rest_axi_bready),
        .s_axi_araddr(sysctrl_rest_axi_araddr),
        .s_axi_arvalid(sysctrl_rest_axi_arvalid),
        .s_axi_arready(sysctrl_rest_axi_arready),
        .s_axi_rdata(sysctrl_rest_axi_rdata),
        .s_axi_rresp(sysctrl_rest_axi_rresp),
        .s_axi_rvalid(sysctrl_rest_axi_rvalid),
        .s_axi_rready(sysctrl_rest_axi_rready),
        .m0_axi_awaddr(plic_axi_awaddr),
        .m0_axi_awvalid(plic_axi_awvalid),
        .m0_axi_awready(plic_axi_awready),
        .m0_axi_wdata(plic_axi_wdata),
        .m0_axi_wstrb(plic_axi_wstrb),
        .m0_axi_wvalid(plic_axi_wvalid),
        .m0_axi_wready(plic_axi_wready),
        .m0_axi_bresp(plic_axi_bresp),
        .m0_axi_bvalid(plic_axi_bvalid),
        .m0_axi_bready(plic_axi_bready),
        .m0_axi_araddr(plic_axi_araddr),
        .m0_axi_arvalid(plic_axi_arvalid),
        .m0_axi_arready(plic_axi_arready),
        .m0_axi_rdata(plic_axi_rdata),
        .m0_axi_rresp(plic_axi_rresp),
        .m0_axi_rvalid(plic_axi_rvalid),
        .m0_axi_rready(plic_axi_rready),
        .m1_axi_awaddr(unused_plic_rest_axi_awaddr),
        .m1_axi_awvalid(unused_plic_rest_axi_awvalid),
        .m1_axi_awready(1'b1),
        .m1_axi_wdata(unused_plic_rest_axi_wdata),
        .m1_axi_wstrb(unused_plic_rest_axi_wstrb),
        .m1_axi_wvalid(unused_plic_rest_axi_wvalid),
        .m1_axi_wready(1'b1),
        .m1_axi_bresp(2'b11),
        .m1_axi_bvalid(1'b1),
        .m1_axi_bready(unused_plic_rest_axi_bready),
        .m1_axi_araddr(unused_plic_rest_axi_araddr),
        .m1_axi_arvalid(unused_plic_rest_axi_arvalid),
        .m1_axi_arready(1'b1),
        .m1_axi_rdata(32'b0),
        .m1_axi_rresp(2'b11),
        .m1_axi_rvalid(1'b1),
        .m1_axi_rready(unused_plic_rest_axi_rready)
    );

    m32_axi_interconnect_2x1 #(
        .SLAVE0_BASE(UART_BASE),
        .SLAVE0_MASK(UART_MASK),
        .SLAVE1_BASE(32'h0000_0000),
        .SLAVE1_MASK(32'h0000_0000)
    ) axi_periph_decode (
        .clk(clk),
        .rst_n(soc_rst_n),
        .s_axi_awaddr(periph_axi_awaddr),
        .s_axi_awvalid(periph_axi_awvalid),
        .s_axi_awready(periph_axi_awready),
        .s_axi_wdata(periph_axi_wdata),
        .s_axi_wstrb(periph_axi_wstrb),
        .s_axi_wvalid(periph_axi_wvalid),
        .s_axi_wready(periph_axi_wready),
        .s_axi_bresp(periph_axi_bresp),
        .s_axi_bvalid(periph_axi_bvalid),
        .s_axi_bready(periph_axi_bready),
        .s_axi_araddr(periph_axi_araddr),
        .s_axi_arvalid(periph_axi_arvalid),
        .s_axi_arready(periph_axi_arready),
        .s_axi_rdata(periph_axi_rdata),
        .s_axi_rresp(periph_axi_rresp),
        .s_axi_rvalid(periph_axi_rvalid),
        .s_axi_rready(periph_axi_rready),
        .m0_axi_awaddr(uart_axi_awaddr),
        .m0_axi_awvalid(uart_axi_awvalid),
        .m0_axi_awready(uart_axi_awready),
        .m0_axi_wdata(uart_axi_wdata),
        .m0_axi_wstrb(uart_axi_wstrb),
        .m0_axi_wvalid(uart_axi_wvalid),
        .m0_axi_wready(uart_axi_wready),
        .m0_axi_bresp(uart_axi_bresp),
        .m0_axi_bvalid(uart_axi_bvalid),
        .m0_axi_bready(uart_axi_bready),
        .m0_axi_araddr(uart_axi_araddr),
        .m0_axi_arvalid(uart_axi_arvalid),
        .m0_axi_arready(uart_axi_arready),
        .m0_axi_rdata(uart_axi_rdata),
        .m0_axi_rresp(uart_axi_rresp),
        .m0_axi_rvalid(uart_axi_rvalid),
        .m0_axi_rready(uart_axi_rready),
        .m1_axi_awaddr(periph_rest_axi_awaddr),
        .m1_axi_awvalid(periph_rest_axi_awvalid),
        .m1_axi_awready(periph_rest_axi_awready),
        .m1_axi_wdata(periph_rest_axi_wdata),
        .m1_axi_wstrb(periph_rest_axi_wstrb),
        .m1_axi_wvalid(periph_rest_axi_wvalid),
        .m1_axi_wready(periph_rest_axi_wready),
        .m1_axi_bresp(periph_rest_axi_bresp),
        .m1_axi_bvalid(periph_rest_axi_bvalid),
        .m1_axi_bready(periph_rest_axi_bready),
        .m1_axi_araddr(periph_rest_axi_araddr),
        .m1_axi_arvalid(periph_rest_axi_arvalid),
        .m1_axi_arready(periph_rest_axi_arready),
        .m1_axi_rdata(periph_rest_axi_rdata),
        .m1_axi_rresp(periph_rest_axi_rresp),
        .m1_axi_rvalid(periph_rest_axi_rvalid),
        .m1_axi_rready(periph_rest_axi_rready)
    );

    m32_axi_interconnect_2x1 #(
        .SLAVE0_BASE(GPIO_BASE),
        .SLAVE0_MASK(GPIO_MASK),
        .SLAVE1_BASE(SPI_BASE),
        .SLAVE1_MASK(SPI_MASK)
    ) axi_periph_rest_decode (
        .clk(clk),
        .rst_n(soc_rst_n),
        .s_axi_awaddr(periph_rest_axi_awaddr),
        .s_axi_awvalid(periph_rest_axi_awvalid),
        .s_axi_awready(periph_rest_axi_awready),
        .s_axi_wdata(periph_rest_axi_wdata),
        .s_axi_wstrb(periph_rest_axi_wstrb),
        .s_axi_wvalid(periph_rest_axi_wvalid),
        .s_axi_wready(periph_rest_axi_wready),
        .s_axi_bresp(periph_rest_axi_bresp),
        .s_axi_bvalid(periph_rest_axi_bvalid),
        .s_axi_bready(periph_rest_axi_bready),
        .s_axi_araddr(periph_rest_axi_araddr),
        .s_axi_arvalid(periph_rest_axi_arvalid),
        .s_axi_arready(periph_rest_axi_arready),
        .s_axi_rdata(periph_rest_axi_rdata),
        .s_axi_rresp(periph_rest_axi_rresp),
        .s_axi_rvalid(periph_rest_axi_rvalid),
        .s_axi_rready(periph_rest_axi_rready),
        .m0_axi_awaddr(gpio_axi_awaddr),
        .m0_axi_awvalid(gpio_axi_awvalid),
        .m0_axi_awready(gpio_axi_awready),
        .m0_axi_wdata(gpio_axi_wdata),
        .m0_axi_wstrb(gpio_axi_wstrb),
        .m0_axi_wvalid(gpio_axi_wvalid),
        .m0_axi_wready(gpio_axi_wready),
        .m0_axi_bresp(gpio_axi_bresp),
        .m0_axi_bvalid(gpio_axi_bvalid),
        .m0_axi_bready(gpio_axi_bready),
        .m0_axi_araddr(gpio_axi_araddr),
        .m0_axi_arvalid(gpio_axi_arvalid),
        .m0_axi_arready(gpio_axi_arready),
        .m0_axi_rdata(gpio_axi_rdata),
        .m0_axi_rresp(gpio_axi_rresp),
        .m0_axi_rvalid(gpio_axi_rvalid),
        .m0_axi_rready(gpio_axi_rready),
        .m1_axi_awaddr(spi_axi_awaddr),
        .m1_axi_awvalid(spi_axi_awvalid),
        .m1_axi_awready(spi_axi_awready),
        .m1_axi_wdata(spi_axi_wdata),
        .m1_axi_wstrb(spi_axi_wstrb),
        .m1_axi_wvalid(spi_axi_wvalid),
        .m1_axi_wready(spi_axi_wready),
        .m1_axi_bresp(spi_axi_bresp),
        .m1_axi_bvalid(spi_axi_bvalid),
        .m1_axi_bready(spi_axi_bready),
        .m1_axi_araddr(spi_axi_araddr),
        .m1_axi_arvalid(spi_axi_arvalid),
        .m1_axi_arready(spi_axi_arready),
        .m1_axi_rdata(spi_axi_rdata),
        .m1_axi_rresp(spi_axi_rresp),
        .m1_axi_rvalid(spi_axi_rvalid),
        .m1_axi_rready(spi_axi_rready)
    );

    m32_axi_rom #(
        .MEM_WORDS(ROM_WORDS),
        .MEM_ADDR_MSB(ROM_ADDR_MSB),
        .IF_PORT_ENABLE(0),
        .INIT_FILE(ROM_INIT_FILE)
    ) boot_rom (
        .clk(clk),
        .rst_n(soc_rst_n),
        .if_addr(32'b0),
        .if_rdata(unused_boot_rom_if_rdata),
        .s_axi_awaddr(32'b0),
        .s_axi_awvalid(1'b0),
        .s_axi_awready(unused_rom_axi_awready),
        .s_axi_wdata(32'b0),
        .s_axi_wstrb(4'b0),
        .s_axi_wvalid(1'b0),
        .s_axi_wready(unused_rom_axi_wready),
        .s_axi_bresp(unused_rom_axi_bresp),
        .s_axi_bvalid(unused_rom_axi_bvalid),
        .s_axi_bready(1'b1),
        .s_axi_araddr(rom_axi_araddr),
        .s_axi_arvalid(rom_axi_arvalid),
        .s_axi_arready(rom_axi_arready),
        .s_axi_rdata(rom_axi_rdata),
        .s_axi_rresp(rom_axi_rresp),
        .s_axi_rvalid(rom_axi_rvalid),
        .s_axi_rready(rom_axi_rready)
    );

`ifndef M32_BRAM_EXTRA_LATENCY
`define M32_BRAM_EXTRA_LATENCY 0
`endif
    m32_axi_bram #(
        .MEM_WORDS(BRAM_WORDS),
        .MEM_ADDR_MSB(BRAM_ADDR_MSB),
        .EXTRA_READ_LATENCY(`M32_BRAM_EXTRA_LATENCY),
        .INIT_FILE(BRAM_INIT_FILE)
    ) dmem_bram (
        .clk(clk),
        .rst_n(soc_rst_n),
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

    m32_clint_axi clint (
        .clk(clk),
        .rst_n(soc_rst_n),
        .s_axi_awaddr(clint_axi_awaddr),
        .s_axi_awvalid(clint_axi_awvalid),
        .s_axi_awready(clint_axi_awready),
        .s_axi_wdata(clint_axi_wdata),
        .s_axi_wstrb(clint_axi_wstrb),
        .s_axi_wvalid(clint_axi_wvalid),
        .s_axi_wready(clint_axi_wready),
        .s_axi_bresp(clint_axi_bresp),
        .s_axi_bvalid(clint_axi_bvalid),
        .s_axi_bready(clint_axi_bready),
        .s_axi_araddr(clint_axi_araddr),
        .s_axi_arvalid(clint_axi_arvalid),
        .s_axi_arready(clint_axi_arready),
        .s_axi_rdata(clint_axi_rdata),
        .s_axi_rresp(clint_axi_rresp),
        .s_axi_rvalid(clint_axi_rvalid),
        .s_axi_rready(clint_axi_rready),
        .timer_irq(timer_irq),
        .software_irq(software_irq)
    );

    m32_plic_axi plic (
        .clk(clk),
        .rst_n(soc_rst_n),
        .s_axi_awaddr(plic_axi_awaddr),
        .s_axi_awvalid(plic_axi_awvalid),
        .s_axi_awready(plic_axi_awready),
        .s_axi_wdata(plic_axi_wdata),
        .s_axi_wstrb(plic_axi_wstrb),
        .s_axi_wvalid(plic_axi_wvalid),
        .s_axi_wready(plic_axi_wready),
        .s_axi_bresp(plic_axi_bresp),
        .s_axi_bvalid(plic_axi_bvalid),
        .s_axi_bready(plic_axi_bready),
        .s_axi_araddr(plic_axi_araddr),
        .s_axi_arvalid(plic_axi_arvalid),
        .s_axi_arready(plic_axi_arready),
        .s_axi_rdata(plic_axi_rdata),
        .s_axi_rresp(plic_axi_rresp),
        .s_axi_rvalid(plic_axi_rvalid),
        .s_axi_rready(plic_axi_rready),
        .irq_sources({30'b0, uart_irq}),
        .external_irq(external_irq)
    );

    m32_uart_axi uart (
        .clk(clk),
        .rst_n(soc_rst_n),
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
        .rx_valid(uart_rx_valid),
        .rx_data(uart_rx_data),
        .rx_error(uart_rx_error),
        .tx_ready(uart_tx_ready),
        .tx_valid(uart_tx_valid),
        .tx_data(uart_tx_data),
        .irq(uart_irq),
        .clks_per_bit(uart_clks_per_bit)
    );

    m32_gpio_axi #(
        .GPIO_WIDTH(GPIO_WIDTH)
    ) gpio (
        .clk(clk),
        .rst_n(soc_rst_n),
        .s_axi_awaddr(gpio_axi_awaddr),
        .s_axi_awvalid(gpio_axi_awvalid),
        .s_axi_awready(gpio_axi_awready),
        .s_axi_wdata(gpio_axi_wdata),
        .s_axi_wstrb(gpio_axi_wstrb),
        .s_axi_wvalid(gpio_axi_wvalid),
        .s_axi_wready(gpio_axi_wready),
        .s_axi_bresp(gpio_axi_bresp),
        .s_axi_bvalid(gpio_axi_bvalid),
        .s_axi_bready(gpio_axi_bready),
        .s_axi_araddr(gpio_axi_araddr),
        .s_axi_arvalid(gpio_axi_arvalid),
        .s_axi_arready(gpio_axi_arready),
        .s_axi_rdata(gpio_axi_rdata),
        .s_axi_rresp(gpio_axi_rresp),
        .s_axi_rvalid(gpio_axi_rvalid),
        .s_axi_rready(gpio_axi_rready),
        .gpio_in(gpio_in),
        .gpio_out(gpio_out),
        .gpio_oe(gpio_oe),
        .sim_pass_valid(sim_pass_valid),
        .sim_pass_value(sim_pass_value)
    );

    m32_spi_flash_axi #(
        .XIP_BASE(SPI_XIP_BASE),
        .RESET_DIVIDER(16'd4)
    ) spi_flash (
        .clk(clk),
        .rst_n(soc_rst_n),
        .s_axi_awaddr(spi_axi_awaddr),
        .s_axi_awvalid(spi_axi_awvalid),
        .s_axi_awready(spi_axi_awready),
        .s_axi_wdata(spi_axi_wdata),
        .s_axi_wstrb(spi_axi_wstrb),
        .s_axi_wvalid(spi_axi_wvalid),
        .s_axi_wready(spi_axi_wready),
        .s_axi_bresp(spi_axi_bresp),
        .s_axi_bvalid(spi_axi_bvalid),
        .s_axi_bready(spi_axi_bready),
        .s_axi_araddr(spi_axi_araddr),
        .s_axi_arvalid(spi_axi_arvalid),
        .s_axi_arready(spi_axi_arready),
        .s_axi_rdata(spi_axi_rdata),
        .s_axi_rresp(spi_axi_rresp),
        .s_axi_rvalid(spi_axi_rvalid),
        .s_axi_rready(spi_axi_rready),
        .xip_axi_awaddr(spi_xip_axi_awaddr),
        .xip_axi_awvalid(spi_xip_axi_awvalid),
        .xip_axi_awready(spi_xip_axi_awready),
        .xip_axi_wdata(spi_xip_axi_wdata),
        .xip_axi_wstrb(spi_xip_axi_wstrb),
        .xip_axi_wvalid(spi_xip_axi_wvalid),
        .xip_axi_wready(spi_xip_axi_wready),
        .xip_axi_bresp(spi_xip_axi_bresp),
        .xip_axi_bvalid(spi_xip_axi_bvalid),
        .xip_axi_bready(spi_xip_axi_bready),
        .xip_axi_araddr(spi_xip_axi_araddr),
        .xip_axi_arvalid(spi_xip_axi_arvalid),
        .xip_axi_arready(spi_xip_axi_arready),
        .xip_axi_rdata(spi_xip_axi_rdata),
        .xip_axi_rresp(spi_xip_axi_rresp),
        .xip_axi_rvalid(spi_xip_axi_rvalid),
        .xip_axi_rready(spi_xip_axi_rready),
        .spi_cs_no(spi_cs_no),
        .spi_dq_o(spi_dq_o),
        .spi_dq_oe(spi_dq_oe),
        .spi_dq_i(spi_dq_i),
        .spi_sck_o(spi_sck_o),
        .flash_rst_no(flash_rst_no)
    );

endmodule

`default_nettype wire
