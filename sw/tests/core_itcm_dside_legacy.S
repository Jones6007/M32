    .section .text
    .globl _start
_start:
    li   x1, 0x80020000       # DTCM
    li   x2, 0x80011000       # ITCM data window, away from test text
    li   x3, 0x11223344
    li   x4, 0x55667788

    # DTCM overlap-capable op immediately before the legacy ITCM sequence.
    sw   x3, 0(x1)
    lw   x5, 0(x1)

    # ITCM D-side store/load must complete in EX, in program order.
    sw   x4, 0(x2)
    lw   x6, 0(x2)

    # Return immediately to DTCM overlap-capable traffic.
    sw   x6, 4(x1)
    lw   x7, 4(x1)
    bne  x5, x3, fail
    bne  x6, x4, fail
    bne  x7, x4, fail

pass:
    li   x20, 1
    li   x21, 0x10001010
    sw   x20, 0(x21)
1:  j 1b

fail:
    li   x20, -1
    li   x21, 0x10001010
    sw   x20, 0(x21)
2:  j 2b
