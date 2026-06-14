ENTRY(_start)

MEMORY
{
    RAM (rwx) : ORIGIN = 0x00000000, LENGTH = 8M
}

PHDRS
{
    text PT_LOAD FLAGS(5);  /* R + X */
    data PT_LOAD FLAGS(6);  /* R + W */
}

SECTIONS
{
    .text :
    {
        . = ALIGN(4);
        _text_start = .;

        KEEP(*(.text.start))
        *(.text*)
        *(.rodata*)

        /* picolibc init/fini arrays */
        . = ALIGN(4);
        __preinit_array_start = .;
        KEEP(*(.preinit_array))
        __preinit_array_end = .;

        __init_array_start = .;
        KEEP(*(SORT(.init_array.*)))
        KEEP(*(.init_array))
        __init_array_end = .;

        __fini_array_start = .;
        KEEP(*(SORT(.fini_array.*)))
        KEEP(*(.fini_array))
        __fini_array_end = .;

        . = ALIGN(4);
        _text_end = .;
    } > RAM :text

    .data :
    {
        . = ALIGN(4);
        _data_start = .;

        /* GP centred over data+bss so relaxation covers both */
        __global_pointer$ = . + 0x800;

        *(.data*)
        *(.sdata*)          /* picolibc small-data */
        *(.sdata2*)

        . = ALIGN(4);
        _data_end = .;
    } > RAM :data

    .bss (NOLOAD) :
    {
        . = ALIGN(4);
        _bss_start = .;

        *(.bss*)
        *(.sbss*)           /* picolibc small-bss */
        *(COMMON)

        . = ALIGN(4);
        _bss_end = .;
    } > RAM                 /* no PHDR — NOLOAD needs none */

    . = ALIGN(8);
    _end = .;
    __heap_start = .;
    __heap_end   = ORIGIN(RAM) + LENGTH(RAM) - 4K;   /* leave room for stack */

    __stack_top  = ORIGIN(RAM) + LENGTH(RAM);
}