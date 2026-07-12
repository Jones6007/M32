/*
 * Fatal trap trampoline for M32 SDK bare-metal apps.
 *
 * Installed as mtvec by crt0 (strong override of crt0's weak
 * default_trap_handler). Saves the full general-purpose register file to a
 * static buffer, switches to a private dump stack (so a corrupted/overflowed
 * sp cannot prevent the dump), and calls m32_core_dump(regs, mcause, mepc,
 * mtval), which prints a UART core dump and halts.
 *
 * Register save uses mscratch to free one scratch register (x5/t0) before a
 * base pointer is available. This handler is fatal and never returns, so it
 * does not preserve mscratch or restore any state.
 */

    .section .bss.core_dump, "aw", @nobits
    .balign 4
    .globl m32_core_dump_regs
m32_core_dump_regs:
    .space 32 * 4                    /* x0..x31 */

m32_core_dump_stack:
    .space 512
m32_core_dump_stack_top:

    .section .text.core_dump_entry, "ax", @progbits
    .balign 4
    .globl default_trap_handler
    .type default_trap_handler, @function
default_trap_handler:
    csrw    mscratch, x5             /* stash original x5 (t0) */
    la      x5, m32_core_dump_regs   /* x5 = &regs[0] */
    sw      x0,  0(x5)
    sw      x1,  4(x5)
    sw      x2,  8(x5)
    sw      x3,  12(x5)
    sw      x4,  16(x5)
    csrr    x1, mscratch             /* recover original x5 (x1 already saved) */
    sw      x1,  20(x5)              /* store x5 */
    sw      x6,  24(x5)
    sw      x7,  28(x5)
    sw      x8,  32(x5)
    sw      x9,  36(x5)
    sw      x10, 40(x5)
    sw      x11, 44(x5)
    sw      x12, 48(x5)
    sw      x13, 52(x5)
    sw      x14, 56(x5)
    sw      x15, 60(x5)
    sw      x16, 64(x5)
    sw      x17, 68(x5)
    sw      x18, 72(x5)
    sw      x19, 76(x5)
    sw      x20, 80(x5)
    sw      x21, 84(x5)
    sw      x22, 88(x5)
    sw      x23, 92(x5)
    sw      x24, 96(x5)
    sw      x25, 100(x5)
    sw      x26, 104(x5)
    sw      x27, 108(x5)
    sw      x28, 112(x5)
    sw      x29, 116(x5)
    sw      x30, 120(x5)
    sw      x31, 124(x5)

    /* All GPRs saved; free to clobber anything now. */
    mv      a0, x5                   /* regs pointer */
    csrr    a1, mcause
    csrr    a2, mepc
    csrr    a3, mtval
    la      sp, m32_core_dump_stack_top
    call    m32_core_dump
1:
    wfi
    j       1b

    .size default_trap_handler, . - default_trap_handler
