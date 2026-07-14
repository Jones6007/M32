.section .text
.globl _start

_start:
    .2byte 0x0001
    addi x5, x0, 7
    .2byte 0x0001

    addi x6, x0, 7
    bne  x5, x6, fail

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
