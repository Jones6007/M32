.section .vector, "ax"
.globl _start
_start:
    la sp, __stack_top
    call main

    li t0, 0x80040ff0
    li t1, 1
    beqz a0, 1f
    li t1, 0xdead
1:
    sw t1, 0(t0)

2:
    j 2b
