#include "../env/m32_test.h"

RVTEST_CODE_BEGIN
    jal  x1, target1
    jal  x0, fail
target1:
    li   x2, 0x80000004
    bne  x1, x2, fail

    auipc x3, 0
    addi  x3, x3, 17
    jalr  x4, 0(x3)
    jal   x0, fail
target2:
    li   x5, 0x80000020
    bne  x4, x5, fail

    jal  x0, pass

pass:
    RVTEST_PASS
fail:
    RVTEST_FAIL
RVTEST_CODE_END
