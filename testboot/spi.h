#pragma once
#include <stdint.h>
#include <stddef.h>

// Single byte full-duplex transfer. Blocks until complete.
uint8_t spi_transfer(uint8_t tx);

// Multi-byte transfer.
// tx  — bytes to send; pass NULL to clock out 0x00 for each byte
// rx  — buffer for received bytes; pass NULL to discard
// len — number of bytes
void spi_transfer_buf(const uint8_t *tx, uint8_t *rx, uint32_t len);

// Initialise the SPI peripheral, mirroring the bootrom config:
//   CR0 = 0, CR1 = SPE, CR2 = 0, BR = 0, CSR = 0
// Call once before any spi_transfer / spi_transfer_buf calls.
void spi_init(void);


void spi_send_debug(const char* buffer, size_t len);