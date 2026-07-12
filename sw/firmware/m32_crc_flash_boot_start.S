.section .text.start
.globl _start

_start:
    la t0, boot_trap
    csrw mtvec, t0
    li sp, 0x80050000
    call boot_main
1:
    j 1b

boot_trap:
    li t0, 0x80040fd0
    csrr t1, mcause
    sw t1, 0(t0)
    csrr t1, mepc
    sw t1, 4(t0)
    csrr t1, mtval
    sw t1, 8(t0)
    li t1, 0x0000e001
    sw t1, 32(t0)
1:
    j 1b
