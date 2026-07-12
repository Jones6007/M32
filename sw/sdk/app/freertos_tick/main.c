#include <stdint.h>
#include "FreeRTOS.h"
#include "task.h"
#include "csr.h"
#include "uart16550.h"

extern void freertos_risc_v_trap_handler(void);

static void puts_uart(const char *s)
{
    while (*s != '\0') {
        uart_putc(*s);
        s++;
    }
}

static void put_dec(uint32_t value)
{
    char buf[10];
    int i = 0;

    if (value == 0u) {
        uart_putc('0');
        return;
    }

    while (value != 0u) {
        buf[i] = (char)('0' + (value % 10u));
        value /= 10u;
        i++;
    }

    while (i > 0) {
        i--;
        uart_putc(buf[i]);
    }
}

static void tick_task(void *arg)
{
    (void)arg;

    for (;;) {
        puts_uart("[tick] ");
        put_dec((uint32_t)xTaskGetTickCount());
        puts_uart("\r\n");
        vTaskDelay(pdMS_TO_TICKS(1));
    }
}

int main(void)
{
    uart_init();

    if (xTaskCreate(tick_task, "tick", 256, 0, 1, 0) != pdPASS) {
        puts_uart("tick task create failed\r\n");
        return 1;
    }

    write_csr(mtvec, (uint32_t)freertos_risc_v_trap_handler);
    vTaskStartScheduler();
    return 1;
}
