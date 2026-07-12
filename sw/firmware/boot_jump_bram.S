.section .text, "ax", @progbits
.globl _start
.type _start, @function

_start:
    li t0, 0x80042000
    jr t0

.size _start, . - _start
