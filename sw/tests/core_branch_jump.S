    .section .text
    .globl _start
_start:
    addi x1, x0, 3
    addi x2, x0, 0
loop:
    addi x2, x2, 1
    addi x1, x1, -1
    bne  x1, x0, loop
    addi x3, x0, 3
    bne  x2, x3, fail

    beq  x2, x3, beq_ok
    jal  x0, fail
beq_ok:
    blt  x0, x3, blt_ok
    jal  x0, fail
blt_ok:
    bge  x3, x2, bge_ok
    jal  x0, fail
bge_ok:
    bltu x0, x3, bltu_ok
    jal  x0, fail
bltu_ok:
    bgeu x3, x2, bgeu_ok
    jal  x0, fail
bgeu_ok:
    jal  x4, jal_target
    jal  x0, fail
jal_target:
    auipc x5, 0
    addi  x6, x5, 16
    jalr  x7, 0(x6)
    jal   x0, fail
jalr_target:
    addi x8, x0, 1
    jal  x0, pass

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
