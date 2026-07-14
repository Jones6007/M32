    .section .text
    .globl _start
_start:
    li   x1, 0x80020000
    li   x2, 11
    li   x3, 22

    # sw/sw, sw/lw, and back-to-back lw/lw.
    sw   x2, 0(x1)
    sw   x3, 4(x1)
    lw   x4, 0(x1)
    lw   x5, 4(x1)
    bne  x4, x2, fail
    bne  x5, x3, fail

    # Zero-gap load-use, load-to-store-data, and load-to-store-address.
    lw   x6, 0(x1)
    addi x7, x6, 1
    li   x8, 12
    bne  x7, x8, fail
    lw   x9, 4(x1)
    sw   x9, 8(x1)
    lw   x10, 8(x1)
    bne  x10, x3, fail
    lw   x11, 12(x1)
    add  x11, x11, x1
    sw   x2, 0(x11)
    lw   x12, 0(x1)
    bne  x12, x2, fail

    # One intervening instruction and taken-branch wrong-path suppression.
    lw   x13, 4(x1)
    addi x14, x0, 1
    addi x15, x13, 1
    li   x16, 23
    bne  x15, x16, fail
    lw   x17, 0(x1)
    beq  x17, x2, branch_ok
    sw   x0, 16(x1)
branch_ok:
    lw   x18, 16(x1)
    bne  x18, x0, fail

pass:
    li   x20, 1
    li   x21, 0x10001010
    sw   x20, 0(x21)
1:  j 1b

fail:
    li   x20, -1
    li   x21, 0x10001010
    sw   x20, 0(x21)
2:  j 2b
