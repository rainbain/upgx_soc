#include "rasterizer.h"
#include <stdint.h>
#include <stdbool.h>

#define MIN(a, b) ((a) > (b) ? (b) : (a))
#define MAX(a, b) ((a) < (b) ? (b) : (a))

void rasterize(int ax, int ay,
               int bx, int by,
               int cx, int cy,
               void (*fragment)(const Fragment *, void *),
               void *userdata)
{
    // Compute bounding box by accumulating MIN/MAXes
    int16_t minx = MIN(MIN(ax, bx), cx);
    int16_t miny = MIN(MIN(ay, by), cy);
    int16_t maxx = MAX(MAX(ax, bx), cx);
    int16_t maxy = MAX(MAX(ay, by), cy);

    // w0 derivatives
    int16_t dw0_dx =  cy - by;
    int16_t dw0_dy =  bx - cx;

    // w1 derivatives
    int16_t dw1_dx =  ay - cy;
    int16_t dw1_dy =  cx - ax;

    // w2 derivatives
    int16_t dw2_dx =  by - ay;
    int16_t dw2_dy =  ax - bx;

    // Differences
    int16_t minx_ax = minx - ax;
    int16_t minx_bx = minx - bx;
    int16_t minx_cx = minx - cx;

    int16_t miny_ay = miny - ay;
    int16_t miny_by = miny - by;
    int16_t miny_cy = miny - cy;

    // Calculate area using edge function
    int area = dw1_dy * dw2_dx - dw1_dx * dw2_dy;


    bool negate_en = false;
    if(area < 0) {
        negate_en = true;
        area = -area;
    }

    // Saturated Q0:32 reciprocal
    uint64_t area_recip = (double)(0x100000000) / area;
    if(area_recip > 0xFFFFFFFF)
        area_recip = 0xFFFFFFFF;
        
    // Compute initial edge functions
    int32_t w0_i = minx_bx * dw0_dx + miny_by * dw0_dy;
    int32_t w1_i = minx_cx * dw1_dx + miny_cy * dw1_dy;
    int32_t w2_i = minx_ax * dw2_dx + miny_ay * dw2_dy;

    Fragment fragment_out;
    int32_t w0 = w0_i;
    int32_t w1 = w1_i;
    int32_t w2 = w2_i;

    // Rasterizer acts as 6, 32 bit counters
    for(float y = miny; y <= maxy; y++) {
        w0 = w0_i;
        w1 = w1_i;
        w2 = w2_i;
        for(float x = minx; x <= maxx; x++) {
            // If in triangle
            // CODE AFTER OR IS TEMPORARY
            if((w0 >= 0 && w1 >= 0 && w2 >= 0) ||
                (w0 <= 0 && w1 <= 0 && w2 <= 0)) {
                
                // Rough encoding of the reciprocal area down to 16 bits.
                // Such as to allow a 32x16 multiplication for normalization
                int shift;
                uint16_t s_area_recip;
                if(area_recip > 0x00FFFFFF) {
                    shift = 16;
                    s_area_recip = area_recip >> 16;
                } else {
                    shift = 8;
                    s_area_recip = area_recip >> 8;
                }

                // Rasterizer negates if needed
                int32_t w0_n = negate_en ? -w0 : w0;
                int32_t w1_n = negate_en ? -w1 : w1;
                int32_t w2_n = negate_en ? -w2 : w2;


                fragment_out.w0 = (w0_n * s_area_recip) << shift;
                fragment_out.w1 = (w1_n * s_area_recip) << shift;
                fragment_out.w2 = (w2_n * s_area_recip) << shift;
                fragment_out.x = x;
                fragment_out.y = y;

                fragment(&fragment_out, userdata);
            }

            w0 += dw0_dx;
            w1 += dw1_dx;
            w2 += dw2_dx;
        }

        w0_i += dw0_dy;
        w1_i += dw1_dy;
        w2_i += dw2_dy;
    }
}