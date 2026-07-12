#include "../env/m32_test.h"

RVTEST_CODE_BEGIN
    addi x1, x0, 17
    addi x2, x0, -5
    add  x3, x1, x2
    addi x4, x0, 12
    bne  x3, x4, fail

    sub  x5, x1, x2
    addi x6, x0, 22
    bne  x5, x6, fail

    xor  x7, x1, x2
    addi x8, x0, -22
    bne  x7, x8, fail

    or   x9, x1, x0
    bne  x9, x1, fail

    and  x10, x1, x0
    bne  x10, x0, fail

    slt  x11, x2, x1
    addi x12, x0, 1
    bne  x11, x12, fail

    sltu x13, x2, x1
    bne  x13, x0, fail

    slli x14, x12, 7
    addi x15, x0, 128
    bne  x14, x15, fail

    srli x16, x14, 4
    addi x17, x0, 8
    bne  x16, x17, fail

    srai x18, x2, 1
    addi x19, x0, -3
    bne  x18, x19, fail

    RVTEST_PASS
fail:
    RVTEST_FAIL
RVTEST_CODE_END
