    .section .text
    .globl _start
_start:
    .word 0x00001163
    addi x1, x0, 1
    jal  x0, pass

fail:
    li   x21, 0x80040ff0
    addi x20, x0, -1
    sw   x20, 0(x21)
fail_loop:
    jal  x0, fail_loop

pass:
    addi x20, x0, 1
    li   x21, 0x80040ff0
    sw   x20, 0(x21)
done:
    jal  x0, done
