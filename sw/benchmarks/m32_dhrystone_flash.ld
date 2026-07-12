ENTRY(main)

MEMORY
{
    ITCM (rx)  : ORIGIN = 0x80010000, LENGTH = 16K
    BRAM (rwx) : ORIGIN = 0x80042000, LENGTH = 56K
}

SECTIONS
{
    .text : {
        *(.text .text.*)
    } > ITCM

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
