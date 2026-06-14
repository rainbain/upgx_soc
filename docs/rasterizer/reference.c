// ─────────────────────────────────────────────────────────────────────────────
//  reference.c  —  Float reference rasterizer (golden comparison)
//
//  Top-left fill rule applied to raw edge values (before scaling):
//    Owned edge:     include if raw_edge >= 0  (include exact boundary)
//    Non-owned edge: include if raw_edge >  0  (exclude exact boundary)
//
//  This matches the integer rasterizer which tests 2*edge + bias >= 0
//  with bias=0 (owned) or bias=-1 (non-owned), equivalent to:
//    owned:     2*edge >= 0 ↔ edge >= 0
//    non-owned: 2*edge >= 1 ↔ edge > 0  (since 2*edge is integer)
// ─────────────────────────────────────────────────────────────────────────────
#include "reference.h"
#include <math.h>

static inline float edgef(float ax, float ay, float bx, float by, float px, float py) {
    return (px - ax) * (by - ay) - (py - ay) * (bx - ax);
}

// Returns 1 if this edge direction is "owned" (top-left rule)
static inline int is_owned(float px, float py, float qx, float qy) {
    float dy = qy - py;
    return (dy > 0.f) || (dy == 0.f && qx < px);
}

void rasterize_ref(float ax, float ay,
                   float bx, float by,
                   float cx, float cy,
                   void (*fragment)(const RefFragment *, void *),
                   void *userdata)
{
    float area = edgef(ax, ay, bx, by, cx, cy);
    if (area == 0.f) return;

    int own_bc = is_owned(bx, by, cx, cy);
    int own_ca = is_owned(cx, cy, ax, ay);
    int own_ab = is_owned(ax, ay, bx, by);

    int minx = (int)fminf(fminf(ax, bx), cx);
    int miny = (int)fminf(fminf(ay, by), cy);
    int maxx = (int)fmaxf(fmaxf(ax, bx), cx);
    int maxy = (int)fmaxf(fmaxf(ay, by), cy);

    RefFragment frag;
    for (frag.y = miny; frag.y <= maxy; frag.y++) {
        for (frag.x = minx; frag.x <= maxx; frag.x++) {
            float px = frag.x + 0.5f, py = frag.y + 0.5f;
            // Raw edge values (signed, in screen-space units)
            float e0 = edgef(bx, by, cx, cy, px, py);  // weight for A
            float e1 = edgef(cx, cy, ax, ay, px, py);  // weight for B
            float e2 = edgef(ax, ay, bx, by, px, py);  // weight for C

            // Coverage: strictly inside, or on owned edge
            int in0 = own_bc ? (e0 >= 0.f) : (e0 > 0.f);
            int in1 = own_ca ? (e1 >= 0.f) : (e1 > 0.f);
            int in2 = own_ab ? (e2 >= 0.f) : (e2 > 0.f);

            // For CCW (area<0): flip the sign convention
            if (area < 0.f) { in0 = own_bc ? (e0 <= 0.f) : (e0 < 0.f);
                               in1 = own_ca ? (e1 <= 0.f) : (e1 < 0.f);
                               in2 = own_ab ? (e2 <= 0.f) : (e2 < 0.f); }

            if (in0 && in1 && in2) {
                frag.w0 = e0 / area;
                frag.w1 = e1 / area;
                frag.w2 = e2 / area;
                fragment(&frag, userdata);
            }
        }
    }
}

void rasterize_ref_cov(float ax, float ay, float bx, float by, float cx, float cy,
                       uint8_t *buf, int W, int H, uint8_t color)
{
    float area = edgef(ax, ay, bx, by, cx, cy);
    if (area == 0.f) return;

    int own_bc = is_owned(bx, by, cx, cy);
    int own_ca = is_owned(cx, cy, ax, ay);
    int own_ab = is_owned(ax, ay, bx, by);

    int minx = (int)fminf(fminf(ax, bx), cx); if (minx < 0) minx = 0;
    int miny = (int)fminf(fminf(ay, by), cy); if (miny < 0) miny = 0;
    int maxx = (int)fmaxf(fmaxf(ax, bx), cx); if (maxx >= W) maxx = W-1;
    int maxy = (int)fmaxf(fmaxf(ay, by), cy); if (maxy >= H) maxy = H-1;

    for (int y = miny; y <= maxy; y++) {
        for (int x = minx; x <= maxx; x++) {
            float px = x + 0.5f, py = y + 0.5f;
            float e0 = edgef(bx, by, cx, cy, px, py);
            float e1 = edgef(cx, cy, ax, ay, px, py);
            float e2 = edgef(ax, ay, bx, by, px, py);
            int in0, in1, in2;
            if (area > 0.f) {
                in0 = own_bc ? (e0 >= 0.f) : (e0 > 0.f);
                in1 = own_ca ? (e1 >= 0.f) : (e1 > 0.f);
                in2 = own_ab ? (e2 >= 0.f) : (e2 > 0.f);
            } else {
                in0 = own_bc ? (e0 <= 0.f) : (e0 < 0.f);
                in1 = own_ca ? (e1 <= 0.f) : (e1 < 0.f);
                in2 = own_ab ? (e2 <= 0.f) : (e2 < 0.f);
            }
            if (in0 && in1 && in2)
                buf[y * W + x] |= color;
        }
    }
}