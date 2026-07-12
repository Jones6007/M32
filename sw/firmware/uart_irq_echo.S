#define UART_THR       0x10000000
#define UART_RBR       0x10000000
#define UART_IER       0x10000004
#define UART_FCR       0x10000008
#define UART_LCR       0x1000000c
#define UART_LSR       0x10000014
#define UART_LSR_THRE  0x20
#define PLIC_PRIORITY1 0x0c000004
#define PLIC_ENABLE    0x0c002000
#define PLIC_THRESHOLD 0x0c200000
#define PLIC_CLAIM     0x0c200004
#define SIM_MAGIC      0x80040ff0

.section .text
.globl _start

_start:
    jal  x1, uart_init

    la   x5, trap_handler
    csrw mtvec, x5

    li   x5, PLIC_PRIORITY1
    li   x6, 1
    sw   x6, 0(x5)
    li   x5, PLIC_ENABLE
    li   x6, 2
    sw   x6, 0(x5)
    li   x5, PLIC_THRESHOLD
    sw   x0, 0(x5)

    li   x5, UART_IER
    sw   x6, 0(x5)

    li   x6, 0x00000800
    csrs mie, x6
    li   x6, 0x00000008
    csrs mstatus, x6

    addi x20, x0, 0
wait_loop:
    jal  x0, wait_loop

uart_init:
    li   x5, UART_LCR
    li   x6, 0x80
    sw   x6, 0(x5)
    li   x5, UART_THR
    li   x6, 27
    sw   x6, 0(x5)
    li   x5, UART_IER
    sw   x0, 0(x5)
    li   x5, UART_LCR
    li   x6, 0x03
    sw   x6, 0(x5)
    li   x5, UART_FCR
    li   x6, 0x07
    sw   x6, 0(x5)
    li   x5, UART_IER
    sw   x0, 0(x5)
    jalr x0, 0(x1)

putc:
    li   x5, UART_LSR
1:
    lw   x6, 0(x5)
    andi x6, x6, UART_LSR_THRE
    beq  x6, x0, 1b
    li   x5, UART_THR
    sw   x10, 0(x5)
    jalr x0, 0(x1)

trap_handler:
    csrr x6, mcause
    li   x7, 0x8000000b
    bne  x6, x7, fail

    li   x5, PLIC_CLAIM
    lw   x8, 0(x5)
    li   x7, 1
    bne  x8, x7, fail

    li   x5, UART_LSR
    lw   x6, 0(x5)
    andi x6, x6, 0x01
    beq  x6, x0, complete_irq

    li   x5, UART_RBR
    lw   x10, 0(x5)
    andi x10, x10, 0xff
    jal  x1, putc

complete_irq:
    li   x5, PLIC_CLAIM
    sw   x8, 0(x5)

    beq  x6, x0, 1f

    addi x20, x20, 1
    li   x7, 3
    blt  x20, x7, 1f
    li   x5, SIM_MAGIC
    li   x6, 1
    sw   x6, 0(x5)
1:
    mret

fail:
    li   x5, SIM_MAGIC
    li   x6, 2
    sw   x6, 0(x5)
1:
    jal  x0, 1b
