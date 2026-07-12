#ifndef M32_SDK_CLINT_H
#define M32_SDK_CLINT_H

#include <stdint.h>
#include "memory_map.h"

static inline volatile uint32_t *clint_reg(uint32_t offset)
{
    return (volatile uint32_t *)(M32_CLINT_BASE + offset);
}

static inline uint64_t clint_get_mtime(void)
{
    uint32_t hi0;
    uint32_t lo;
    uint32_t hi1;

    do {
        hi0 = *clint_reg(M32_CLINT_MTIME_HI);
        lo = *clint_reg(M32_CLINT_MTIME_LO);
        hi1 = *clint_reg(M32_CLINT_MTIME_HI);
    } while (hi0 != hi1);

    return ((uint64_t)hi1 << 32) | lo;
}

static inline void clint_set_mtimecmp(uint64_t value)
{
    *clint_reg(M32_CLINT_MTIMECMP_HI) = 0xffffffffu;
    *clint_reg(M32_CLINT_MTIMECMP_LO) = (uint32_t)value;
    *clint_reg(M32_CLINT_MTIMECMP_HI) = (uint32_t)(value >> 32);
}

static inline void clint_set_msip(int value)
{
    *clint_reg(M32_CLINT_MSIP) = (value != 0) ? 1u : 0u;
}

#endif
