.section .text
.globl _start

_start:
    .2byte 0x4401
    .2byte 0x0405
    .2byte 0x4489
    .2byte 0x8522
    .2byte 0x9526
    .2byte 0x0001

    li   x11, 3
    bne  x10, x11, fail

    .2byte 0x4601
    .2byte 0xc211
    .2byte 0x4685
    .2byte 0x4709
    .2byte 0xe311
    .2byte 0x478d
    .2byte 0xa011
    .2byte 0x4811
    .2byte 0x0001
    .2byte 0x0001

    bne  x13, x0, fail
    bne  x15, x0, fail
    bne  x16, x0, fail
    li   x17, 2
    bne  x14, x17, fail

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
