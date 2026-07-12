#include <stdint.h>
#include "FreeRTOS.h"
#include "task.h"
#include "core_dump.h"
#include "csr.h"
#include "uart16550.h"

static void hook_puts(const char *s)
{
    while (*s != '\0') {
        uart_putc(*s);
        s++;
    }
}

static void hook_halt(void) __attribute__((noreturn));
static void hook_halt(void)
{
    for (;;) {
        __asm__ volatile ("wfi");
    }
}

void m32_freertos_assert(const char *file, int line)
{
    (void)file;
    (void)line;
    taskDISABLE_INTERRUPTS();
    uart_init();
    hook_puts("\n*** M32 FreeRTOS ASSERT ***\n");
    hook_halt();
}

void freertos_risc_v_application_exception_handler(void)
{
    uint32_t mcause = read_csr(mcause);
    uint32_t mepc = read_csr(mepc);
    uint32_t mtval = read_csr(mtval);

    m32_fatal_csrs(mcause, mepc, mtval);
}

void vApplicationMallocFailedHook(void)
{
    taskDISABLE_INTERRUPTS();
    uart_init();
    hook_puts("\n*** M32 FreeRTOS MALLOC FAILED ***\n");
    hook_halt();
}

void vApplicationStackOverflowHook(TaskHandle_t task, char *name)
{
    (void)task;
    (void)name;
    taskDISABLE_INTERRUPTS();
    uart_init();
    hook_puts("\n*** M32 FreeRTOS STACK OVERFLOW ***\n");
    hook_halt();
}
