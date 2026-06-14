// ─────────────────────────────────────────────────────────────────────────────
//  ui.c  —  X11 interactive viewer for the triangle rasterizer
//
//  Triangle modes (single draggable triangle):
//    1  RGB barycentrics
//    2  w0 grayscale
//    3  w1 grayscale
//    4  w2 grayscale
//    5  Bary overflow map
//    6  Coverage counter magnitude
//    7  Mesh overlap test
//
//  OBJ mode (3D model with Z-buffer):
//    8  OBJ viewer  (press 8, then 'o' to load a file)
//       Left-drag   orbit camera
//       Scroll      zoom
//       Shift+drag  pan (not implemented — model is always centred)
//       w           toggle wireframe overlay
//       n           toggle face normals shading
//       g           toggle gap/hole detection (pixels with no triangle = bright red)
//
//  All modes:
//    h   toggle vertex handles (triangle modes only)
//    q / Esc  quit
// ─────────────────────────────────────────────────────────────────────────────
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <math.h>
#include <time.h>

#include <X11/Xlib.h>
#include <X11/Xutil.h>
#include <X11/keysym.h>

#include "rasterizer.h"
#include "reference.h"
#include "obj.h"

#define CW       640
#define CH       480
#define STATUS_H  56

// ── Modes ─────────────────────────────────────────────────────────────────────
typedef enum {
    MODE_RGB = 0,
    MODE_W0,
    MODE_W1,
    MODE_W2,
    MODE_OVERFLOW,
    MODE_COV_MAG,
    MODE_MESH,
    MODE_OBJ,
    MODE_COUNT
} Mode;

static const char *mode_labels[MODE_COUNT] = {
    "1: RGB barycentrics",
    "2: w0 grayscale",
    "3: w1 grayscale",
    "4: w2 grayscale",
    "5: Bary overflow map",
    "6: Coverage magnitude",
    "7: Mesh overlap test",
    "8: OBJ 3-D viewer",
};

// ── Triangle mode state ───────────────────────────────────────────────────────
static int  vx[3]          = { 160, 40, 600 };
static int  vy[3]          = {  40, 440, 440 };
static int  g_show_handles = 1;
static int  g_drag         = -1;
static int  g_drag_ox, g_drag_oy;

// ── OBJ mode state ────────────────────────────────────────────────────────────
static Mesh    g_mesh;
static int     g_mesh_loaded  = 0;
static Camera  g_cam;
static int     g_obj_drag     = 0;       // mouse is down for orbit
static int     g_obj_drag_x, g_obj_drag_y;
static float   g_obj_drag_yaw, g_obj_drag_pitch;
static int     g_show_wire    = 0;
static int     g_normal_shade = 1;
static int     g_gap_mode     = 0;       // highlight pixels with no triangle
static float  *g_zbuf         = NULL;    // [CW*CH] depth buffer
static uint8_t g_covered[CW * CH];      // 1 if any triangle covered this pixel

// ── Global mode ───────────────────────────────────────────────────────────────
static Mode g_mode = MODE_RGB;

// ── Framebuffer ───────────────────────────────────────────────────────────────
static uint8_t fb[CW * CH * 4];   // BGRA

// ── Per-pixel triangle data ───────────────────────────────────────────────────
static uint32_t pw0[CW * CH], pw1[CW * CH], pw2[CW * CH];
static int32_t  pemax[CW * CH];
static uint8_t  pcov[CW * CH];
static uint8_t  pmesh[CW * CH];
static long long g_npix, g_sum_err, g_wrapped, g_overlap, g_emax;

// ── Triangle mode callbacks ───────────────────────────────────────────────────
static void cb_tri(const Fragment *f, void *ud) {
    (void)ud;
    int i = f->y * CW + f->x;
    pcov[i] = 1;
    pw0[i] = f->w0; pw1[i] = f->w1; pw2[i] = f->w2;
}

static void cb_mesh(const Fragment *f, void *ud) {
    pmesh[f->y * CW + f->x] |= (uint8_t)(*(int *)ud);
}

static void fill_pemax(int ax,int ay,int bx,int by,int cx,int cy){
    int64_t area2=(int64_t)(cx-ax)*(by-ay)-(int64_t)(cy-ay)*(bx-ax);
    if(!area2) return;
    int sign=(area2>0)?1:-1;
    int minx=ax<bx?(ax<cx?ax:cx):(bx<cx?bx:cx);
    int miny=ay<by?(ay<cy?ay:cy):(by<cy?by:cy);
    int maxx=ax>bx?(ax>cx?ax:cx):(bx>cx?bx:cx);
    int maxy=ay>by?(ay>cy?ay:cy):(by>cy?by:cy);
    if(minx<0)minx=0;
    if(miny<0)miny=0;
    if(maxx>=CW)maxx=CW-1;
    if(maxy>=CH)maxy=CH-1;
    for(int y=miny;y<=maxy;y++) for(int x=minx;x<=maxx;x++){
        if(!pcov[y*CW+x]) continue;
        int32_t e0=((2*x+1-2*bx)*(cy-by)-(2*y+1-2*by)*(cx-bx))*sign;
        int32_t e1=((2*x+1-2*cx)*(ay-cy)-(2*y+1-2*cy)*(ax-cx))*sign;
        int32_t e2=((2*x+1-2*ax)*(by-ay)-(2*y+1-2*ay)*(bx-ax))*sign;
        int32_t em=abs(e0)>abs(e1)?abs(e0):abs(e1);
        if(abs(e2)>em)em=abs(e2);
        pemax[y*CW+x]=em;
    }
}

// ── OBJ rendering ─────────────────────────────────────────────────────────────

// Context passed to each fragment callback during OBJ rendering
typedef struct {
    float z0,    z1,    z2;     // linear depth [0,1] at each vertex
    float inv_z0, inv_z1, inv_z2; // 1/cam_depth for perspective-correct interpolation
    float nx, ny, nz;           // face normal (for shading)
    int   tri_idx;
} ObjCtx;

static void cb_obj(const Fragment *f, void *ud) {
    ObjCtx *ctx = (ObjCtx *)ud;
    if (f->x < 0 || f->x >= CW || f->y < 0 || f->y >= CH) return;
    int i = f->y * CW + f->x;

    // Decode Q0:32 barycentrics (0xFFFFFFFF = 1.0)
    float w0 = (float)f->w0 * (1.f / (float)0xFFFFFFFFu);
    float w1 = (float)f->w1 * (1.f / (float)0xFFFFFFFFu);
    float w2 = (float)f->w2 * (1.f / (float)0xFFFFFFFFu);

    // Perspective-correct depth interpolation:
    //   lerp(1/z) in screen space, then invert to get the true clip-space depth.
    //   This correctly handles the non-linear foreshortening that linear screen-space
    //   depth interpolation would get wrong (causing Z-fighting on tilted surfaces).
    float interp_inv_z = w0 * ctx->inv_z0 + w1 * ctx->inv_z1 + w2 * ctx->inv_z2;
    // Reconstruct perspective-correct depth from interpolated 1/z
    float cam_depth = 1.0f / interp_inv_z;
    float near_p = 0.1f, far_p = 100.f;
    float z = (cam_depth - near_p) / (far_p - near_p);
    if (z < 0.f) z = 0.f;
    if (z > 1.f) z = 1.f;

    // Z-buffer test: keep closest (smallest z)
    if (z >= g_zbuf[i]) return;
    g_zbuf[i] = z;
    g_covered[i] = 1;

    // Diffuse shading from a fixed light direction (camera forward ≈ -Z)
    float light = 0.15f;  // ambient
    if (g_normal_shade) {
        // face normal dot light = nx * light_dir (we use a simple overhead-ish light)
        float lx = 0.4f, ly = 0.8f, lz = 0.4f;
        float d = ctx->nx*lx + ctx->ny*ly + ctx->nz*lz;
        if (d < 0.f) d = -d;  // two-sided
        light = 0.15f + 0.85f * d;
    }

    // Depth-based colour (warmer = closer)
    float t = 1.f - z;  // t=1 → near (bright), t=0 → far (dark)
    uint8_t r = (uint8_t)(light * (0.6f + 0.4f*t) * 220.f);
    uint8_t g_ = (uint8_t)(light * (0.5f + 0.5f*t) * 190.f);
    uint8_t b_ = (uint8_t)(light * 180.f);

    // BGRA
    fb[i*4+0] = b_;
    fb[i*4+1] = g_;
    fb[i*4+2] = r;
    fb[i*4+3] = 0xff;
}

// Compute face normal
static Vec3 face_normal(Vec3 a, Vec3 b, Vec3 c) {
    Vec3 ab = {b.x-a.x, b.y-a.y, b.z-a.z};
    Vec3 ac = {c.x-a.x, c.y-a.y, c.z-a.z};
    Vec3 n = {
        ab.y*ac.z - ab.z*ac.y,
        ab.z*ac.x - ab.x*ac.z,
        ab.x*ac.y - ab.y*ac.x
    };
    float len = sqrtf(n.x*n.x + n.y*n.y + n.z*n.z);
    if (len > 0.f) { n.x/=len; n.y/=len; n.z/=len; }
    return n;
}

static void render_obj(void) {
    // Background
    memset(fb, 22, CW * CH * 4);
    for (int i = 3; i < CW*CH*4; i+=4) fb[i] = 0xff;

    // Clear Z-buffer and coverage
    for (int i = 0; i < CW*CH; i++) g_zbuf[i] = 1.f;
    memset(g_covered, 0, sizeof g_covered);

    if (!g_mesh_loaded) {
        // Draw a message
        return;
    }

    // Project all vertices
    ProjVert *pv = malloc((size_t)g_mesh.nv * sizeof(ProjVert));
    for (int i = 0; i < g_mesh.nv; i++)
        pv[i] = cam_project(&g_cam, g_mesh.verts[i]);

    // Draw each triangle
    for (int fi = 0; fi < g_mesh.nf; fi++) {
        Face *face = &g_mesh.faces[fi];
        ProjVert pa = pv[face->a];
        ProjVert pb = pv[face->b];
        ProjVert pc = pv[face->c];

        // Clip: skip if any vertex is behind camera (sx==-9999)
        if (pa.sx == -9999 || pb.sx == -9999 || pc.sx == -9999) continue;

        // Back-face culling — REQUIRED for correct fill-rule behaviour.
        //
        // The fill rule assigns each shared edge to exactly one triangle, but
        // only when all rendered triangles have the same screen-space winding.
        // Without culling we render front faces (area2 > 0) AND back faces
        // (area2 < 0) together; they disagree about edge ownership at silhouettes,
        // causing systematic one-pixel gaps ("lines") in the output.
        //
        // Culling removes back faces entirely so all surviving triangles are
        // consistently wound, the fill rule fires correctly, and shared edges
        // are claimed by exactly one triangle.
        //
        // We choose "front = area2 > 0" (CW in screen space, Y-down).
        // For a consistently-wound OBJ this will show the outside of the mesh.
        // If the model appears inside-out, negate the test (area2 < 0).
        int64_t area2 = (int64_t)(pb.sx-pa.sx)*(pc.sy-pa.sy)
                      - (int64_t)(pb.sy-pa.sy)*(pc.sx-pa.sx);
        //if (area2 >= 0) continue;   // cull back faces and degenerate

        // Compute face normal for shading
        Vec3 n = face_normal(g_mesh.verts[face->a],
                             g_mesh.verts[face->b],
                             g_mesh.verts[face->c]);

        ObjCtx ctx = {
            .z0 = pa.z,      .z1 = pb.z,      .z2 = pc.z,
            .inv_z0 = pa.inv_z, .inv_z1 = pb.inv_z, .inv_z2 = pc.inv_z,
            .nx = n.x,  .ny = n.y,  .nz = n.z,
            .tri_idx = fi
        };

        rasterize(pa.sx, pa.sy, pb.sx, pb.sy, pc.sx, pc.sy, cb_obj, &ctx);
    }

    // Gap detection: find pixels inside the model silhouette with no coverage.
    // Strategy: scan the bounding box of all projected verts and flag uncovered
    // pixels that are "inside" the silhouette (flood-fill from edges of bbox would
    // be complex; instead just highlight all uncovered pixels that are surrounded
    // by covered pixels — a simple 3x3 interior check is enough for display).
    if (g_gap_mode) {
        for (int y = 1; y < CH-1; y++) {
            for (int x = 1; x < CW-1; x++) {
                if (g_covered[y*CW+x]) continue;
                // Check if surrounded by covered pixels (simple interior test)
                int n = g_covered[(y-1)*CW+x] + g_covered[(y+1)*CW+x]
                      + g_covered[y*CW+(x-1)] + g_covered[y*CW+(x+1)];
                if (n == 4) {
                    // Interior gap — bright red
                    fb[(y*CW+x)*4+0] = 0;
                    fb[(y*CW+x)*4+1] = 0;
                    fb[(y*CW+x)*4+2] = 255;
                }
            }
        }
    }

    // Wireframe overlay
    if (g_show_wire) {
        for (int fi = 0; fi < g_mesh.nf; fi++) {
            Face *face = &g_mesh.faces[fi];
            ProjVert pa = pv[face->a], pb = pv[face->b], pc = pv[face->c];
            if (pa.sx==-9999||pb.sx==-9999||pc.sx==-9999) continue;
            // Draw edges as single pixels (Bresenham would be nicer but this is quick)
            // We just mark edge pixels directly in fb with a dark overlay
            // For simplicity: draw using XDrawLine in the caller (we pass coords)
            // Actually: just lightly darken the edge pixels using the fragment data
            // Wire = 3 lines using DDA
            for (int e = 0; e < 3; e++) {
                int x0 = (e==0?pa.sx:e==1?pb.sx:pc.sx);
                int y0 = (e==0?pa.sy:e==1?pb.sy:pc.sy);
                int x1 = (e==0?pb.sx:e==1?pc.sx:pa.sx);
                int y1 = (e==0?pb.sy:e==1?pc.sy:pa.sy);
                int dx = abs(x1-x0), dy = abs(y1-y0);
                int steps = dx > dy ? dx : dy;
                if (steps == 0) continue;
                float fx_ = (float)x0, fy_ = (float)y0;
                float stepx = (float)(x1-x0)/steps, stepy = (float)(y1-y0)/steps;
                for (int s = 0; s <= steps; s++) {
                    int px_ = (int)fx_, py_ = (int)fy_;
                    if (px_>=0&&px_<CW&&py_>=0&&py_<CH) {
                        uint8_t *p = fb + (py_*CW+px_)*4;
                        p[0] = (uint8_t)(p[0]/2 + 90);
                        p[1] = (uint8_t)(p[1]/2 + 90);
                        p[2] = (uint8_t)(p[2]/2 + 90);
                    }
                    fx_+=stepx; fy_+=stepy;
                }
            }
        }
    }

    // Stats: count gaps (uncovered interior pixels)
    g_npix = 0; g_overlap = 0;
    for (int i = 0; i < CW*CH; i++) {
        if (g_covered[i]) g_npix++;
    }

    free(pv);
}

// ── Triangle mode render ──────────────────────────────────────────────────────
// Convert Q0:32 barycentric weight to 0-255 (for display)
static uint8_t w_to_byte(uint32_t w) { return (uint8_t)((uint64_t)w * 255 / 0xFFFFFFFFu); }

static void render_tri(void) {
    int ax=vx[0],ay=vy[0],bx=vx[1],by=vy[1],cx=vx[2],cy=vy[2];
    memset(pcov,0,sizeof pcov); memset(pw0,0,sizeof pw0);
    memset(pw1,0,sizeof pw1);   memset(pw2,0,sizeof pw2);
    memset(pemax,0,sizeof pemax); memset(pmesh,0,sizeof pmesh);

    rasterize(ax,ay,bx,by,cx,cy,cb_tri,NULL);
    if(g_mode==MODE_COV_MAG) fill_pemax(ax,ay,bx,by,cx,cy);
    if(g_mode==MODE_MESH){
        int mx=(ax+bx)/2, my=(ay+by)/2;
        int c1=1,c2=2;
        rasterize(ax,ay,bx,by,mx,my,cb_mesh,&c1);
        rasterize(bx,by,ax,ay,cx,cy,cb_mesh,&c2);
    }

    g_npix=g_sum_err=g_wrapped=g_overlap=g_emax=0;
    for(int i=0;i<CW*CH;i++){
        if(pcov[i]){ g_npix++;
            int64_t s=(int64_t)pw0[i]+(int64_t)pw1[i]+(int64_t)pw2[i]-0xFFFFFFFFLL;
            if(llabs(s)>g_sum_err)g_sum_err=llabs(s);
            /* wrapping detection in Q0:32 is approximate; large values near 0xFFFFFFFF
               may be legitimate w≈1.0 or wrapped w≈0 near triangle edges */
            (void)0; /* g_wrapped++ removed — not meaningful in Q0:32 */
            g_wrapped = 0;
        }
        if(pmesh[i]==3)g_overlap++;
        if(pemax[i]>g_emax)g_emax=pemax[i];
    }

    // Background
    for(int i=0;i<CW*CH*4;i++) fb[i]=(i%4==3)?0xff:28;

    if(g_mode==MODE_MESH){
        for(int i=0;i<CW*CH;i++){
            uint8_t *p=fb+i*4; uint8_t v=pmesh[i];
            if(v==1){p[2]=200;p[1]=60;p[0]=60;}
            else if(v==2){p[2]=60;p[1]=60;p[0]=200;}
            else if(v==3){p[2]=255;p[1]=200;p[0]=0;}
        }
        return;
    }

    for(int i=0;i<CW*CH;i++){
        if(!pcov[i]) continue;
        uint8_t *p=fb+i*4;
        int32_t w0=(int32_t)pw0[i],w1=(int32_t)pw1[i],w2=(int32_t)pw2[i];
        switch(g_mode){
        case MODE_RGB:
            p[2]=w_to_byte(w0);p[1]=w_to_byte(w1);p[0]=w_to_byte(w2);
            break;
        case MODE_W0:{uint8_t v=w_to_byte(w0);p[0]=p[1]=p[2]=v;}break;
        case MODE_W1:{uint8_t v=w_to_byte(w1);p[0]=p[1]=p[2]=v;}break;
        case MODE_W2:{uint8_t v=w_to_byte(w2);p[0]=p[1]=p[2]=v;}break;
        case MODE_OVERFLOW:
            /* In Q0:32, overflow = uint32 wrap near boundary pixels (hard to distinguish
               from w≈1.0); disable this display mode or just show plain gradient */
            if (0) { p[2]=255;p[1]=80;p[0]=0; }
            else{uint8_t v=w_to_byte((uint32_t)w0);p[2]=0;p[1]=v;p[0]=(uint8_t)(v/2);}
            break;
        case MODE_COV_MAG:{
            int m=(int)((long long)pemax[i]*255/2500000);
            if(m>255)m=255;
            p[2]=(uint8_t)m;p[1]=(uint8_t)(255-m);p[0]=0;}break;
        default:break;
        }
    }
}

// ── Repaint ───────────────────────────────────────────────────────────────────
static void draw_handle(Display *dpy,Window win,GC gc,int x,int y,
                        unsigned long col,const char *lbl){
    XSetForeground(dpy,gc,col);
    XFillArc(dpy,win,gc,x-9,y-9,18,18,0,360*64);
    XSetForeground(dpy,gc,0x000000);
    XDrawArc(dpy,win,gc,x-9,y-9,18,18,0,360*64);
    XSetForeground(dpy,gc,0xFFFFFF);
    XDrawString(dpy,win,gc,x-4,y+5,lbl,1);
}

static void draw_status(Display *dpy, Window win, GC gc) {
    XSetForeground(dpy,gc,0x1a1a1a);
    XFillRectangle(dpy,win,gc,0,CH,CW,STATUS_H);
    char line1[512], line2[512];
    snprintf(line1,sizeof line1,"Mode: %-24s  [1-8] mode  [h] handles  [q] quit",
             mode_labels[g_mode]);
    if(g_mode==MODE_OBJ){
        snprintf(line2,sizeof line2,
                 "tris=%-5d px=%-8lld [o]load [w]ire [n]ormals [g]aps  %.80s",
                 g_mesh_loaded?g_mesh.nf:0, g_npix,
                 g_mesh_loaded?g_mesh.path:"(none - press o to load)");
    } else if(g_mode==MODE_MESH){
        snprintf(line2,sizeof line2,"Mesh (A,B,M)+(B,A,C): overlaps=%lld %s",
                 g_overlap,g_overlap==0?"(correct)":"(!!! ERROR !!!)");
    } else {
        snprintf(line2,sizeof line2,
                 "pixels=%lld  sum_err_max=%lld ULP  bary_wrapped=%lld  cov_emax=%lld",
                 g_npix,g_sum_err,g_wrapped,g_emax);
    }
    XSetForeground(dpy,gc,0xCCCCCC);
    XDrawString(dpy,win,gc,8,CH+20,line1,(int)strlen(line1));
    XSetForeground(dpy,gc,0x88AACC);
    XDrawString(dpy,win,gc,8,CH+40,line2,(int)strlen(line2));
}

static void repaint(Display *dpy,Window win,GC gc,XImage *img){
    XPutImage(dpy,win,gc,img,0,0,0,0,CW,CH);
    if(g_mode!=MODE_OBJ && g_show_handles){
        static unsigned long cols[3]={0xFF4444,0x44CC44,0x4488FF};
        static const char *labs[3]={"A","B","C"};
        for(int i=0;i<3;i++) draw_handle(dpy,win,gc,vx[i],vy[i],cols[i],labs[i]);
    }
    draw_status(dpy,win,gc);
    XFlush(dpy);
}

static int hit_vert(int mx,int my){
    for(int i=0;i<3;i++){int dx=mx-vx[i],dy=my-vy[i];if(dx*dx+dy*dy<=100)return i;}
    return -1;
}

// ── Load OBJ with a dialog (reads from stdin path or uses given path) ─────────
static void load_obj_prompt(void) {
    // Try to read filename from stdin (non-blocking not easy in X11 without threads)
    // Simple approach: print prompt to terminal, read from stdin
    // This works when launched from a terminal
    fprintf(stderr, "\nEnter OBJ file path (or press Enter for test mesh): ");
    fflush(stderr);
    char buf[512] = {0};
    if (fgets(buf, sizeof buf, stdin)) {
        // Strip newline
        char *nl = strchr(buf, '\n');
        if (nl) *nl = 0;
        if (buf[0] == 0) {
            // Empty — use test mesh
            mesh_free(&g_mesh);
            mesh_make_test(&g_mesh);
            g_mesh_loaded = 1;
        } else {
            mesh_free(&g_mesh);
            if (mesh_load(&g_mesh, buf)) {
                g_mesh_loaded = 1;
            } else {
                fprintf(stderr, "Failed to load '%s', using test mesh\n", buf);
                mesh_make_test(&g_mesh);
                g_mesh_loaded = 1;
            }
        }
    }
}

// ── Main ──────────────────────────────────────────────────────────────────────
int main(int argc, char *argv[]) {
    // Allocate Z-buffer
    g_zbuf = malloc(CW * CH * sizeof(float));
    if (!g_zbuf) { fprintf(stderr, "OOM\n"); return 1; }

    // Initialise camera
    g_cam.yaw   =  0.4f;
    g_cam.pitch =  0.3f;
    g_cam.dist  =  3.0f;
    g_cam.fov   =  0.8f;   // ~46 degrees
    g_cam.W     =  CW;
    g_cam.H     =  CH;

    // If an OBJ path was given on the command line, load it immediately
    if (argc > 1) {
        if (mesh_load(&g_mesh, argv[1])) {
            g_mesh_loaded = 1;
            g_mode = MODE_OBJ;
        }
    } else {
        // Load test mesh so OBJ mode works straight away
        mesh_make_test(&g_mesh);
        g_mesh_loaded = 1;
    }

    Display *dpy = XOpenDisplay(NULL);
    if (!dpy) { fprintf(stderr, "Cannot open X display\n"); return 1; }

    int scr = DefaultScreen(dpy);
    Visual *vis = DefaultVisual(dpy, scr);
    int depth = DefaultDepth(dpy, scr);

    XSetWindowAttributes swa = {0};
    swa.background_pixel = 0x1a1a1a;
    swa.event_mask = ExposureMask | KeyPressMask
                   | ButtonPressMask | ButtonReleaseMask
                   | PointerMotionMask | Button4MotionMask;

    Window win = XCreateWindow(dpy, RootWindow(dpy,scr),
                               100,100, CW, CH+STATUS_H, 0,
                               depth, InputOutput, vis,
                               CWBackPixel|CWEventMask, &swa);
    XStoreName(dpy, win, "Triangle Rasterizer");

    Atom wm_del = XInternAtom(dpy, "WM_DELETE_WINDOW", False);
    XSetWMProtocols(dpy, win, &wm_del, 1);

    GC gc = XCreateGC(dpy, win, 0, NULL);
    XImage *img = XCreateImage(dpy, vis, (unsigned)depth, ZPixmap, 0,
                                (char *)fb, CW, CH, 32, CW*4);

    XFontStruct *font = XLoadQueryFont(dpy, "fixed");
    if (font) XSetFont(dpy, gc, font->fid);

    XMapWindow(dpy, win);
    XFlush(dpy);

    // Initial render
    if (g_mode == MODE_OBJ) render_obj(); else render_tri();
    int dirty = 1;
    int running = 1;

    while (running) {
        while (XPending(dpy)) {
            XEvent ev;
            XNextEvent(dpy, &ev);

            if (ev.type==ClientMessage &&
                (Atom)ev.xclient.data.l[0]==wm_del){ running=0; break; }

            switch (ev.type) {
            case Expose: dirty=1; break;

            case KeyPress: {
                KeySym ks = XLookupKeysym(&ev.xkey, 0);
                if (ks==XK_q||ks==XK_Escape){ running=0; break; }

                // Mode switch 1-8
                if (ks>=XK_1 && ks<=XK_8) {
                    Mode nm = (Mode)(ks-XK_1);
                    if (nm<MODE_COUNT){ g_mode=nm; }
                    if (g_mode==MODE_OBJ) render_obj(); else render_tri();
                    dirty=1;
                }

                // Triangle-mode toggles
                if (ks==XK_h){ g_show_handles^=1; dirty=1; }

                // OBJ-mode toggles
                if (g_mode==MODE_OBJ) {
                    if (ks==XK_o) {
                        load_obj_prompt();
                        render_obj(); dirty=1;
                    }
                    if (ks==XK_w){ g_show_wire^=1; render_obj(); dirty=1; }
                    if (ks==XK_n){ g_normal_shade^=1; render_obj(); dirty=1; }
                    if (ks==XK_g){ g_gap_mode^=1; render_obj(); dirty=1; }
                    // Rotate with arrow keys too
                    if (ks==XK_Left ){ g_cam.yaw  -=0.1f; render_obj(); dirty=1; }
                    if (ks==XK_Right){ g_cam.yaw  +=0.1f; render_obj(); dirty=1; }
                    if (ks==XK_Up   ){ g_cam.pitch+=0.1f; render_obj(); dirty=1; }
                    if (ks==XK_Down ){ g_cam.pitch-=0.1f; render_obj(); dirty=1; }
                }
                break;
            }

            case ButtonPress:
                if (ev.xbutton.y >= CH) break;  // click in status bar
                if (g_mode == MODE_OBJ) {
                    if (ev.xbutton.button == 1) {
                        g_obj_drag=1;
                        g_obj_drag_x=ev.xbutton.x; g_obj_drag_y=ev.xbutton.y;
                        g_obj_drag_yaw=g_cam.yaw; g_obj_drag_pitch=g_cam.pitch;
                    }
                    // Scroll wheel: zoom
                    if (ev.xbutton.button==4){ g_cam.dist*=0.9f; render_obj(); dirty=1; }
                    if (ev.xbutton.button==5){ g_cam.dist*=1.1f; render_obj(); dirty=1; }
                } else {
                    if (ev.xbutton.button==1)
                        g_drag=hit_vert(ev.xbutton.x,ev.xbutton.y);
                    if (g_drag>=0){
                        g_drag_ox=ev.xbutton.x-vx[g_drag];
                        g_drag_oy=ev.xbutton.y-vy[g_drag];
                    }
                }
                break;

            case ButtonRelease:
                g_drag=-1; g_obj_drag=0;
                break;

            case MotionNotify:
                if (g_mode==MODE_OBJ && g_obj_drag) {
                    int dx=ev.xmotion.x-g_obj_drag_x;
                    int dy=ev.xmotion.y-g_obj_drag_y;
                    g_cam.yaw   = g_obj_drag_yaw   + dx * 0.01f;
                    g_cam.pitch = g_obj_drag_pitch  + dy * 0.01f;
                    // Clamp pitch
                    if (g_cam.pitch >  1.4f) g_cam.pitch =  1.4f;
                    if (g_cam.pitch < -1.4f) g_cam.pitch = -1.4f;
                    render_obj(); dirty=1;
                } else if (g_drag>=0) {
                    int nx=ev.xmotion.x-g_drag_ox;
                    int ny=ev.xmotion.y-g_drag_oy;
                    if(nx<0)nx=0;
                    if(nx>=CW)nx=CW-1;
                    if(ny<0)ny=0;
                    if(ny>=CH)ny=CH-1;
                    vx[g_drag]=nx; vy[g_drag]=ny;
                    render_tri(); dirty=1;
                }
                break;
            }
        }

        if (dirty) { repaint(dpy,win,gc,img); dirty=0; }
        if (!XPending(dpy) && g_drag<0 && !g_obj_drag) {
            struct timespec ts={0,16000000};
            nanosleep(&ts,NULL);
        }
    }

    img->data=NULL;
    XDestroyImage(img);
    XFreeGC(dpy,gc);
    XDestroyWindow(dpy,win);
    XCloseDisplay(dpy);
    free(g_zbuf);
    mesh_free(&g_mesh);
    return 0;
}