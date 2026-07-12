#define GPIO_OUT 0x10001000
#define GPIO_OE  0x10001004

.section .text
.globl _start

_start:
    li   x5, GPIO_OE
    li   x6, 0x0000000f
    sw   x6, 0(x5)

    li   x5, GPIO_OUT
    li   x6, 0x00000001

loop:
    sw   x6, 0(x5)
    jal  x1, delay

    slli x6, x6, 1
    li   x7, 0x00000010
    bne  x6, x7, loop
    li   x6, 0x00000001
    jal  x0, loop

delay:
    li   x7, 2500000
1:
    addi x7, x7, -1
    bne  x7, x0, 1b
    jalr x0, 0(x1)
