    .section .text
    .globl _start
_start:
    auipc x1, 0
    addi  x1, x1, 17
    jalr  x2, 0(x1)
    jal   x0, fail
target:
    li    x3, 0x8000000c
    bne   x2, x3, fail
    fence
    jal   x0, pass

pass:
    addi x20, x0, 1
    li   x21, 0x10001010
    sw   x20, 0(x21)
done:
    jal  x0, done

fail:
    li   x21, 0x10001010
    addi x20, x0, -1
    sw   x20, 0(x21)
fail_loop:
    jal  x0, fail_loop
