#include <stddef.h>
#include <stdint.h>
#include "FreeRTOS.h"
#include "task.h"
#include "plic.h"
#include "plic_isr.h"

#define BSP_PLIC_MAX_SOURCE 8u

static bsp_irq_handler_t irq_handlers[BSP_PLIC_MAX_SOURCE + 1u];
static volatile uint32_t s_yield_pending;

int bsp_plic_register_handler(unsigned source, bsp_irq_handler_t fn)
{
    if ((source == 0u) || (source > BSP_PLIC_MAX_SOURCE)) {
        return -1;
    }

    irq_handlers[source] = fn;
    return 0;
}

void bsp_plic_request_yield(void)
{
    s_yield_pending = 1u;
}

void freertos_risc_v_application_interrupt_handler(void)
{
    uint32_t id;

    do {
        id = plic_claim();
        if (id != 0u) {
            if ((id <= BSP_PLIC_MAX_SOURCE) && (irq_handlers[id] != NULL)) {
                irq_handlers[id]();
            }
            plic_complete(id);
        }
    } while (id != 0u);

    if (s_yield_pending != 0u) {
        s_yield_pending = 0u;
        vTaskSwitchContext();
    }
}
