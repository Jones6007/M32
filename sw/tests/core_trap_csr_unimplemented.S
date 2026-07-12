.section .text
.globl _start

_start:
    .word 0x7c0020f3

    li   x1, 0x80040ff0
    addi x2, x0, 2
    sw   x2, 0(x1)
1:
    jal  x0, 1b
