#include "../env/m32_test.h"

RVTEST_CODE_BEGIN
    li   x1, 0x80020000
    addi x2, x0, -1
    sw   x2, 0(x1)
    lw   x3, 0(x1)
    bne  x3, x2, fail

    addi x4, x0, 0x7f
    sb   x4, 1(x1)
    lb   x5, 1(x1)
    bne  x5, x4, fail
    lbu  x6, 1(x1)
    bne  x6, x4, fail

    addi x7, x0, -128
    sb   x7, 2(x1)
    lb   x8, 2(x1)
    bne  x8, x7, fail
    lbu  x9, 2(x1)
    addi x10, x0, 128
    bne  x9, x10, fail

    addi x11, x0, -1
    sh   x11, 4(x1)
    lh   x12, 4(x1)
    bne  x12, x11, fail
    lhu  x13, 4(x1)
    lui  x14, 0x10
    addi x14, x14, -1
    bne  x13, x14, fail

    RVTEST_PASS
fail:
    RVTEST_FAIL
RVTEST_CODE_END
