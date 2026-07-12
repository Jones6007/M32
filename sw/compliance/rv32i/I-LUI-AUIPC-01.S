#include "../env/m32_test.h"

RVTEST_CODE_BEGIN
    lui  x1, 0x12345
    lui  x2, 0x12346
    addi x3, x0, 1
    slli x3, x3, 12
    sub  x2, x2, x3
    bne  x1, x2, fail

    auipc x4, 0
    li    x5, 0x80000018
    bne   x4, x5, fail

    RVTEST_PASS
fail:
    RVTEST_FAIL
RVTEST_CODE_END
