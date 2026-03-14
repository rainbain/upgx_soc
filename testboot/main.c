#include "soc.h"

#include "spi_dbg.h"

#include <stdbool.h>
#include <stddef.h>

#include <stdio.h>
#include <string.h>

#define GPIO_LED (1<<1)

typedef struct
{
    volatile uint32_t op;
    volatile uint32_t dout;
    volatile uint32_t data_latency;
    volatile uint32_t burst_data[16];
} demomem_t;

#define DEMOMEM_OP_WRITE (1<<31)
#define DEMOMEM_OP_AS    (1<<30)
#define HYPERRAM_CFG_0 (1<<11)

/* GPIO instance */
#define DEMOMEM_BASE 
#define DEMOMEM   ((demomem_t *) 0x13000000UL)

void delay() {
    for(int i = 0; i < 100; i++) {
        __asm__ volatile ("nop");
    }
}

const char msg[] = "My dad was the type who believed in strong swearing.\0\0\0";

int main() {
    GPIO->DIR = 0b1111;
    while(true) {
        GPIO->OUT = 0b1111;
        delay();
        GPIO->OUT = 0b0000;
        delay();
    }

    return 0;

    spi_dbg_initialize();

    // Write Config Register 0
    DEMOMEM->data_latency = 7; // 6 CA Bytes + 2 bytes
    for(int i = 0; i < 8; i++)
    DEMOMEM->burst_data[i] =
        (1<<15) |       // Deep sleep disabled
        (0b000 << 12) | // Drive Stringth = 34 ohm
        (0b1111 << 8) | // Reserved (1)
        (0b1110 << 4) | // Initial Latency = 3 clock cycles
        (0b1    << 3) | // Fixed 2x latency
        (0b1    << 2) | // Normal Burst Mode
        (0b11   << 0) ; // 32 byte burst
    DEMOMEM->op = DEMOMEM_OP_WRITE | DEMOMEM_OP_AS | HYPERRAM_CFG_0;


    // Configure Memory
    DEMOMEM->data_latency = 4 + (3 * 2 * 2); // 6 CA Bytes + 3 2x latency
    

    GPIO->DIR = GPIO_LED;

    int i = 0;
    for(i = 0; i < 16; i++) {
        int a = msg[i*2 + 0] & 0xFF;
        int b = msg[i*2 + 1] & 0xFF;
        int ab = (a << 8) | b;
        DEMOMEM->burst_data[i] = ab;
    }

    DEMOMEM->op = 0x80000000;

    for(int i = 0; i < 16; i++) {
        DEMOMEM->burst_data[i] = 0;
    }

    i = 0;
    while(true) {
        DEMOMEM->op = 0;
        uint16_t din = DEMOMEM->burst_data[i];
        int a = din >> 8;
        int b = din & 0xFF;
        printf("%c%c", a, b);

        if(i == 15) {
            i = 0;
            printf("...\n");
        } else {
            i++;
        }
    }
    return 0;
}