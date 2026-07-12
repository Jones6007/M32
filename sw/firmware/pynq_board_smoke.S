#define UART_THR         0x10000000
#define UART_LSR         0x10000014
#define UART_LSR_THRE    0x20
#define GPIO_OUT         0x10001000
#define GPIO_OE          0x10001004
#define CLINT_MTIMECMP_L 0x02004000
#define CLINT_MTIMECMP_H 0x02004004
#define CLINT_MTIME_L    0x0200bff8
#define CLINT_MTIME_H    0x0200bffc

.section .text
.globl _start

_start:
    li   x5, GPIO_OE
    li   x6, 0x0000000f
    sw   x6, 0(x5)
    li   x5, GPIO_OUT
    li   x6, 0x0000000f
    sw   x6, 0(x5)

    la   x5, trap_handler
    csrw mtvec, x5

    li   x5, CLINT_MTIME_L
    sw   x0, 0(x5)
    li   x5, CLINT_MTIME_H
    sw   x0, 0(x5)
    li   x5, CLINT_MTIMECMP_H
    sw   x0, 0(x5)
    li   x5, CLINT_MTIMECMP_L
    li   x6, 50000
    sw   x6, 0(x5)

    li   x6, 0x00000080
    csrw mie, x6
    li   x7, 0x00000008
    csrs mstatus, x7

wait_timer_irq:
    beq  x20, x0, wait_timer_irq

    la   x8, ok_msg
print_loop:
    lbu  x9, 0(x8)
    beq  x9, x0, led_chase_init
    addi x10, x9, 0
    jal  x1, putc
    addi x8, x8, 1
    jal  x0, print_loop

led_chase_init:
    li   x5, GPIO_OUT
    li   x6, 0x00000001

led_chase:
    sw   x6, 0(x5)
    jal  x1, delay

    slli x6, x6, 1
    li   x7, 0x00000010
    bne  x6, x7, led_chase
    li   x6, 0x00000001
    jal  x0, led_chase

delay:
    li   x7, 2500000
1:
    addi x7, x7, -1
    bne  x7, x0, 1b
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
    li   x7, 0x80000007
    bne  x6, x7, trap_handler

    li   x6, -1
    li   x5, CLINT_MTIMECMP_L
    sw   x6, 0(x5)
    li   x5, CLINT_MTIMECMP_H
    sw   x6, 0(x5)
    addi x20, x0, 1
    mret

ok_msg:
    .asciz "PYNQ TIMER OK\n"
