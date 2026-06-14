#pragma once
#include <stdint.h>

// Simple float reference rasterizer for golden comparison.
// Uses per-pixel edge evaluation — no stepping, no integer tricks.
// Fragment callback receives (x, y, w0, w1, w2) as float barycentrics [0,1].
typedef struct { int x, y; float w0, w1, w2; } RefFragment;

void rasterize_ref(float ax, float ay,
                   float bx, float by,
                   float cx, float cy,
                   void (*fragment)(const RefFragment *, void *),
                   void *userdata);

// Coverage-only variant: marks buf[y*W+x] |= color for each covered pixel.
void rasterize_ref_cov(float ax, float ay, float bx, float by, float cx, float cy,
                       uint8_t *buf, int W, int H, uint8_t color);
