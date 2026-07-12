ENTRY(_start)

MEMORY
{
    ITCM (rx)  : ORIGIN = 0x80010000, LENGTH = 16K
    DTCM (rwx) : ORIGIN = 0x80020000, LENGTH = 16K
    BRAM (rwx) : ORIGIN = 0x80042000, LENGTH = 56K
}

SECTIONS
{
    .vector : {
        KEEP(*(.vector))
    } > ITCM

    .dtcm_data : {
        __dtcm_start = .;
        KEEP(*(.dtcm_data))
        KEEP(*(.dtcm_data.*))
        __dtcm_end = .;
    } > DTCM

    .text : {
        *(.text .text.*)
    } > BRAM

    .rodata : {
        *(.srodata .srodata.*)
        *(.rodata .rodata.*)
    } > BRAM

    .data : {
        *(.sdata .sdata.*)
        *(.data .data.*)
    } > BRAM

    .bss (NOLOAD) : {
        __bss_start = .;
        *(.sbss .sbss.*)
        *(.bss .bss.*)
        *(COMMON)
        __bss_end = .;
    } > BRAM

    . = ORIGIN(BRAM) + LENGTH(BRAM);
    __stack_top = .;
}
