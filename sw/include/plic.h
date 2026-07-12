#ifndef M32_PLIC_H
#define M32_PLIC_H

#include <stdint.h>

#define PLIC_BASE 0x0c000000u
#define PLIC_PRIORITY(src) (PLIC_BASE + (4u * (uint32_t)(src)))
#define PLIC_ENABLE (PLIC_BASE + 0x2000u)
#define PLIC_THRESHOLD (PLIC_BASE + 0x200000u)
#define PLIC_CLAIM (PLIC_BASE + 0x200004u)

static inline volatile uint32_t *plic_reg(uint32_t addr)
{
    return (volatile uint32_t *)addr;
}

static inline void plic_set_priority(uint32_t src, uint32_t pri)
{
    *plic_reg(PLIC_PRIORITY(src)) = pri;
}

static inline void plic_enable(uint32_t src)
{
    *plic_reg(PLIC_ENABLE) |= (1u << src);
}

static inline void plic_set_threshold(uint32_t threshold)
{
    *plic_reg(PLIC_THRESHOLD) = threshold;
}

static inline uint32_t plic_claim(void)
{
    return *plic_reg(PLIC_CLAIM);
}

static inline void plic_complete(uint32_t id)
{
    *plic_reg(PLIC_CLAIM) = id;
}

#endif
