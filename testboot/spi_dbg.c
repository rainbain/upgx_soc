#include "spi_dbg.h"

#include "soc.h"

#include <stdbool.h>

#define CONFIG_SPI_CR0 (0)
#define CONFIG_SPI_CR1 (SPI_CR1_SPE)
#define CONFIG_SPI_CR2 (0)
#define CONFIG_SPI_BR  (0)
#define CONFIG_SPI_CSR (0)

static void spi_write(const char* data, size_t length) {
    for(size_t i = 0; i < length; i++) {
        // Control flow from the Advanced iCE40 I2C and SPI Hardened IP User Guide.
        while((SPI->SR & SPI_SR_TRDY) == 0);

        // Write it
        SPI->TXDR = data[i];

        // Wait for RRDY (RX)
        while((SPI->SR & SPI_SR_RRDY) == 0);

        // Dummy Read
        (void)SPI->RXDR;

        // Wait for not TIP
        while(SPI->SR & SPI_SR_TIP);
    }
}

static void spi_read(char* data, size_t length) {
    for(size_t i = 0; i < length; i++) {
        // Control flow from the Advanced iCE40 I2C and SPI Hardened IP User Guide.
        while((SPI->SR & SPI_SR_TRDY) == 0);

        // Write it
        SPI->TXDR = 0;

        // Wait for RRDY (RX)
        while((SPI->SR & SPI_SR_RRDY) == 0);

        // Dummy Read
        data[i] = SPI->RXDR;

        // Wait for not TIP
        while(SPI->SR & SPI_SR_TIP);
    }
}

void spi_dbg_initialize() {
    // Load SPI config
    SPI->CR0 = CONFIG_SPI_CR0;
    SPI->CR1 = CONFIG_SPI_CR1;
    SPI->CR2 = CONFIG_SPI_CR2;
    SPI->BR = CONFIG_SPI_BR;
    SPI->CSR = CONFIG_SPI_CSR;
}

void spi_dbg_write(const char* str) {
    // temp strlen
    size_t len = 0;
    while(str[len] != 0)
        len++;

    while(true) {
        // Wait for a poll command
        // This syncs the interfaces and ensures the C code does not begin
        // Mid poll.
        char command;
        spi_read(&command, 1);
        if(command == 0x01) {
            break;
        }
    }
    
    uint8_t len_small = len;
    spi_write((const char*)&len_small, 1);
    spi_write(str, len_small);
}