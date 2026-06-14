// ─────────────────────────────────────────────────────────────────────────────
//  obj.h  —  Minimal OBJ loader and 3D scene
// ─────────────────────────────────────────────────────────────────────────────
#pragma once
#include <stdint.h>

// ── 3D types ──────────────────────────────────────────────────────────────────
typedef struct { float x, y, z; } Vec3;

typedef struct {
    int a, b, c;   // indices into verts[] (0-based)
} Face;

typedef struct {
    Vec3  *verts;    // 3D vertex positions
    Face  *faces;    // triangulated faces (quads split to 2 tris on load)
    int    nv, nf;
    char   path[256];
} Mesh;

// Load a .obj file.  Returns 1 on success, 0 on error.
// Only reads vertex positions and faces (ignores normals, UVs, materials).
// Quads are split into two triangles.
int  mesh_load(Mesh *m, const char *path);
void mesh_free(Mesh *m);

// Generate a built-in test mesh (cube + two spheres) so the viewer works
// without an external file.
void mesh_make_test(Mesh *m);

// ── Projected vertex (screen + depth) ────────────────────────────────────────
typedef struct {
    int   sx, sy;   // screen pixel (integer, for rasterizer)
    float z;        // linear depth [0,1] for Z-buffer comparison
    float inv_z;    // 1.0 / cam_depth  (for perspective-correct interpolation)
} ProjVert;

// ── Camera / projection ───────────────────────────────────────────────────────
typedef struct {
    float yaw, pitch;   // orbit angles (radians)
    float dist;         // distance from origin
    float fov;          // vertical field of view (radians)
    int   W, H;         // viewport size
} Camera;

// Project a 3D point → screen pixel + depth.
// z is linearised to [0,1]: 0=near plane, 1=far plane.
ProjVert cam_project(const Camera *cam, Vec3 v);