.section .text.start
.global _start
.extern main

_start:
    /* Set up stack pointer */
    la   sp, __stack_top

    /* Set up global pointer */
    la   gp, __global_pointer$

    /* Clear .bss */
    la   t0, _bss_start
    la   t1, _bss_end

bss_clear:
    bgeu t0, t1, bss_done
    sw   zero, 0(t0)
    addi t0, t0, 4
    j    bss_clear

bss_done:
    /* Call main */
    call main

/* If main returns, loop forever */
hang:
    j hang
