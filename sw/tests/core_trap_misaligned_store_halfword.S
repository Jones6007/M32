    .section .text
    .globl _start
_start:
    li   x1, 0x80020000
    addi x2, x0, 1
    sh   x2, 1(x1)

    li   x21, 0x10001010
    addi x20, x0, -1
    sw   x20, 0(x21)
fail_loop:
    jal  x0, fail_loop
