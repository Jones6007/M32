    .section .text
    .globl _start
_start:
    addi x1, x0, 7
    fence.i
    addi x2, x0, 7
    bne  x1, x2, fail

    addi x3, x0, 1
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
