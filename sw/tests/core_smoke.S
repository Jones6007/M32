    .section .text
    .globl _start
_start:
    addi x1, x0, 5
    addi x2, x0, 7
    add  x3, x1, x2
    addi x4, x0, 12
    bne  x3, x4, fail

    li   x5, 0x80020000
    sw   x3, 0(x5)
    lw   x6, 0(x5)
    bne  x6, x4, fail

    addi x7, x0, 3
loop:
    addi x7, x7, -1
    bne  x7, x0, loop

    addi x8, x0, 1
    li   x9, 0x80040ff0
    sw   x8, 0(x9)

done:
    jal  x0, done

fail:
    li   x9, 0x80040ff0
    addi x8, x0, -1
    sw   x8, 0(x9)
    jal  x0, fail
