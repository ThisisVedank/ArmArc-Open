// The camera looks down a bending three-lane road. Lengths are in centimetres.
// y = horizon + focal_length * camera_height / depth, with a 240 pixel lens.
enum { FOCAL = 240, CAMERA = 270, PLAYER_Z = 600, AXLE = FOCAL * CAMERA / PLAYER_Z };
static int inverse_depth[HEIGHT - HORIZON];
static int road_x[HEIGHT - HORIZON];
static int sunx;

static int wave(int t) {
    unsigned u = (unsigned int)t & 511;
    int a = (int)(u & 255);
    int v = a * (256 - a);
    return u < 256 ? v : -v;
}

static int middle(int position) {
    // Interpolation keeps a moving camera smooth between curve samples.
    int a = position / 128 + 67, b = position / 64 + 181;
    int first = wave(a) + (wave(a + 1) - wave(a)) * (position & 127) / 128;
    int second = wave(b) + (wave(b + 1) - wave(b)) * (position & 63) / 64;
    return first / 8 + second / 32;
}

static unsigned seed;
static unsigned random_word(void) {
    seed = seed * 1664525u + 1013904223u;
    return seed >> 8;
}

static void skybox(int x, int y, int w, int h, Color c) {
    int right = min2(x + w, PAN), bottom = min2(y + h, HORIZON);
    for (int j = max2(y, 0); j < bottom; j++) {
        for (int i = max2(x, 0); i < right; i++) skyline[j * PAN + i] = c | 0xff000000u;
    }
}

enum { SOLAR_X = 351, SOLAR_Y = 52 };

static void prepare_sky(void) {
    seed = 117;
    for (int q = 1; q < HEIGHT - HORIZON; q++) inverse_depth[q] = FOCAL * CAMERA / q;
    for (int y = 0; y < HORIZON; y++) {
        Color sky;
        if (y < 30) sky = tint(0x201547, 0x684497, (unsigned int)(y * 8));
        else if (y < 58) sky = tint(0x684497, 0xf26c9e, (unsigned int)((y - 30) * 9));
        else sky = tint(0xf26c9e, 0xffcc80, (unsigned int)((y - 58) * 8));
        skybox(0, y, PAN, 1, sky);
        for (int i = -78; i <= 78; i++) {
            int r2 = i * i + (y - SOLAR_Y) * (y - SOLAR_Y);
            int glow = max2(0, 125 - r2 / 45);
            Color base = tint(sky, 0xff9362, (unsigned int)glow);
            if (r2 < 32 * 32 && (y < 45 || (y % 6) >= (y - 38) / 11)) {
                base = tint(0xfffaad, 0xff6267, (unsigned int)((y - 20) * 4));
            }
            skybox(SOLAR_X + i, y, 1, 1, base);
        }
    }
    for (int i = 0; i < 145; i++) {
        int x = (int)random_word() % PAN, y = (int)random_word() % 42;
        if (magnitude(x - SOLAR_X) < 36) continue;
        skybox(x, y, 1, 1, i % 5 ? 0xa788ce : 0xffefa8);
        if (i % 21 == 0) {
            skybox(x - 1, y, 3, 1, 0xffefa8);
            skybox(x, y - 1, 1, 3, 0xffefa8);
        }
    }
    for (int n = 0; n < 19; n++) {
        int x = (int)random_word() % PAN, y = 33 + (int)random_word() % 37;
        if (magnitude(x - SOLAR_X) < 43) continue;
        int w = 12 + (int)(random_word() & 63);
        skybox(x, y, w, 1, 0xed89a3);
        skybox(x + 8, y - 1, w / 3, 1, 0xffaaa1);
    }

    // Two mountain spines below a banded sunset.
    for (int i = 0; i < PAN; i++) {
        int peak = 63 + wave(i * 6) / 2400 + wave(i * 2 + 37) / 2100 + wave(i * 24) / 8200;
        int edge = 72 + wave(i * 8 + 94) / 3600 + wave(i * 21 + 20) / 6400;
        skybox(i, peak, 1, HORIZON, 0xab558d);
        skybox(i, peak, 1, 2, 0xdf6f97);
        skybox(i, edge, 1, HORIZON, 0x704381);
    }

    // Distant towers frame the water without covering the setting sun.
    for (int layer = 0; layer < 2; layer++) {
        for (int x = -8; x < PAN;) {
            int w = 5 + (int)(random_word() % 12);
            int density = clamp(magnitude(x - SOLAR_X) - 18, 0, 105);
            int h = 3 + (int)(random_word() % (unsigned)(8 + density / 3));
            int top = HORIZON - h;
            if (layer == 0) top -= 6;
            Color wall = layer ? 0x261c4a : 0x493165;
            Color rim = layer ? 0x472a67 : 0x663775;
            skybox(x, top, w, h + 6, wall);
            skybox(x + 2, top - 3, w / 2, 3, wall);
            skybox(x + w - 3, top, 3, h, rim);
            if (h > 29) {
                skybox(x + w / 2, top - 12, 1, 10, wall);
                skybox(x + w / 2, top - 13, 1, 1, 0xff6677);
            }
            for (int y = top + 2; y < HORIZON - 1; y += 3) {
                for (int k = 2; k < w - 2; k += 3) {
                    unsigned lights = random_word() & 15;
                    if (lights < 5) skybox(x + k, y, 2, 1, lights < 2 ? 0xf4a37c : 0x8c60b2);
                }
            }
            if (layer && h > 23) skybox(x + w - 1, top, 1, h / 2, (w & 1) ? 0x60d7fa : 0xfa5685);
            x += w + (int)(random_word() & 3);
        }
    }
    skybox(0, HORIZON - 2, PAN, 2, 0x251944);
    for (int i = 0; i < 85; i++) skybox((int)random_word() % PAN, HORIZON - 2, 2, 1, 0xffba78);
}

static void palm_tree(int x, int y, int h, int side) {
    // A bowed trunk and jagged, drooping fronds.
    int top = y - h;
    int width = 1 + h / 19;
    int tip = x - side * h / 7;
    int pontoon = h / 5;
    box(x - pontoon, y - 1, 2 * pontoon + 1, 1 + h / 18, 0x1b193c);
    box(x - pontoon + 1, y - 2, 2 * pontoon - 1, 1, 0xce7196);
    box(x - pontoon + 2, y + 1 + h / 18, 2 * pontoon - 4, 1, 0xb46aa7);
    box(x - pontoon / 2, y + 3 + h / 18, pontoon, 1, 0x764c95);
    for (int i = 0; i < h; i++) {
        int slant = i * i / (7 * h);
        int a = x - side * slant;
        box(a - width / 2, y - i, width, 1, 0x191439);
        dot(a - side * width / 2, y - i, (i & 7) ? 0x7e3b67 : 0xff6381);
    }
    for (int j = 0; j < 8; j++) {
        int sign = (j & 1) ? 1 : -1;
        int kind = j / 2;
        int w = max2(3, h * (kind + 3) / 13);
        for (int i = 0; i < w; i++) {
            int k = i * 64 / w;
            int a = tip + sign * i;
            int rise = (k * (76 - k) / 64 + k * (2 - kind) / 4) * h / 96;
            int len = (64 - k) * h / 530 + 1;
            if ((i + kind) % 5 == 0) len = len / 2 + 1;
            box(a, top - rise, 1, len, 0x191334);
            dot(a, top - rise, 0x442453);
        }
    }
}

static void coastal_road(int distance, int px, int clock) {
    int anchor = middle(distance + PLAYER_Z);
    int heading = (middle(distance + 1800) - anchor) / 5;
    int camera_x = anchor + px / 3;
    int offset = clamp(80 + heading + px / 42, 0, PAN - WIDTH);
    sunx = SOLAR_X - offset;
    for (int y = 0; y < HORIZON; y++) {
        for (int x = 0; x < WIDTH; x++) pixels[y * WIDTH + x] = skyline[y * PAN + x + offset];
    }
    for (int q = 0; q < HEIGHT - HORIZON; q++) {
        int y = HORIZON + q;
        int z = inverse_depth[q];
        int at = distance + z;
        int mid = WIDTH / 2 + (middle(at) - camera_x) * q / CAMERA - heading * (AXLE - q) / AXLE;
        road_x[q] = mid;
        int half = 11 * q / 6;
        int l = mid - half, r = mid + half;
        int w = q / 10 + 1;
        int water_width = q / 4 + 4;
        Color water = tint(0x8c579c, 0x101745, (unsigned int)(min2(125, q) * 2));
        span(0, y, WIDTH, water);
        span(sunx - water_width, y, sunx + water_width, (q % 3) ? 0xed818b : 0xd56699);
        for (int j = 0; j < 6; j++) {
            unsigned v = (unsigned)(q * 39 + clock / 8 + j * j * 461);
            int start = (int)((v ^ (v >> 4)) % WIDTH);
            span(start, y, start + 4 + (int)(v & 15), y & 2 ? 0x7358a0 : 0x5a4890);
        }
        if (!q) continue;
        Color asphalt = ((at / 380) & 1) ? 0x34244e : 0x30224a;
        if (q < 13) asphalt = tint(0x9576af, asphalt, (unsigned int)(q * 19));
        span(l - w * 2, y, r + w * 2, 0x21153e);
        span(l - w, y, r + w, ((at / 190) & 1) ? 0x71faff : 0x1680ae);
        span(l, y, r, asphalt);
        int lane = q * 5 / 9, width = 1 + q / 37;
        int fade = 1 + q / 7;
        span(l, y, l + fade, 0x4b295d);
        span(r - fade, y, r, 0x4b295d);
        if ((at % 850) < 410) {
            span(mid - lane - width, y, mid - lane + width, 0xe8b2df);
            span(mid + lane - width, y, mid + lane + width, 0xe8b2df);
        }
        int edge = 5 * q / 3;
        span(mid - edge - width, y, mid - edge + width, 0xfd6f9b);
        span(mid + edge - width, y, mid + edge + width, 0xfd6f9b);
        if ((at % 960) < 15) span(l, y, r, 0x49345e);
        if ((at % 1550) < 300) {
            int stripe = q * 13 / 9;
            span(mid - stripe - width, y, mid - stripe, 0x60416f);
            span(mid + stripe, y, mid + stripe + width, 0x60416f);
        }
    }
    // Near trees and markers occlude distant geometry.
    int start = 1 + distance / 1200;
    for (int n = start + 11; n >= start; n--) {
        int z = n * 1200 - distance;
        int q = FOCAL * CAMERA / z;
        if (q >= HEIGHT - HORIZON) continue;
        int y = HORIZON + q;
        for (int dir = -1; dir <= 1; dir += 2) {
            int lampx = road_x[q] + dir * (2 * q);
            int height = q * 2 / 5 + 1;
            box(lampx - q / 28, y - height, q / 14 + 1, height, 0x151330);
            box(lampx - q / 28, y - height, q / 14 + 1, height / 3 + 1, 0xffce66);
            if ((n + (dir == 1)) % 2 == 0) {
                palm_tree(road_x[q] + dir * (q * 8 / 3), y, q * 10 / 7, dir);
            }
        }
    }
}
