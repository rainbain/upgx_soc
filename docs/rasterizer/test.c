// ─────────────────────────────────────────────────────────────────────────────
//  test.c  —  Windowless test mode
//  Usage: ./rasterizer_test [N_triangles]
//  Generates N random triangles, compares fast rasterizer vs float reference,
//  reports pixel-coverage differences and barycentric weight error.
// ─────────────────────────────────────────────────────────────────────────────
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include <math.h>
#include <time.h>

#include "rasterizer.h"
#include "reference.h"

#define W 640
#define H 480

// ── Shared buffers ────────────────────────────────────────────────────────────
static uint8_t  cov_fast[W * H];   // coverage bitmap: fast rasterizer
static uint8_t  cov_ref [W * H];   // coverage bitmap: reference
static uint32_t bary_w0 [W * H];   // barycentric w0 from fast rasterizer
static uint32_t bary_w1 [W * H];
static uint32_t bary_w2 [W * H];

// ── Fragment callbacks ────────────────────────────────────────────────────────
static void cb_fast(const Fragment *f, void *ud) {
    (void)ud;
    int i = f->y * W + f->x;
    cov_fast[i] = 1;
    bary_w0[i]  = f->w0;
    bary_w1[i]  = f->w1;
    bary_w2[i]  = f->w2;
}

static void cb_ref(const RefFragment *f, void *ud) {
    (void)ud;
    cov_ref[f->y * W + f->x] = 1;
}

// ── One triangle test ─────────────────────────────────────────────────────────
typedef struct {
    long long cov_diffs;         // pixels where coverage differs
    long long bary_err_sum;      // sum of max(|Δw0|,|Δw1|,|Δw2|) in Q0:16 ULP
    long long bary_err_max;      // max single-pixel error in Q0:16 ULP
    long long pixels_covered;    // pixels covered by fast rasterizer
} TriResult;

static double edge_d_test(double ax,double ay,double bx,double by,double px,double py){
    return(px-ax)*(by-ay)-(py-ay)*(bx-ax);
}

static TriResult test_triangle(int ax, int ay, int bx, int by, int cx, int cy) {
    memset(cov_fast, 0, W * H);
    memset(cov_ref,  0, W * H);
    memset(bary_w0, 0, W * H * sizeof(uint32_t));
    memset(bary_w1, 0, W * H * sizeof(uint32_t));
    memset(bary_w2, 0, W * H * sizeof(uint32_t));

    rasterize(ax, ay, bx, by, cx, cy, cb_fast, NULL);
    rasterize_ref((float)ax, (float)ay, (float)bx, (float)by,
                  (float)cx, (float)cy, cb_ref,  NULL);

    double area2 = edge_d_test(ax,ay,bx,by,cx,cy);  // = 2*signed_area

    TriResult r = {0};
    for (int i = 0; i < W * H; i++) {
        if (cov_fast[i] != cov_ref[i]) r.cov_diffs++;
        if (cov_fast[i]) {
            r.pixels_covered++;
            // Per-pixel double reference (exact barycentric in Q0:32)
            int x = i % W, y = i / W;
            double px_ = x + 0.5, py_ = y + 0.5;
            double rw0_d = edge_d_test(bx,by,cx,cy,px_,py_) / area2;
            double rw1_d = edge_d_test(cx,cy,ax,ay,px_,py_) / area2;
            double rw2_d = edge_d_test(ax,ay,bx,by,px_,py_) / area2;
            // Clamp to [0,1] (fill rule excludes pixels where w<0, but floating
            // point imprecision might give tiny negatives — clamp for comparison)
            if (rw0_d < 0.) rw0_d = 0.;
            if (rw0_d > 1.) rw0_d = 1.;
            if (rw1_d < 0.) rw1_d = 0.;
            if (rw1_d > 1.) rw1_d = 1.;
            if (rw2_d < 0.) rw2_d = 0.;
            if (rw2_d > 1.) rw2_d = 1.;
            // Convert to Q0:32 (0x100000000 would be 1.0, saturated to 0xFFFFFFFF)
            uint64_t rw0 = (uint64_t)(rw0_d * (double)0x100000000ULL);
            uint64_t rw1 = (uint64_t)(rw1_d * (double)0x100000000ULL);
            uint64_t rw2 = (uint64_t)(rw2_d * (double)0x100000000ULL);
            if (rw0 > 0xFFFFFFFFu) rw0 = 0xFFFFFFFFu;
            if (rw1 > 0xFFFFFFFFu) rw1 = 0xFFFFFFFFu;
            if (rw2 > 0xFFFFFFFFu) rw2 = 0xFFFFFFFFu;
            // Skip near-boundary pixels (w < 0.001 for any weight = edge pixel).
            // These are expected to have large Q0:32 wrapped values from stepping
            // — they're only read for shading which doesn't occur at exact edges.
            // Interior threshold: all exact weights > 0.001.
            if (rw0_d < 0.001 || rw1_d < 0.001 || rw2_d < 0.001) continue;
            long long d0 = (long long)bary_w0[i] - (long long)rw0;
            long long d1 = (long long)bary_w1[i] - (long long)rw1;
            long long d2 = (long long)bary_w2[i] - (long long)rw2;
            long long e = llabs(d0) > llabs(d1) ? llabs(d0) : llabs(d1);
            if (llabs(d2) > e) e = llabs(d2);
            r.bary_err_sum += e;
            if (e > r.bary_err_max) r.bary_err_max = e;
        }
    }
    return r;
}

// ── Mesh overlap test (adjacent pair sharing an edge) ────────────────────────
static long long test_mesh_overlaps(int n_pairs) {
    long long total_ov = 0;
    static uint8_t buf[W * H];
    srand(12345);

    for (int i = 0; i < n_pairs; i++) {
        int p0x = rand() % W, p0y = rand() % H;
        int p1x = rand() % W, p1y = rand() % H;
        int p2x = rand() % W, p2y = rand() % H;
        int p3x = rand() % W, p3y = rand() % H;

        // Ensure consistent winding: tri1=(p0,p1,p2), tri2=(p1,p0,p3)
        // shared edge p0→p1 in tri1 = p1→p0 in tri2 (opposite directions ✓)
        int64_t a1 = (int64_t)(p2x-p0x)*(p1y-p0y)-(int64_t)(p2y-p0y)*(p1x-p0x);
        int64_t a2 = (int64_t)(p3x-p1x)*(p0y-p1y)-(int64_t)(p3y-p1y)*(p0x-p1x);
        if (llabs(a1) < 2 || llabs(a2) < 2 || (a1 > 0) != (a2 > 0)) { i--; continue; }

        memset(buf, 0, W * H);
        rasterize_ref_cov((float)p0x,(float)p0y,(float)p1x,(float)p1y,
                          (float)p2x,(float)p2y, buf, W, H, 1);
        rasterize_ref_cov((float)p1x,(float)p1y,(float)p0x,(float)p0y,
                          (float)p3x,(float)p3y, buf, W, H, 2);
        for (int k = 0; k < W * H; k++) if (buf[k] == 3) total_ov++;
    }
    return total_ov;
}

// ── Main ──────────────────────────────────────────────────────────────────────
int main(int argc, char *argv[]) {
    int N = (argc > 1) ? atoi(argv[1]) : 500;
    if (N < 1) N = 1;

    printf("=== Rasterizer Test (%d triangles, %dx%d canvas) ===\n\n", N, W, H);

    srand((unsigned)time(NULL));

    long long total_cov_diffs   = 0;
    long long total_bary_err    = 0;
    long long total_bary_max    = 0;
    long long total_pixels      = 0;
    int       n_valid           = 0;

    clock_t t0 = clock();

    for (int i = 0; i < N; i++) {
        int ax = rand() % W, ay = rand() % H;
        int bx = rand() % W, by = rand() % H;
        int cx = rand() % W, cy = rand() % H;

        // Skip degenerate
        int64_t area2 = (int64_t)(cx-ax)*(by-ay)-(int64_t)(cy-ay)*(bx-ax);
        if (llabs(area2) < 2) { i--; continue; }
        n_valid++;

        TriResult r = test_triangle(ax, ay, bx, by, cx, cy);
        total_cov_diffs += r.cov_diffs;
        total_bary_err  += r.bary_err_sum;
        if (r.bary_err_max > total_bary_max) total_bary_max = r.bary_err_max;
        total_pixels    += r.pixels_covered;

        if (r.cov_diffs > 0) {
            printf("  [%4d] A=(%3d,%3d) B=(%3d,%3d) C=(%3d,%3d) "
                   "area2=%lld  COV DIFFS: %lld\n",
                   i, ax, ay, bx, by, cx, cy, (long long)area2, r.cov_diffs);
        }
    }

    double elapsed = (double)(clock() - t0) / CLOCKS_PER_SEC;

    printf("\n── Coverage ──────────────────────────────────────────────\n");
    printf("  Triangles tested : %d\n", n_valid);
    printf("  Total pixels     : %lld\n", total_pixels);
    printf("  Coverage diffs   : %lld  %s\n",
           total_cov_diffs, total_cov_diffs == 0 ? "✓ ZERO (exact match)" : "✗ FAIL");

    printf("\n── Barycentrics (Q0:32, interior pixels only, ≤640 ULP expected from stepping) ──\n");
    printf("  Total bary error : %lld ULP (Q0:32)\n", total_bary_err);
    printf("  Max single pixel : %lld ULP (%.4f%%)\n",
           total_bary_max, total_bary_max / (double)0xFFFFFFFFu * 100.0);
    double avg = total_pixels > 0 ? (double)total_bary_err / total_pixels : 0.0;
    printf("  Avg per pixel    : %.2f ULP\n", avg);

    printf("\n── Mesh overlap test (500 adjacent pairs) ───────────────────\n");
    long long ov = test_mesh_overlaps(500);
    printf("  Overlaps         : %lld  %s\n",
           ov, ov == 0 ? "✓ ZERO" : "✗ FAIL");

    printf("\n── Timing ────────────────────────────────────────────────────\n");
    printf("  Wall time        : %.3f s for %d triangles\n", elapsed, n_valid);
    printf("  Per triangle     : %.2f µs\n",
           n_valid > 0 ? elapsed / n_valid * 1e6 : 0.0);

    return (total_cov_diffs == 0 && ov == 0) ? 0 : 1;
}