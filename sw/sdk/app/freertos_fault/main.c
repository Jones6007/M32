#include <stdint.h>
#include "FreeRTOS.h"
#include "task.h"
#include "csr.h"
#include "uart16550.h"

extern void freertos_risc_v_trap_handler(void);

static void puts_uart(const char *text)
{
    while (*text != '\0') {
        uart_putc(*text);
        text++;
    }
}

static void fault_task(void *arg)
{
    (void)arg;

    puts_uart("[F] about to fault\r\n");
    __asm__ volatile (".word 0x00000000");
    __builtin_unreachable();
}

int main(void)
{
    uart_init();

    if (xTaskCreate(fault_task, "fault", 256, 0, 1, 0) != pdPASS) {
        puts_uart("fault task create failed\r\n");
        return 1;
    }

    write_csr(mtvec, (uint32_t)freertos_risc_v_trap_handler);
    vTaskStartScheduler();
    return 1;
}
