#define UART_THR    0x10000000
#define UART_RBR    0x10000000
#define UART_LSR    0x10000014
#define UART_LSR_DR 0x01
#define UART_LSR_THRE 0x20
#define GPIO_OUT    0x10001000
#define GPIO_OE     0x10001004

.section .text
.globl _start

_start:
    li   x5, GPIO_OE
    li   x6, 0x0000000f
    sw   x6, 0(x5)

    la   x8, banner
print_banner:
    lbu  x9, 0(x8)
    beq  x9, x0, echo_loop
    addi x10, x9, 0
    jal  x1, putc
    addi x8, x8, 1
    jal  x0, print_banner

echo_loop:
    li   x5, UART_LSR
wait_rx:
    lw   x6, 0(x5)
    andi x6, x6, UART_LSR_DR
    beq  x6, x0, wait_rx

    li   x5, UART_RBR
    lw   x6, 0(x5)

    addi x10, x6, 0
    jal  x1, putc

    li   x5, GPIO_OUT
    sw   x6, 0(x5)
    jal  x0, echo_loop

putc:
    li   x5, UART_LSR
1:
    lw   x6, 0(x5)
    andi x6, x6, UART_LSR_THRE
    beq  x6, x0, 1b
    li   x5, UART_THR
    sw   x10, 0(x5)
    jalr x0, 0(x1)

banner:
    .asciz "PYNQ UART ECHO\n"
