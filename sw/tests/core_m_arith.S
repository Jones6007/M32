.section .text
.globl _start

_start:
    li   x1, 7
    li   x2, -3
    mul  x3, x1, x2
    li   x4, -21
    bne  x3, x4, fail

    li   x5, 0x80000000
    li   x6, 2
    mulh x7, x5, x6
    li   x8, -1
    bne  x7, x8, fail

    li   x9, -2
    li   x10, 0xffffffff
    mulhsu x11, x9, x10
    li   x12, -2
    bne  x11, x12, fail

    li   x13, 0xffffffff
    li   x14, 0xffffffff
    mulhu x15, x13, x14
    li   x16, 0xfffffffe
    bne  x15, x16, fail

    li   x17, -20
    li   x18, 6
    div  x19, x17, x18
    li   x20, -3
    bne  x19, x20, fail
    rem  x21, x17, x18
    li   x22, -2
    bne  x21, x22, fail

    li   x23, 20
    li   x24, 6
    divu x25, x23, x24
    li   x26, 3
    bne  x25, x26, fail
    remu x27, x23, x24
    li   x28, 2
    bne  x27, x28, fail

    li   x29, 123
    div  x30, x29, x0
    li   x31, -1
    bne  x30, x31, fail
    rem  x30, x29, x0
    bne  x30, x29, fail

    li   x1, 0x80000000
    li   x2, -1
    div  x3, x1, x2
    bne  x3, x1, fail
    rem  x4, x1, x2
    bne  x4, x0, fail

pass:
    li   x1, 0x10001010
    addi x2, x0, 1
    sw   x2, 0(x1)
1:
    jal  x0, 1b

fail:
    li   x1, 0x10001010
    addi x2, x0, 2
    sw   x2, 0(x1)
1:
    jal  x0, 1b
