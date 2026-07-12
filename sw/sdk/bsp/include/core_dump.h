#ifndef M32_CORE_DUMP_H
#define M32_CORE_DUMP_H

#include <stdint.h>

/*
 * Fatal exception core dump.
 *
 * m32_core_dump() prints the trapping context (mcause with a decoded reason,
 * mepc, mtval, all 32 general-purpose registers by ABI name, and a short stack
 * dump) over the UART, mirrors mcause/mepc/mtval to the trap-dump markers, and
 * halts. It never returns.
 *
 * `regs` points to 32 words indexed by x-register number: regs[0] = x0,
 * regs[1] = x1 (ra), regs[2] = x2 (sp), ... regs[31] = x31.
 *
 * The default trap handler installed by crt0 (default_trap_handler, defined in
 * core_dump_entry.S) saves the register file and calls this. A FreeRTOS build
 * can call it from its own exception path with a compatible register frame.
 */
void m32_core_dump(const uint32_t *regs, uint32_t mcause, uint32_t mepc,
                   uint32_t mtval) __attribute__((noreturn));

void m32_fatal_csrs(uint32_t mcause, uint32_t mepc,
                    uint32_t mtval) __attribute__((noreturn));

#endif
