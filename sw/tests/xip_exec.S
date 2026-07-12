.section .text, "ax", @progbits
.globl _start
.type _start, @function

_start:
    li t0, 3
1:
    addi t0, t0, -1
    bnez t0, 1b

    li t1, 0x80040ff0
    li t2, 1
    sw t2, 0(t1)
2:
    j 2b

.size _start, . - _start
