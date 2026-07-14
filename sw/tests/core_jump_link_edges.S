    .section .text
    .globl _start
_start:
    jal  x1, first_target
    jal  x0, fail
first_target:
    li   x2, 0x80000004
    bne  x1, x2, fail

    auipc x3, 0
    addi  x3, x3, 17
    jalr  x4, 0(x3)
    jal   x0, fail
second_target:
    li   x5, 0x80000020
    bne  x4, x5, fail

    auipc x6, 0
    addi  x6, x6, 16
    jalr  x0, 0(x6)
    jal   x0, fail
third_target:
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
