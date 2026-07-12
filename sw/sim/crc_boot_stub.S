.section .text.start, "ax", @progbits
.globl _start
_start:
    li t0, 0x80040ff0
    li t1, 1
    sw t1, 0(t0)
1:
    j 1b
