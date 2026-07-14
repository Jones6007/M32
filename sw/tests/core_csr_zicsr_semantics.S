.section .text
.globl _start

_start:
    li   x5, 0x12345678
    csrw mscratch, x5

    li   x6, 0x87654321
    csrrw x7, mscratch, x6
    bne  x7, x5, fail
    csrr x8, mscratch
    bne  x8, x6, fail

    csrrs x9, mscratch, x0
    bne  x9, x6, fail
    csrr x10, mscratch
    bne  x10, x6, fail

    csrrc x11, mscratch, x0
    bne  x11, x6, fail
    csrr x12, mscratch
    bne  x12, x6, fail

    csrwi mscratch, 0
    li   x13, 0x0000000f
    csrrs x14, mscratch, x13
    bne  x14, x0, fail
    csrr x15, mscratch
    bne  x15, x13, fail

    li   x16, 0x00000005
    csrrc x17, mscratch, x16
    bne  x17, x13, fail
    csrr x18, mscratch
    li   x19, 0x0000000a
    bne  x18, x19, fail

    csrrsi x20, mscratch, 0
    bne  x20, x19, fail
    csrrci x21, mscratch, 0
    bne  x21, x19, fail
    csrr x22, mscratch
    bne  x22, x19, fail

    li   x23, 0x80000003
    csrw mtvec, x23
    csrr x24, mtvec
    li   x25, 0x80000001
    bne  x24, x25, fail

    li   x26, 0x80000005
    csrw mepc, x26
    csrr x27, mepc
    li   x28, 0x80000004
    bne  x27, x28, fail

    csrr x29, misa
    csrrw x30, misa, x0
    bne  x30, x29, fail
    csrr x31, misa
    bne  x31, x29, fail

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
