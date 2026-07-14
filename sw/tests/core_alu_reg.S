    .section .text
    .globl _start
_start:
    addi x1, x0, 17
    addi x2, x0, 5

    add  x3, x1, x2
    addi x4, x0, 22
    bne  x3, x4, fail

    sub  x3, x1, x2
    addi x4, x0, 12
    bne  x3, x4, fail

    sll  x3, x2, x2
    addi x4, x0, 160
    bne  x3, x4, fail

    addi x5, x0, -1
    slt  x3, x5, x2
    addi x4, x0, 1
    bne  x3, x4, fail

    sltu x3, x5, x2
    bne  x3, x0, fail

    xor  x3, x1, x2
    addi x4, x0, 20
    bne  x3, x4, fail

    addi x6, x0, 128
    srl  x3, x6, x2
    addi x4, x0, 4
    bne  x3, x4, fail

    sra  x3, x5, x2
    bne  x3, x5, fail

    or   x3, x1, x2
    addi x4, x0, 21
    bne  x3, x4, fail

    and  x3, x1, x2
    addi x4, x0, 1
    bne  x3, x4, fail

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
