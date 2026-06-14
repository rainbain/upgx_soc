# ─────────────────────────────────────────────────────────────────────────────
#  Makefile — triangle rasterizer project
# ─────────────────────────────────────────────────────────────────────────────

CC      = gcc
CFLAGS  = -std=gnu11 -O2 -Wall -Wextra -Wshadow \
           -fno-strict-aliasing -I.
LDFLAGS = -lm

X11_CFLAGS  = $(shell pkg-config --cflags x11 2>/dev/null)
X11_LDFLAGS = $(shell pkg-config --libs   x11 2>/dev/null)

RAST_SRCS = rasterizer.c reference.c

.PHONY: all test ui clean

all: rasterizer_test rasterizer_ui

rasterizer_test: $(RAST_SRCS) test.c
	$(CC) $(CFLAGS) -o $@ $^ $(LDFLAGS)

rasterizer_ui: $(RAST_SRCS) obj.c ui.c
	$(CC) $(CFLAGS) $(X11_CFLAGS) -o $@ $^ $(LDFLAGS) $(X11_LDFLAGS)

test: rasterizer_test
	./rasterizer_test 500

clean:
	rm -f rasterizer_test rasterizer_ui *.o
