.section .text
.globl _start

_start:
    li   x2, 0x80020400
    li   x10, 0x80020300

    li   x9, 0x12345678
    sw   x9, 0(x10)
    addi x0, x0, 0
    .2byte 0x4104
    .2byte 0x0001
    li   x5, 0x12345678
    bne  x9, x5, fail

    li   x9, 0x89abcdef
    .2byte 0xc144
    .2byte 0x0001
    addi x0, x0, 0
    lw   x6, 4(x10)
    li   x5, 0x89abcdef
    bne  x6, x5, fail

    li   x11, 0xa5a55a5a
    sw   x11, 8(x2)
    addi x0, x0, 0
    .2byte 0x45a2
    .2byte 0x0001
    li   x5, 0xa5a55a5a
    bne  x11, x5, fail

    li   x11, 0x0badcafe
    .2byte 0xc62e
    .2byte 0x0001
    addi x0, x0, 0
    lw   x7, 12(x2)
    li   x5, 0x0badcafe
    bne  x7, x5, fail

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
