    .section .text
    .globl _start
_start:
    addi x1, x0, -1
    addi x2, x0, 1

    blt  x1, x2, signed_lt_ok
    jal  x0, fail
signed_lt_ok:
    bge  x2, x1, signed_ge_ok
    jal  x0, fail
signed_ge_ok:
    bltu x2, x1, unsigned_lt_ok
    jal  x0, fail
unsigned_lt_ok:
    bgeu x1, x2, unsigned_ge_ok
    jal  x0, fail
unsigned_ge_ok:
    addi x3, x0, 4
back_loop:
    addi x3, x3, -1
    bne  x3, x0, back_loop

    addi x4, x0, 9
    addi x5, x0, 9
    beq  x4, x5, pass
    jal  x0, fail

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
