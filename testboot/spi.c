#include "spi.h"

#include <stddef.h>

void spi_send_debug(const char* buffer, size_t len) {
    spi_transfer(len);
    spi_transfer_buf((const uint8_t*)buffer, NULL, len);
}