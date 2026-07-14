#ifndef M32_RVMODEL_MACROS_H
#define M32_RVMODEL_MACROS_H

#define RVMODEL_DATA_SECTION

/*
 * M32 Milestone 1 has no privileged CSR boot sequence. The ACT4 config must
 * keep privileged tests excluded until machine-mode CSR/trap state exists.
 */
#define RVMODEL_BOOT
#define RVMODEL_BOOT_TO_MMODE

#define RVMODEL_HALT_PASS \
  li x31, 0x10001010;     \
  li x30, 1;              \
  sw x30, 0(x31);         \
1:                        \
  j 1b;

#define RVMODEL_HALT_FAIL \
  li x31, 0x10001010;     \
  li x30, -1;             \
  sw x30, 0(x31);         \
1:                        \
  j 1b;

#define RVMODEL_IO_INIT(_R1, _R2, _R3)
#define RVMODEL_IO_WRITE_STR(_R1, _R2, _R3, _STR_PTR)

#define RVMODEL_SET_MEXT_INT(_R1, _R2)
#define RVMODEL_CLR_MEXT_INT(_R1, _R2)
#define RVMODEL_SET_MSW_INT(_R1, _R2)
#define RVMODEL_CLR_MSW_INT(_R1, _R2)
#define RVMODEL_SET_SEXT_INT(_R1, _R2)
#define RVMODEL_CLR_SEXT_INT(_R1, _R2)
#define RVMODEL_SET_SSW_INT(_R1, _R2)
#define RVMODEL_CLR_SSW_INT(_R1, _R2)
#define RVMODEL_INTERRUPT_LATENCY 0
#define RVMODEL_TIMER_INT_SOON_DELAY 1
#define RVMODEL_MAX_CYCLES_PER_TIMER_TICK 1

#endif
