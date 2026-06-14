
#include <stdio.h>

#include "spi.h"

static char buffer[128];
static size_t buffer_pos = 0;

static int libc_put(char c, FILE* file) {
    (void)file;
    if(buffer_pos < sizeof(buffer) - 1) {
        buffer[buffer_pos] = c;
        buffer_pos++;
    }

    if(c == '\n' || buffer_pos >= (sizeof(buffer) - 1)) {
        buffer[buffer_pos] = 0;
        spi_send_debug(buffer, buffer_pos);

        buffer_pos = 0;
    }
    return 1;
}

static int libc_get(FILE* file) {
    (void)file;
    return 0;
}

static int libc_flush(FILE* file) {
    (void)file;
    return 0;
}

FILE static_stdout = {
    .unget = 0,
    .flags = __SRD | __SWR, 

    .put = libc_put,
    .get = libc_get,
    .flush = libc_flush
};

FILE *const stdout = &static_stdout;