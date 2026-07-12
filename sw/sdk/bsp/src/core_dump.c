#include <stdint.h>
#include "core_dump.h"
#include "memory_map.h"
#include "uart16550.h"

static void cd_puts(const char *s)
{
    while (*s != '\0') {
        uart_putc(*s);
        s++;
    }
}

static void cd_hex32(uint32_t value)
{
    static const char digits[] = "0123456789abcdef";
    int shift;

    cd_puts("0x");
    for (shift = 28; shift >= 0; shift -= 4) {
        uart_putc(digits[(value >> shift) & 0xfu]);
    }
}

static const char *const kAbiNames[32] = {
    "zero", "ra", "sp", "gp", "tp", "t0", "t1", "t2",
    "s0",   "s1", "a0", "a1", "a2", "a3", "a4", "a5",
    "a6",   "a7", "s2", "s3", "s4", "s5", "s6", "s7",
    "s8",   "s9", "s10", "s11", "t3", "t4", "t5", "t6"
};

/* Decode the synchronous exception codes we can reasonably hit on M32. */
static const char *cause_text(uint32_t mcause)
{
    if ((mcause & 0x80000000u) != 0u) {
        return "interrupt";
    }
    switch (mcause) {
    case 0u:  return "instruction address misaligned";
    case 1u:  return "instruction access fault";
    case 2u:  return "illegal instruction";
    case 3u:  return "breakpoint";
    case 4u:  return "load address misaligned";
    case 5u:  return "load access fault";
    case 6u:  return "store/AMO address misaligned";
    case 7u:  return "store/AMO access fault";
    case 8u:  return "environment call from U-mode";
    case 11u: return "environment call from M-mode";
    default:  return "unknown";
    }
}

static int addr_in_ram(uint32_t addr)
{
    const uint32_t sdk_bram_end = M32_BRAM_PAYLOAD_BASE + 0x0000e000u;

    if ((addr >= M32_DTCM_BASE) && (addr < (M32_DTCM_BASE + M32_DTCM_SIZE))) {
        return 1;
    }
    if ((addr >= M32_BRAM_PAYLOAD_BASE) && (addr < sdk_bram_end)) {
        return 1;
    }
    return 0;
}

void m32_core_dump(const uint32_t *regs, uint32_t mcause, uint32_t mepc,
                   uint32_t mtval)
{
    uint32_t sp = regs[2];
    int i;

    /* Mirror the CSRs to the trap-dump markers for marker-based tooling. */
    *(volatile uint32_t *)M32_TRAP_DUMP_MCAUSE = mcause;
    *(volatile uint32_t *)M32_TRAP_DUMP_MEPC = mepc;
    *(volatile uint32_t *)M32_TRAP_DUMP_MTVAL = mtval;

    /* UART may already be up; re-init is idempotent and makes the dump robust
     * even if the fault happened before the app configured the UART. */
    uart_init();

    cd_puts("\n*** M32 EXCEPTION ***\n");
    cd_puts("mcause="); cd_hex32(mcause);
    cd_puts(" ("); cd_puts(cause_text(mcause)); cd_puts(")\n");
    cd_puts("mepc  ="); cd_hex32(mepc);
    cd_puts("  mtval ="); cd_hex32(mtval); uart_putc('\n');

    for (i = 0; i < 32; i++) {
        cd_puts(kAbiNames[i]);
        /* pad ABI name to 4 chars for alignment */
        {
            int n = 0;
            const char *p = kAbiNames[i];
            while (p[n] != '\0') { n++; }
            while (n < 4) { uart_putc(' '); n++; }
        }
        uart_putc('=');
        cd_hex32(regs[i]);
        if ((i & 3) == 3) {
            uart_putc('\n');
        } else {
            uart_putc(' ');
        }
    }

    cd_puts("stack @"); cd_hex32(sp); uart_putc('\n');
    if (((sp & 3u) == 0u) && addr_in_ram(sp)) {
        const volatile uint32_t *s = (const volatile uint32_t *)sp;
        int line;
        for (line = 0; line < 8; line++) {
            uint32_t addr = sp + (uint32_t)(line * 16);
            int col;
            if (!addr_in_ram(addr) || !addr_in_ram(addr + 12u)) {
                break;
            }
            cd_hex32(addr); uart_putc(':');
            for (col = 0; col < 4; col++) {
                uart_putc(' ');
                cd_hex32(s[(line * 4) + col]);
            }
            uart_putc('\n');
        }
    } else {
        cd_puts("  (sp not in RAM; stack dump skipped)\n");
    }

    cd_puts("*** HALT ***\n");
    for (;;) {
        __asm__ volatile ("wfi");
    }
}

void m32_fatal_csrs(uint32_t mcause, uint32_t mepc, uint32_t mtval)
{
    *(volatile uint32_t *)M32_TRAP_DUMP_MCAUSE = mcause;
    *(volatile uint32_t *)M32_TRAP_DUMP_MEPC = mepc;
    *(volatile uint32_t *)M32_TRAP_DUMP_MTVAL = mtval;

    uart_init();

    cd_puts("\n*** M32 FreeRTOS EXCEPTION ***\n");
    cd_puts("mcause="); cd_hex32(mcause);
    cd_puts(" ("); cd_puts(cause_text(mcause)); cd_puts(")\n");
    cd_puts("mepc  ="); cd_hex32(mepc);
    cd_puts("  mtval ="); cd_hex32(mtval); uart_putc('\n');
    cd_puts("*** HALT ***\n");

    for (;;) {
        __asm__ volatile ("wfi");
    }
}
