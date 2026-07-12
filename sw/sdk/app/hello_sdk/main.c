#include <stdint.h>
#include "memory_map.h"
#include "uart16550.h"

volatile uint32_t hello_isr_data __attribute__((section(".dtcm_data"))) = 0x12345678u;
volatile uint32_t hello_bram_data = 0xa5a55a5au;

void hello_vector_stub(void) __attribute__((section(".vector")));
void hello_vector_stub(void)
{
    hello_isr_data++;
}

static void puts_uart(const char *text)
{
    while (*text != '\0') {
        uart_putc(*text);
        text++;
    }
}

int main(void)
{
    void (*volatile keep_vector)(void) = hello_vector_stub;

    uart_init();
    if (keep_vector == 0) {
        return 1;
    }
    *(volatile uint32_t *)M32_GPIO_BASE = hello_isr_data ^ hello_bram_data;
    puts_uart("SDK smoke ok\r\n");
    return 0;
}
