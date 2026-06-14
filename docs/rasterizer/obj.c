// ─────────────────────────────────────────────────────────────────────────────
//  obj.c  —  OBJ loader, test mesh generator, camera projection
// ─────────────────────────────────────────────────────────────────────────────
#include "obj.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>

// ── Dynamic array helpers ─────────────────────────────────────────────────────
static void *da_grow(void *ptr, int *cap, int need, size_t elem) {
    if (need <= *cap) return ptr;
    while (*cap < need) *cap = *cap ? *cap * 2 : 64;
    return realloc(ptr, (size_t)*cap * elem);
}

// ── OBJ loader ────────────────────────────────────────────────────────────────
int mesh_load(Mesh *m, const char *path) {
    FILE *f = fopen(path, "r");
    if (!f) { fprintf(stderr, "Cannot open '%s'\n", path); return 0; }

    m->verts = NULL; m->faces = NULL; m->nv = m->nf = 0;
    int vc = 0, fc = 0;
    char line[512];

    while (fgets(line, sizeof line, f)) {
        if (line[0] == 'v' && line[1] == ' ') {
            float x, y, z;
            if (sscanf(line + 2, "%f %f %f", &x, &y, &z) == 3) {
                m->verts = da_grow(m->verts, &vc, m->nv + 1, sizeof(Vec3));
                m->verts[m->nv++] = (Vec3){x, y, z};
            }
        } else if (line[0] == 'f' && line[1] == ' ') {
            int idx[4] = {0};
            int n = 0;
            char *p = line + 2;
            while (n < 4 && *p) {
                int vi = 0;
                while (*p == ' ' || *p == '\t') p++;
                if (!*p || *p == '\n') break;
                if (sscanf(p, "%d", &vi) == 1)
                    idx[n++] = vi > 0 ? vi - 1 : m->nv + vi;
                while (*p && *p != ' ' && *p != '\t' && *p != '\n') p++;
            }
            if (n >= 3) {
                m->faces = da_grow(m->faces, &fc, m->nf + 1, sizeof(Face));
                m->faces[m->nf++] = (Face){idx[0], idx[1], idx[2]};
                if (n == 4) {
                    m->faces = da_grow(m->faces, &fc, m->nf + 1, sizeof(Face));
                    m->faces[m->nf++] = (Face){idx[0], idx[2], idx[3]};
                }
            }
        }
    }
    fclose(f);

    if (m->nv == 0 || m->nf == 0) {
        fprintf(stderr, "OBJ '%s': loaded %d verts %d faces\n", path, m->nv, m->nf);
        mesh_free(m); return 0;
    }

    snprintf(m->path, sizeof m->path, "%s", path);

    // Centre and normalise to unit sphere
    Vec3 mn = m->verts[0], mx = m->verts[0];
    for (int i = 1; i < m->nv; i++) {
        if (m->verts[i].x < mn.x) mn.x = m->verts[i].x;
        if (m->verts[i].y < mn.y) mn.y = m->verts[i].y;
        if (m->verts[i].z < mn.z) mn.z = m->verts[i].z;
        if (m->verts[i].x > mx.x) mx.x = m->verts[i].x;
        if (m->verts[i].y > mx.y) mx.y = m->verts[i].y;
        if (m->verts[i].z > mx.z) mx.z = m->verts[i].z;
    }
    Vec3 cen = {(mn.x+mx.x)*0.5f, (mn.y+mx.y)*0.5f, (mn.z+mx.z)*0.5f};
    float scale = 0;
    for (int i = 0; i < m->nv; i++) {
        float dx=m->verts[i].x-cen.x, dy=m->verts[i].y-cen.y, dz=m->verts[i].z-cen.z;
        float r = sqrtf(dx*dx+dy*dy+dz*dz);
        if (r > scale) scale = r;
    }
    if (scale > 0) {
        for (int i = 0; i < m->nv; i++) {
            m->verts[i].x = (m->verts[i].x - cen.x) / scale;
            m->verts[i].y = (m->verts[i].y - cen.y) / scale;
            m->verts[i].z = (m->verts[i].z - cen.z) / scale;
        }
    }

    fprintf(stderr, "Loaded '%s': %d verts, %d tris\n", path, m->nv, m->nf);
    return 1;
}

void mesh_free(Mesh *m) {
    free(m->verts); free(m->faces);
    m->verts = NULL; m->faces = NULL;
    m->nv = m->nf = 0;
}

// ── Icosphere ─────────────────────────────────────────────────────────────────
static int push_v(Mesh *m, int *vc, float x, float y, float z) {
    float r = sqrtf(x*x+y*y+z*z);
    if (r < 1e-9f) r = 1.f;
    m->verts = da_grow(m->verts, vc, m->nv+1, sizeof(Vec3));
    m->verts[m->nv] = (Vec3){x/r, y/r, z/r};
    return m->nv++;
}

static void push_f(Mesh *m, int *fc, int a, int b, int c) {
    m->faces = da_grow(m->faces, fc, m->nf+1, sizeof(Face));
    m->faces[m->nf++] = (Face){a, b, c};
}

void mesh_make_test(Mesh *m) {
    m->verts = NULL; m->faces = NULL; m->nv = m->nf = 0;
    snprintf(m->path, sizeof m->path, "(built-in test mesh)");
    int vc = 0, fc = 0;

    // Icosphere
    float t = (1.f + sqrtf(5.f)) * 0.5f;
    int b = m->nv;
    push_v(m,&vc,-1,t,0); push_v(m,&vc, 1,t,0); push_v(m,&vc,-1,-t,0); push_v(m,&vc, 1,-t,0);
    push_v(m,&vc,0,-1,t); push_v(m,&vc,0, 1,t); push_v(m,&vc,0,-1,-t); push_v(m,&vc,0, 1,-t);
    push_v(m,&vc,t,0,-1); push_v(m,&vc,t,0, 1); push_v(m,&vc,-t,0,-1); push_v(m,&vc,-t,0, 1);
    static const int ico[20][3] = {
        {0,11,5},{0,5,1},{0,1,7},{0,7,10},{0,10,11},{1,5,9},{5,11,4},{11,10,2},{10,7,6},{7,1,8},
        {3,9,4},{3,4,2},{3,2,6},{3,6,8},{3,8,9},{4,9,5},{2,4,11},{6,2,10},{8,6,7},{9,8,1}
    };
    // Subdivide once
    Face orig[20];
    for (int i=0;i<20;i++){push_f(m,&fc,b+ico[i][0],b+ico[i][1],b+ico[i][2]); orig[i]=m->faces[m->nf-1];}
    m->nf -= 20;
    for (int i=0;i<20;i++){
        int a=orig[i].a, bb=orig[i].b, cc=orig[i].c;
        Vec3 va=m->verts[a], vb=m->verts[bb], vc2=m->verts[cc];
        int ab=push_v(m,&vc,(va.x+vb.x)*.5f,(va.y+vb.y)*.5f,(va.z+vb.z)*.5f);
        int bc=push_v(m,&vc,(vb.x+vc2.x)*.5f,(vb.y+vc2.y)*.5f,(vb.z+vc2.z)*.5f);
        int ca=push_v(m,&vc,(vc2.x+va.x)*.5f,(vc2.y+va.y)*.5f,(vc2.z+va.z)*.5f);
        push_f(m,&fc,a,ab,ca); push_f(m,&fc,bb,bc,ab);
        push_f(m,&fc,cc,ca,bc); push_f(m,&fc,ab,bc,ca);
    }
    // Scale to unit sphere
    for (int i=b;i<m->nv;i++){
        m->verts[i].x*=0.85f; m->verts[i].y*=0.85f; m->verts[i].z*=0.85f;
    }
    fprintf(stderr, "Test mesh: %d verts, %d tris\n", m->nv, m->nf);
}

// ── Camera projection ─────────────────────────────────────────────────────────
// Orbit camera: sits at (yaw, pitch, dist) looking toward the origin.
// Camera space: X=right, Y=up, Z=toward camera (right-handed, -Z = forward into scene).
// Perspective: near=0.1, far=100, Z=[0,1] linear depth.

ProjVert cam_project(const Camera *cam, Vec3 v) {
    // Camera position in world space
    float cy_ = cosf(cam->yaw),   sy_ = sinf(cam->yaw);
    float cp  = cosf(cam->pitch), sp  = sinf(cam->pitch);

    float cam_px = cam->dist * cy_ * cp;
    float cam_py = cam->dist * sp;
    float cam_pz = cam->dist * sy_ * cp;

    // Vector from camera to vertex
    float dx = v.x - cam_px;
    float dy = v.y - cam_py;
    float dz = v.z - cam_pz;

    // Camera basis vectors
    // Forward = normalize(origin - cam_pos) = (-cam_px, -cam_py, -cam_pz) / dist
    float fx = -cy_*cp, fy = -sp, fz = -sy_*cp;  // already unit length

    // Right = forward × world_up, normalised
    // world_up = (0,1,0)
    float rx =  fz, ry = 0.f, rz = -fx;  // cross(f, up): (fy*0-fz*1, fz*0-fx*0, fx*1-fy*0)
    // Actually: right = normalize(cross(forward, (0,1,0)))
    // cross(f, up) = (fy*0-fz*1, fz*0-fx*0, fx*1-fy*0) = (-fz, 0, fx)
    rx = -fz; ry = 0.f; rz = fx;
    float rlen = sqrtf(rx*rx+rz*rz);
    if (rlen < 1e-6f) { ProjVert p={-9999,-9999,1.f,0.f}; return p; }
    rx/=rlen; rz/=rlen;

    // Up = cross(right, forward)
    float ux = ry*fz - rz*fy;
    float uy = rz*fx - rx*fz;
    float uz = rx*fy - ry*fx;

    // Project vertex into camera space
    // cam_x = dot(right, d), cam_y = dot(up, d), cam_z = dot(-forward, d) = depth
    float cam_x = rx*dx + ry*dy + rz*dz;
    float cam_y = ux*dx + uy*dy + uz*dz;
    float cam_z = -(fx*dx + fy*dy + fz*dz);  // positive when in front of camera

    float near_p = 0.1f, far_p = 100.f;

    // cam_z is negative for in-front points (right-handed, -Z into scene)
    float depth = -cam_z;  // positive depth = distance from camera
    if (depth < near_p) {
        // Behind or on near plane
        ProjVert pv = {-9999, -9999, 1.f, 0.f};
        return pv;
    }

    // Perspective divide
    float inv_depth = 1.f / depth;
    float half_h = tanf(cam->fov * 0.5f);
    float aspect  = (float)cam->W / (float)cam->H;

    float ndcx = cam_x * inv_depth / (half_h * aspect);
    float ndcy = cam_y * inv_depth /  half_h;

    ProjVert pv;
    pv.z     = (depth - near_p) / (far_p - near_p);
    if (pv.z < 0.f) pv.z = 0.f;
    if (pv.z > 1.f) pv.z = 1.f;
    pv.inv_z = 1.0f / depth;   // reciprocal true camera depth (for perspective-correct interp)

    // NDC [-1,1] → screen pixels [0,W) × [0,H), Y flipped (screen Y down)
    pv.sx = (int)roundf((ndcx + 1.f) * 0.5f * (float)cam->W);
    pv.sy = (int)roundf((1.f - ndcy) * 0.5f * (float)cam->H);

    return pv;
}