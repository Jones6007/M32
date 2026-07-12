ENTRY(_start)

MEMORY
{
    ITCM (rx) : ORIGIN = 0x80010000, LENGTH = 16K
    /* BRAM decode window is 64 KiB (0x8004_0000..0x8004_FFFF); the app region
       starts at +0x2000, so 56 KiB is the usable length and the stack top
       lands exactly at the end of the window (0x8005_0000). */
    BRAM (rw) : ORIGIN = 0x80042000, LENGTH = 56K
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
    } > BRAM

    .data : {
        *(.data .data.* .sdata .sdata.*)
        . = ALIGN(4);
    } > BRAM

    .bss (NOLOAD) : {
        __bss_start = .;
        *(.bss .bss.* .sbss .sbss.* COMMON)
        . = ALIGN(4);
        __bss_end = .;
    } > BRAM

    __stack_top = ORIGIN(BRAM) + LENGTH(BRAM);
    PROVIDE(__global_pointer$ = ORIGIN(BRAM) + 0x800);

    /DISCARD/ : {
        *(.eh_frame)
        *(.comment)
    }
}
