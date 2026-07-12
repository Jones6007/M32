ENTRY(_start)

MEMORY
{
    ITCM (rx)  : ORIGIN = 0x80000000, LENGTH = 16K
    DTCM (rwx) : ORIGIN = 0x80020000, LENGTH = 16K
}

SECTIONS
{
    .text : {
        KEEP(*(.vector))
        *(.text .text.*)
    } > ITCM

    .rodata : {
        *(.srodata .srodata.*)
        *(.rodata .rodata.*)
    } > DTCM

    .data : {
        *(.sdata .sdata.*)
        *(.data .data.*)
    } > DTCM

    .bss (NOLOAD) : {
        *(.sbss .sbss.*)
        *(.bss .bss.*)
        *(COMMON)
    } > DTCM

    . = ORIGIN(DTCM) + LENGTH(DTCM);
    __stack_top = .;
}
