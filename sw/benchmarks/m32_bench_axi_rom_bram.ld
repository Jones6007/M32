ENTRY(_start)

MEMORY
{
    ROM  (rx)  : ORIGIN = 0x80000000, LENGTH = 8K
    BRAM (rwx) : ORIGIN = 0x80042000, LENGTH = 56K
}

SECTIONS
{
    .text : {
        KEEP(*(.vector))
        *(.text .text.*)
    } > ROM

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
