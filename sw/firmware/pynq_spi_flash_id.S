#define UART_THR    0x10000000
#define UART_LSR    0x10000014
#define UART_LSR_THRE 0x20
#define SPI_CTRL    0x10002000
#define SPI_STATUS  0x10002004
#define SPI_TXRX    0x10002008
#define SPI_CS      0x1000200c

.section .text
.globl _start

_start:
    li   x5, SPI_CTRL
    li   x6, 4
    sw   x6, 0(x5)

    la   x8, banner
    jal  x1, puts

    li   x5, SPI_CS
    li   x6, 1
    sw   x6, 0(x5)

    li   x10, 0x9f
    jal  x1, spi_xfer
    li   x10, 0x00
    jal  x1, spi_xfer
    addi x18, x10, 0
    li   x10, 0x00
    jal  x1, spi_xfer
    addi x19, x10, 0
    li   x10, 0x00
    jal  x1, spi_xfer
    addi x20, x10, 0

    li   x5, SPI_CS
    sw   x0, 0(x5)

    addi x10, x18, 0
    jal  x1, puthex8
    li   x10, ' '
    jal  x1, putc
    addi x10, x19, 0
    jal  x1, puthex8
    li   x10, ' '
    jal  x1, putc
    addi x10, x20, 0
    jal  x1, puthex8
    li   x10, '\n'
    jal  x1, putc

    li   x21, 2000000
delay:
    addi x21, x21, -1
    bne  x21, x0, delay
    jal  x0, _start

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

puthex8:
    addi x11, x1, 0
    addi x12, x10, 0
    srli x10, x12, 4
    jal  x1, puthex4
    andi x10, x12, 0x0f
    jal  x1, puthex4
    jalr x0, 0(x11)

puthex4:
    andi x10, x10, 0x0f
    li   x6, 10
    blt  x10, x6, 1f
    addi x10, x10, 55
    jal  x0, putc
1:
    addi x10, x10, 48
    jal  x0, putc

banner:
    .asciz "PYNQ SF3 JEDEC ID: "
