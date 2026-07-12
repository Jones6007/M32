ENTRY(_start)

MEMORY
{
    BRAM (rwx) : ORIGIN = 0x80040000, LENGTH = 0x00002000
}

SECTIONS
{
    .text : {
        *(.text.start)
        *(.text .text.*)
        *(.rodata .rodata.*)
    } > BRAM

    .data : {
        *(.data .data.*)
    } > BRAM

    .bss : {
        *(.bss .bss.*)
        *(COMMON)
    } > BRAM

    . = ALIGN(16);
    PROVIDE(__stack_top = ORIGIN(BRAM) + LENGTH(BRAM));
}
