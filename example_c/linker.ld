MEMORY
{
    /* Assuming 4KB of internal EBR SRAM starting at 0x00000000 */
    RAM (xrw) : ORIGIN = 0x00000000, LENGTH = 0x1000 
}

SECTIONS
{
    .text : {
        *(.text.init) /* Ensure the startup assembly goes first */
        *(.text*)     /* All other code */
        *(.rodata*)   /* Read-only data (constants, strings) */
    } > RAM

    .data : {
        *(.data*)     /* Initialized variables */
        *(.sdata*)
    } > RAM

    .bss : {
        *(.bss*)      /* Zero-initialized variables */
        *(.sbss*)
    } > RAM

    /* Set the stack pointer to the very end of the RAM */
    _stack_top = ORIGIN(RAM) + LENGTH(RAM);
}