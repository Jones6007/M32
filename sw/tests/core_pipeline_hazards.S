    .section .text
    .globl _start
_start:
    li   x1, 0x80020000

    addi x2, x0, 7
    addi x3, x2, 5
    slli x4, x3, 2
    sub  x5, x4, x3
    xor  x6, x5, x2
    addi x7, x0, 35
    bne  x6, x7, fail

    sw   x6, 0(x1)
    lw   x8, 0(x1)
    addi x9, x8, 1
    addi x10, x0, 36
    bne  x9, x10, fail

    addi x11, x1, 4
    sw   x9, 0(x11)
    lw   x12, 4(x1)
    bne  x12, x9, fail

    addi x13, x0, 0
    beq  x0, x0, branch_taken
    addi x13, x0, 1
branch_taken:
    bne  x13, x0, fail

    jal  x14, jal_taken
    addi x13, x0, 2
jal_taken:
    bne  x13, x0, fail

    auipc x14, 0
    addi  x14, x14, 16
    jalr  x15, 0(x14)
    addi  x13, x0, 3
jalr_taken:
    bne   x13, x0, fail

    addi x16, x0, 1
    addi x16, x16, -1
    beq  x16, x0, branch_dep_taken
    addi x13, x0, 4
branch_dep_taken:
    bne  x13, x0, fail

    jal  x0, pass

pass:
    addi x20, x0, 1
    li   x21, 0x80040ff0
    sw   x20, 0(x21)
done:
    jal  x0, done

fail:
    li   x21, 0x80040ff0
    addi x20, x0, -1
    sw   x20, 0(x21)
fail_loop:
    jal  x0, fail_loop
