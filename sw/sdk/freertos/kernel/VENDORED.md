# Vendored FreeRTOS-Kernel

Source: https://github.com/FreeRTOS/FreeRTOS-Kernel
Tag: V11.1.0
Commit: dbf70559b27d39c1fdb68dfb9a32140b6a6777a0

Subset vendored for the M32 RV32IM port:
- Core: tasks.c queue.c list.c timers.c event_groups.c, include/
- Port: portable/GCC/RISC-V/{portASM.S,port.c,portContext.h,portmacro.h}
- Chip: portable/GCC/RISC-V/chip_specific_extensions/RISCV_MTIME_CLINT_no_extensions/
- Heap: portable/MemMang/heap_4.c

Unmodified upstream sources. M32 integration (FreeRTOSConfig.h, PLIC/exception
hooks) lives outside kernel/ under sw/sdk/freertos/ and sw/sdk/bsp/.
