    .section .text
    .globl _start
_start:
    li   x1, 0x80020000
    addi x2, x0, -1
    sw   x2, 0(x1)
    lw   x3, 0(x1)
    bne  x3, x2, fail

    addi x4, x0, 0x7f
    sb   x4, 1(x1)
    lbu  x5, 1(x1)
    bne  x5, x4, fail
    lb   x6, 1(x1)
    bne  x6, x4, fail

    addi x7, x0, -128
    sb   x7, 2(x1)
    lb   x8, 2(x1)
    bne  x8, x7, fail
    lbu  x9, 2(x1)
    addi x10, x0, 128
    bne  x9, x10, fail

    addi x11, x0, -1
    sh   x11, 4(x1)
    lh   x12, 4(x1)
    bne  x12, x11, fail
    lhu  x13, 4(x1)
    lui  x14, 0x10
    addi x14, x14, -1
    bne  x13, x14, fail

    addi x15, x0, 0x12
    slli x15, x15, 8
    addi x15, x15, 0x34
    sh   x15, 6(x1)
    lhu  x16, 6(x1)
    bne  x16, x15, fail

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
