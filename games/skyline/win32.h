// Minimal Windows declarations for an ordinary x64 PE built without WinSDK headers.
#define IMPORT __declspec(dllimport)
typedef unsigned long long Word;
typedef void *Handle;
typedef struct { int left, top, right, bottom; } Rect;
typedef struct {
    Handle hwnd;
    unsigned message;
    Word wp, lp;
    unsigned time;
    int x, y;
    unsigned reserved;
} Msg;
typedef struct {
    unsigned size;
    int width, height;
    unsigned short planes, depth;
    unsigned compression, bytes;
    int xppm, yppm;
    unsigned used, important;
} Dib;
_Static_assert(sizeof(Msg) == 48 && sizeof(Dib) == 40, "x64 Windows layouts required");
static const Dib image = {40, WIDTH, -HEIGHT, 1, 32, 0, WIDTH * HEIGHT * 4, 0, 0, 0, 0};

IMPORT __declspec(noreturn) void ExitProcess(unsigned code);
IMPORT const char *GetCommandLineA(void);
IMPORT Handle GetStdHandle(unsigned type);
IMPORT int WriteFile(Handle out, const void *bytes, unsigned count, unsigned *written, void *async);
IMPORT void Sleep(unsigned ms);
IMPORT Handle CreateWindowExA(unsigned ex, const char *cls, const char *title,
    unsigned style, int x, int y, int width, int height, Handle parent, Handle menu,
    Handle instance, void *data);
IMPORT int GetClientRect(Handle window, Rect *rect);
IMPORT Handle GetDC(Handle window);
IMPORT int ReleaseDC(Handle window, Handle dc);
IMPORT int IsWindow(Handle window);
IMPORT int PeekMessageA(Msg *msg, Handle window, unsigned first, unsigned last, unsigned remove);
IMPORT int TranslateMessage(const Msg *msg);
IMPORT Word DispatchMessageA(const Msg *msg);
IMPORT short GetAsyncKeyState(int vk);
IMPORT int StretchDIBits(Handle dc, int x, int y, int w, int h, int sx, int sy, int sw, int sh,
    const void *bits, const Dib *info, unsigned usage, unsigned op);

static int option(const char *args, const char *literal) {
    while (*literal && *literal == *args) { literal++; args++; }
    return !*literal && (*args == 0 || *args == ' ' || *args == '\t');
}

static const char *argument(void) {
    const char *p = GetCommandLineA();
    int quoted = 0;
    while (*p && (*p != ' ' || quoted) && (*p != '\t' || quoted)) {
        if (*p == '"') quoted = !quoted;
        p++;
    }
    while (*p == ' ' || *p == '\t') p++;
    return p;
}

static void output(const void *buffer, unsigned size) {
    const unsigned char *p = (const unsigned char *)buffer;
    Handle out = GetStdHandle((unsigned)-11);
    while (size) {
        unsigned n = 0;
        unsigned chunk = size > 16384u ? 16384u : size;
        if (!WriteFile(out, p, chunk, &n, 0) || !n || n > chunk) ExitProcess(8);
        p += n;
        size -= n;
    }
}

static void report(void) {
    static const char hex[] = "0123456789abcdef";
    unsigned value = frame_tag();
    char line[9];
    line[8] = '\n';
    for (int i = 7; i >= 0; i--) {
        line[i] = hex[value & 15];
        value >>= 4;
    }
    output(line, sizeof(line));
}

static int down(int vk) { return GetAsyncKeyState(vk) < 0; }

static int play(int demo) {
    // The predefined black STATIC control paints any unused letterbox area.
    Handle hwnd = CreateWindowExA(0, "STATIC", "Prism Run", 0x10cf0004,
        (int)0x80000000u, (int)0x80000000u, 1200, 675, 0, 0, 0, 0);
    if (!hwnd) return 3;
    int frame = 0;
    while (!demo || frame < 240) {
        Msg msg;
        while (PeekMessageA(&msg, 0, 0, 0, 1)) {
            if (msg.message == 0x12) return 0;
            TranslateMessage(&msg);
            DispatchMessageA(&msg);
        }
        if (!IsWindow(hwnd) || down(0x1b)) return 0;
        int keys = demo ? replay_keys(frame) : 0;
        if (!demo) {
            if (down(0x25)) keys |= LEFT;
            if (down(0x27)) keys |= RIGHT;
            if (down(0x26)) keys |= GAS;
            if (down(0x28)) keys |= BRAKE;
            if (down(0x20)) keys |= START;
        }
        tick(keys);
        draw();
        Rect client;
        if (!GetClientRect(hwnd, &client)) return 4;
        int w = client.right, h = client.bottom;
        if (w > 0 && h > 0) {
            int dw = min2(w, h * WIDTH / HEIGHT);
            int dh = min2(h, w * HEIGHT / WIDTH);
            Handle dc = GetDC(hwnd);
            if (!dc) return 5;
            int lines = StretchDIBits(dc, (w - dw) / 2, (h - dh) / 2, dw, dh,
                0, 0, WIDTH, HEIGHT, pixels, &image, 0, 0x00cc0020);
            ReleaseDC(hwnd, dc);
            if (!lines || lines == -1) return 6;
        }
        if (demo) frame++;
        Sleep(16);
    }
    return 0;
}

void start(void) {
    const char *arg = argument();
    prepare_sky();
    if (option(arg, "--quick") || option(arg, "--pixels") || option(arg, "--verify")) {
        int last = option(arg, "--verify") ? 119 : 0;
        for (int i = 0; i <= last; i++) {
            tick(replay_keys(i));
            draw();
            if (option(arg, "--pixels")) output(pixels, sizeof(pixels));
            else if (i == 0 || i == 1 || i == 59 || i == 119) report();
        }
        ExitProcess(0);
    }
    ExitProcess((unsigned)play(option(arg, "--demo")));
}
