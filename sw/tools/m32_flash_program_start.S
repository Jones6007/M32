.section .text.start
.globl _start

_start:
    la   sp, __stack_top
    call m32_flash_program_main
1:
    j    1b
