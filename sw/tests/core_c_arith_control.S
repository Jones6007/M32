.section .text
.globl _start

_start:
    li   x2, 0x80020400
    .2byte 0x0800
    li   x5, 0x80020410
    bne  x8, x5, fail

    .2byte 0x6141
    li   x5, 0x80020410
    bne  x2, x5, fail

    li   x9, 3
    .2byte 0x048a
    li   x5, 12
    bne  x9, x5, fail

    li   x10, 0x80000000
    .2byte 0x8105
    li   x5, 0x40000000
    bne  x10, x5, fail

    li   x11, 0x80000000
    .2byte 0x8585
    li   x5, 0xc0000000
    bne  x11, x5, fail

    li   x12, -1
    .2byte 0x9a71
    li   x5, -4
    bne  x12, x5, fail

    li   x13, 9
    li   x14, 4
    .2byte 0x8e99
    li   x5, 5
    bne  x13, x5, fail

    li   x13, 0xaa
    li   x14, 0x0f
    .2byte 0x8eb9
    li   x5, 0xa5
    bne  x13, x5, fail

    li   x13, 0xa0
    li   x14, 0x0f
    .2byte 0x8ed9
    li   x5, 0xaf
    bne  x13, x5, fail

    li   x13, 0xa5
    li   x14, 0x0f
    .2byte 0x8ef9
    li   x5, 0x05
    bne  x13, x5, fail

    .2byte 0x2011
    .2byte 0x0001
    auipc x5, 0
    addi x5, x5, -2
    bne  x1, x5, fail

    la   x15, jr_target
    .2byte 0x8782
    jal  x0, fail
jr_target:
    la   x16, jalr_target
    .2byte 0x9802
    jal  x0, fail
jalr_target:
    addi x5, x16, -4
    bne  x1, x5, fail

pass:
    li   x1, 0x10001010
    addi x2, x0, 1
    sw   x2, 0(x1)
3:
    jal  x0, 3b

fail:
    li   x1, 0x10001010
    addi x2, x0, 2
    sw   x2, 0(x1)
4:
    jal  x0, 4b
