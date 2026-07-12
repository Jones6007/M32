#include <stdint.h>
#include "FreeRTOS.h"
#include "queue.h"
#include "task.h"
#include "csr.h"
#include "plic.h"
#include "plic_isr.h"
#include "uart16550.h"

#define UART_PLIC_SOURCE 1u
#define UART_IER_ERBFI  (1u << 0)

extern void freertos_risc_v_trap_handler(void);

static QueueHandle_t rxq;

static void uart_init_preserve_rx(void)
{
    uart_write(UART_LCR, 0x80u);
    uart_write(UART_THR, 27u);
    uart_write(UART_IER, 0u);
    uart_write(UART_LCR, 0x03u);
    uart_write(UART_FCR, 0x01u);
    uart_write(UART_IER, 0u);
}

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

static void heartbeat_task(void *arg)
{
    uint32_t count = 0;

    (void)arg;

    puts_uart("[heap] free ");
    put_dec((uint32_t)xPortGetFreeHeapSize());
    puts_uart(" min ");
    put_dec((uint32_t)xPortGetMinimumEverFreeHeapSize());
    puts_uart("\r\n");

    for (;;) {
        puts_uart("[A] tick ");
        put_dec(count);
        puts_uart("\r\n");
        count++;
        vTaskDelay(pdMS_TO_TICKS(5));
    }
}

static void echo_task(void *arg)
{
    (void)arg;

    for (;;) {
        char c;

        if (xQueueReceive(rxq, &c, portMAX_DELAY) == pdTRUE) {
            puts_uart("[B] rx=");
            uart_putc(c);
            puts_uart("\r\n");
        }
    }
}

static void uart_rx_isr(void)
{
    BaseType_t woken = pdFALSE;

    while ((uart_read(UART_LSR) & UART_LSR_DR) != 0u) {
        char c = (char)(uint8_t)uart_read(UART_RBR);
        (void)xQueueSendFromISR(rxq, &c, &woken);
    }

    if (woken == pdTRUE) {
        bsp_plic_request_yield();
    }
}

int main(void)
{
    uart_init_preserve_rx();

    rxq = xQueueCreate(16, sizeof(char));
    if (rxq == NULL) {
        puts_uart("rx queue create failed\r\n");
        return 1;
    }

    bsp_plic_register_handler(UART_PLIC_SOURCE, uart_rx_isr);
    plic_set_threshold(0);
    plic_set_priority(UART_PLIC_SOURCE, 1);
    plic_enable(UART_PLIC_SOURCE);
    uart_write(UART_IER, uart_read(UART_IER) | UART_IER_ERBFI);
    set_csr(mie, MIE_MEIE);

    if (xTaskCreate(heartbeat_task, "heartbeat", 256, 0, 1, 0) != pdPASS) {
        puts_uart("heartbeat task create failed\r\n");
        return 1;
    }
    if (xTaskCreate(echo_task, "echo", 256, 0, 2, 0) != pdPASS) {
        puts_uart("echo task create failed\r\n");
        return 1;
    }

    write_csr(mtvec, (uint32_t)freertos_risc_v_trap_handler);
    vTaskStartScheduler();
    return 1;
}
