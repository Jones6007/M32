#include <stdint.h>
#include "uart16550.h"

static void puts_uart(const char *text)
{
    while (*text != '\0') {
        uart_putc(*text);
        text++;
    }
}

int main(void)
{
    register uint32_t marker_s1 __asm__("s1") = 0x11112222u;
    register uint32_t marker_s2 __asm__("s2") = 0x33334444u;
    register uint32_t marker_s3 __asm__("s3") = 0x55556666u;

    uart_init();
    puts_uart("fault_test start\r\n");

    __asm__ volatile ("" : "+r"(marker_s1), "+r"(marker_s2), "+r"(marker_s3));
    __asm__ volatile (".word 0x00000000");
    __builtin_unreachable();
}
