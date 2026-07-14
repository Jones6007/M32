.section .text
.globl _start

_start:
    li   x5, 0x12345678

    .2byte 0x0001
    .2byte 0x0005
    .2byte 0x4005
    .2byte 0x0006

    li   x6, 0x12345678
    bne  x5, x6, fail
    bne  x0, x0, fail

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
