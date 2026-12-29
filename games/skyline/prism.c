// Prism Run, a stand-alone Win64 test game. No engine, CRT or external assets.
#include "paint.h"
#include "scenery.h"

enum { TITLE, RACE, CRASH, FINISH, PAUSE };
enum { LEFT = 1, RIGHT = 2, GAS = 4, BRAKE = 8, START = 16 };
enum { ROAD_END = 300000, SPACING = 2200 };
static struct {
    int mode, frame, distance, speed, x, drift;
    int lives, gems, best, hit, prize, pressed, fuel, elapsed;
} run;

static int lane_for(int index) {
    // Odd markers carry a prism, even markers carry a barrier.
    static const signed char lanes[36] = {
        0,0,1,0,1,-1,0,1,-1,1,0,1,-1,0,-1,1,0,1,
        -1,0,-1,-1,1,1,0,-1,0,1,1,-1,1,0,-1,-1,0,1
    };
    return lanes[index % 36] * 300;
}

static void start_race(void) {
    run.mode = RACE;
    run.distance = 0;
    run.speed = 52;
    run.x = 0;
    run.drift = 0;
    run.lives = 3;
    run.gems = 0;
    run.hit = 0;
    run.prize = 0;
    run.fuel = 210;
    run.elapsed = 0;
}

static void tick(int keys) {
    int launch = (keys & START) && !run.pressed;
    run.pressed = keys & START;
    if (run.mode == PAUSE) {
        if (launch) run.mode = RACE;
        return;
    }
    run.frame = (run.frame + 1) & 65535;
    if (run.mode != RACE) {
        if (launch) start_race();
        return;
    }
    if (launch) { run.mode = PAUSE; return; }
    run.elapsed++;
    if (run.hit) run.hit--;
    if (run.prize) run.prize--;
    int steer = ((keys & RIGHT) != 0) - ((keys & LEFT) != 0);
    int boost = (keys & GAS) && !(keys & BRAKE) && run.fuel > 0;
    if (boost) run.fuel--;
    int target = (keys & BRAKE) ? 32 : boost ? 115 : 75;
    if (magnitude(run.x) > 345) target = 45;
    run.speed += clamp(target - run.speed, -3, 1);
    run.drift = steer ? clamp(run.drift + steer * 3, -14, 14) : run.drift * 3 / 4;
    run.x = clamp(run.x + run.drift, -365, 365);
    int previous = run.distance;
    run.distance += run.speed;
    // A marker can cross the player's front bumper only once.
    int near = (previous + 150) / SPACING;
    if ((run.distance + 150) / SPACING != near) {
        int i = near + 1;
        int dx = magnitude(run.x - lane_for(i));
        if ((i & 1) && dx < 120) {
            run.gems++;
            run.fuel = min2(210, run.fuel + 90);
            if (run.gems > run.best) run.best = run.gems;
            run.prize = 22;
        }
        if (!(i & 1) && dx < 162 && !run.hit) {
            run.lives--;
            run.speed = 20;
            run.hit = 45;
            if (!run.lives) run.mode = CRASH;
        }
    }
    if (run.distance >= ROAD_END && run.mode == RACE) {
        run.distance = ROAD_END;
        run.mode = FINISH;
    }
}

static void prism(int x, int cy, int w) {
    // An asymmetrically lit, faceted diamond.
    int h = w * 3 / 2 + 1;
    for (int dy = -h; dy <= h; dy++) {
        int extent = w * (h - magnitude(dy)) / h;
        int ridge = -extent / 3;
        span(x - extent - 1, cy + dy, x + extent + 2, 0x15314d);
        span(x - extent, cy + dy, x + ridge, dy < 0 ? 0xdbffff : 0x3cdefc);
        span(x + ridge, cy + dy, x + extent + 1, dy < 0 ? 0x55fce9 : 0x148fe4);
        dot(x + ridge, cy + dy, 0xecffff);
        dot(x + extent, cy + dy, 0x95fbff);
    }
}

static void barrier(int x, int y, int q) {
    int w = 1 + q / 3, h = 2 + q / 4;
    int l = x - w, r = x + w;
    int top = y - h;
    int thick = 1 + q / 28;
    box(l, y - 2, w * 2, 3, 0x180f2e);
    box(l, top, 2 * w, h, 0x9d224f);
    box(l, top, 2 * w, thick, 0xffcf7c);
    box(l, top + thick, 2 * w, h / 5 + 1, 0xff3449);
    box(l, top + h / 3, 2 * w, h / 2 + 1, 0x300f32);
    for (int j = 0; j < h / 2 + 1; j++) {
        for (int k = 0; k < 5; k++) {
            int a = l + k * 2 * w / 5 + (h / 2 - j) * 2 / 3;
            span(a, top + h / 3 + j, min2(r, a + w / 5 + 1), 0xff5c48);
        }
    }
    box(l, top - thick, 2 * thick, thick, 0xff3358);
    box(r - thick * 2, top - thick, 2 * thick, thick, 0xff3358);
    box(l, y - thick, w / 4, thick, 0x180d25);
    box(r - w / 4, y - thick, w / 4, thick, 0x180d25);
}

static void traffic(void) {
    int first = (run.distance + 150) / SPACING + 1;
    for (int i = first + 6; i >= first; i--) {
        int z = i * SPACING - run.distance + PLAYER_Z;
        int q = FOCAL * CAMERA / z;
        if (q <= 1 || q >= HEIGHT - HORIZON) continue;
        int x = road_x[q] + lane_for(i) * q / CAMERA;
        int y = HORIZON + q;
        if (i & 1) {
            int size = q / 6 + 1;
            span(x - size, y, x + size + 1, 0x1e1939);
            prism(x, y - size * 2 - 1 + wave(run.frame * 6) / 8900, size);
        } else {
            barrier(x, y, q);
        }
    }
}

static void coupe(void) {
    int x = WIDTH / 2 + (run.x - run.x / 3) * AXLE / CAMERA;
    int y = HORIZON + AXLE + 1;
    int turn = run.drift / 3;
    if (run.hit > 28 && run.mode == RACE) x += (run.frame & 2) ? -2 : 2;
    Color flank = run.hit && ((run.hit & 7) < 3) ? 0xff6b50 : 0xb35adb;
    // Pool of underglow, tires and exhaust.
    for (int j = 0; j < 7; j++) {
        int half = 42 - magnitude(j - 3) * 3;
        span(x - half, y - 2 + j, x + half, j > 4 ? 0x45236b : 0x180e2c);
    }
    box(x - 28, y - 1, 56, 2, 0x5b37b3);
    box(x - 13, y + 1, 26, 1, 0x9756e8);
    for (int side = -1; side <= 1; side += 2) {
        int tire = x + side * 30;
        box(tire - 5, y - 13, 11, 14, 0x0b0a20);
        box(tire - 4, y - 7, 9, 1, 0x24173e);
        int jet = x + side * 20;
        if (run.speed > 0 && run.mode != CRASH) {
            int len = (run.speed / 12) + (run.frame + side * 3) % 3;
            for (int j = 0; j < len; j++) {
                int w = max2(0, 4 - j / 2);
                span(jet - w, y - 1 + j, jet + w + 1, j < 3 ? 0xfbffff : 0x33e9ff);
            }
        }
    }
    // The glass reflects the amber horizon above the engine cover.
    for (int j = 0; j < 13; j++) {
        int w = 17 + j;
        int cx = x + turn * (12 - j) / 12;
        int sy = y - 36 + j;
        span(cx - w - 2, sy, cx + w + 2, 0x130f32);
        span(cx - w, sy, cx + w, flank);
        if (j > 1) {
            Color glass = tint(0x164560, 0xba5aa0, (unsigned)(j * 19));
            span(cx - w + 4, sy, cx + w - 4, glass);
            span(cx + 5 - j, sy, cx + 8 - j, 0x8282cc);
            span(cx + 10 - j, sy, cx + 11 - j, 0x9aa7e8);
            dot(cx + w - 5, sy, 0x74ebff);
            dot(cx - w + 4, sy, 0x86d4ff);
        }
        if (j == 10) span(cx - w + 5, sy, cx + w - 5, 0xff9b97);
    }
    box(x + turn - 15, y - 36, 30, 1, 0xffc2e9);
    for (int j = 0; j < 8; j++) {
        int half = 29 + j;
        span(x - half - 2, y - 25 + j, x + half + 2, 0x130f32);
        span(x - half, y - 25 + j, x + half, j == 0 ? 0xffb1e5 : flank);
        span(x - 22, y - 25 + j, x + 22, j & 1 ? 0x392456 : 0x190e31);
    }
    // Rear fascia with a divided brake light bar, diffuser and reflective trim.
    box(x - 37, y - 18, 74, 15, 0x0e0e2c);
    box(x - 35, y - 17, 70, 10, 0x332052);
    box(x - 34, y - 16, 68, 7, 0x9a214f);
    box(x - 34, y - 15, 68, 4, 0xff425b);
    box(x - 34, y - 15, 68, 1, 0xffdb9e);
    box(x - 15, y - 14, 30, 4, 0x33123c);
    for (int i = -12; i <= 12; i += 3) box(x + i, y - 13, 1, 3, 0xb12d54);
    for (int dir = -1; dir <= 1; dir += 2) {
        int edge = x + dir * 35;
        box(edge, y - 18, 2, 11, flank);
        box(edge, y - 17, 1, 8, 0xff91b8);
        box(x + dir * 27 - 3, y - 14, 6, 2, 0xffeec5);
        box(x + dir * 26, y - 25, 2, 6, 0x150d28);
        box(x + dir * 20 - 4, y - 6, 9, 4, 0x7862b6);
        box(x + dir * 20 - 3, y - 5, 7, 3, 0x37c8fc);
        box(x + dir * 31 - 3, y - 25, 6, 2, 0xfd6e96);
    }
    box(x - 36, y - 23, 72, 3, 0x180e2c);
    box(x - 35, y - 23, 70, 1, 0xff80aa);
    box(x - 32, y - 8, 64, 1, 0xb578e0);
    box(x - 9, y - 7, 18, 5, 0xffcc8b);
    box(x - 7, y - 6, 14, 3, 0x30192e);
    box(x - 5, y - 5, 10, 1, 0xffd6a1);
}

static void dashboard(void) {
    badge(-12, 0, 107, 31, 0x171532);
    number(9, 6, 2, (unsigned)(run.speed * 216 / 100), 3, 0xfff6de);
    text(48, 12, 1, "KM/H", 0xd1bde9);
    for (int i = 0; i < 14; i++) {
        Color c = i * 8 < run.speed ? (i > 10 ? 0xff5c88 : 0x5bf9e8) : 0x46355f;
        box(9 + i * 6, 23, 5, 3, c);
    }
    badge(301, 0, 108, 31, 0x171532);
    prism(322, 15, 5);
    number(334, 6, 2, (unsigned)run.gems, 2, 0xfff6de);
    for (int i = 0; i < 3; i++) badge(361 + i * 9, 7, 6, 16, i < run.lives ? 0xff5d88 : 0x452c56);
    text(333, 22, 1, "GEMS", 0xcebce5);
    box(135, 18, 130, 3, 0x60467c);
    box(135, 18, run.distance * 130 / ROAD_END, 3, 0xffc976);
    int progress = 135 + run.distance * 130 / ROAD_END;
    box(progress - 1, 17, 3, 5, 0xfff3c9);
    text(158, 6, 1, "COAST", 0x78efe8);
    number(196, 6, 1, (unsigned)((ROAD_END - run.distance) / 100), 4, 0xfff6de);
    text(223, 6, 1, "M", 0xfff6de);
    badge(133, 208, 128, 17, 0x171532);
    text(144, 213, 1, "BOOST", 0xeee5ff);
    for (int i = 0; i < 15; i++) {
        Color c = 14 * i < run.fuel ? 0x5bf9e8 : 0x3e315a;
        badge(178 + i * 5, 213, 4, 7, c);
    }
    if (run.prize > 3) {
        centered(37 + run.prize / 3, 1, "+1 GEM", 0x3d1a48);
        centered(36 + run.prize / 3, 1, "+1 GEM", 0x92fff2);
    }
    if (run.hit > 24) {
        box(0, 0, WIDTH, 2, 0xff465c);
        box(0, HEIGHT - 2, WIDTH, 2, 0xff465c);
        box(0, 0, 3, HEIGHT, 0xff465c);
        box(WIDTH - 3, 0, 3, HEIGHT, 0xff465c);
        centered(57, 1, "IMPACT", 0x821d36);
        centered(56, 1, "IMPACT", 0xffeddc);
    }
}

static void title(void) {
    centered(8, 1, "PACIFIC COAST  /  3 KM", 0xffecbf);
    logo_word(75, 25, "PRISM", 0xfffdea, 0x6ae7fe);
    logo_word(229, 25, "RUN", 0xffe263, 0xff437e);
    for (int n = 0; n < 3; n++) {
        Color c = n == 0 ? 0x4debef : n == 1 ? 0xffcd75 : 0xff5c89;
        badge(41 + 9 * n, 34, 6, 21, c);
        badge(328 + 9 * n, 34, 6, 21, c);
    }
    badge(122, 113, 149, 22, 0x170f30);
    badge(124, 115, 145, 18, 0x332155);
    box(138, 118, 38, 12, (run.frame & 32) ? 0xffcf6f : 0xffecaf);
    text(142, 121, 1, "SPACE", 0x271838);
    text(184, 121, 1, "START ENGINE", 0xfff8f1);
    badge(89, 137, 227, 17, 0x251b43);
    prism(102, 145, 4);
    text(113, 142, 1, "REFILL BOOST", 0x9cfff2);
    barrier(212, 150, 31);
    text(228, 142, 1, "DODGE BARRIERS", 0xffbbb7);
    box(0, 208, WIDTH, 17, 0x150e2e);
    centered(213, 1, "LEFT/RIGHT STEER    UP BOOST    DOWN BRAKE    SPACE PAUSE", 0xd9c5ff);
}

static void result(void) {
    badge(94, 42, 196, 94, 0x120f30);
    if (run.mode == FINISH) centered(57, 2, "FINISH LINE", 0x67ffdd);
    else centered(57, 2, "WRECKED", 0xff5d87);
    text(131, 85, 1, "GEMS", 0x9ef1fe);
    number(162, 85, 1, (unsigned)run.gems, 2, 0xfaf2f8);
    text(222, 85, 1, "BEST", 0xffdf89);
    number(253, 85, 1, (unsigned)run.best, 2, 0xfaf2f8);
    number(166, 98, 1, (unsigned)(run.elapsed / 3600), 2, 0xfff4e0);
    text(178, 98, 1, ":", 0xfff4e0);
    number(184, 98, 1, (unsigned)(run.elapsed / 60 % 60), 2, 0xfff4e0);
    text(196, 98, 1, ".", 0xfff4e0);
    number(202, 98, 1, (unsigned)((run.elapsed % 60) * 100 / 60), 2, 0xfff4e0);
    text(220, 98, 1, "S", 0xfff4e0);
    centered(118, 1, "SPACE  /  RACE AGAIN", 0xfff4e0);
}

static void draw(void) {
    coastal_road(run.distance, run.x, run.frame);
    traffic();
    coupe();
    if (run.mode == TITLE) title();
    else if (run.mode == RACE) dashboard();
    else if (run.mode == PAUSE) {
        badge(112, 70, 160, 58, 0x171532);
        centered(82, 2, "PAUSED", 0xffdc8f);
        centered(110, 1, "SPACE  /  RESUME", 0xfff4e0);
    } else result();
}

static int replay_keys(int frame) {
    if (frame == 0) return 0;
    if (frame == 1) return START;
    if (frame < 51) return GAS;
    if (frame < 72) return RIGHT | GAS;
    if (frame < 111) return GAS;
    if (frame < 155) return LEFT;
    if (frame < 178) return BRAKE;
    if (frame < 201) return RIGHT;
    return GAS;
}

static unsigned frame_tag(void) {
    unsigned tag = 2166136261u;
    for (int n = 0; n < WIDTH * HEIGHT; n++) tag = (tag ^ pixels[n]) * 16777619u;
    return tag;
}

#ifdef _WIN32
#include "win32.h"
#endif
