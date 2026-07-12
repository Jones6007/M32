ENTRY(_start)

MEMORY
{
    ITCM (rx)  : ORIGIN = 0x80010000, LENGTH = 16K
    DTCM (rwx) : ORIGIN = 0x80020000, LENGTH = 16K
    BRAM (rwx) : ORIGIN = 0x80042000, LENGTH = 56K
}

PHDRS
{
    itcm PT_LOAD FLAGS(5);
    dtcm PT_LOAD FLAGS(6);
    text PT_LOAD FLAGS(5);
    data PT_LOAD FLAGS(6);
}

SECTIONS
{
    .vector : {
        KEEP(*(.vector))
        KEEP(*(.vector.*))
        *portASM*.o(.text .text.*)
    } > ITCM :itcm

    .dtcm_data : {
        KEEP(*(.dtcm_data))
        KEEP(*(.dtcm_data.*))
        KEEP(*(.freertos_isr_data))
        KEEP(*(.freertos_isr_data.*))
        . = ALIGN(4);
    } > DTCM :dtcm

    .text : {
        *(.text.start)
        *(.text .text.*)
    } > BRAM :text

    .rodata : {
        *(.rodata .rodata.* .srodata .srodata.*)
    } > BRAM :text

    .data : {
        *(.data .data.* .sdata .sdata.*)
    } > BRAM :data

    .bss (NOLOAD) : {
        __bss_start = .;
        *(.bss .bss.* .sbss .sbss.* COMMON)
        . = ALIGN(4);
        __bss_end = .;
    } > BRAM :data

    __stack_top = ORIGIN(BRAM) + LENGTH(BRAM);
    PROVIDE(__global_pointer$ = ORIGIN(BRAM) + 0x800);

    /DISCARD/ : {
        *(.eh_frame)
        *(.comment)
        *(.riscv.attributes)
    }
}
