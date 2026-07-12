#define CLINT_MTIMECMP_L 0x02004000
#define CLINT_MTIMECMP_H 0x02004004
#define CLINT_MTIME_L    0x0200bff8
#define CLINT_MTIME_H    0x0200bffc
#define TIMER_INTERVAL   4096

.section .vector, "ax"
.globl _start
.globl timer_trap_handler

_start:
    la sp, __stack_top

    la t0, timer_trap_handler
    csrw mtvec, t0

    call timer_reload

    li t0, 0x80
    csrs mie, t0
    li t0, 0x8
    csrs mstatus, t0

    call main

    li t0, 0x80040ff0
    li t1, 1
    beqz a0, 1f
    li t1, 0xdead
1:
    sw t1, 0(t0)

2:
    j 2b

.align 2
timer_trap_handler:
    addi sp, sp, -32
    sw ra, 0(sp)
    sw t0, 4(sp)
    sw t1, 8(sp)
    sw t2, 12(sp)
    sw t3, 16(sp)
    sw t4, 20(sp)
    sw t5, 24(sp)
    sw t6, 28(sp)

    csrr t0, mcause
    li t1, 0x80000007
    bne t0, t1, timer_trap_done

    la t0, tick_count
    lw t1, 0(t0)
    addi t1, t1, 1
    sw t1, 0(t0)

    call timer_reload

timer_trap_done:
    lw ra, 0(sp)
    lw t0, 4(sp)
    lw t1, 8(sp)
    lw t2, 12(sp)
    lw t3, 16(sp)
    lw t4, 20(sp)
    lw t5, 24(sp)
    lw t6, 28(sp)
    addi sp, sp, 32
    mret

timer_reload:
    li t0, CLINT_MTIME_L
    lw t1, 0(t0)
    li t0, CLINT_MTIME_H
    lw t2, 0(t0)

    li t3, TIMER_INTERVAL
    add t3, t1, t3
    sltu t4, t3, t1
    add t4, t2, t4

    li t5, -1
    li t0, CLINT_MTIMECMP_H
    sw t5, 0(t0)
    li t0, CLINT_MTIMECMP_L
    sw t3, 0(t0)
    li t0, CLINT_MTIMECMP_H
    sw t4, 0(t0)
    ret

.section .dtcm_data, "aw"
.globl tick_count
.align 2
tick_count:
    .word 0
