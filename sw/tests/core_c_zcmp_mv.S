.section .text
.globl _start

_start:
    la   x5, fail
    csrw mtvec, x5

    li   x10, 0x11112222
    li   x11, 0x33334444
    li   x8,  0xaaaaaaaa
    li   x9,  0xbbbbbbbb
    .2byte 0xac26
    li   x5, 0x11112222
    bne  x8, x5, fail
    li   x5, 0x33334444
    bne  x9, x5, fail

    li   x8,  0x55556666
    li   x9,  0x77778888
    li   x10, 0x12121212
    li   x11, 0x34343434
    .2byte 0xac66
    li   x5, 0x55556666
    bne  x10, x5, fail
    li   x5, 0x77778888
    bne  x11, x5, fail

    li   x10, 0x01020304
    li   x11, 0x05060708
    li   x18, 0x18181818
    li   x23, 0x23232323
    .2byte 0xad3e
    li   x5, 0x01020304
    bne  x18, x5, fail
    li   x5, 0x05060708
    bne  x23, x5, fail

    li   x18, 0x90919293
    li   x23, 0xa0a1a2a3
    li   x10, 0x10101010
    li   x11, 0x11111111
    .2byte 0xad7e
    li   x5, 0x90919293
    bne  x10, x5, fail
    li   x5, 0xa0a1a2a3
    bne  x11, x5, fail

pass:
    li   x1, 0x10001010
    addi x2, x0, 1
    sw   x2, 0(x1)
1:
    jal  x0, 1b

.align 2
fail:
    li   x1, 0x10001010
    addi x2, x0, 2
    sw   x2, 0(x1)
1:
    jal  x0, 1b
