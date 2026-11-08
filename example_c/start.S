.section .text.init
.global _start

_start:
    /* Initialize the Stack Pointer */
    /* _stack_top is defined in the linker script */
    la sp, _stack_top 
    
    /* Jump to the C main function */
    call main
    
loop:
    /* If main ever returns, trap the CPU in an infinite loop */
    j loop