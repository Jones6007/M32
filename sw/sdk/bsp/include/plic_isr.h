#ifndef M32_SDK_PLIC_ISR_H
#define M32_SDK_PLIC_ISR_H

typedef void (*bsp_irq_handler_t)(void);

int bsp_plic_register_handler(unsigned source, bsp_irq_handler_t fn);
void bsp_plic_request_yield(void);

#endif
