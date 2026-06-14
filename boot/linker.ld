ENTRY(_start)

MEMORY
{
ROM (rx)  : ORIGIN = 0x80000000, LENGTH = 1024
RAM (rwx) : ORIGIN = 0x00000000, LENGTH = 1024
}

SECTIONS
{
.text :
{
KEEP(*(.text.start))
*(.text*)
*(.rodata*)
} > ROM
.data :
{
    *(.data*)
} > RAM

/* Stack at top of RAM */
__stack_top = ORIGIN(RAM) + LENGTH(RAM);

}
