/*
 * Self-playing Snake — userspace C (libc, no input)
 *
 * Algorithm:
 *   1. Pre-compute a Hamiltonian cycle over the entire grid using a
 *      boustrophedon (row-by-row zigzag) path that wraps at the edges.
 *   2. Assign every cell a "cycle index" 0..W*H-1.
 *   3. Each tick the head's cycle index advances.  Before moving, check
 *      whether we can skip forward (shortcut): a shortcut from head->next
 *      is safe when:
 *        a. next is adjacent to head, and
 *        b. next's cycle index is ahead of head's (mod cycle length), and
 *        c. the shortcut does not "jump over" the food (food must re
 * 
 
 in
 *           reachable), and
 *        d. next is not currently occupied by the snake body.
 *      We greedily pick the farthest safe shortcut.
 *   4. Render with ANSI escape codes via printf/putchar.
 *
 * Build:  cc -O2 -o snake main.c
 * Run:    ./snake
 */

#include <stdio.h>
//#include <unistd.h>     /* usleep */
#include "spi.h"

/* ── tuneable constants ─────────────────────────────────────────── */
#define W        20         /* grid width  (must be even) */
#define H        20         /* grid height (must be even) */
#define N        (W * H)   /* total cells                */

/* microseconds between frames — lower = faster */
#define FRAME_US 40000

/* ── ANSI helpers ────────────────────────────────────────────────── */

static void goto_rc(int r, int c)  { printf("\033[%d;%dH", r, c); }
static void clear_screen(void)     { printf("\033[2J");            }
static void hide_cursor(void)      { printf("\033[?25l");          }
static void show_cursor(void)      { printf("\033[?25h");          }
static void reset_color(void)      { printf("\033[0m");            }
static void color_green(void)      { printf("\033[32m");           }
static void color_yellow(void)     { printf("\033[33m");           }
static void color_red(void)        { printf("\033[31m");           }
static void color_cyan(void)       { printf("\033[36m");           }

/* ── grid coordinate helpers ─────────────────────────────────────── */

static inline int idx(int x, int y) { return y * W + x; }
static inline int cx(int i)         { return i % W;     }
static inline int cy(int i)         { return i / W;     }

/* ── Hamiltonian cycle ───────────────────────────────────────────── */
/*
 * Boustrophedon layout (even W, even H):
 *
 *   Phase 1 — zigzag through every row using columns 1..W-1:
 *     Even rows: col 1 -> W-1  (left to right)
 *     Odd  rows: col W-1 -> 1  (right to left)
 *
 *   Phase 2 — descend column 0 from row H-1 back to row 0,
 *             closing the cycle back to (col 1, row 0).
 *
 * cycle_order[k] = grid cell index of the k-th step in the cycle.
 * cycle_pos[cell] = k  such that  cycle_order[k] == cell.
 */
static int cycle_order[N];
static int cycle_pos[N];

static void build_hamiltonian(void)
{
    int k = 0;
    for (int y = 0; y < H; y++) {
        if (y % 2 == 0)
            for (int x = 1; x < W; x++)      cycle_order[k++] = idx(x, y);
        else
            for (int x = W - 1; x >= 1; x--) cycle_order[k++] = idx(x, y);
    }
    for (int y = H - 1; y >= 0; y--)         cycle_order[k++] = idx(0, y);

    for (int i = 0; i < N; i++)
        cycle_pos[cycle_order[i]] = i;
}

/* Steps forward on the cycle from from_k to to_k (result in 1..N). */
static inline int cycle_dist(int from_k, int to_k)
{
    int d = to_k - from_k;
    if (d <= 0) d += N;
    return d;
}

/* ── game state ──────────────────────────────────────────────────── */

#define MAXBODY N

static int body[MAXBODY]; /* circular buffer — occupied cell indices */
static int head;          /* body[] index of the head                */
static int tail;          /* body[] index of the tail                */
static int length;        /* current snake length                    */
static int food;          /* cell index of the food pellet           */
static int score;
static int game_over;

static int occupied[N];   /* 1 if that cell is part of the snake     */

/* LCG — good enough for food placement */
static unsigned int rng_state = 12345;
static unsigned int rng_next(void)
{
    rng_state = rng_state * 1664525u + 1013904223u;
    return rng_state;
}

static void place_food(void)
{
    /* random probe */
    for (int tries = N * 2; tries > 0; tries--) {
        int c = (int)(rng_next() % (unsigned int)N);
        if (!occupied[c] && c != body[head]) { food = c; return; }
    }
    /* linear fallback */
    for (int i = 0; i < N; i++) {
        if (!occupied[i]) { food = i; return; }
    }
    game_over = 1; /* board completely full */
}

/* Advance the head to cell; returns 1 if food was eaten. */
static int move_head(int cell)
{
    head = (head + 1) % MAXBODY;
    body[head] = cell;
    occupied[cell] = 1;
    length++;

    if (cell == food) {
        score++;
        return 1;
    }
    /* drop tail */
    occupied[body[tail]] = 0;
    tail = (tail + 1) % MAXBODY;
    length--;
    return 0;
}

/* ── AI: greedy shortcut on the Hamiltonian cycle ───────────────── */

/* Returns 1 if every cycle cell strictly between hk and hk+dist is free. */
static int intermediate_clear(int hk, int dist)
{
    for (int i = 1; i < dist; i++)
        if (occupied[cycle_order[(hk + i) % N]]) return 0;
    return 1;
}

static int get_next_cell(void)
{
    int hcell = body[head];
    int hk    = cycle_pos[hcell];
    int fk    = cycle_pos[food];

    static const int dx[4] = { 1, -1,  0, 0 };
    static const int dy[4] = { 0,  0,  1, -1 };

    int hx           = cx(hcell), hy = cy(hcell);
    int dist_to_food = cycle_dist(hk, fk);
    int cycle_next   = cycle_order[(hk + 1) % N];

    int best_cell = -1, best_dist = 0;

    for (int d = 0; d < 4; d++) {
        int nx = hx + dx[d], ny = hy + dy[d];
        if (nx < 0 || nx >= W || ny < 0 || ny >= H) continue;
        int nc = idx(nx, ny);
        if (occupied[nc]) continue;                         /* rule 1 */

        int nk   = cycle_pos[nc];
        int dist = cycle_dist(hk, nk);
        if (dist > dist_to_food) continue;                  /* rule 2 */
        if (dist > 1 && !intermediate_clear(hk, dist))      /* rule 3 */
            continue;

        if (dist > best_dist) { best_dist = dist; best_cell = nc; }
    }

    if (best_cell != -1) return best_cell;

    /* fallback: plain cycle step */
    if (!occupied[cycle_next]) return cycle_next;

    /* last resort: any free neighbour */
    for (int d = 0; d < 4; d++) {
        int nx = hx + dx[d], ny = hy + dy[d];
        if (nx < 0 || nx >= W || ny < 0 || ny >= H) continue;
        int nc = idx(nx, ny);
        if (!occupied[nc]) return nc;
    }

    game_over = 1;
    return hcell;
}

/* ── rendering ───────────────────────────────────────────────────── */

#define CELL_EMPTY  0
#define CELL_SNAKE  1
#define CELL_HEAD   2
#define CELL_FOOD   3

static int display[N];

static void draw_cell(int cell, int type)
{
    goto_rc(cy(cell) + 2, cx(cell) * 2 + 2);
    switch (type) {
        case CELL_HEAD:  color_cyan();   printf("@@"); break;
        case CELL_SNAKE: color_green();  printf("##"); break;
        case CELL_FOOD:  color_red();    printf("**"); break;
        default:         reset_color();  printf("  "); break;
    }
    reset_color();
}

static void draw_border(void)
{
    color_yellow();
    goto_rc(1, 1);
    for (int x = 0; x < W * 2 + 2; x++) putchar('#');

    for (int y = 0; y < H; y++) {
        goto_rc(y + 2, 1);        putchar('#');
        goto_rc(y + 2, W * 2 + 2); putchar('#');
    }

    goto_rc(H + 2, 1);
    for (int x = 0; x < W * 2 + 2; x++) putchar('#');
    reset_color();
}

static void draw_score(void)
{
    goto_rc(H + 3, 1);
    printf("Score: %d   Length: %d        ", score, length);
}

static void full_render(void)
{
    for (int i = 0; i < N; i++) {
        int t;
        if      (i == body[head]) t = CELL_HEAD;
        else if (occupied[i])     t = CELL_SNAKE;
        else if (i == food)       t = CELL_FOOD;
        else                      t = CELL_EMPTY;
        draw_cell(i, t);
        display[i] = t;
    }
    draw_score();
    fflush(stdout);
}

static void incremental_render(int old_tail, int new_head,
                                int food_changed, int old_food)
{
    /* erase vacated tail */
    if (display[old_tail] != CELL_EMPTY) {
        draw_cell(old_tail, CELL_EMPTY);
        display[old_tail] = CELL_EMPTY;
    }
    /* previous head is now body */
    int prev_head = body[(head - 1 + MAXBODY) % MAXBODY];
    if (display[prev_head] != CELL_SNAKE) {
        draw_cell(prev_head, CELL_SNAKE);
        display[prev_head] = CELL_SNAKE;
    }
    /* new head */
    draw_cell(new_head, CELL_HEAD);
    display[new_head] = CELL_HEAD;

    if (food_changed) {
        draw_cell(old_food, CELL_EMPTY);
        display[old_food] = CELL_EMPTY;
        draw_cell(food, CELL_FOOD);
        display[food] = CELL_FOOD;
    }

    draw_score();
    fflush(stdout);
}

/* ── main ────────────────────────────────────────────────────────── */

int main(void)
{
    spi_init();
    printf("Hello World!\n");
    hide_cursor();
    clear_screen();
    fflush(stdout);

    build_hamiltonian();

    /* initialise snake: length 3 at top-left moving right */
    head = 2; tail = 0; length = 3;
    for (int i = 0; i < N; i++) { occupied[i] = 0; display[i] = CELL_EMPTY; }
    body[0] = idx(0, 0); body[1] = idx(1, 0); body[2] = idx(2, 0);
    occupied[idx(0,0)] = occupied[idx(1,0)] = occupied[idx(2,0)] = 1;

    score = 0; game_over = 0;

    food = idx(W / 2, H / 2);
    display[food] = CELL_FOOD;

    draw_border();
    full_render();

    while (!game_over) {
        //usleep(FRAME_US);

        int next = get_next_cell();
        if (game_over) break;

        int old_tail  = body[tail];
        int old_food  = food;
        int food_changed = 0;

        if (move_head(next)) {
            food_changed = 1;
            if (length < N) place_food();
            else            game_over = 1; /* perfect — board full */
        }

        incremental_render(old_tail, next, food_changed, old_food);
    }

    goto_rc(H + 4, 1);
    if (length >= N) {
        color_green();
        printf("*** YOU WIN — perfect score! ***\n");
    } else {
        color_red();
        printf("GAME OVER\n");
    }
    reset_color();
    printf("\n");
    show_cursor();
    fflush(stdout);

    return 0;
}