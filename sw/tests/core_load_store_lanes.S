    .section .text
    .globl _start
_start:
    li   x1, 0x80020000
    addi x2, x0, 0
    sw   x2, 0(x1)

    addi x3, x0, 0x11
    sb   x3, 0(x1)
    addi x3, x0, 0x22
    sb   x3, 1(x1)
    addi x3, x0, 0x33
    sb   x3, 2(x1)
    addi x3, x0, 0x44
    sb   x3, 3(x1)

    lbu  x4, 0(x1)
    addi x5, x0, 0x11
    bne  x4, x5, fail
    lbu  x4, 1(x1)
    addi x5, x0, 0x22
    bne  x4, x5, fail
    lbu  x4, 2(x1)
    addi x5, x0, 0x33
    bne  x4, x5, fail
    lbu  x4, 3(x1)
    addi x5, x0, 0x44
    bne  x4, x5, fail

    lh   x6, 0(x1)
    lui  x7, 0x2
    addi x7, x7, 0x211
    bne  x6, x7, fail

    lhu  x6, 2(x1)
    lui  x7, 0x4
    addi x7, x7, 0x433
    bne  x6, x7, fail

    addi x8, x0, -1
    sb   x8, 3(x1)
    lb   x9, 3(x1)
    bne  x9, x8, fail
    lbu  x9, 3(x1)
    addi x10, x0, 255
    bne  x9, x10, fail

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
