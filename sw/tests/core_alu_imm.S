    .section .text
    .globl _start
_start:
    addi x1, x0, -1
    addi x2, x0, 1
    slti x3, x1, 0
    addi x4, x0, 1
    bne  x3, x4, fail

    sltiu x3, x1, 1
    bne   x3, x0, fail

    xori x5, x1, -1
    bne  x5, x0, fail

    ori  x6, x0, 0x55
    andi x7, x6, 0x0f
    addi x8, x0, 5
    bne  x7, x8, fail

    addi x9, x0, 1
    slli x9, x9, 5
    addi x10, x0, 32
    bne  x9, x10, fail

    srli x11, x1, 28
    addi x12, x0, 15
    bne  x11, x12, fail

    srai x13, x1, 4
    bne  x13, x1, fail

    lui  x14, 0x12345
    addi x15, x0, 1
    slli x15, x15, 12
    lui  x16, 0x12346
    sub  x16, x16, x15
    bne  x14, x16, fail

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
