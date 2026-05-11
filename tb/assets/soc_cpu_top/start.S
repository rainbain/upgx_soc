.section .text._start
.global _start
.extern main
.extern _stack_top

_start:
    # Initialize stack pointer
    la sp, _stack_top

    # Call C entry point
    call main

loop:
    j loop