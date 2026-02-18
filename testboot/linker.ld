ENTRY(_start)

MEMORY
{
    RAM (rwx) : ORIGIN = 0x00000000, LENGTH = 32K
}

PHDRS
{
    text PT_LOAD FLAGS(5); /* R + X = 4 + 1 */
    data PT_LOAD FLAGS(6); /* R + W = 4 + 2 */
}

SECTIONS
{
    /* Code and read-only data */
    .text :
    {
        . = ALIGN(4);
        _text_start = .;

        KEEP(*(.text.start))
        *(.text*)
        *(.rodata*)

        . = ALIGN(4);
        _text_end = .;
    } > RAM :text


    /* Initialized data */
    .data :
    {
        . = ALIGN(4);
        _data_start = .;

        *(.data*)

        . = ALIGN(4);
        _data_end = .;
    } > RAM :data


    /* Zero-initialized data */
    .bss (NOLOAD) :
    {
        . = ALIGN(4);
        _bss_start = .;

        *(.bss*)
        *(COMMON)

        . = ALIGN(4);
        _bss_end = .;
    } > RAM :data


    . = ALIGN(8);
    _end = .;
    __heap_start = .;

    __stack_top = ORIGIN(RAM) + LENGTH(RAM);
    __global_pointer$ = . + 0x800;
}
