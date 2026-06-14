// ─────────────────────────────────────────────────────────────────────────────
//  rasterizer.h  —  Public interface for the triangle rasterizer
// ─────────────────────────────────────────────────────────────────────────────
#pragma once
#include <stdint.h>

// One emitted fragment per covered pixel.
//
// w0/w1/w2 are Q0:32 barycentric weights:
//   0x00000000 = 0.0
//   0xFFFFFFFF = 1.0  (saturated — never overflows)
//   w0 + w1 + w2 == 0xFFFFFFFF  (exact, by construction)
//
// To convert to float: (float)w0 * (1.0f / 0xFFFFFFFF)
// Or equivalently:     (float)w0 * 0x1p-32f  (close enough for shading)
typedef struct {
    int      x, y;
    uint32_t w0, w1, w2;
} Fragment;

// Rasterize triangle with integer pixel-coordinate vertices.
// Calls fragment() for each covered pixel, row-major order.
// Consistent winding across a mesh is required for gap-free tiling.
void rasterize(int ax, int ay,
               int bx, int by,
               int cx, int cy,
               void (*fragment)(const Fragment *, void *userdata),
               void *userdata);