.section .text
.globl _start

_start:
    li   x5, 0x12345678
    csrw mscratch, x5

    li   x6, 0x87654321
    csrrw x7, mscratch, x6
    bne  x7, x5, fail

    csrrs x8, mscratch, x0
    bne  x8, x6, fail

    li   x9, 0x0000000f
    csrrs x10, mscratch, x9
    bne  x10, x6, fail
    csrr x11, mscratch
    li   x12, 0x8765432f
    bne  x11, x12, fail

    li   x13, 0x00000005
    csrrc x14, mscratch, x13
    bne  x14, x12, fail
    csrr x15, mscratch
    li   x16, 0x8765432a
    bne  x15, x16, fail

    csrrsi x17, mscratch, 0
    bne  x17, x16, fail
    csrrci x18, mscratch, 0
    bne  x18, x16, fail

    li   x19, 0x00000008
    csrrs x20, mstatus, x19
    and  x20, x20, x19
    bne  x20, x0, fail
    csrr x21, mstatus
    and  x21, x21, x19
    bne  x21, x19, fail
    csrrc x22, mstatus, x19
    and  x22, x22, x19
    bne  x22, x19, fail
    csrr x23, mstatus
    and  x23, x23, x19
    bne  x23, x0, fail

    li   x5, 0x80000102
    csrw mtvec, x5
    csrr x6, mtvec
    li   x7, 0x80000100
    bne  x6, x7, fail

    li   x5, 0x80000103
    csrw mtvec, x5
    csrr x6, mtvec
    li   x7, 0x80000101
    bne  x6, x7, fail

    li   x5, 0x80000101
    csrw mtvec, x5
    csrr x6, mtvec
    bne  x6, x5, fail

pass:
    li   x1, 0x10001010
    addi x2, x0, 1
    sw   x2, 0(x1)
1:
    jal  x0, 1b

fail:
    li   x1, 0x10001010
    addi x2, x0, 2
    sw   x2, 0(x1)
1:
    jal  x0, 1b
