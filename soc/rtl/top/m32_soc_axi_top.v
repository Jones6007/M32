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
    output reg        sim_pass_valid,
    output reg [31:0] sim_pass_value,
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
    localparam [31:0] ROM_BASE = 32'h8000_0000;
    localparam [31:0] ROM_MASK = 32'hffff_e000;
    localparam [31:0] ITCM_BASE = 32'h8001_0000;
    localparam [31:0] ITCM_MASK = 32'hffff_c000;
    localparam [31:0] DTCM_BASE = 32'h8002_0000;
    localparam [31:0] DTCM_MASK = 32'hffff_c000;
    localparam [31:0] BRAM_BASE = 32'h8004_0000;
    localparam [31:0] BRAM_MASK = 32'hffff_0000;
    localparam [31:0] UART_BASE = 32'h1000_0000;
    localparam [31:0] UART_MASK = 32'hffff_f000;
    localparam [31:0] GPIO_BASE = 32'h1000_1000;
    localparam [31:0] GPIO_MASK = 32'hffff_f000;
    localparam [31:0] SPI_BASE = 32'h1000_2000;
    localparam [31:0] SPI_MASK = 32'hffff_f000;
    localparam [31:0] SPI_XIP_BASE = 32'h2000_0000;
    localparam [31:0] SPI_XIP_MASK = 32'hff00_0000;
    localparam [31:0] PERIPH_BASE = 32'h1000_0000;
    localparam [31:0] PERIPH_MASK = 32'hffff_c000;
    localparam [31:0] CLINT_BASE = 32'h0200_0000;
    localparam [31:0] CLINT_MASK = 32'hffff_0000;
    localparam [31:0] SYSCTRL_BASE = 32'h0000_0000;
    localparam [31:0] SYSCTRL_MASK = 32'hf000_0000;
    localparam [31:0] PLIC_BASE = 32'h0c00_0000;
    localparam [31:0] PLIC_MASK = 32'hff00_0000;
    localparam [31:0] SIM_MAGIC_ADDR = 32'h8004_0ff0;

    /* verilator lint_off UNUSEDSIGNAL */
    wire [31:0] imem_addr;
    /* verilator lint_on UNUSEDSIGNAL */
    wire        imem_valid;
    wire        imem_ready;
    wire [31:0] imem_rdata;
    wire        imem_resp_valid;
    wire        imem_resp_ready;
    wire        imem_resp_err;
    wire        dmem_valid;
    wire        dmem_we;
    wire [31:0] dmem_addr;
    wire [31:0] dmem_wdata;
    wire [3:0]  dmem_wstrb;
    wire        dmem_ready;
    wire        dmem_resp_ready;
    wire        dmem_resp_valid;
    wire [31:0] dmem_rdata;
    wire [31:0] dmem_local_rdata;
    wire        dmem_resp_err;
    wire        timer_irq;
    /* verilator lint_off UNUSEDSIGNAL */
    wire        software_irq;
    /* verilator lint_on UNUSEDSIGNAL */
    /* verilator lint_off UNUSEDSIGNAL */
    wire        retire_valid;
    wire [31:0] retire_pc;
    wire [31:0] retire_instr;
    wire        retire_wb_en;
    wire [4:0]  retire_wb_rd;
    wire [31:0] retire_wb_data;
    wire        retire_mem_valid;
    wire        retire_mem_we;
    wire [31:0] retire_mem_addr;
    wire [31:0] retire_mem_wdata;
    wire [3:0]  retire_mem_wstrb;
    wire        retire_trap;
    wire [31:0] retire_trap_cause;
    /* verilator lint_on UNUSEDSIGNAL */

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
    wire        lsu_req_ready;
    wire        lsu_resp_valid;
    wire [31:0] lsu_resp_rdata;
    wire        lsu_resp_err;

    wire [31:0] bus_axi_awaddr;
    wire        bus_axi_awvalid;
    wire        bus_axi_awready;
    wire [31:0] bus_axi_wdata;
    wire [3:0]  bus_axi_wstrb;
    wire        bus_axi_wvalid;
    wire        bus_axi_wready;
    wire [1:0]  bus_axi_bresp;
    wire        bus_axi_bvalid;
    wire        bus_axi_bready;
    wire [31:0] bus_axi_araddr;
    wire        bus_axi_arvalid;
    wire        bus_axi_arready;
    wire [31:0] bus_axi_rdata;
    wire [1:0]  bus_axi_rresp;
    wire        bus_axi_rvalid;
    wire        bus_axi_rready;

    wire        core_debug_req;
    /* verilator lint_off UNOPTFLAT */
    wire        core_dmem_is_local;
    /* verilator lint_on UNOPTFLAT */
    wire        core_debug_mode;
    wire        debug_ndmreset_req;

    wire        dmi_req_valid;
    wire        dmi_req_ready;
    wire [6:0]  dmi_req_addr;
    wire [31:0] dmi_req_wdata;
    wire [1:0]  dmi_req_op;
    wire        dmi_resp_valid;
    wire        dmi_resp_ready;
    wire [31:0] dmi_resp_rdata;
    wire [1:0]  dmi_resp_op;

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

    wire [31:0] sys_axi_awaddr;
    wire        sys_axi_awvalid;
    wire        sys_axi_awready;
    wire [31:0] sys_axi_wdata;
    wire [3:0]  sys_axi_wstrb;
    wire        sys_axi_wvalid;
    wire        sys_axi_wready;
    wire [1:0]  sys_axi_bresp;
    wire        sys_axi_bvalid;
    wire        sys_axi_bready;
    wire [31:0] sys_axi_araddr;
    wire        sys_axi_arvalid;
    wire        sys_axi_arready;
    wire [31:0] sys_axi_rdata;
    wire [1:0]  sys_axi_rresp;
    wire        sys_axi_rvalid;
    wire        sys_axi_rready;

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

    /* verilator lint_off UNUSEDSIGNAL */
    wire [31:0] unused_xip_rest_axi_awaddr;
    wire        unused_xip_rest_axi_awvalid;
    wire [31:0] unused_xip_rest_axi_wdata;
    wire [3:0]  unused_xip_rest_axi_wstrb;
    wire        unused_xip_rest_axi_wvalid;
    wire        unused_xip_rest_axi_bready;
    wire [31:0] unused_xip_rest_axi_araddr;
    wire        unused_xip_rest_axi_arvalid;
    wire        unused_xip_rest_axi_rready;
    /* verilator lint_on UNUSEDSIGNAL */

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
    wire [31:0] spi_xip_ctrl_axi_araddr;
    wire        spi_xip_ctrl_axi_arvalid;
    wire        spi_xip_ctrl_axi_arready;
    wire [31:0] spi_xip_ctrl_axi_rdata;
    wire [1:0]  spi_xip_ctrl_axi_rresp;
    wire        spi_xip_ctrl_axi_rvalid;
    wire        spi_xip_ctrl_axi_rready;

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

    wire [31:0] drom_axi_araddr;
    wire        drom_axi_arvalid;
    wire        drom_axi_arready;
    wire [31:0] drom_axi_rdata;
    wire [1:0]  drom_axi_rresp;
    wire        drom_axi_rvalid;
    wire        drom_axi_rready;

    wire [31:0] ifetch_rom_axi_araddr;
    wire        ifetch_rom_axi_arvalid;
    wire        ifetch_rom_axi_arready;
    wire [31:0] ifetch_rom_axi_rdata;
    wire [1:0]  ifetch_rom_axi_rresp;
    wire        ifetch_rom_axi_rvalid;
    wire        ifetch_rom_axi_rready;
    wire [31:0] ifetch_bram_axi_araddr;
    wire        ifetch_bram_axi_arvalid;
    wire        ifetch_bram_axi_arready;
    wire [31:0] ifetch_bram_axi_rdata;
    wire [1:0]  ifetch_bram_axi_rresp;
    wire        ifetch_bram_axi_rvalid;
    wire        ifetch_bram_axi_rready;
    wire [31:0] ifetch_xip_axi_araddr;
    wire        ifetch_xip_axi_arvalid;
    wire        ifetch_xip_axi_arready;
    wire [31:0] ifetch_xip_axi_rdata;
    wire [1:0]  ifetch_xip_axi_rresp;
    wire        ifetch_xip_axi_rvalid;
    wire        ifetch_xip_axi_rready;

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
    wire [31:0] dbram_axi_araddr;
    wire        dbram_axi_arvalid;
    wire        dbram_axi_arready;
    wire [31:0] dbram_axi_rdata;
    wire [1:0]  dbram_axi_rresp;
    wire        dbram_axi_rvalid;
    wire        dbram_axi_rready;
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

    wire [31:0] ifetch_mem_req_addr;
    wire        ifetch_mem_req_valid;
    wire        ifetch_mem_req_ready;
    wire [31:0] ifetch_mem_resp_rdata;
    wire        ifetch_mem_resp_valid;
    wire        ifetch_mem_resp_ready;
    wire        ifetch_mem_resp_err;
    wire        ifetch_to_itcm = ((ifetch_mem_req_addr & ITCM_MASK) == ITCM_BASE);
    wire        ifetch_to_debug =
        ENABLE_DEBUG && ((ifetch_mem_req_addr & `M32_DEBUG_MASK) == `M32_DEBUG_BASE);
    wire        ifetch_axi_req_ready;
    wire        ifetch_axi_resp_valid;
    wire [31:0] ifetch_axi_resp_rdata;
    wire        ifetch_axi_resp_err;
    wire        itcm_ready;
    wire        itcm_resp_valid;
    wire [31:0] itcm_rdata;
    wire        itcm_resp_err;
    wire        itcm_req_from_dmem;
    wire        itcm_req_valid;
    wire        itcm_req_we;
    wire [31:0] itcm_req_addr;
    wire [31:0] itcm_req_wdata;
    wire [3:0]  itcm_req_wstrb;
    wire        itcm_resp_ready;
    reg         itcm_resp_to_dmem;
    wire        dbgmem_req_from_dmem;
    wire        dbgmem_req_valid;
    wire        dbgmem_req_ready;
    wire        dbgmem_req_we;
    wire [31:0] dbgmem_req_addr;
    wire [31:0] dbgmem_req_wdata;
    wire [3:0]  dbgmem_req_wstrb;
    wire        dbgmem_resp_valid;
    wire [31:0] dbgmem_resp_rdata;
    reg         dbgmem_resp_to_dmem;
    wire [31:0] ifetch_axi_araddr;
    wire        ifetch_axi_arvalid;
    wire        ifetch_axi_arready;
    wire [31:0] ifetch_axi_rdata;
    wire [1:0]  ifetch_axi_rresp;
    wire        ifetch_axi_rvalid;
    wire        ifetch_axi_rready;
    wire        dmem_to_itcm = ((dmem_addr & ITCM_MASK) == ITCM_BASE);
    wire        dmem_to_dtcm = ((dmem_addr & DTCM_MASK) == DTCM_BASE);
    wire        dmem_to_debug =
        ENABLE_DEBUG && ((dmem_addr & `M32_DEBUG_MASK) == `M32_DEBUG_BASE);
    assign core_dmem_is_local = dmem_to_itcm || dmem_to_dtcm || dmem_to_debug;
    wire        dtcm_ready;
    wire        dtcm_resp_valid;
    wire [31:0] dtcm_rdata;
    wire        dtcm_resp_err;
    wire        soc_rst_n = rst_n && !debug_ndmreset_req;
    wire        imem_redirect_valid;
    wire [31:0] imem_redirect_addr;
    /* verilator lint_off UNUSEDSIGNAL */
    wire [31:0] unused_ifetch_instr_addr;
    wire [31:0] unused_boot_rom_if_rdata;
    wire        unused_core_debug_mode = core_debug_mode;
    /* verilator lint_on UNUSEDSIGNAL */

    generate
        if (ENABLE_DEBUG == 1'b0) begin : gen_debug_disabled
            assign debug_ndmreset_req = 1'b0;
            assign core_debug_req = 1'b0;
            assign jtag_tdo = 1'b0;

            assign bus_axi_awaddr = core_axi_awaddr;
            assign bus_axi_awvalid = core_axi_awvalid;
            assign core_axi_awready = bus_axi_awready;
            assign bus_axi_wdata = core_axi_wdata;
            assign bus_axi_wstrb = core_axi_wstrb;
            assign bus_axi_wvalid = core_axi_wvalid;
            assign core_axi_wready = bus_axi_wready;
            assign core_axi_bresp = bus_axi_bresp;
            assign core_axi_bvalid = bus_axi_bvalid;
            assign bus_axi_bready = core_axi_bready;
            assign bus_axi_araddr = core_axi_araddr;
            assign bus_axi_arvalid = core_axi_arvalid;
            assign core_axi_arready = bus_axi_arready;
            assign core_axi_rdata = bus_axi_rdata;
            assign core_axi_rresp = bus_axi_rresp;
            assign core_axi_rvalid = bus_axi_rvalid;
            assign bus_axi_rready = core_axi_rready;

            assign dbgmem_req_ready = 1'b1;
            assign dbgmem_resp_valid = 1'b0;
            assign dbgmem_resp_rdata = 32'b0;

            assign dmi_req_ready = 1'b1;
            assign dmi_req_valid = 1'b0;
            assign dmi_req_addr = 7'b0;
            assign dmi_req_wdata = 32'b0;
            assign dmi_req_op = 2'b00;
            assign dmi_resp_valid = 1'b0;
            assign dmi_resp_ready = 1'b1;
            assign dmi_resp_rdata = 32'b0;
            assign dmi_resp_op = 2'b00;

            assign dbg_axi_awaddr = 32'b0;
            assign dbg_axi_awvalid = 1'b0;
            assign dbg_axi_awready = 1'b0;
            assign dbg_axi_wdata = 32'b0;
            assign dbg_axi_wstrb = 4'b0000;
            assign dbg_axi_wvalid = 1'b0;
            assign dbg_axi_wready = 1'b0;
            assign dbg_axi_bresp = 2'b00;
            assign dbg_axi_bvalid = 1'b0;
            assign dbg_axi_bready = 1'b1;
            assign dbg_axi_araddr = 32'b0;
            assign dbg_axi_arvalid = 1'b0;
            assign dbg_axi_arready = 1'b0;
            assign dbg_axi_rdata = 32'b0;
            assign dbg_axi_rresp = 2'b00;
            assign dbg_axi_rvalid = 1'b0;
            assign dbg_axi_rready = 1'b1;

            /* verilator lint_off UNUSEDSIGNAL */
            wire        unused_jtag_tck = jtag_tck;
            wire        unused_jtag_tms = jtag_tms;
            wire        unused_jtag_tdi = jtag_tdi;
            /* verilator lint_on UNUSEDSIGNAL */
        end else begin : gen_debug_enabled
            m32_jtag_dtm jtag_dtm (
                .clk(clk),
                .rst_n(rst_n),
                .jtag_tck(jtag_tck),
                .jtag_tms(jtag_tms),
                .jtag_tdi(jtag_tdi),
                .jtag_tdo(jtag_tdo),
                .dmi_req_valid(dmi_req_valid),
                .dmi_req_ready(dmi_req_ready),
                .dmi_req_addr(dmi_req_addr),
                .dmi_req_wdata(dmi_req_wdata),
                .dmi_req_op(dmi_req_op),
                .dmi_resp_valid(dmi_resp_valid),
                .dmi_resp_ready(dmi_resp_ready),
                .dmi_resp_rdata(dmi_resp_rdata),
                .dmi_resp_op(dmi_resp_op)
            );

            m32_debug_module_axi debug_module (
                .clk(clk),
                .rst_n(rst_n),
                .dmi_req_valid(dmi_req_valid),
                .dmi_req_ready(dmi_req_ready),
                .dmi_req_addr(dmi_req_addr),
                .dmi_req_wdata(dmi_req_wdata),
                .dmi_req_op(dmi_req_op),
                .dmi_resp_valid(dmi_resp_valid),
                .dmi_resp_ready(dmi_resp_ready),
                .dmi_resp_rdata(dmi_resp_rdata),
                .dmi_resp_op(dmi_resp_op),
                .debug_req(core_debug_req),
                .ndmreset_req(debug_ndmreset_req),
                .dbgmem_req_valid(dbgmem_req_valid),
                .dbgmem_we(dbgmem_req_we),
                .dbgmem_addr(dbgmem_req_addr),
                .dbgmem_wdata(dbgmem_req_wdata),
                .dbgmem_wstrb(dbgmem_req_wstrb),
                .dbgmem_req_ready(dbgmem_req_ready),
                .dbgmem_resp_valid(dbgmem_resp_valid),
                .dbgmem_rdata(dbgmem_resp_rdata),
                .m_axi_awaddr(dbg_axi_awaddr),
                .m_axi_awvalid(dbg_axi_awvalid),
                .m_axi_awready(dbg_axi_awready),
                .m_axi_wdata(dbg_axi_wdata),
                .m_axi_wstrb(dbg_axi_wstrb),
                .m_axi_wvalid(dbg_axi_wvalid),
                .m_axi_wready(dbg_axi_wready),
                .m_axi_bresp(dbg_axi_bresp),
                .m_axi_bvalid(dbg_axi_bvalid),
                .m_axi_bready(dbg_axi_bready),
                .m_axi_araddr(dbg_axi_araddr),
                .m_axi_arvalid(dbg_axi_arvalid),
                .m_axi_arready(dbg_axi_arready),
                .m_axi_rdata(dbg_axi_rdata),
                .m_axi_rresp(dbg_axi_rresp),
                .m_axi_rvalid(dbg_axi_rvalid),
                .m_axi_rready(dbg_axi_rready)
            );

            m32_axi_arbiter_2x1 axi_master_arb (
                .clk(clk),
                .rst_n(soc_rst_n),
                .s0_axi_awaddr(core_axi_awaddr),
                .s0_axi_awvalid(core_axi_awvalid),
                .s0_axi_awready(core_axi_awready),
                .s0_axi_wdata(core_axi_wdata),
                .s0_axi_wstrb(core_axi_wstrb),
                .s0_axi_wvalid(core_axi_wvalid),
                .s0_axi_wready(core_axi_wready),
                .s0_axi_bresp(core_axi_bresp),
                .s0_axi_bvalid(core_axi_bvalid),
                .s0_axi_bready(core_axi_bready),
                .s0_axi_araddr(core_axi_araddr),
                .s0_axi_arvalid(core_axi_arvalid),
                .s0_axi_arready(core_axi_arready),
                .s0_axi_rdata(core_axi_rdata),
                .s0_axi_rresp(core_axi_rresp),
                .s0_axi_rvalid(core_axi_rvalid),
                .s0_axi_rready(core_axi_rready),
                .s1_axi_awaddr(dbg_axi_awaddr),
                .s1_axi_awvalid(dbg_axi_awvalid),
                .s1_axi_awready(dbg_axi_awready),
                .s1_axi_wdata(dbg_axi_wdata),
                .s1_axi_wstrb(dbg_axi_wstrb),
                .s1_axi_wvalid(dbg_axi_wvalid),
                .s1_axi_wready(dbg_axi_wready),
                .s1_axi_bresp(dbg_axi_bresp),
                .s1_axi_bvalid(dbg_axi_bvalid),
                .s1_axi_bready(dbg_axi_bready),
                .s1_axi_araddr(dbg_axi_araddr),
                .s1_axi_arvalid(dbg_axi_arvalid),
                .s1_axi_arready(dbg_axi_arready),
                .s1_axi_rdata(dbg_axi_rdata),
                .s1_axi_rresp(dbg_axi_rresp),
                .s1_axi_rvalid(dbg_axi_rvalid),
                .s1_axi_rready(dbg_axi_rready),
                .m_axi_awaddr(bus_axi_awaddr),
                .m_axi_awvalid(bus_axi_awvalid),
                .m_axi_awready(bus_axi_awready),
                .m_axi_wdata(bus_axi_wdata),
                .m_axi_wstrb(bus_axi_wstrb),
                .m_axi_wvalid(bus_axi_wvalid),
                .m_axi_wready(bus_axi_wready),
                .m_axi_bresp(bus_axi_bresp),
                .m_axi_bvalid(bus_axi_bvalid),
                .m_axi_bready(bus_axi_bready),
                .m_axi_araddr(bus_axi_araddr),
                .m_axi_arvalid(bus_axi_arvalid),
                .m_axi_arready(bus_axi_arready),
                .m_axi_rdata(bus_axi_rdata),
                .m_axi_rresp(bus_axi_rresp),
                .m_axi_rvalid(bus_axi_rvalid),
                .m_axi_rready(bus_axi_rready)
            );
        end
    endgenerate
    localparam [1:0] IFETCH_SEL_ROM = 2'd0;
    localparam [1:0] IFETCH_SEL_BRAM = 2'd1;
    localparam [1:0] IFETCH_SEL_XIP = 2'd2;
    localparam [1:0] IFETCH_SEL_ERR = 2'd3;
    reg [1:0] ifetch_resp_sel;
    reg       ifetch_err_valid;
    wire      ifetch_to_rom = ((ifetch_axi_araddr & ROM_MASK) == ROM_BASE);
    wire      ifetch_to_bram = ((ifetch_axi_araddr & BRAM_MASK) == BRAM_BASE);
    wire      ifetch_to_xip = ((ifetch_axi_araddr & SPI_XIP_MASK) == SPI_XIP_BASE);
    wire      ifetch_ar_fire = ifetch_axi_arvalid && ifetch_axi_arready;
    wire      ifetch_r_fire = ifetch_axi_rvalid && ifetch_axi_rready;

    m32_core #(
        .RESET_VECTOR(RESET_VECTOR),
        .TRAP_TO_HANDLER(1'b1),
        .ENABLE_RVC(ENABLE_RVC)
    ) core (
        .clk(clk),
        .rst_n(soc_rst_n),
        .timer_irq(timer_irq),
        .software_irq(software_irq),
        .external_irq(external_irq),
        .debug_req(core_debug_req),
        .dmem_is_local(core_dmem_is_local),
        .dmem_is_dtcm(dmem_to_dtcm),
        .debug_mode(core_debug_mode),
        .imem_addr(imem_addr),
        .imem_valid(imem_valid),
        .imem_ready(imem_ready),
        .imem_rdata(imem_rdata),
        .imem_resp_valid(imem_resp_valid),
        .imem_resp_ready(imem_resp_ready),
        .imem_resp_err(imem_resp_err),
        .imem_redirect_valid(imem_redirect_valid),
        .imem_redirect_addr(imem_redirect_addr),
        .dmem_valid(dmem_valid),
        .dmem_we(dmem_we),
        .dmem_addr(dmem_addr),
        .dmem_wdata(dmem_wdata),
        .dmem_wstrb(dmem_wstrb),
        .dmem_ready(dmem_ready),
        .dmem_resp_ready(dmem_resp_ready),
        .dmem_resp_valid(dmem_resp_valid),
        .dmem_rdata(dmem_rdata),
        .dmem_local_rdata(dmem_local_rdata),
        .dmem_resp_err(dmem_resp_err),
        .trap(trap),
        .trap_pc(trap_pc),
        .trap_instr(trap_instr),
        .trap_cause(trap_cause),
        .retire_valid(retire_valid),
        .retire_pc(retire_pc),
        .retire_instr(retire_instr),
        .retire_wb_en(retire_wb_en),
        .retire_wb_rd(retire_wb_rd),
        .retire_wb_data(retire_wb_data),
        .retire_mem_valid(retire_mem_valid),
        .retire_mem_we(retire_mem_we),
        .retire_mem_addr(retire_mem_addr),
        .retire_mem_wdata(retire_mem_wdata),
        .retire_mem_wstrb(retire_mem_wstrb),
        .retire_trap(retire_trap),
        .retire_trap_cause(retire_trap_cause)
    );

    m32_ifetch_prefetch_buffer #(
        .PREFETCH_FIFO_LIMIT(1)
    ) ifetch_buffer (
        .clk(clk),
        .rst_n(soc_rst_n),
        .flush(trap),
        .redirect_valid(imem_redirect_valid),
        .redirect_addr(imem_redirect_addr),
        .req_valid(imem_valid),
        .req_ready(imem_ready),
        .req_addr(imem_addr),
        .instr_valid(imem_resp_valid),
        .instr_ready(imem_resp_ready),
        .instr_addr(unused_ifetch_instr_addr),
        .instr_rdata(imem_rdata),
        .instr_err(imem_resp_err),
        .mem_req_valid(ifetch_mem_req_valid),
        .mem_req_ready(ifetch_mem_req_ready),
        .mem_req_addr(ifetch_mem_req_addr),
        .mem_resp_valid(ifetch_mem_resp_valid),
        .mem_resp_ready(ifetch_mem_resp_ready),
        .mem_resp_rdata(ifetch_mem_resp_rdata),
        .mem_resp_err(ifetch_mem_resp_err)
    );

    m32_ifetch_axi_adapter ifetch_axi (
        .clk(clk),
        .rst_n(soc_rst_n),
        .req_valid(ifetch_mem_req_valid && !ifetch_to_itcm && !ifetch_to_debug),
        .req_ready(ifetch_axi_req_ready),
        .req_addr(ifetch_mem_req_addr),
        .resp_valid(ifetch_axi_resp_valid),
        .resp_ready(ifetch_mem_resp_ready),
        .resp_rdata(ifetch_axi_resp_rdata),
        .resp_err(ifetch_axi_resp_err),
        .m_axi_araddr(ifetch_axi_araddr),
        .m_axi_arvalid(ifetch_axi_arvalid),
        .m_axi_arready(ifetch_axi_arready),
        .m_axi_rdata(ifetch_axi_rdata),
        .m_axi_rresp(ifetch_axi_rresp),
        .m_axi_rvalid(ifetch_axi_rvalid),
        .m_axi_rready(ifetch_axi_rready)
    );

    m32_tcm #(
        .MEM_WORDS(TCM_WORDS),
        .MEM_ADDR_MSB(TCM_ADDR_MSB),
        .ALWAYS_READY(1'b1),
        .INIT_FILE(ITCM_INIT_FILE)
    ) itcm (
        .clk(clk),
        .rst_n(soc_rst_n),
        .req_valid(itcm_req_valid),
        .req_ready(itcm_ready),
        .req_we(itcm_req_we),
        .req_addr(itcm_req_addr),
        .req_wdata(itcm_req_wdata),
        .req_wstrb(itcm_req_wstrb),
        .resp_valid(itcm_resp_valid),
        .resp_ready(itcm_resp_ready),
        .resp_rdata(itcm_rdata),
        .resp_err(itcm_resp_err)
    );

    assign itcm_req_from_dmem = dmem_valid && dmem_to_itcm;
    assign itcm_req_valid = itcm_req_from_dmem || (ifetch_mem_req_valid && ifetch_to_itcm);
    assign itcm_req_we = itcm_req_from_dmem && dmem_we;
    assign itcm_req_addr = itcm_req_from_dmem ? dmem_addr : ifetch_mem_req_addr;
    assign itcm_req_wdata = itcm_req_from_dmem ? dmem_wdata : 32'b0;
    assign itcm_req_wstrb = itcm_req_from_dmem ? dmem_wstrb : 4'b0000;
    assign itcm_resp_ready = itcm_resp_to_dmem ? dmem_resp_ready : ifetch_mem_resp_ready;

    always @(posedge clk) begin
        if (!soc_rst_n) begin
            itcm_resp_to_dmem <= 1'b0;
        end else if (itcm_req_valid && itcm_ready) begin
            itcm_resp_to_dmem <= itcm_req_from_dmem;
        end
    end

    assign dbgmem_req_from_dmem = dmem_valid && dmem_to_debug;
    assign dbgmem_req_valid =
        dbgmem_req_from_dmem || (ifetch_mem_req_valid && ifetch_to_debug);
    assign dbgmem_req_we = dbgmem_req_from_dmem && dmem_we;
    assign dbgmem_req_addr = dbgmem_req_from_dmem ? dmem_addr : ifetch_mem_req_addr;
    assign dbgmem_req_wdata = dbgmem_req_from_dmem ? dmem_wdata : 32'b0;
    assign dbgmem_req_wstrb = dbgmem_req_from_dmem ? dmem_wstrb : 4'b0000;

    always @(posedge clk) begin
        if (!soc_rst_n) begin
            dbgmem_resp_to_dmem <= 1'b0;
        end else if (dbgmem_req_valid && dbgmem_req_ready) begin
            dbgmem_resp_to_dmem <= dbgmem_req_from_dmem;
        end
    end

    assign ifetch_mem_req_ready = ifetch_to_itcm ? (itcm_ready && !itcm_req_from_dmem)
                                : ifetch_to_debug ? (dbgmem_req_ready && !dbgmem_req_from_dmem)
                                : ifetch_axi_req_ready;
    assign ifetch_mem_resp_valid = (itcm_resp_valid && !itcm_resp_to_dmem) ||
                                   (dbgmem_resp_valid && !dbgmem_resp_to_dmem) ||
                                   ifetch_axi_resp_valid;
    assign ifetch_mem_resp_rdata = (itcm_resp_valid && !itcm_resp_to_dmem) ? itcm_rdata
                                  : (dbgmem_resp_valid && !dbgmem_resp_to_dmem) ? dbgmem_resp_rdata
                                  : ifetch_axi_resp_rdata;
    assign ifetch_mem_resp_err = (itcm_resp_valid && !itcm_resp_to_dmem) ? itcm_resp_err
                                : (dbgmem_resp_valid && !dbgmem_resp_to_dmem) ? 1'b0
                                : ifetch_axi_resp_err;

    m32_lsu_axi_adapter lsu_axi (
        .clk(clk),
        .rst_n(soc_rst_n),
        .req_valid(dmem_valid && !dmem_to_itcm && !dmem_to_dtcm && !dmem_to_debug),
        .req_ready(lsu_req_ready),
        .req_we(dmem_we),
        .req_addr(dmem_addr),
        .req_wdata(dmem_wdata),
        .req_wstrb(dmem_wstrb),
        .resp_valid(lsu_resp_valid),
        .resp_ready(dmem_resp_ready),
        .resp_rdata(lsu_resp_rdata),
        .resp_err(lsu_resp_err),
        .m_axi_awaddr(core_axi_awaddr),
        .m_axi_awvalid(core_axi_awvalid),
        .m_axi_awready(core_axi_awready),
        .m_axi_wdata(core_axi_wdata),
        .m_axi_wstrb(core_axi_wstrb),
        .m_axi_wvalid(core_axi_wvalid),
        .m_axi_wready(core_axi_wready),
        .m_axi_bresp(core_axi_bresp),
        .m_axi_bvalid(core_axi_bvalid),
        .m_axi_bready(core_axi_bready),
        .m_axi_araddr(core_axi_araddr),
        .m_axi_arvalid(core_axi_arvalid),
        .m_axi_arready(core_axi_arready),
        .m_axi_rdata(core_axi_rdata),
        .m_axi_rresp(core_axi_rresp),
        .m_axi_rvalid(core_axi_rvalid),
        .m_axi_rready(core_axi_rready)
    );

    m32_tcm #(
        .MEM_WORDS(TCM_WORDS),
        .MEM_ADDR_MSB(TCM_ADDR_MSB),
        .ALWAYS_READY(1'b1),
        .INIT_FILE(DTCM_INIT_FILE)
    ) dtcm (
        .clk(clk),
        .rst_n(soc_rst_n),
        .req_valid(dmem_valid && dmem_to_dtcm),
        .req_ready(dtcm_ready),
        .req_we(dmem_we),
        .req_addr(dmem_addr),
        .req_wdata(dmem_wdata),
        .req_wstrb(dmem_wstrb),
        .resp_valid(dtcm_resp_valid),
        .resp_ready(dmem_resp_ready),
        .resp_rdata(dtcm_rdata),
        .resp_err(dtcm_resp_err)
    );

    assign dmem_ready = dmem_to_itcm ? itcm_ready
                      : dmem_to_dtcm ? dtcm_ready
                      : dmem_to_debug ? dbgmem_req_ready
                      : lsu_req_ready;
    assign dmem_resp_valid = (itcm_resp_valid && itcm_resp_to_dmem) ||
                             dtcm_resp_valid ||
                             (dbgmem_resp_valid && dbgmem_resp_to_dmem) ||
                             lsu_resp_valid;
    assign dmem_rdata = (itcm_resp_valid && itcm_resp_to_dmem) ? itcm_rdata
                      : dtcm_resp_valid ? dtcm_rdata
                      : (dbgmem_resp_valid && dbgmem_resp_to_dmem) ? dbgmem_resp_rdata
                      : lsu_resp_rdata;
    assign dmem_local_rdata = dtcm_resp_valid ? dtcm_rdata : 32'b0;
    assign dmem_resp_err = (itcm_resp_valid && itcm_resp_to_dmem) ? itcm_resp_err
                         : dtcm_resp_valid ? dtcm_resp_err
                         : (dbgmem_resp_valid && dbgmem_resp_to_dmem) ? 1'b0
                         : lsu_resp_err;

    assign ifetch_rom_axi_araddr = ifetch_axi_araddr;
    assign ifetch_rom_axi_arvalid = ifetch_axi_arvalid && ifetch_to_rom;
    assign ifetch_bram_axi_araddr = ifetch_axi_araddr;
    assign ifetch_bram_axi_arvalid = ifetch_axi_arvalid && ifetch_to_bram;
    assign ifetch_xip_axi_araddr = ifetch_axi_araddr;
    assign ifetch_xip_axi_arvalid = ifetch_axi_arvalid && ifetch_to_xip;
    assign ifetch_axi_arready = ifetch_to_rom ? ifetch_rom_axi_arready
                           : ifetch_to_bram ? ifetch_bram_axi_arready
                           : ifetch_to_xip ? ifetch_xip_axi_arready
                           : !ifetch_err_valid;
    assign ifetch_axi_rvalid = ifetch_err_valid
                           || ((ifetch_resp_sel == IFETCH_SEL_ROM) && ifetch_rom_axi_rvalid)
                           || ((ifetch_resp_sel == IFETCH_SEL_BRAM) && ifetch_bram_axi_rvalid)
                           || ((ifetch_resp_sel == IFETCH_SEL_XIP) && ifetch_xip_axi_rvalid);
    assign ifetch_axi_rdata = (ifetch_resp_sel == IFETCH_SEL_ROM) ? ifetch_rom_axi_rdata
                          : (ifetch_resp_sel == IFETCH_SEL_BRAM) ? ifetch_bram_axi_rdata
                          : (ifetch_resp_sel == IFETCH_SEL_XIP) ? ifetch_xip_axi_rdata
                          : 32'b0;
    assign ifetch_axi_rresp = ifetch_err_valid ? 2'b11
                          : (ifetch_resp_sel == IFETCH_SEL_ROM) ? ifetch_rom_axi_rresp
                          : (ifetch_resp_sel == IFETCH_SEL_BRAM) ? ifetch_bram_axi_rresp
                          : (ifetch_resp_sel == IFETCH_SEL_XIP) ? ifetch_xip_axi_rresp
                          : 2'b11;
    assign ifetch_rom_axi_rready = (ifetch_resp_sel == IFETCH_SEL_ROM) && ifetch_axi_rready;
    assign ifetch_bram_axi_rready = (ifetch_resp_sel == IFETCH_SEL_BRAM) && ifetch_axi_rready;
    assign ifetch_xip_axi_rready = (ifetch_resp_sel == IFETCH_SEL_XIP) && ifetch_axi_rready;

    always @(posedge clk) begin
        if (!soc_rst_n) begin
            ifetch_resp_sel <= IFETCH_SEL_ROM;
            ifetch_err_valid <= 1'b0;
        end else begin
            if (ifetch_r_fire) begin
                ifetch_err_valid <= 1'b0;
            end
            if (ifetch_ar_fire) begin
                ifetch_resp_sel <= ifetch_to_rom ? IFETCH_SEL_ROM
                                : ifetch_to_bram ? IFETCH_SEL_BRAM
                                : ifetch_to_xip ? IFETCH_SEL_XIP
                                : IFETCH_SEL_ERR;
                ifetch_err_valid <= !ifetch_to_rom && !ifetch_to_bram && !ifetch_to_xip;
            end
        end
    end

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
        .m2_axi_awaddr(sys_axi_awaddr),
        .m2_axi_awvalid(sys_axi_awvalid),
        .m2_axi_awready(sys_axi_awready),
        .m2_axi_wdata(sys_axi_wdata),
        .m2_axi_wstrb(sys_axi_wstrb),
        .m2_axi_wvalid(sys_axi_wvalid),
        .m2_axi_wready(sys_axi_wready),
        .m2_axi_bresp(sys_axi_bresp),
        .m2_axi_bvalid(sys_axi_bvalid),
        .m2_axi_bready(sys_axi_bready),
        .m2_axi_araddr(sys_axi_araddr),
        .m2_axi_arvalid(sys_axi_arvalid),
        .m2_axi_arready(sys_axi_arready),
        .m2_axi_rdata(sys_axi_rdata),
        .m2_axi_rresp(sys_axi_rresp),
        .m2_axi_rvalid(sys_axi_rvalid),
        .m2_axi_rready(sys_axi_rready)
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
        .SLAVE0_BASE(SPI_XIP_BASE),
        .SLAVE0_MASK(SPI_XIP_MASK),
        .SLAVE1_BASE(32'hffff_ffff),
        .SLAVE1_MASK(32'hffff_ffff)
    ) axi_xip_decode (
        .clk(clk),
        .rst_n(soc_rst_n),
        .s_axi_awaddr(sys_axi_awaddr),
        .s_axi_awvalid(sys_axi_awvalid),
        .s_axi_awready(sys_axi_awready),
        .s_axi_wdata(sys_axi_wdata),
        .s_axi_wstrb(sys_axi_wstrb),
        .s_axi_wvalid(sys_axi_wvalid),
        .s_axi_wready(sys_axi_wready),
        .s_axi_bresp(sys_axi_bresp),
        .s_axi_bvalid(sys_axi_bvalid),
        .s_axi_bready(sys_axi_bready),
        .s_axi_araddr(sys_axi_araddr),
        .s_axi_arvalid(sys_axi_arvalid),
        .s_axi_arready(sys_axi_arready),
        .s_axi_rdata(sys_axi_rdata),
        .s_axi_rresp(sys_axi_rresp),
        .s_axi_rvalid(sys_axi_rvalid),
        .s_axi_rready(sys_axi_rready),
        .m0_axi_awaddr(spi_xip_axi_awaddr),
        .m0_axi_awvalid(spi_xip_axi_awvalid),
        .m0_axi_awready(spi_xip_axi_awready),
        .m0_axi_wdata(spi_xip_axi_wdata),
        .m0_axi_wstrb(spi_xip_axi_wstrb),
        .m0_axi_wvalid(spi_xip_axi_wvalid),
        .m0_axi_wready(spi_xip_axi_wready),
        .m0_axi_bresp(spi_xip_axi_bresp),
        .m0_axi_bvalid(spi_xip_axi_bvalid),
        .m0_axi_bready(spi_xip_axi_bready),
        .m0_axi_araddr(spi_xip_axi_araddr),
        .m0_axi_arvalid(spi_xip_axi_arvalid),
        .m0_axi_arready(spi_xip_axi_arready),
        .m0_axi_rdata(spi_xip_axi_rdata),
        .m0_axi_rresp(spi_xip_axi_rresp),
        .m0_axi_rvalid(spi_xip_axi_rvalid),
        .m0_axi_rready(spi_xip_axi_rready),
        .m1_axi_awaddr(unused_xip_rest_axi_awaddr),
        .m1_axi_awvalid(unused_xip_rest_axi_awvalid),
        .m1_axi_awready(1'b1),
        .m1_axi_wdata(unused_xip_rest_axi_wdata),
        .m1_axi_wstrb(unused_xip_rest_axi_wstrb),
        .m1_axi_wvalid(unused_xip_rest_axi_wvalid),
        .m1_axi_wready(1'b1),
        .m1_axi_bresp(2'b11),
        .m1_axi_bvalid(1'b1),
        .m1_axi_bready(unused_xip_rest_axi_bready),
        .m1_axi_araddr(unused_xip_rest_axi_araddr),
        .m1_axi_arvalid(unused_xip_rest_axi_arvalid),
        .m1_axi_arready(1'b1),
        .m1_axi_rdata(32'b0),
        .m1_axi_rresp(2'b11),
        .m1_axi_rvalid(1'b1),
        .m1_axi_rready(unused_xip_rest_axi_rready)
    );

    m32_axi_interconnect_3x1 #(
        .SLAVE0_BASE(ROM_BASE),
        .SLAVE0_MASK(ROM_MASK),
        .SLAVE1_BASE(BRAM_BASE),
        .SLAVE1_MASK(BRAM_MASK),
        .SLAVE2_BASE(32'h0000_0000),
        .SLAVE2_MASK(32'h0000_0000)
    ) axi_root_decode (
        .clk(clk),
        .rst_n(soc_rst_n),
        .s_axi_awaddr(bus_axi_awaddr),
        .s_axi_awvalid(bus_axi_awvalid),
        .s_axi_awready(bus_axi_awready),
        .s_axi_wdata(bus_axi_wdata),
        .s_axi_wstrb(bus_axi_wstrb),
        .s_axi_wvalid(bus_axi_wvalid),
        .s_axi_wready(bus_axi_wready),
        .s_axi_bresp(bus_axi_bresp),
        .s_axi_bvalid(bus_axi_bvalid),
        .s_axi_bready(bus_axi_bready),
        .s_axi_araddr(bus_axi_araddr),
        .s_axi_arvalid(bus_axi_arvalid),
        .s_axi_arready(bus_axi_arready),
        .s_axi_rdata(bus_axi_rdata),
        .s_axi_rresp(bus_axi_rresp),
        .s_axi_rvalid(bus_axi_rvalid),
        .s_axi_rready(bus_axi_rready),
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
        .m0_axi_araddr(drom_axi_araddr),
        .m0_axi_arvalid(drom_axi_arvalid),
        .m0_axi_arready(drom_axi_arready),
        .m0_axi_rdata(drom_axi_rdata),
        .m0_axi_rresp(drom_axi_rresp),
        .m0_axi_rvalid(drom_axi_rvalid),
        .m0_axi_rready(drom_axi_rready),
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
        .m1_axi_araddr(dbram_axi_araddr),
        .m1_axi_arvalid(dbram_axi_arvalid),
        .m1_axi_arready(dbram_axi_arready),
        .m1_axi_rdata(dbram_axi_rdata),
        .m1_axi_rresp(dbram_axi_rresp),
        .m1_axi_rvalid(dbram_axi_rvalid),
        .m1_axi_rready(dbram_axi_rready),
        .m2_axi_awaddr(slow_axi_awaddr),
        .m2_axi_awvalid(slow_axi_awvalid),
        .m2_axi_awready(slow_axi_awready),
        .m2_axi_wdata(slow_axi_wdata),
        .m2_axi_wstrb(slow_axi_wstrb),
        .m2_axi_wvalid(slow_axi_wvalid),
        .m2_axi_wready(slow_axi_wready),
        .m2_axi_bresp(slow_axi_bresp),
        .m2_axi_bvalid(slow_axi_bvalid),
        .m2_axi_bready(slow_axi_bready),
        .m2_axi_araddr(slow_axi_araddr),
        .m2_axi_arvalid(slow_axi_arvalid),
        .m2_axi_arready(slow_axi_arready),
        .m2_axi_rdata(slow_axi_rdata),
        .m2_axi_rresp(slow_axi_rresp),
        .m2_axi_rvalid(slow_axi_rvalid),
        .m2_axi_rready(slow_axi_rready)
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

    m32_axi_read_arbiter_2x1 rom_read_arb (
        .clk(clk),
        .rst_n(soc_rst_n),
        .s0_axi_araddr(ifetch_rom_axi_araddr),
        .s0_axi_arvalid(ifetch_rom_axi_arvalid),
        .s0_axi_arready(ifetch_rom_axi_arready),
        .s0_axi_rdata(ifetch_rom_axi_rdata),
        .s0_axi_rresp(ifetch_rom_axi_rresp),
        .s0_axi_rvalid(ifetch_rom_axi_rvalid),
        .s0_axi_rready(ifetch_rom_axi_rready),
        .s1_axi_araddr(drom_axi_araddr),
        .s1_axi_arvalid(drom_axi_arvalid),
        .s1_axi_arready(drom_axi_arready),
        .s1_axi_rdata(drom_axi_rdata),
        .s1_axi_rresp(drom_axi_rresp),
        .s1_axi_rvalid(drom_axi_rvalid),
        .s1_axi_rready(drom_axi_rready),
        .m_axi_araddr(rom_axi_araddr),
        .m_axi_arvalid(rom_axi_arvalid),
        .m_axi_arready(rom_axi_arready),
        .m_axi_rdata(rom_axi_rdata),
        .m_axi_rresp(rom_axi_rresp),
        .m_axi_rvalid(rom_axi_rvalid),
        .m_axi_rready(rom_axi_rready)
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

    m32_axi_read_arbiter_2x1 bram_read_arb (
        .clk(clk),
        .rst_n(soc_rst_n),
        .s0_axi_araddr(ifetch_bram_axi_araddr),
        .s0_axi_arvalid(ifetch_bram_axi_arvalid),
        .s0_axi_arready(ifetch_bram_axi_arready),
        .s0_axi_rdata(ifetch_bram_axi_rdata),
        .s0_axi_rresp(ifetch_bram_axi_rresp),
        .s0_axi_rvalid(ifetch_bram_axi_rvalid),
        .s0_axi_rready(ifetch_bram_axi_rready),
        .s1_axi_araddr(dbram_axi_araddr),
        .s1_axi_arvalid(dbram_axi_arvalid),
        .s1_axi_arready(dbram_axi_arready),
        .s1_axi_rdata(dbram_axi_rdata),
        .s1_axi_rresp(dbram_axi_rresp),
        .s1_axi_rvalid(dbram_axi_rvalid),
        .s1_axi_rready(dbram_axi_rready),
        .m_axi_araddr(bram_axi_araddr),
        .m_axi_arvalid(bram_axi_arvalid),
        .m_axi_arready(bram_axi_arready),
        .m_axi_rdata(bram_axi_rdata),
        .m_axi_rresp(bram_axi_rresp),
        .m_axi_rvalid(bram_axi_rvalid),
        .m_axi_rready(bram_axi_rready)
    );

    m32_axi_read_arbiter_2x1 xip_read_arb (
        .clk(clk),
        .rst_n(soc_rst_n),
        .s0_axi_araddr(ifetch_xip_axi_araddr),
        .s0_axi_arvalid(ifetch_xip_axi_arvalid),
        .s0_axi_arready(ifetch_xip_axi_arready),
        .s0_axi_rdata(ifetch_xip_axi_rdata),
        .s0_axi_rresp(ifetch_xip_axi_rresp),
        .s0_axi_rvalid(ifetch_xip_axi_rvalid),
        .s0_axi_rready(ifetch_xip_axi_rready),
        .s1_axi_araddr(spi_xip_axi_araddr),
        .s1_axi_arvalid(spi_xip_axi_arvalid),
        .s1_axi_arready(spi_xip_axi_arready),
        .s1_axi_rdata(spi_xip_axi_rdata),
        .s1_axi_rresp(spi_xip_axi_rresp),
        .s1_axi_rvalid(spi_xip_axi_rvalid),
        .s1_axi_rready(spi_xip_axi_rready),
        .m_axi_araddr(spi_xip_ctrl_axi_araddr),
        .m_axi_arvalid(spi_xip_ctrl_axi_arvalid),
        .m_axi_arready(spi_xip_ctrl_axi_arready),
        .m_axi_rdata(spi_xip_ctrl_axi_rdata),
        .m_axi_rresp(spi_xip_ctrl_axi_rresp),
        .m_axi_rvalid(spi_xip_ctrl_axi_rvalid),
        .m_axi_rready(spi_xip_ctrl_axi_rready)
    );

    m32_axi_bram #(
        .MEM_WORDS(BRAM_WORDS),
        .MEM_ADDR_MSB(BRAM_ADDR_MSB),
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
        .gpio_oe(gpio_oe)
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
        .xip_axi_araddr(spi_xip_ctrl_axi_araddr),
        .xip_axi_arvalid(spi_xip_ctrl_axi_arvalid),
        .xip_axi_arready(spi_xip_ctrl_axi_arready),
        .xip_axi_rdata(spi_xip_ctrl_axi_rdata),
        .xip_axi_rresp(spi_xip_ctrl_axi_rresp),
        .xip_axi_rvalid(spi_xip_ctrl_axi_rvalid),
        .xip_axi_rready(spi_xip_ctrl_axi_rready),
        .spi_cs_no(spi_cs_no),
        .spi_dq_o(spi_dq_o),
        .spi_dq_oe(spi_dq_oe),
        .spi_dq_i(spi_dq_i),
        .spi_sck_o(spi_sck_o),
        .flash_rst_no(flash_rst_no)
    );

    always @(posedge clk) begin
        if (!soc_rst_n) begin
            sim_pass_valid <= 1'b0;
            sim_pass_value <= 32'b0;
        end else begin
            sim_pass_valid <= 1'b0;
            if (dmem_valid && dmem_ready && dmem_we && (dmem_addr == SIM_MAGIC_ADDR)) begin
                sim_pass_valid <= 1'b1;
                sim_pass_value <= dmem_wdata;
            end
        end
    end
endmodule

`default_nettype wire
