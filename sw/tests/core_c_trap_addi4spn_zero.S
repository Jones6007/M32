.section .text
.globl _start

_start:
    .2byte 0x0000

    li   x1, 0x80040ff0
    addi x2, x0, 2
    sw   x2, 0(x1)
1:
    jal  x0, 1b
