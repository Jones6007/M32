.section .text
.globl _start

_start:
    la   x5, trap_handler
    csrw mtvec, x5

    csrr t0, mhartid
    bne  t0, x0, fail

    li   t1, 0x12345678
    wfi
    li   t2, 0x87654321
    li   t3, 0x87654321
    bne  t2, t3, fail
    li   t3, 0x12345678
    bne  t1, t3, fail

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

trap_handler:
    jal  x0, fail
