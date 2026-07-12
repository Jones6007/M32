.section .text
.globl _start

_start:
    la   x5, timer_handler
    csrw mtvec, x5

    li   x6, 0x00000080
    csrw mie, x6
    li   x7, 0x00000008
    csrs mstatus, x7

wait_irq:
    beq  x20, x0, wait_irq

    li   x21, 0x80000007
    bne  x22, x21, fail
    la   x23, wait_irq
    bne  x24, x23, fail

pass:
    li   x1, 0x80040ff0
    addi x2, x0, 1
    sw   x2, 0(x1)
1:
    jal  x0, 1b

fail:
    li   x1, 0x80040ff0
    addi x2, x0, 2
    sw   x2, 0(x1)
1:
    jal  x0, 1b

timer_handler:
    csrr x22, mcause
    csrr x24, mepc
    addi x20, x0, 1
    mret
