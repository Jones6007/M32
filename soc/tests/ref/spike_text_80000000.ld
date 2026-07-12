ENTRY(_start)

SECTIONS
{
    . = 0x80000000;
    .text : { *(.text*) }
    . = ALIGN(4);
    .rodata : { *(.rodata*) }
    .data : { *(.data*) }
    .bss : { *(.bss*) }
}
