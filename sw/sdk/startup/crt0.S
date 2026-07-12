#include "memory_map.h"

.section .text.start, "ax", @progbits
.globl _start
.type _start, @function

_start:
    la sp, __stack_top

    la t0, __bss_start
    la t1, __bss_end
1:
    bgeu t0, t1, 2f
    sw zero, 0(t0)
    addi t0, t0, 4
    j 1b

2:
    la t0, default_trap_handler
    csrw mtvec, t0
    call main

    li t0, M32_PASS_FAIL_MARKER
    li t1, 1
    beqz a0, 3f
    li t1, 0xdead
3:
    sw t1, 0(t0)
4:
    j 4b

.size _start, . - _start

/*
 * Weak fallback trap handler: used only if the BSP core-dump handler
 * (core_dump_entry.S, a strong default_trap_handler) is not linked. Dumps
 * mcause/mepc/mtval to the trap markers and halts. The SDK build always links
 * the core-dump handler, which overrides this and prints a full UART core dump.
 */
.section .text.default_trap, "ax", @progbits
.weak default_trap_handler
.type default_trap_handler, @function

default_trap_handler:
    li t0, M32_TRAP_DUMP_MCAUSE
    csrr t1, mcause
    sw t1, 0(t0)
    csrr t1, mepc
    sw t1, 4(t0)
    csrr t1, mtval
    sw t1, 8(t0)
1:
    j 1b

.size default_trap_handler, . - default_trap_handler
