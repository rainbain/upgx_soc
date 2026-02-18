#include "soc.h"

#include "spi_dbg.h"

#include <stdbool.h>
#include <stddef.h>

#include <stdio.h>

#define GPIO_LED (1<<1)

void delay() {
    for(int i = 0; i < 1000000; i++) {
        __asm__ volatile ("nop");
    }
}

int main() {
    spi_dbg_initialize();

    int i = 0;

    GPIO->DIR = GPIO_LED;

    while(true) {
        GPIO->OUT |= GPIO_LED;
        printf("LED On %d\n", i);
        i++;

        delay();

        GPIO->OUT &= ~GPIO_LED;
        printf("LED off %d\n", i);
        i++;

        delay();
    }
    return 0;
}