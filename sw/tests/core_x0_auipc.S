    .section .text
    .globl _start
_start:
    addi x0, x0, 123
    bne  x0, x0, fail

    addi x1, x0, 8
    jal  x0, after_skip
    addi x1, x0, -1
after_skip:
    addi x2, x0, 8
    bne  x1, x2, fail

    auipc x3, 0
    li    x4, 0x8000001c
    bne   x3, x4, fail

    jal   x5, link_target
    jal   x0, fail
link_target:
    li    x6, 0x80000030
    bne   x5, x6, fail

    addi x7, x0, 1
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
