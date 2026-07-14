#ifndef M32_SDK_MEMORY_MAP_H
#define M32_SDK_MEMORY_MAP_H

#define M32_BOOT_ROM_BASE       0x80000000u
#define M32_BOOT_ROM_SIZE       0x00002000u

#define M32_ITCM_BASE           0x80010000u
#define M32_ITCM_SIZE           0x00004000u

#define M32_DTCM_BASE           0x80020000u
#define M32_DTCM_SIZE           0x00004000u

#define M32_BRAM_BASE           0x80040000u
#define M32_BRAM_SIZE           0x00040000u
#define M32_BRAM_PAYLOAD_BASE   0x80042000u
#define M32_BRAM_MARKER_BASE    0x80040000u
#define M32_BRAM_MARKER_SIZE    0x00002000u

#define M32_XIP_FLASH_BASE      0x20000000u

#define M32_CLINT_BASE          0x02000000u
#define M32_CLINT_MSIP          0x00000000u
#define M32_CLINT_MTIMECMP_LO   0x00004000u
#define M32_CLINT_MTIMECMP_HI   0x00004004u
#define M32_CLINT_MTIME_LO      0x0000bff8u
#define M32_CLINT_MTIME_HI      0x0000bffcu

#define M32_PLIC_BASE           0x0c000000u
#define M32_UART16550_BASE      0x10000000u
#define M32_GPIO_BASE           0x10001000u
#define M32_GPIO_SCRATCH        0x10001010u  /* sim pass/fail scratch register (offset 0x10) */
#define M32_SPI_FLASH_CTRL_BASE 0x10002000u

#define M32_TRAP_DUMP_MCAUSE    0x80040fd0u
#define M32_TRAP_DUMP_MEPC      0x80040fd4u
#define M32_TRAP_DUMP_MTVAL     0x80040fd8u
#define M32_PASS_FAIL_MARKER    M32_GPIO_SCRATCH  /* GPIO scratch register, not a RAM hole */

#endif
