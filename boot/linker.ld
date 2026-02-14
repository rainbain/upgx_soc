ENTRY(_start)

MEMORY
{
ROM (rx)  : ORIGIN = 0x10000000, LENGTH = 1K
RAM (rwx) : ORIGIN = 0x00000000, LENGTH = 1K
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
