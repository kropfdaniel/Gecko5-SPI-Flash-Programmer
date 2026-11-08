#include <stdint.h>

// Example Wishbone base addresses
#define GPIO_BASE 0x40000000 
#define UART_BASE 0x40000010 

// Pointers to memory-mapped registers
volatile uint32_t* const GPIO_OUT = (uint32_t*) GPIO_BASE;
volatile uint32_t* const UART_TX  = (uint32_t*) UART_BASE;

// Bare-metal delay loop
void delay(uint32_t loops) {
    for (volatile uint32_t i = 0; i < loops; i++) {
        // volatile prevents the compiler from optimizing this loop away
    }
}

// The main function has no OS to return to, so it must loop forever
int main() {
    while (1) {
        *GPIO_OUT = 0x00000001; // Set GPIO bit 0 high (e.g., turn on LED)
        *UART_TX  = 'H';        // Send 'H' over UART
        delay(500000);

        *GPIO_OUT = 0x00000000; // Set GPIO bit 0 low
        *UART_TX  = 'i';        // Send 'i' over UART
        delay(500000);
    }
    return 0;
}