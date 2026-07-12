#include "../env/m32_test.h"

RVTEST_CODE_BEGIN
    addi x1, x0, 7
    addi x2, x0, -3
    mul  x3, x1, x2
    addi x4, x0, -21
    bne  x3, x4, fail

    mulh x5, x2, x1
    addi x6, x0, -1
    bne  x5, x6, fail

    mulhu x7, x1, x1
    bne   x7, x0, fail

    addi x8, x0, -22
    div  x9, x8, x2
    addi x10, x0, 7
    bne  x9, x10, fail

    rem  x11, x8, x2
    addi x12, x0, -1
    bne  x11, x12, fail

    divu x13, x1, x0
    addi x14, x0, -1
    bne  x13, x14, fail

    remu x15, x1, x0
    bne  x15, x1, fail

    RVTEST_PASS
fail:
    RVTEST_FAIL
RVTEST_CODE_END
