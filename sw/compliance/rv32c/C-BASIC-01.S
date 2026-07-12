#include "../env/m32_test.h"

RVTEST_CODE_BEGIN
    .option push
    .option rvc
    c.li   x8, 4
    c.addi x8, 3
    c.li   x9, 7
    bne    x8, x9, fail

    c.add  x9, x8
    addi   x10, x0, 14
    bne    x9, x10, fail

    li     x11, 0x80020000
    c.sw   x9, 0(x11)
    c.lw   x12, 0(x11)
    bne    x12, x10, fail

    c.j    pass
    c.li   x13, -1
fail:
    .option pop
    RVTEST_FAIL
pass:
    RVTEST_PASS
RVTEST_CODE_END
