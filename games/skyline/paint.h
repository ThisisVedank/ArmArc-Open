// Integer BGRX pixel primitives for the Windows game. Coordinates use half-open bounds.
typedef unsigned int Color;
enum { WIDTH = 400, HEIGHT = 225, HORIZON = 88, PAN = WIDTH + 160 };
static Color pixels[WIDTH * HEIGHT];
static Color skyline[PAN * HORIZON];

static int min2(int a, int b) { return a < b ? a : b; }
static int max2(int a, int b) { return a > b ? a : b; }
static int clamp(int v, int lo, int hi) { return max2(lo, min2(v, hi)); }
static int magnitude(int v) { return v < 0 ? -v : v; }

static Color tint(Color a, Color b, unsigned int n) {
    unsigned int k = 256 - n;
    unsigned int rb = (((a & 0xff00ffu) * k + (b & 0xff00ffu) * n) >> 8) & 0xff00ffu;
    unsigned int g = (((a & 0x00ff00u) * k + (b & 0x00ff00u) * n) >> 8) & 0x00ff00u;
    return 0xff000000u | rb | g;
}

static void dot(int x, int y, Color c) {
    if ((unsigned)x < WIDTH && (unsigned)y < HEIGHT) pixels[y * WIDTH + x] = c | 0xff000000u;
}

static void span(int x, int y, int right, Color c) {
    if ((unsigned)y >= HEIGHT) return;
    x = max2(x, 0);
    right = min2(right, WIDTH);
    for (int i = x; i < right; i++) pixels[y * WIDTH + i] = c | 0xff000000u;
}

static void box(int x, int y, int w, int h, Color c) {
    if (w <= 0 || h <= 0) return;
    int y1 = min2(y + h, HEIGHT);
    for (int j = max2(y, 0); j < y1; j++) span(x, j, x + w, c);
}


// 5 by 7 display letterforms designed for the in-game dashboard.
static const unsigned char font[][7] = {
    {14,17,17,31,17,17,17}, {30,17,17,30,17,17,30},
    {15,16,16,16,16,16,15}, {30,17,17,17,17,17,30},
    {31,16,16,30,16,16,31}, {31,16,16,30,16,16,16},
    {15,16,16,23,17,17,15}, {17,17,17,31,17,17,17},
    {31,4,4,4,4,4,31}, {7,2,2,2,2,18,12},
    {17,18,20,24,20,18,17}, {16,16,16,16,16,16,31},
    {17,27,21,21,17,17,17}, {17,25,25,21,19,19,17},
    {14,17,17,17,17,17,14}, {30,17,17,30,16,16,16},
    {14,17,17,17,21,18,13}, {30,17,17,30,20,18,17},
    {15,16,16,14,1,1,30}, {31,4,4,4,4,4,4},
    {17,17,17,17,17,17,14}, {17,17,17,17,17,10,4},
    {17,17,17,21,21,21,10}, {17,17,10,4,10,17,17},
    {17,17,10,4,4,4,4}, {31,1,2,4,8,16,31},
    {14,17,19,21,25,17,14}, {4,12,4,4,4,4,14},
    {30,1,1,14,16,16,31}, {30,1,1,14,1,1,30},
    {2,6,10,18,31,2,2}, {31,16,16,30,1,1,30},
    {14,16,16,30,17,17,14}, {31,1,2,4,8,8,8},
    {14,17,17,14,17,17,14}, {14,17,17,15,1,1,14},
    {1,1,2,4,8,16,16}, {0,0,0,31,0,0,0},
    {0,0,0,0,0,6,6}, {0,4,0,0,0,4,0},
    {0,4,4,31,4,4,0}, {16,8,4,2,4,8,16},
    {1,2,4,8,4,2,1}, {0,0,0,0,0,0,0}
};

static int glyph(unsigned char c) {
    if (c >= 'A' && c <= 'Z') return c - 'A';
    if (c >= '0' && c <= '9') return c - '0' + 26;
    if (c == '/') return 36;
    if (c == '-') return 37;
    if (c == '.') return 38;
    if (c == ':') return 39;
    if (c == '+') return 40;
    if (c == '>') return 41;
    if (c == '<') return 42;
    return 43;
}

static void letter(int x, int y, int scale, int ch, Color c) {
    for (int j = 0; j < 7; j++) {
        int row = font[ch][j];
        for (int i = 0; i < 5; i++) {
            if ((row & (16 >> i)) != 0) box(x + scale * i, y + scale * j, scale, scale, c);
        }
    }
}

static void text(int x, int y, int scale, const char *s, Color c) {
    for (; *s; s++, x += 6 * scale) letter(x, y, scale, glyph((unsigned char)*s), c);
}

static void centered(int y, int scale, const char *s, Color c) {
    int len = 0;
    while (s[len]) len++;
    text((WIDTH - (6 * len - 1) * scale) / 2, y, scale, s, c);
}

static void number(int x, int y, int scale, unsigned n, int digits, Color c) {
    for (int i = digits - 1; i >= 0; i--) {
        letter(x + i * scale * 6, y, scale, 26 + (int)(n % 10), c);
        n /= 10;
    }
}

static void badge(int x, int y, int width, int height, Color c) {
    for (int j = 0; j < height; j++) {
        int shift = (height - j) / 3;
        span(x + shift, y + j, x + width + shift, c);
    }
}

static void logo_word(int x, int y, const char *s, Color top, Color bottom) {
    for (int layer = 0; layer < 3; layer++) {
        int offset = x;
        for (int n = 0; s[n]; n++, offset += 29) {
            int ch = glyph((unsigned char)s[n]);
            for (int j = 0; j < 35; j++) {
                Color ink = tint(top, bottom, (unsigned int)(j * 7));
                if (j == 16) ink = 0xfffcf7;
                int row = font[ch][j / 5];
                int sx = offset + (34 - j) / 4;
                for (int k = 0; k < 5; k++, sx += 5) {
                    if ((row & (16 >> k)) == 0) continue;
                    if (layer == 0) box(sx - 2, y + j, 12, 8, 0x160e37);
                    if (layer == 1) span(sx - 1, y + j + 3, sx + 7, 0x98276f);
                    if (layer == 2) span(sx, y + j, sx + 7, ink);
                }
            }
        }
    }
}
