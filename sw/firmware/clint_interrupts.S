#define CLINT_MSIP       0x02000000
#define CLINT_MTIMECMP_L 0x02004000
#define CLINT_MTIMECMP_H 0x02004004
#define CLINT_MTIME_L    0x0200bff8
#define CLINT_MTIME_H    0x0200bffc
#define SIM_MAGIC        0x10001010

.section .text
.globl _start

_start:
    la   x5, trap_handler
    csrw mtvec, x5

    li   x6, 0x00000088
    csrw mie, x6
    li   x7, 0x00000008
    csrs mstatus, x7

    li   x5, CLINT_MSIP
    addi x6, x0, 1
    sw   x6, 0(x5)

wait_sw_irq:
    beq  x20, x0, wait_sw_irq
    li   x6, 0x80000003
    bne  x22, x6, fail

    li   x5, CLINT_MTIME_L
    sw   x0, 0(x5)
    li   x5, CLINT_MTIME_H
    sw   x0, 0(x5)
    li   x5, CLINT_MTIMECMP_H
    sw   x0, 0(x5)
    li   x5, CLINT_MTIMECMP_L
    li   x6, 80
    sw   x6, 0(x5)

wait_timer_irq:
    beq  x21, x0, wait_timer_irq
    li   x6, 0x80000007
    bne  x23, x6, fail

pass:
    li   x5, SIM_MAGIC
    addi x6, x0, 1
    sw   x6, 0(x5)
1:
    jal  x0, 1b

fail:
    li   x5, SIM_MAGIC
    addi x6, x0, 2
    sw   x6, 0(x5)
1:
    jal  x0, 1b

trap_handler:
    csrr x6, mcause
    li   x7, 0x80000003
    beq  x6, x7, handle_software_irq
    li   x7, 0x80000007
    beq  x6, x7, handle_timer_irq
    jal  x0, fail

handle_software_irq:
    csrr x22, mcause
    csrr x24, mepc
    li   x5, CLINT_MSIP
    sw   x0, 0(x5)
    addi x20, x0, 1
    mret

handle_timer_irq:
    csrr x23, mcause
    csrr x25, mepc
    li   x6, -1
    li   x5, CLINT_MTIMECMP_L
    sw   x6, 0(x5)
    li   x5, CLINT_MTIMECMP_H
    sw   x6, 0(x5)
    addi x21, x0, 1
    mret
