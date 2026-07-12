#include "../env/m32_test.h"

RVTEST_CODE_BEGIN
    addi    x1, x0, 1
    fence.i
    addi    x2, x1, 2
    addi    x3, x0, 3
    bne     x2, x3, fail

    RVTEST_PASS
fail:
    RVTEST_FAIL
RVTEST_CODE_END
