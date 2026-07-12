.section .text
.globl _start

_start:
    la   x5, trap_handler
    csrw mtvec, x5

    li   x6, 0x55aa1234
    csrw mscratch, x6
    csrr x7, mscratch
    bne  x6, x7, fail

    li   x8, 0x00000008
    csrrs x0, mstatus, x8
    csrr x9, mstatus
    and  x9, x9, x8
    bne  x9, x8, fail
    csrrc x0, mstatus, x8
    csrr x9, mstatus
    and  x9, x9, x8
    bne  x9, x0, fail

    csrwi mscratch, 7
    csrr x10, mscratch
    addi x11, x0, 7
    bne  x10, x11, fail

    la   x16, ecall_site
    la   x12, after_ecall
ecall_site:
    ecall

after_ecall:
    addi x13, x0, 11
    bne  x20, x13, fail
    bne  x21, x16, fail
    csrr x14, mepc
    bne  x14, x12, fail
    csrr x15, mtval
    bne  x15, x0, fail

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
    csrr x20, mcause
    csrr x21, mepc
    addi x22, x21, 4
    csrw mepc, x22
    mret
