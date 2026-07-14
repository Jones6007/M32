#define UART_TXDATA 0x10000000
#define SIM_MAGIC   0x10001010

.section .text
.globl _start
_start:
    lui x10, %hi(UART_TXDATA)
    addi x10, x10, %lo(UART_TXDATA)

    addi x11, x0, 'M'
    sw x11, 0(x10)
    addi x11, x0, '3'
    sw x11, 0(x10)
    addi x11, x0, '2'
    sw x11, 0(x10)
    addi x11, x0, ' '
    sw x11, 0(x10)
    addi x11, x0, 'S'
    sw x11, 0(x10)
    addi x11, x0, 'o'
    sw x11, 0(x10)
    addi x11, x0, 'C'
    sw x11, 0(x10)
    addi x11, x0, '\n'
    sw x11, 0(x10)

    lui x10, %hi(SIM_MAGIC)
    addi x10, x10, %lo(SIM_MAGIC)
    addi x11, x0, 1
    sw x11, 0(x10)

1:
    jal x0, 1b
