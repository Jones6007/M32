#include "../env/m32_test.h"

RVTEST_CODE_BEGIN
    addi  x1, x0, 0x5a
    csrrw x2, mscratch, x1
    bne   x2, x0, fail

    csrr  x3, mscratch
    bne   x3, x1, fail

    addi  x4, x0, 0x0f
    csrrs x5, mscratch, x4
    bne   x5, x1, fail
    csrr  x6, mscratch
    addi  x7, x0, 0x5f
    bne   x6, x7, fail

    addi  x8, x0, 0x50
    csrrc x9, mscratch, x8
    bne   x9, x7, fail
    csrr  x10, mscratch
    addi  x11, x0, 0x0f
    bne   x10, x11, fail

    csrrwi x12, mscratch, 3
    bne    x12, x11, fail
    csrr   x13, mscratch
    addi   x14, x0, 3
    bne    x13, x14, fail

    RVTEST_PASS
fail:
    RVTEST_FAIL
RVTEST_CODE_END
