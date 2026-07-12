.section .text
.globl _start

.macro pad2
    nop
    ori x0, x0, 0
.endm

_start:
    li   x5, 0x80000202
    csrw mtvec, x5
    csrr x6, mtvec
    li   x7, 0x80000200
    bne  x6, x7, warl_fail

    li   x5, 0x80000203
    csrw mtvec, x5
    csrr x6, mtvec
    li   x7, 0x80000201
    bne  x6, x7, warl_fail

    csrw mtvec, x7
    csrr x6, mtvec
    bne  x6, x7, warl_fail

    li   x5, 0x80
    csrw mie, x5
    li   x5, 0x8
    csrw mstatus, x5
    j    wait_timer

    .rept 17
    pad2
    .endr
warl_fail:
    j warl_fail

    .rept 3
    pad2
    .endr
    nop
wait_timer:
    j wait_timer
after_timer:
    li   x5, 0x800
    csrw mie, x5
    li   x5, 0x8
    csrs mstatus, x5
    pad2
wait_external:
    j wait_external
after_external:
    ecall
    .rept 3
    pad2
    .endr
after_exception:
    j after_exception

/* Four-byte vector slots. Every cause used by this test jumps to a distinct marker. */
    .rept 23
    pad2
    .endr
    nop
vector_base:
    j exception_marker
    j wrong_marker
    j wrong_marker
    j wrong_marker
    j wrong_marker
    j wrong_marker
    j wrong_marker
    j timer_marker
    j wrong_marker
    j wrong_marker
    j wrong_marker
    j external_marker

    .rept 26
    pad2
    .endr
timer_marker:
    csrw mie, x0
    la   x5, after_timer
    csrw mepc, x5
    mret

    pad2
    nop
external_marker:
    csrw mie, x0
    la   x5, after_external
    csrw mepc, x5
    mret

    pad2
    nop
exception_marker:
    j exception_marker

    pad2
    nop
wrong_marker:
    j wrong_marker
