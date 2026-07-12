ENTRY(_start)

MEMORY
{
    BRAM (rwx) : ORIGIN = 0x80042000, LENGTH = 56K
}

SECTIONS
{
    .text : {
        *(.text.start)
        *(.text .text.*)
    } > BRAM

    __stack_top = ORIGIN(BRAM) + LENGTH(BRAM);
    PROVIDE(__global_pointer$ = ORIGIN(BRAM) + 0x800);

    /DISCARD/ : {
        *(.eh_frame)
        *(.comment)
        *(.riscv.attributes)
    }
}
