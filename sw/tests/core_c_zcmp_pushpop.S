.section .text
.globl _start

_start:
    la   x5, fail
    csrw mtvec, x5

    li   x2, 0x80040e00
    addi x6, x2, 0

    li   x1, 0x11112222
    .2byte 0xb842
    addi x5, x6, -16
    bne  x2, x5, fail
    addi x1, x0, 0
    .2byte 0xba42
    bne  x2, x6, fail
    li   x5, 0x11112222
    bne  x1, x5, fail

    li   x1,  0x21212121
    li   x8,  0x88888888
    li   x9,  0x99999999
    li   x18, 0x18181818
    .2byte 0xb876
    addi x5, x6, -32
    bne  x2, x5, fail
    addi x1, x0, 0
    addi x8, x0, 0
    addi x9, x0, 0
    addi x18, x0, 0
    .2byte 0xba76
    bne  x2, x6, fail
    li   x5, 0x21212121
    bne  x1, x5, fail
    li   x5, 0x88888888
    bne  x8, x5, fail
    li   x5, 0x99999999
    bne  x9, x5, fail
    li   x5, 0x18181818
    bne  x18, x5, fail

    li   x1, 0x33334444
    .2byte 0xb84e
    addi x5, x6, -64
    bne  x2, x5, fail
    addi x1, x0, 0
    .2byte 0xba4e
    bne  x2, x6, fail
    li   x5, 0x33334444
    bne  x1, x5, fail

    la   x1, popret_target
    li   x8,  0x12345678
    li   x9,  0x23456789
    li   x18, 0x3456789a
    .2byte 0xb876
    addi x1, x0, 0
    addi x8, x0, 0
    addi x9, x0, 0
    addi x18, x0, 0
    .2byte 0xbe76
    jal  x0, fail

popret_target:
    bne  x2, x6, fail
    li   x5, 0x12345678
    bne  x8, x5, fail
    li   x5, 0x23456789
    bne  x9, x5, fail
    li   x5, 0x3456789a
    bne  x18, x5, fail

    la   x1, popretz_target
    li   x10, 0x5555aaaa
    .2byte 0xb842
    addi x1, x0, 0
    li   x10, 0xa5a5a5a5
    .2byte 0xbc42
    jal  x0, fail

popretz_target:
    bne  x2, x6, fail
    bne  x10, x0, fail

    /* full {ra, s0-s11} round-trip: exercises s3-s11, num=13, 64-byte frame */
    li   x2, 0x80040e00
    addi x6, x2, 0
    li   x1,  0x11111111
    li   x8,  0x88888888
    li   x9,  0x99999999
    li   x18, 0x22222222
    li   x19, 0x33333333
    li   x20, 0x44444444
    li   x21, 0x55555555
    li   x22, 0x66666666
    li   x23, 0x77777777
    li   x24, 0x24242424
    li   x25, 0x25252525
    li   x26, 0x26262626
    li   x27, 0x27272727
    .2byte 0xb8f2          /* cm.push {ra,s0-s11}, -64 */
    addi x5, x6, -64
    bne  x2, x5, fail
    addi x1,  x0, 0
    addi x8,  x0, 0
    addi x9,  x0, 0
    addi x18, x0, 0
    addi x19, x0, 0
    addi x20, x0, 0
    addi x21, x0, 0
    addi x22, x0, 0
    addi x23, x0, 0
    addi x24, x0, 0
    addi x25, x0, 0
    addi x26, x0, 0
    addi x27, x0, 0
    .2byte 0xbaf2          /* cm.pop {ra,s0-s11}, 64 */
    bne  x2, x6, fail
    li   x5, 0x11111111
    bne  x1,  x5, fail
    li   x5, 0x88888888
    bne  x8,  x5, fail
    li   x5, 0x99999999
    bne  x9,  x5, fail
    li   x5, 0x22222222
    bne  x18, x5, fail
    li   x5, 0x33333333
    bne  x19, x5, fail
    li   x5, 0x44444444
    bne  x20, x5, fail
    li   x5, 0x55555555
    bne  x21, x5, fail
    li   x5, 0x66666666
    bne  x22, x5, fail
    li   x5, 0x77777777
    bne  x23, x5, fail
    li   x5, 0x24242424
    bne  x24, x5, fail
    li   x5, 0x25252525
    bne  x25, x5, fail
    li   x5, 0x26262626
    bne  x26, x5, fail
    li   x5, 0x27272727
    bne  x27, x5, fail

pass:
    li   x1, 0x80040ff0
    addi x2, x0, 1
    sw   x2, 0(x1)
1:
    jal  x0, 1b

.align 2
fail:
    li   x1, 0x80040ff0
    addi x2, x0, 2
    sw   x2, 0(x1)
1:
    jal  x0, 1b
