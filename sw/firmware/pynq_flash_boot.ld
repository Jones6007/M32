ENTRY(_start)

MEMORY
{
    ROM (rx) : ORIGIN = 0x80000000, LENGTH = 8K
}

SECTIONS
{
    .text : {
        *(.text.start)
        *(.text .text.*)
        *(.rodata .rodata.*)
    } > ROM
}
