ENTRY(_start)

MEMORY
{
    ITCM (rx)  : ORIGIN = 0x80000000, LENGTH = 64K
    BRAM (rwx) : ORIGIN = 0x80042000, LENGTH = 56K
}

SECTIONS
{
    .vector : {
        KEEP(*(.vector))
    } > ITCM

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
        *(.sbss .sbss.*)
        *(.bss .bss.*)
        *(COMMON)
    } > BRAM

    . = ORIGIN(BRAM) + LENGTH(BRAM);
    __stack_top = .;
}
