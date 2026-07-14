#ifndef M32_TEST_H
#define M32_TEST_H

#define M32_MAGIC_ADDR 0x10001010

#define RVTEST_CODE_BEGIN \
    .section .text; \
    .globl _start; \
_start:

#define RVTEST_PASS \
    li   x31, M32_MAGIC_ADDR; \
    addi x30, x0, 1; \
    sw   x30, 0(x31); \
1:  jal  x0, 1b

#define RVTEST_FAIL \
    li   x31, M32_MAGIC_ADDR; \
    addi x30, x0, -1; \
    sw   x30, 0(x31); \
1:  jal  x0, 1b

#define RVTEST_CODE_END

#endif
