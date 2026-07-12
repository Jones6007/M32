#ifndef M32_SDK_CSR_H
#define M32_SDK_CSR_H

#include <stdint.h>

#define read_csr(reg) ({ \
    uint32_t __tmp; \
    __asm__ volatile ("csrr %0, " #reg : "=r"(__tmp)); \
    __tmp; \
})

#define write_csr(reg, val) do { \
    uint32_t __tmp = (uint32_t)(val); \
    __asm__ volatile ("csrw " #reg ", %0" :: "rK"(__tmp) : "memory"); \
} while (0)

#define set_csr(reg, bits) ({ \
    uint32_t __tmp = (uint32_t)(bits); \
    uint32_t __old; \
    __asm__ volatile ("csrrs %0, " #reg ", %1" : "=r"(__old) : "rK"(__tmp) : "memory"); \
    __old; \
})

#define clear_csr(reg, bits) ({ \
    uint32_t __tmp = (uint32_t)(bits); \
    uint32_t __old; \
    __asm__ volatile ("csrrc %0, " #reg ", %1" : "=r"(__old) : "rK"(__tmp) : "memory"); \
    __old; \
})

#define MCAUSE_INTERRUPT 0x80000000u
#define MCAUSE_MTIP      0x80000007u
#define MCAUSE_MEIP      0x8000000bu
#define MCAUSE_MSIP      0x80000003u

#define MIE_MSIE     (1u << 3)
#define MIE_MTIE     (1u << 7)
#define MIE_MEIE     (1u << 11)
#define MSTATUS_MIE  (1u << 3)

#endif
