    .section .text
    .globl _start
_start:
    li   s0, 0x80020000       # DTCM: local
    li   s1, 0x80040000       # BRAM: non-local AXI
    li   s2, 0x10000000       # UART: non-local AXI

    li   t0, 0x11223344
    li   t1, 0x55667788

    # Local overlap activity and local -> non-local transitions.
    sw   t0, 0(s0)
    sw   t1, 4(s0)
    lw   t2, 0(s0)
    sw   t2, 0(s1)
    lw   t3, 4(s0)
    sw   t3, 4(s1)

    # Non-local -> local transitions, with data checks.
    lw   t4, 0(s1)
    sw   t4, 8(s0)
    lw   t5, 4(s1)
    sw   t5, 12(s0)
    lw   a0, 8(s0)
    bne  a0, t0, fail
    lw   a1, 12(s0)
    bne  a1, t1, fail

    # Reproduce the rejected sequence: two AXI UART stores separated by a
    # taken backward branch after local-overlap traffic.
    li   t0, 2
uart_loop:
    li   t1, 'M'
    sw   t1, 0(s2)
    addi t0, t0, -1
    bnez t0, uart_loop

    # Finish with another non-local -> local pair.
    lw   t2, 0(s1)
    sw   t2, 16(s0)
    lw   t3, 16(s0)
    li   t0, 0x11223344
    bne  t3, t0, fail

pass:
    li   t0, 1
    li   t1, 0x10001010
    sw   t0, 0(t1)
1:  j 1b

fail:
    li   t0, -1
    li   t1, 0x10001010
    sw   t0, 0(t1)
2:  j 2b
