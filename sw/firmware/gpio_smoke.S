#define GPIO_OUT   0x10001000
#define GPIO_OE    0x10001004
#define GPIO_IN    0x10001008
#define SIM_MAGIC  0x80040ff0

.section .text
.globl _start
_start:
    li   x5, GPIO_OUT
    li   x6, 0x000000a5
    sw   x6, 0(x5)
    lw   x7, 0(x5)
    bne  x7, x6, fail

    li   x5, GPIO_OE
    li   x6, 0x000000ff
    sw   x6, 0(x5)
    lw   x7, 0(x5)
    bne  x7, x6, fail

    li   x5, GPIO_IN
    lw   x7, 0(x5)
    li   x6, 0x0000003c
    bne  x7, x6, fail

pass:
    li   x5, SIM_MAGIC
    addi x6, x0, 1
    sw   x6, 0(x5)
1:
    jal  x0, 1b

fail:
    li   x5, SIM_MAGIC
    addi x6, x0, 2
    sw   x6, 0(x5)
1:
    jal  x0, 1b
