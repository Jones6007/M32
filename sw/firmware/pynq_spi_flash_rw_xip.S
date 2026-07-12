#define UART_THR    0x10000000
#define UART_LSR    0x10000014
#define UART_LSR_THRE 0x20
#define SPI_CTRL    0x10002000
#define SPI_STATUS  0x10002004
#define SPI_TXRX    0x10002008
#define SPI_CS      0x1000200c

#define FLASH_OFF   0x00100000
#define XIP_BASE    0x20000000

.section .text
.globl _start

_start:
    li   x5, SPI_CTRL
    li   x6, 4
    sw   x6, 0(x5)

    la   x8, banner
    jal  x1, puts

    li   x10, 0x9f
    jal  x1, spi_read_id
    li   x6, 0x20
    bne  x18, x6, fail_id
    li   x6, 0xba
    bne  x19, x6, fail_id
    li   x6, 0x19
    bne  x20, x6, fail_id
    la   x8, id_ok
    jal  x1, puts

    jal  x1, flash_wren
    li   x10, 0x20
    li   x11, FLASH_OFF
    jal  x1, flash_cmd_addr
    jal  x1, flash_wait_ready

    jal  x1, flash_wren
    li   x10, 0x02
    li   x11, FLASH_OFF
    jal  x1, flash_begin_cmd_addr
    la   x12, pattern
    li   x13, 16
1:
    lbu  x10, 0(x12)
    jal  x1, spi_xfer
    addi x12, x12, 1
    addi x13, x13, -1
    bne  x13, x0, 1b
    jal  x1, spi_cs_high
    jal  x1, flash_wait_ready
    la   x8, prog_ok
    jal  x1, puts

    li   x11, FLASH_OFF
    jal  x1, flash_read_begin
    la   x12, pattern
    li   x13, 16
2:
    li   x10, 0
    jal  x1, spi_xfer
    lbu  x6, 0(x12)
    bne  x10, x6, fail_mmio
    addi x12, x12, 1
    addi x13, x13, -1
    bne  x13, x0, 2b
    jal  x1, spi_cs_high
    la   x8, mmio_ok
    jal  x1, puts

    li   x10, 0
    jal  x1, test_xip_mode
    la   x8, xip1_ok
    jal  x1, puts

    li   x10, 1
    jal  x1, test_xip_mode
    la   x8, xip2_ok
    jal  x1, puts

    li   x10, 2
    jal  x1, test_xip_mode
    la   x8, xip4_ok
    jal  x1, puts

pass:
    la   x8, pass_msg
    jal  x1, puts
    jal  x0, hang

fail_id:
    la   x8, fail_id_msg
    jal  x1, puts
    jal  x0, hang
fail_mmio:
    jal  x1, spi_cs_high
    la   x8, fail_mmio_msg
    jal  x1, puts
    jal  x0, hang
fail_xip:
    la   x8, fail_xip_msg
    jal  x1, puts
    jal  x0, hang

hang:
    li   x21, 2000000
1:
    addi x21, x21, -1
    bne  x21, x0, 1b
    jal  x0, hang

flash_wren:
    addi x23, x1, 0
    li   x10, 0x06
    jal  x1, flash_cmd
    jalr x0, 0(x23)

flash_wait_ready:
    addi x22, x1, 0
1:
    li   x10, 0x05
    jal  x1, spi_cs_low
    jal  x1, spi_xfer
    li   x10, 0
    jal  x1, spi_xfer
    addi x6, x10, 0
    jal  x1, spi_cs_high
    andi x6, x6, 1
    bne  x6, x0, 1b
    jalr x0, 0(x22)

flash_cmd:
    addi x22, x1, 0
    jal  x1, spi_cs_low
    jal  x1, spi_xfer
    jal  x1, spi_cs_high
    jalr x0, 0(x22)

flash_cmd_addr:
    addi x23, x1, 0
    jal  x1, flash_begin_cmd_addr
    jal  x1, spi_cs_high
    jalr x0, 0(x23)

test_xip_mode:
    addi x23, x1, 0
    slli x6, x10, 16
    addi x6, x6, 4
    li   x5, SPI_CTRL
    sw   x6, 0(x5)

    li   x5, XIP_BASE
    li   x6, FLASH_OFF
    add  x5, x5, x6
    lw   x10, 0(x5)
    li   x6, 0x44332211
    bne  x10, x6, fail_xip
    lw   x10, 4(x5)
    li   x6, 0x88776655
    bne  x10, x6, fail_xip
    lw   x10, 8(x5)
    li   x6, 0xccbbaa99
    bne  x10, x6, fail_xip
    lw   x10, 12(x5)
    li   x6, 0x00ffeedd
    bne  x10, x6, fail_xip
    jalr x0, 0(x23)

flash_read_begin:
    li   x10, 0x03
    jal  x0, flash_begin_cmd_addr

flash_begin_cmd_addr:
    addi x22, x1, 0
    addi x14, x10, 0
    addi x15, x11, 0
    jal  x1, spi_cs_low
    addi x10, x14, 0
    jal  x1, spi_xfer
    srli x10, x15, 16
    andi x10, x10, 0xff
    jal  x1, spi_xfer
    srli x10, x15, 8
    andi x10, x10, 0xff
    jal  x1, spi_xfer
    andi x10, x15, 0xff
    jal  x1, spi_xfer
    jalr x0, 0(x22)

spi_read_id:
    addi x22, x1, 0
    jal  x1, spi_cs_low
    jal  x1, spi_xfer
    li   x10, 0
    jal  x1, spi_xfer
    addi x18, x10, 0
    li   x10, 0
    jal  x1, spi_xfer
    addi x19, x10, 0
    li   x10, 0
    jal  x1, spi_xfer
    addi x20, x10, 0
    jal  x1, spi_cs_high
    jalr x0, 0(x22)

spi_cs_low:
    li   x5, SPI_CS
    li   x6, 1
    sw   x6, 0(x5)
    jalr x0, 0(x1)

spi_cs_high:
    li   x5, SPI_CS
    sw   x0, 0(x5)
    jalr x0, 0(x1)

spi_xfer:
    li   x5, SPI_TXRX
    sw   x10, 0(x5)
    li   x5, SPI_STATUS
1:
    lw   x6, 0(x5)
    andi x6, x6, 0x8
    beq  x6, x0, 1b
    li   x5, SPI_TXRX
    lw   x10, 0(x5)
    andi x10, x10, 0xff
    jalr x0, 0(x1)

puts:
    addi x9, x1, 0
1:
    lbu  x10, 0(x8)
    beq  x10, x0, 2f
    jal  x1, putc
    addi x8, x8, 1
    jal  x0, 1b
2:
    jalr x0, 0(x9)

putc:
    li   x5, UART_LSR
2:
    lw   x6, 0(x5)
    andi x6, x6, UART_LSR_THRE
    beq  x6, x0, 2b
    li   x5, UART_THR
    sw   x10, 0(x5)
    li   x7, 5000
1:
    addi x7, x7, -1
    bne  x7, x0, 1b
    jalr x0, 0(x1)

banner:
    .asciz "PYNQ SF3 RW/XIP\n"
id_ok:
    .asciz "ID OK\n"
prog_ok:
    .asciz "PROGRAM OK\n"
mmio_ok:
    .asciz "MMIO READ OK\n"
xip1_ok:
    .asciz "XIP 1 OK\n"
xip2_ok:
    .asciz "XIP 2 OK\n"
xip4_ok:
    .asciz "XIP 4 OK\n"
pass_msg:
    .asciz "PASS\n"
fail_id_msg:
    .asciz "FAIL ID\n"
fail_mmio_msg:
    .asciz "FAIL MMIO\n"
fail_xip_msg:
    .asciz "FAIL XIP\n"
pattern:
    .byte 0x11,0x22,0x33,0x44,0x55,0x66,0x77,0x88
    .byte 0x99,0xaa,0xbb,0xcc,0xdd,0xee,0xff,0x00
