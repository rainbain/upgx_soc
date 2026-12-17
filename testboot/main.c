#include "spi.h"

#include <stdio.h>
#include <string.h>
#include <stdbool.h>
 
#include "soc.h"
 
static uint16_t fe_read(volatile uint16_t *reg) {
    return *reg;
}
 
static void fe_write(volatile uint16_t *reg, uint16_t val) {
    *reg = val;
}
 
static uint32_t fe_read32(void) {
    return FRONTEND_DEBUG_MEM_DATA(
        fe_read(&FRONTEND_MMIO->DEBUG_MEM_HIGH),
        fe_read(&FRONTEND_MMIO->DEBUG_MEM_LOW)
    );
}
 
static void fe_write32(uint8_t addr, uint32_t val) {
    fe_write(&FRONTEND_MMIO->DEBUG_MEM_LOW,  (uint16_t)(val & 0xFFFF));
    fe_write(&FRONTEND_MMIO->DEBUG_MEM_HIGH, (uint16_t)(val >> 16));
    fe_write(&FRONTEND_MMIO->DEBUG_MEM_REQ,  FRONTEND_DEBUG_MEM_ADDR(addr) | FRONTEND_DEBUG_MEM_WREN);
}
 
static uint32_t fe_read_mem(uint8_t addr) {
    fe_write(&FRONTEND_MMIO->DEBUG_MEM_REQ, FRONTEND_DEBUG_MEM_ADDR(addr));
    return fe_read32();
}

static uint32_t bswap32(uint32_t v) {
    return ((v & 0xFF000000) >> 24) |
           ((v & 0x00FF0000) >>  8) |
           ((v & 0x0000FF00) <<  8) |
           ((v & 0x000000FF) << 24);
}

static void fe_memcpy(uint8_t fe_addr,
                      void *buf_v, uint8_t count, bool write)
{
    uint32_t* buf = (uint32_t*)buf_v;

    for (uint8_t i = 0; i < count; i++) {
        if (write) {
            fe_write32(fe_addr + i, bswap32(buf[i]));
        } else {
            buf[i] = bswap32(fe_read_mem(fe_addr + i));
        }
    }
}
 
static void fe_dump(uint8_t start, uint8_t count) {
    for (uint8_t i = 0; i < count; i++) {
        printf("[0x%02X] 0x%08lX\n", start + i, (unsigned long)bswap32(fe_read_mem(start + i)));
    }
}
 
static void fe_start_cycle(void) {
    fe_write(&FRONTEND_MMIO->CTRL, FRONTEND_CTRL_RST_N);
}
 
static void fe_init(void) {
    fe_write(&FRONTEND_MMIO->CTRL, 0);              /* hold in reset */
    fe_write32(0, 0);                               /* TODO: init regs */
}
 
static void fe_wait_done(void) {
    while (!(fe_read(&FRONTEND_MMIO->CTRL) & FRONTEND_CTRL_LS_HALTED))
        ;
}

#define RENDER_TARGET_WIDTH 128
#define RENDER_TARGET_HEIGHT 128
static uint16_t render_target[RENDER_TARGET_WIDTH][RENDER_TARGET_HEIGHT];

static uint16_t rgb565(uint8_t r, uint8_t g, uint8_t b) {
    return ((uint16_t)(r & 0xF8) << 8)
         | ((uint16_t)(g & 0xFC) << 3)
         | (b >> 3);
}

#define MIN(a, b) ((a) > (b) ? (b) : (a))
#define MAX(a, b) ((a) < (b) ? (b) : (a))

typedef struct {
    int32_t dw0_dx;
    int32_t dw0_dy;
    int32_t dw1_dx;
    int32_t dw1_dy;
    int32_t dw2_dx;
    int32_t dw2_dy;
    int16_t maxx;
    int16_t minx;
    int16_t maxy;
    int16_t miny;
    int32_t minx_ax;
    int32_t minx_bx;
    int32_t minx_cx;
    int32_t miny_ay;
    int32_t miny_by;
    int32_t miny_cy;
    uint32_t area_recip;
    int32_t reserved;
    int32_t w0_i;
    int32_t w1_i;
    int32_t w2_i;
} fe_raster_state_t;

static void fe_dump_raster() {
    fe_raster_state_t state;
    fe_memcpy(0x50, &state, sizeof(state) / sizeof(int32_t), false);

    printf("FE RASTER:\n");
    printf("  dw0_dx:     %f\n", (float)state.dw0_dx / 65536.0f);
    printf("  dw0_dy:     %f\n", (float)state.dw0_dy / 65536.0f);
    printf("  dw1_dx:     %f\n", (float)state.dw1_dx / 65536.0f);
    printf("  dw1_dy:     %f\n", (float)state.dw1_dy / 65536.0f);
    printf("  dw2_dx:     %f\n", (float)state.dw2_dx / 65536.0f);
    printf("  dw2_dy:     %f\n", (float)state.dw2_dy / 65536.0f);
    printf("  minx:       %d\n", state.minx);
    printf("  miny:       %d\n", state.miny);
    printf("  maxx:       %d\n", state.maxx);
    printf("  maxy:       %d\n", state.maxy);
    printf("  minx_ax:    %f\n", (float)state.minx_ax / 65536.0f);
    printf("  minx_bx:    %f\n", (float)state.minx_bx / 65536.0f);
    printf("  minx_cx:    %f\n", (float)state.minx_cx / 65536.0f);
    printf("  miny_ay:    %f\n", (float)state.miny_ay / 65536.0f);
    printf("  miny_by:    %f\n", (float)state.miny_by / 65536.0f);
    printf("  miny_cy:    %f\n", (float)state.miny_cy / 65536.0f);
    printf("  area_recip: %f\n", (float)state.area_recip / 4294967296.0f);
    printf("  w0_i:       %f\n", (float)state.w0_i / 65536.0f);
    printf("  w1_i:       %f\n", (float)state.w1_i / 65536.0f);
    printf("  w2_i:       %f\n", (float)state.w2_i / 65536.0f);
}

typedef struct {
    int32_t v2_posx;
    int32_t v2_posy;
    int32_t v2_posz;
    int32_t v2_reserved;

    int32_t v1_posx;
    int32_t v1_posy;
    int32_t v1_posz;
    int32_t v1_reserved;

    int32_t v0_posx;
    int32_t v0_posy;
    int32_t v0_posz;
    int32_t v0_reserved;
} screenspace_tri_t;

static void fe_dump_screen_space_triangle() {
    screenspace_tri_t tri;
    fe_memcpy(0x40, &tri, sizeof(tri) / sizeof(int32_t), false);

    printf("FE SCREEN TRI:\n");
    printf("  V0:\n");
    printf("    X: %f\n", (float)tri.v0_posx / 65536.0f);
    printf("    Y: %f\n", (float)tri.v0_posy / 65536.0f);
    printf("    Z: %f\n", (float)tri.v0_posz / 65536.0f);
    printf("  V1:\n");
    printf("    X: %f\n", (float)tri.v1_posx / 65536.0f);
    printf("    Y: %f\n", (float)tri.v1_posy / 65536.0f);
    printf("    Z: %f\n", (float)tri.v1_posz / 65536.0f);
    printf("  V2:\n");
    printf("    X: %f\n", (float)tri.v2_posx / 65536.0f);
    printf("    Y: %f\n", (float)tri.v2_posy / 65536.0f);
    printf("    Z: %f\n", (float)tri.v2_posz / 65536.0f);
}

typedef struct {
    int32_t v0_x;
    int32_t v1_x;
    int32_t v2_x;
    int32_t v2_recip;
    int32_t v0_y;
    int32_t v1_y;
    int32_t v2_y;
    int32_t v1_recip;
    int32_t v0_z;
    int32_t v1_z;
    int32_t v2_z;
    int32_t v0_recip;
    int32_t v0_w;
    int32_t v1_w;
    int32_t v2_w;
    int32_t reserved;
} transform_tri_t;

static void fe_dump_transformed_tri() {
    transform_tri_t tri;
    fe_memcpy(0x20, &tri, sizeof(tri) / sizeof(int32_t), false);

    printf("FE SCREEN TRI:\n");
    printf("  V0:\n");
    printf("    X: %f\n", (float)tri.v0_x / 65536.0f);
    printf("    Y: %f\n", (float)tri.v0_y / 65536.0f);
    printf("    Z: %f\n", (float)tri.v0_z / 65536.0f);
    printf("    W: %f\n", (float)tri.v0_w / 65536.0f);
    printf("    R: %f\n", (float)tri.v0_recip / 65536.0f);
    printf("  V1:\n");
    printf("    X: %f\n", (float)tri.v1_x / 65536.0f);
    printf("    Y: %f\n", (float)tri.v1_y / 65536.0f);
    printf("    Z: %f\n", (float)tri.v1_z / 65536.0f);
    printf("    W: %f\n", (float)tri.v1_w / 65536.0f);
    printf("    R: %f\n", (float)tri.v1_recip / 65536.0f);
    printf("  V2:\n");
    printf("    X: %f\n", (float)tri.v2_x / 65536.0f);
    printf("    Y: %f\n", (float)tri.v2_y / 65536.0f);
    printf("    Z: %f\n", (float)tri.v2_z / 65536.0f);
    printf("    W: %f\n", (float)tri.v2_w / 65536.0f);
    printf("    R: %f\n", (float)tri.v2_recip / 65536.0f);
}

static void rasterize(int ax, int ay,
               int bx, int by,
               int cx, int cy)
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

    // Saturated Q0:32 reciprocal
    uint64_t area_recip = (double)(0x100000000) / area;
    if(area_recip > 0xFFFFFFFF)
        area_recip = 0xFFFFFFFF;
        
    // Compute initial edge functions
    int32_t w0_i = minx_bx * dw0_dx + miny_by * dw0_dy;
    int32_t w1_i = minx_cx * dw1_dx + miny_cy * dw1_dy;
    int32_t w2_i = minx_ax * dw2_dx + miny_ay * dw2_dy;

    printf("GOLDEN RASTER:\n");
    printf("  dw0_dx:     %f\n", (float)dw0_dx);
    printf("  dw0_dy:     %f\n", (float)dw0_dy);
    printf("  dw1_dx:     %f\n", (float)dw1_dx);
    printf("  dw1_dy:     %f\n", (float)dw1_dy);
    printf("  dw2_dx:     %f\n", (float)dw2_dx);
    printf("  dw2_dy:     %f\n", (float)dw2_dy);
    printf("  minx:       %d\n", minx);
    printf("  miny:       %d\n", miny);
    printf("  maxx:       %d\n", maxx);
    printf("  maxy:       %d\n", maxy);
    printf("  minx_ax:    %f\n", (float)minx_ax);
    printf("  minx_bx:    %f\n", (float)minx_bx);
    printf("  minx_cx:    %f\n", (float)minx_cx);
    printf("  miny_ay:    %f\n", (float)miny_ay);
    printf("  miny_by:    %f\n", (float)miny_by);
    printf("  miny_cy:    %f\n", (float)miny_cy);
    printf("  area_recip: %f\n", (float)area_recip / 4294967296.0f);
    printf("  w0_i:       %f\n", (float)w0_i);
    printf("  w1_i:       %f\n", (float)w1_i);
    printf("  w2_i:       %f\n", (float)w2_i);

    int32_t w0 = w0_i;
    int32_t w1 = w1_i;
    int32_t w2 = w2_i;
    
    for(int y = miny; y <= maxy; y++) {
        w0 = w0_i;
        w1 = w1_i;
        w2 = w2_i;
        for(int x = minx; x <= maxx; x++) {
            // If in triangle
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


                int32_t f_w0 = (w0_n * s_area_recip) << shift;
                int32_t f_w1 = (w1_n * s_area_recip) << shift;
                int32_t f_w2 = (w2_n * s_area_recip) << shift;

                render_target[x][y] = rgb565(f_w0 >> 24, f_w1 >> 24, f_w2 >> 24);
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

static void rasterize_fe()
{

    fe_raster_state_t state;
    fe_memcpy(0x50, &state, sizeof(state) / sizeof(int32_t), false);

    int32_t w0, w1, w2;
    // Rasterizer acts as 6, 32 bit counters
    for(int32_t y = state.miny; y <= state.maxy; y++) {
        w0 = state.w0_i;
        w1 = state.w1_i;
        w2 = state.w2_i;
        for(int32_t x = state.minx; x <= state.maxx; x++) {
            // If in triangle
            // CODE AFTER OR IS TEMPORARY
            if((w0 >= 0 && w1 >= 0 && w2 >= 0) ||
                (w0 <= 0 && w1 <= 0 && w2 <= 0)) {
                
                // Rough encoding of the reciprocal area down to 16 bits.
                // Such as to allow a 32x16 multiplication for normalization
                int shift;
                uint16_t s_area_recip;
                if(state.area_recip > 0x00FFFFFF) {
                    shift = 16;
                    s_area_recip = state.area_recip >> 16;
                } else {
                    shift = 8;
                    s_area_recip = state.area_recip >> 8;
                }


                if(x < 0 || x > RENDER_TARGET_WIDTH || y < 0 || y > RENDER_TARGET_HEIGHT) {
                    printf("Out of bounds fragment: %d %d\n", x, y);
                    continue;
                } 

                uint32_t f_w0 = (w0 * s_area_recip) << shift;
                uint32_t f_w1 = (w1 * s_area_recip) << shift;
                uint32_t f_w2 = (w2 * s_area_recip) << shift;

                render_target[x][y] = rgb565(f_w0 >> 24, f_w1 >> 24, f_w2 >> 24);
            }

            w0 += state.dw0_dx;
            w1 += state.dw1_dx;
            w2 += state.dw2_dx;
        }

        state.w0_i += state.dw0_dy;
        state.w1_i += state.dw1_dy;
        state.w2_i += state.dw2_dy;
    }
}

#define S1516(v) ((int32_t)(v * 65536.0))

int main(void)
{
    spi_init();

    printf("Start\n");

    //for(int x = 0; x < RENDER_TARGET_WIDTH; x++) {
    //    for(int y = 0; y < RENDER_TARGET_HEIGHT; y++) {
    //        render_target[x][y] = rgb565(0, 0, 0);
    //    }
    //}
    
    fe_init();

    // Load the MVP Matrix. S15:16. 
    {
        int32_t mvp[4][4] = {
            S1516(1.0), S1516(0.0), S1516(0.0), S1516(0.0),
            S1516(0.0), S1516(1.0), S1516(0.0), S1516(0.0),
            S1516(0.0), S1516(0.0), S1516(1.0), S1516(0.0),
            S1516(0.0), S1516(0.0), S1516(0.0), S1516(1.0),
        };

        fe_memcpy(0x10, mvp, sizeof(mvp) / sizeof(int32_t), true);
    }

    // Load viewport
    {
        int16_t viewport[] = {
            RENDER_TARGET_WIDTH / 2, RENDER_TARGET_WIDTH / 2,
            -RENDER_TARGET_HEIGHT / 2, RENDER_TARGET_HEIGHT / 2,
            0, 0
        };

        fe_memcpy(0x30, viewport, sizeof(viewport) / sizeof(int32_t), true);
    }

    // Load our triangle
    {
        int16_t triangle[] = {
            -1, 1, 1, 1,   // v0
            -1, -1, 1, 1,   // v1  ← swapped v1 and v2
            1, 0, 1, 1    // v2
        };

        fe_memcpy(0x00, triangle, sizeof(triangle) / sizeof(int32_t), true);
    }

    // Run it
    printf("Frontend Begin\n");
    fe_start_cycle();
    fe_wait_done();
    printf("Frontend Done\n");

    fe_dump_raster();
    fe_dump_screen_space_triangle();
    fe_dump_transformed_tri();
    //fe_dump(0x00, 128);

    rasterize(0, 0,
              0, 127,
              127, 63);
    //rasterize_fe();

    printf("  python3 spitool/spitool.py view_image 0x%08X %d %d\n", render_target, RENDER_TARGET_WIDTH, RENDER_TARGET_HEIGHT);

    ((void (*)(void))0x80000000)();

    return 0;
}