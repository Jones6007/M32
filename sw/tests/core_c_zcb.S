.section .text
.globl _start

_start:
    la   x5, fail
    csrw mtvec, x5

    li   x11, 0x80020300
    li   x12, 0xff807f12
    sw   x12, 0(x11)

    .2byte 0x8188
    li   x5, 0x12
    bne  x10, x5, fail

    .2byte 0x81c8
    li   x5, 0x7f
    bne  x10, x5, fail

    .2byte 0x81a8
    li   x5, 0x80
    bne  x10, x5, fail

    .2byte 0x81e8
    li   x5, 0xff
    bne  x10, x5, fail

    .2byte 0x8588
    li   x5, 0x7f12
    bne  x10, x5, fail

    .2byte 0x85a8
    li   x5, 0xff80
    bne  x10, x5, fail

    .2byte 0x85c8
    li   x5, 0x7f12
    bne  x10, x5, fail

    .2byte 0x85e8
    li   x5, -128
    bne  x10, x5, fail

    addi x11, x11, 4
    sw   x0, 0(x11)
    li   x10, 0xaa
    .2byte 0x8988
    li   x10, 0xbb
    .2byte 0x89c8
    li   x10, 0xcc
    .2byte 0x89a8
    li   x10, 0xdd
    .2byte 0x89e8
    lw   x12, 0(x11)
    li   x5, 0xddccbbaa
    bne  x12, x5, fail

    addi x11, x11, 4
    sw   x0, 0(x11)
    li   x10, 0x1122
    .2byte 0x8d88
    li   x10, 0x3344
    .2byte 0x8da8
    lw   x12, 0(x11)
    li   x5, 0x33441122
    bne  x12, x5, fail

    li   x10, 0xffffff80
    .2byte 0x9d61
    li   x5, 0x80
    bne  x10, x5, fail

    li   x10, 0x80
    .2byte 0x9d65
    li   x5, -128
    bne  x10, x5, fail

    li   x10, 0xffff8001
    .2byte 0x9d69
    li   x5, 0x8001
    bne  x10, x5, fail

    li   x10, 0x8001
    .2byte 0x9d6d
    li   x5, 0xffff8001
    bne  x10, x5, fail

    li   x10, 0x12345678
    .2byte 0x9d75
    li   x5, 0xedcba987
    bne  x10, x5, fail

    li   x10, 7
    li   x11, -3
    .2byte 0x9d4d
    li   x5, -21
    bne  x10, x5, fail

pass:
    li   x1, 0x10001010
    addi x2, x0, 1
    sw   x2, 0(x1)
1:
    jal  x0, 1b

.align 2
fail:
    li   x1, 0x10001010
    addi x2, x0, 2
    sw   x2, 0(x1)
1:
    jal  x0, 1b
