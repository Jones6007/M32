`ifndef M32_MEMORY_MAP_VH
`define M32_MEMORY_MAP_VH

`define M32_RESET_VECTOR      32'h8000_0000

`define M32_BOOT_ROM_BASE     32'h8000_0000
`define M32_BOOT_ROM_SIZE     32'h0000_2000

`define M32_ITCM_BASE         32'h8001_0000
`define M32_ITCM_SIZE         32'h0000_4000

`define M32_DTCM_BASE         32'h8002_0000
`define M32_DTCM_SIZE         32'h0000_4000

`define M32_BRAM_BASE         32'h8004_0000
`define M32_BRAM_SIZE         32'h0004_0000

`define M32_UART_BASE         32'h1000_0000
`define M32_UART_SIZE         32'h0000_1000

`define M32_GPIO_BASE         32'h1000_1000
`define M32_GPIO_SIZE         32'h0000_1000

`define M32_SPI_BASE          32'h1000_2000
`define M32_SPI_SIZE          32'h0000_1000

`define M32_SPI_XIP_BASE      32'h2000_0000
`define M32_SPI_XIP_SIZE      32'h0100_0000

`define M32_CLINT_BASE        32'h0200_0000
`define M32_PLIC_BASE         32'h0c00_0000

// Execution-based debug region (hart-visible debug ROM + data/progbuf/flags).
// 4 KiB at 0x0; debug exception vectors the hart to the ROM entry at 0x800.
// Reached over the core's direct memory interface (not AXI); free below CLINT.
`define M32_DEBUG_BASE        32'h0000_0000
`define M32_DEBUG_SIZE        32'h0000_1000
`define M32_DEBUG_MASK        32'hffff_f000
`define M32_DEBUG_ROM_ENTRY   32'h0000_0800

`define M32_SIM_MAGIC_ADDR    32'h1000_1010

`endif
