.section .text
.globl _start

_start:
    la   x5, fail
    csrw mtvec, x5

    li   x20, 0x80020300
    la   x5, jt_target
    sw   x5, 0(x20)
    la   x5, jalt_target
    sw   x5, 128(x20)

    addi x5, x20, 0
    .word 0x01729073       /* csrw jvt, x5 */
    .word 0x01702373       /* csrr x6, jvt */
    bne  x6, x20, fail

    li   x1, 0x13572468
    addi x7, x0, 0
    .2byte 0xa002          /* cm.jt 0 */
    jal  x0, fail

jt_target:
    addi x7, x0, 1
    li   x5, 0x13572468
    bne  x1, x5, fail
    addi x6, x0, 1
    bne  x7, x6, fail

jalt_site:
    la   x6, jalt_return
    .2byte 0xa082          /* cm.jalt 32 */
jalt_return:
    jal  x0, fail

jalt_target:
    bne  x1, x6, fail
    jal  x0, pass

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
