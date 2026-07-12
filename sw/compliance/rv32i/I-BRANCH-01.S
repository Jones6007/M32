#include "../env/m32_test.h"

RVTEST_CODE_BEGIN
    addi x1, x0, -1
    addi x2, x0, 1

    blt  x1, x2, 1f
    jal  x0, fail
1:
    bge  x2, x1, 2f
    jal  x0, fail
2:
    bltu x2, x1, 3f
    jal  x0, fail
3:
    bgeu x1, x2, 4f
    jal  x0, fail
4:
    addi x3, x0, 5
    addi x4, x0, 0
loop:
    addi x4, x4, 1
    addi x3, x3, -1
    bne  x3, x0, loop
    addi x5, x0, 5
    beq  x4, x5, pass
    jal  x0, fail

pass:
    RVTEST_PASS
fail:
    RVTEST_FAIL
RVTEST_CODE_END
