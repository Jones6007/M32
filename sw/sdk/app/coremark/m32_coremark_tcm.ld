ENTRY(_start)

MEMORY
{
    ITCM (rx) : ORIGIN = 0x80010000, LENGTH = 16K
    DTCM (rw) : ORIGIN = 0x80020000, LENGTH = 16K
}

SECTIONS
{
    .text : {
        KEEP(*(.text.start))
        KEEP(*(.vector))
        KEEP(*(.vector.*))
        *(.text .text.*)
    } > ITCM

    .rodata : {
        *(.rodata .rodata.* .srodata .srodata.*)
        . = ALIGN(4);
    } > DTCM

    .data : {
        *(.data .data.* .sdata .sdata.*)
        . = ALIGN(4);
    } > DTCM

    .bss (NOLOAD) : {
        __bss_start = .;
        *(.bss .bss.* .sbss .sbss.* COMMON)
        . = ALIGN(4);
        __bss_end = .;
    } > DTCM

    __stack_top = ORIGIN(DTCM) + LENGTH(DTCM);
    PROVIDE(__global_pointer$ = ORIGIN(DTCM) + 0x800);

    /DISCARD/ : {
        *(.eh_frame)
        *(.comment)
        *(.riscv.attributes)
    }
}
