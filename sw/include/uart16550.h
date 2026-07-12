#ifndef M32_UART16550_H
#define M32_UART16550_H

#include <stdint.h>

#define UART_BASE 0x10000000u

#define UART_THR 0x00u
#define UART_RBR 0x00u
#define UART_IER 0x04u
#define UART_IIR 0x08u
#define UART_FCR 0x08u
#define UART_LCR 0x0cu
#define UART_MCR 0x10u
#define UART_LSR 0x14u
#define UART_MSR 0x18u
#define UART_SCR 0x1cu

#define UART_LSR_DR   (1u << 0)
#define UART_LSR_THRE (1u << 5)
#define UART_LSR_TEMT (1u << 6)

static inline volatile uint32_t *uart_reg(uint32_t offset)
{
    return (volatile uint32_t *)(UART_BASE + offset);
}

static inline uint32_t uart_read(uint32_t offset)
{
    return *uart_reg(offset);
}

static inline void uart_write(uint32_t offset, uint32_t value)
{
    *uart_reg(offset) = value;
}

static inline void uart_init(void)
{
    uart_write(UART_LCR, 0x80u);
    uart_write(UART_THR, 27u);
    uart_write(UART_IER, 0u);
    uart_write(UART_LCR, 0x03u);
    uart_write(UART_FCR, 0x07u);
    uart_write(UART_IER, 0u);
}

static inline void uart_putc(char c)
{
    if (c == '\n') {
        uart_putc('\r');
    }
    while ((uart_read(UART_LSR) & UART_LSR_THRE) == 0u) {
    }
    uart_write(UART_THR, (uint32_t)(uint8_t)c);
}

static inline int uart_rx_ready(void)
{
    return (int)(uart_read(UART_LSR) & UART_LSR_DR);
}

static inline char uart_getc(void)
{
    while ((uart_read(UART_LSR) & UART_LSR_DR) == 0u) {
    }
    return (char)(uint8_t)uart_read(UART_RBR);
}

#endif
