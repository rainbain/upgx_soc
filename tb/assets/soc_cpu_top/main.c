/*
 * Self-playing Snake — bare-metal C (no libc, no input)
 *
 * Algorithm:
 *   1. Pre-compute a Hamiltonian cycle over the entire grid using a
 *      boustrophedon (row-by-row zigzag) path that wraps at the edges.
 *   2. Assign every cell a "cycle index" 0..W*H-1.
 *   3. Each tick the head's cycle index advances.  Before moving, check
 *      whether we can skip forward (shortcut): a shortcut from head→next
 *      is safe when:
 *        a. next is adjacent to head, and
 *        b. next's cycle index is ahead of head's (mod cycle length), and
 *        c. the shortcut does not "jump over" the food (food must remain
 *           reachable), and
 *        d. next is not currently occupied by the snake body.
 *      We greedily pick the farthest safe shortcut.
 *   4. Render with ANSI escape codes written through the UART puts().
 */

#define UART ((volatile unsigned int *)(0x80000000<<2))
#define STOP ((volatile unsigned int *)(0x80000200<<2))

// runtime.c
// Minimal compiler runtime helpers for RV32I without libgcc/compiler-rt

typedef unsigned int u32;
typedef int s32;

// Unsigned divide
static u32 udiv32(u32 n, u32 d)
{
    if (d == 0)
        return 0;

    u32 q = 0;
    u32 r = 0;

    for (int i = 31; i >= 0; --i) {
        r <<= 1;
        r |= (n >> i) & 1u;

        if (r >= d) {
            r -= d;
            q |= 1u << i;
        }
    }

    return q;
}

// Unsigned modulo
static u32 umod32(u32 n, u32 d)
{
    if (d == 0)
        return 0;

    u32 r = 0;

    for (int i = 31; i >= 0; --i) {
        r <<= 1;
        r |= (n >> i) & 1u;

        if (r >= d)
            r -= d;
    }

    return r;
}

u32 __udivsi3(u32 a, u32 b)
{
    return udiv32(a, b);
}

u32 __umodsi3(u32 a, u32 b)
{
    return umod32(a, b);
}

s32 __divsi3(s32 a, s32 b)
{
    if (b == 0)
        return 0;

    int neg = 0;

    u32 ua;
    u32 ub;

    if (a < 0) {
        ua = (u32)(-a);
        neg ^= 1;
    } else {
        ua = (u32)a;
    }

    if (b < 0) {
        ub = (u32)(-b);
        neg ^= 1;
    } else {
        ub = (u32)b;
    }

    u32 q = udiv32(ua, ub);

    return neg ? -(s32)q : (s32)q;
}

s32 __modsi3(s32 a, s32 b)
{
    if (b == 0)
        return 0;

    int neg = 0;

    u32 ua;
    u32 ub;

    if (a < 0) {
        ua = (u32)(-a);
        neg = 1;
    } else {
        ua = (u32)a;
    }

    if (b < 0)
        ub = (u32)(-b);
    else
        ub = (u32)b;

    u32 r = umod32(ua, ub);

    return neg ? -(s32)r : (s32)r;
}

/* ── tuneable constants ─────────────────────────────────────────── */
#define W       20          /* grid width  (must be even) */
#define H       20          /* grid height (must be even) */
#define N       (W * H)    /* total cells                */

/* delay iterations between frames — tune for your sim speed */
#define DELAY   120

/* ── tiny string / number helpers (no libc) ─────────────────────── */

static void uart_char(char c)
{
    *UART = (unsigned int)c;
}

static void puts_uart(const char *s)
{
    while (*s) { uart_char(*s++); }
}

/* print a non-negative integer */
static void put_int(int v)
{
    char buf[12];
    int  i = 10;
    buf[11] = '\0';
    buf[10] = '\0';
    if (v == 0) { uart_char('0'); return; }
    while (v > 0 && i >= 0) { buf[i--] = '0' + (v % 10); v /= 10; }
    puts_uart(buf + i + 1);
}

static void delay(void)
{
}

/* ── ANSI helpers ────────────────────────────────────────────────── */

/* move cursor to 1-based (row, col) */
static void goto_rc(int r, int c)
{
    puts_uart("\033[");
    put_int(r);
    uart_char(';');
    put_int(c);
    uart_char('H');
}

static void clear_screen(void) { puts_uart("\033[2J"); }
static void hide_cursor(void)  { puts_uart("\033[?25l"); }
static void reset_color(void)  { puts_uart("\033[0m"); }
static void color_green(void)  { puts_uart("\033[32m"); }
static void color_yellow(void) { puts_uart("\033[33m"); }
static void color_red(void)    { puts_uart("\033[31m"); }
static void color_cyan(void)   { puts_uart("\033[36m"); }

/* ── grid coordinate helpers ─────────────────────────────────────── */

static inline int  idx(int x, int y) { return y * W + x; }
static inline int  cx(int i)         { return i % W; }
static inline int  cy(int i)         { return i / W; }

/* ── Hamiltonian cycle ───────────────────────────────────────────── */
/*
 * Boustrophedon layout (even W, even H):
 *
 *   Row 0 (top):   col 0 → W-1  (left to right)
 *   Row 1:         col W-1 → 0  (right to left)
 *   …
 *   Last row:      col 0 → W-1 or W-1 → 0
 *
 * The right edge connects row r to row r+1 going down,
 * and the left edge connects the last row back to row 0 via col 0.
 *
 * cycle_order[k] = grid cell index that is the k-th cell in the cycle.
 * cycle_pos[cell] = k such that cycle_order[k] == cell.
 */

static int cycle_order[N];   /* k → cell */
static int cycle_pos[N];     /* cell → k */

static void build_hamiltonian(void)
{
    /*
     * Valid Hamiltonian CYCLE for an even-W × even-H grid.
     *
     * Phase 1 — snake through every row using columns 1..W-1:
     *   Even rows: col 1 → W-1  (left to right)
     *   Odd  rows: col W-1 → 1  (right to left)
     *
     * Phase 2 — descend column 0 from row H-1 back to row 0.
     *
     * Seam checks:
     *   End of each row connects to start of next via the rightmost col — adjacent ✓
     *   End of last row (col 1, row H-1) → (col 0, row H-1)           — adjacent ✓
     *   Column 0 descent: each row to the one above                    — adjacent ✓
     *   (col 0, row 0) → cycle_order[0] = (col 1, row 0)              — adjacent ✓  CYCLE CLOSED
     */
    int k = 0;
    for (int y = 0; y < H; y++) {
        if (y % 2 == 0) {
            for (int x = 1; x < W; x++)
                cycle_order[k++] = idx(x, y);
        } else {
            for (int x = W - 1; x >= 1; x--)
                cycle_order[k++] = idx(x, y);
        }
    }
    /* column 0, bottom to top */
    for (int y = H - 1; y >= 0; y--)
        cycle_order[k++] = idx(0, y);

    for (int i = 0; i < N; i++)
        cycle_pos[cycle_order[i]] = i;
}

/* distance ahead of `from` to reach `to` on the cycle (1..N) */
static inline int cycle_dist(int from_k, int to_k)
{
    int d = to_k - from_k;
    if (d <= 0) d += N;
    return d;
}

/* ── game state ──────────────────────────────────────────────────── */

/*
 * Snake body stored as a circular buffer of cell indices.
 * body[tail..head] (mod MAXBODY) are occupied cells.
 */
#define MAXBODY N

static int  body[MAXBODY];   /* circular buffer of occupied cells */
static int  head;            /* index into body[] of head          */
static int  tail;            /* index into body[] of tail          */
static int  length;          /* current snake length               */
static int  food;            /* cell index of food                 */
static int  score;
static int  game_over;

/* cell occupation bitmap — 1 if snake body occupies the cell */
static int  occupied[N];

/* simple LCG for food placement */
static unsigned int rng_state = 12345;
static unsigned int rng_next(void)
{
    rng_state = rng_state * 1664525u + 1013904223u;
    return rng_state;
}

static void place_food(void)
{
    /* find a free cell */
    int tries = N * 2;
    while (tries-- > 0) {
        int c = (int)(rng_next() % (unsigned int)N);
        if (!occupied[c] && c != body[head]) {
            food = c;
            return;
        }
    }
    /* fallback: linear scan */
    for (int i = 0; i < N; i++) {
        if (!occupied[i]) { food = i; return; }
    }
    game_over = 1; /* board full — won! */
}

/* push a new head cell; returns 1 if food eaten */
static int move_head(int cell)
{
    head = (head + 1) % MAXBODY;
    body[head] = cell;
    occupied[cell] = 1;
    length++;

    if (cell == food) {
        score++;
        return 1; /* eaten */
    } else {
        /* remove tail */
        occupied[body[tail]] = 0;
        tail = (tail + 1) % MAXBODY;
        length--;
        return 0;
    }
}

/* ── AI: shortcut on the Hamiltonian cycle ───────────────────────── */

/* Check if all cycle positions strictly between hk and nk (going forward)
   are free of snake body. dist = cycle_dist(hk, nk). */
static int intermediate_clear(int hk, int dist)
{
    for (int i = 1; i < dist; i++) {
        int k = (hk + i) % N;
        if (occupied[cycle_order[k]]) return 0;
    }
    return 1;
}

static int get_next_cell(void)
{
    int hcell = body[head];
    int hk    = cycle_pos[hcell];
    int fk    = cycle_pos[food];

    /*
     * Shortcut strategy — find the farthest safe shortcut:
     *
     *   A move to neighbour nc at cycle index nk (distance dist from head) is
     *   a valid shortcut when ALL of these hold:
     *
     *   1. nc is not currently occupied by the snake body.
     *   2. dist <= cycle_dist(hk, fk): we don't skip past the food on the
     *      cycle (food must remain reachable without a full lap first).
     *   3. All cycle cells strictly between hk and nk are currently FREE.
     *      Skipping an occupied cell means the snake body "fences off" a
     *      region of the cycle that the head can no longer reach in order —
     *      this is what causes dead-ends in practice.
     *
     *   Among all valid candidates, pick the one with the greatest dist
     *   (greedy shortcut = maximum path compression per step).
     *
     *   If no shortcut qualifies, fall back to the plain cycle-next cell.
     *   The Hamiltonian cycle guarantees a safe path exists as long as
     *   cycle_next is free, which it always is when no shortcuts have been
     *   taken.  If even cycle_next is blocked (shouldn't happen), try any
     *   free neighbour as a last resort.
     */

    static const int dx[4] = {1, -1, 0,  0};
    static const int dy[4] = {0,  0, 1, -1};

    int hx = cx(hcell), hy = cy(hcell);
    int dist_to_food    = cycle_dist(hk, fk);
    int cycle_next_cell = cycle_order[(hk + 1) % N];

    int best_cell = -1;
    int best_dist = 0;

    for (int d = 0; d < 4; d++) {
        int nx = hx + dx[d];
        int ny = hy + dy[d];
        if (nx < 0 || nx >= W || ny < 0 || ny >= H) continue;
        int nc = idx(nx, ny);
        if (occupied[nc]) continue;                          /* rule 1 */

        int nk   = cycle_pos[nc];
        int dist = cycle_dist(hk, nk);

        if (dist > dist_to_food) continue;                  /* rule 2 */
        if (dist > 1 && !intermediate_clear(hk, dist)) /* rule 3 */
            continue;

        if (dist > best_dist) {
            best_dist = dist;
            best_cell = nc;
        }
    }

    if (best_cell == -1) {
        /* Fall back: pure cycle traversal */
        if (!occupied[cycle_next_cell]) return cycle_next_cell;
        /* Last resort: any free neighbour */
        for (int d = 0; d < 4; d++) {
            int nx = hx + dx[d];
            int ny = hy + dy[d];
            if (nx < 0 || nx >= W || ny < 0 || ny >= H) continue;
            int nc = idx(nx, ny);
            if (!occupied[nc]) return nc;
        }
        game_over = 1;
        return hcell;
    }
    return best_cell;
}

/* ── rendering ───────────────────────────────────────────────────── */

/* We track what was drawn last frame to avoid full redraws. */

#define CELL_EMPTY  0
#define CELL_SNAKE  1
#define CELL_HEAD   2
#define CELL_FOOD   3

static int display[N];   /* what we drew last frame */

static void draw_cell(int cell, int type)
{
    int r = cy(cell) + 2;   /* +2: row 1 is border, row 2 starts grid */
    int c = cx(cell) * 2 + 2; /* *2: each cell is 2 chars wide */
    goto_rc(r, c);
    switch (type) {
        case CELL_HEAD:
            color_cyan();
            puts_uart("@@");
            break;
        case CELL_SNAKE:
            color_green();
            puts_uart("##");
            break;
        case CELL_FOOD:
            color_red();
            puts_uart("**");
            break;
        default:
            reset_color();
            puts_uart("  ");
            break;
    }
    reset_color();
}

static void draw_border(void)
{
    /* top */
    goto_rc(1, 1);
    color_yellow();
    for (int x = 0; x < W * 2 + 2; x++) uart_char('#');
    puts_uart("\n");

    /* sides */
    for (int y = 0; y < H; y++) {
        goto_rc(y + 2, 1);
        puts_uart("#");
        goto_rc(y + 2, W * 2 + 2);
        puts_uart("#\n");
    }

    /* bottom */
    goto_rc(H + 2, 1);
    for (int x = 0; x < W * 2 + 2; x++) uart_char('#');
    puts_uart("\n");
    reset_color();
}

static void draw_score(void)
{
    goto_rc(H + 3, 1);
    puts_uart("Score: ");
    put_int(score);
    puts_uart("   Length: ");
    put_int(length);
    puts_uart("        \n");
}

static void full_render(void)
{
    /* draw every cell */
    for (int i = 0; i < N; i++) {
        int t;
        if (i == body[head])         t = CELL_HEAD;
        else if (occupied[i])        t = CELL_SNAKE;
        else if (i == food)          t = CELL_FOOD;
        else                         t = CELL_EMPTY;
        draw_cell(i, t);
        display[i] = t;
    }
    draw_score();
}

static void incremental_render(int old_tail, int new_head, int food_changed,
                                int old_food)
{
    /* erase old tail */
    if (display[old_tail] != CELL_EMPTY) {
        draw_cell(old_tail, CELL_EMPTY);
        display[old_tail] = CELL_EMPTY;
    }
    /* old head is now body */
    int prev_head = body[(head - 1 + MAXBODY) % MAXBODY];
    if (display[prev_head] != CELL_SNAKE) {
        draw_cell(prev_head, CELL_SNAKE);
        display[prev_head] = CELL_SNAKE;
    }
    /* new head */
    draw_cell(new_head, CELL_HEAD);
    display[new_head] = CELL_HEAD;

    /* food */
    if (food_changed) {
        draw_cell(old_food, CELL_EMPTY);
        display[old_food] = CELL_EMPTY;
        draw_cell(food, CELL_FOOD);
        display[food] = CELL_FOOD;
    }
    draw_score();
}

/* ── main ────────────────────────────────────────────────────────── */

int main(void)
{
    hide_cursor();
    clear_screen();

    build_hamiltonian();

    /* initialise snake: length 3 starting at top-left moving right */
    head = 2; tail = 0;
    length = 3;
    for (int i = 0; i < N; i++) { occupied[i] = 0; display[i] = CELL_EMPTY; }
    body[0] = idx(0, 0);
    body[1] = idx(1, 0);
    body[2] = idx(2, 0);
    occupied[idx(0,0)] = 1;
    occupied[idx(1,0)] = 1;
    occupied[idx(2,0)] = 1;

    score    = 0;
    game_over = 0;

    /* place initial food */
    food = idx(W/2, H/2);
    display[food] = CELL_FOOD;

    draw_border();
    full_render();

    while (!game_over) {
        delay();

        int next = get_next_cell();
        if (game_over) break;

        int old_tail_cell = body[tail];
        int old_food      = food;
        int food_changed  = 0;

        int ate = move_head(next);
        if (ate) {
            food_changed = 1;
            if (length < N) place_food();
            else            game_over = 1; /* won! */
        }

        incremental_render(old_tail_cell, next, food_changed, old_food);
    }

    /* game over message */
    goto_rc(H + 4, 1);
    if (length >= N) {
        color_green();
        puts_uart("*** YOU WIN — perfect score! ***\n");
    } else {
        color_red();
        puts_uart("GAME OVER\n");
    }
    reset_color();
    puts_uart("\n");

    *STOP = 1;
    while (1) {}
    return 0;
}