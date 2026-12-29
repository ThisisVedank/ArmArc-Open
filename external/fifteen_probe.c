// Windows-side integration test, compiled without an SDK or a C runtime.
// Only address the copy of Fifteen from the test directory, in this prefix.
// Never use the desktop DC, system-wide input, or clipboard.
typedef unsigned int U32;
typedef unsigned long long U64;
typedef void *Handle;
typedef struct { int left, top, right, bottom; } Rect;
#define DLL __declspec(dllimport)
DLL void ExitProcess(U32);
DLL Handle GetStdHandle(U32);
DLL int WriteFile(Handle, const void *, U32, U32 *, void *);
DLL U64 GetTickCount64(void);
DLL void Sleep(U32);
DLL U32 GetFullPathNameA(const char *, U32, char *, char **);
DLL Handle OpenProcess(U32, int, U32);
DLL int QueryFullProcessImageNameA(Handle, U32, char *, U32 *);
DLL int CloseHandle(Handle);
DLL int lstrcmpiA(const char *, const char *);
DLL U32 WaitForSingleObject(Handle, U32);
DLL Handle FindWindowA(const char *, const char *);
DLL Handle FindWindowExA(Handle, Handle, const char *, const char *);
DLL U32 GetWindowThreadProcessId(Handle, U32 *);
DLL int GetClientRect(Handle, Rect *);
DLL int IsWindowVisible(Handle);
DLL U32 GetFileAttributesA(const char *);
DLL int PostMessageA(Handle, U32, U64, U64);
DLL U64 SendMessageTimeoutA(Handle, U32, U64, U64, U32, U32, U64 *);

enum {
    QUERY_IMAGE_AND_WAIT = 0x101000,
    WM_GETTEXT = 13, WM_CLOSE = 16, WM_KEYDOWN = 256, WM_CHAR = 258,
    VK_LEFT = 37, EXTENDED_LEFT = 0x014b0001,
    SMTO_ABORTIFHUNG = 2
};
static Handle game, process, status;
static U32 pid;
static char path[1024], actual[1024], label[160];

static void print(const char *s) {
    U32 size = 0, written;
    while (s[size]) ++size;
    WriteFile(GetStdHandle((U32)-11), s, size, &written, 0);
}
static void number(U32 n) {
    char buf[12];
    int i = sizeof(buf);
    buf[--i] = 0;
    do { buf[--i] = '0' + n % 10; n /= 10; } while (n);
    print(&buf[i]);
}

// Check both the owning PID and the still-live process handle before each
// message. A recycled HWND must not redirect input to another program.
static int owned(Handle window) {
    U32 id = 0;
    return window && process && WaitForSingleObject(process, 0) == 258 &&
        GetWindowThreadProcessId(window, &id) && id == pid;
}
static int locate(void) {
    U32 n = GetFullPathNameA("fifteen.exe", sizeof(path), path, 0);
    if (!n || n >= sizeof(path)) return 0;
    U64 deadline = GetTickCount64() + 25000;
    while (GetTickCount64() < deadline) {
        game = FindWindowA("Fifteen", "Fifteen");
        if (game && IsWindowVisible(game) && GetWindowThreadProcessId(game, &pid)) {
            process = OpenProcess(QUERY_IMAGE_AND_WAIT, 0, pid);
            n = sizeof(actual);
            if (process && QueryFullProcessImageNameA(process, 0, actual, &n) &&
                n < sizeof(actual) && !lstrcmpiA(path, actual) && owned(game)) return 1;
            if (process) CloseHandle(process);
            process = 0;
            print("Refusing a different game process.\n");
            return 0;
        }
        Sleep(25);
    }
    return 0;
}

// Wait for the game's own move counter. Sampling after the animation also
// ensures the next observation describes the committed board, not a flash.
static int expect(const char *expected) {
    U64 deadline = GetTickCount64() + 4000;
    while (GetTickCount64() < deadline && owned(game)) {
        status = FindWindowExA(game, 0, "msctls_statusbar32", 0);
        U64 copied = 0;
        if (owned(status) && SendMessageTimeoutA(status, WM_GETTEXT, sizeof(label) - 1,
                (U64)label, SMTO_ABORTIFHUNG, 200, &copied) && copied > 0) {
            label[sizeof(label) - 1] = 0;
            if (!lstrcmpiA(label, expected)) {
                print(label); print("\n");
                Sleep(600);
                return 1;
            }
        }
        Sleep(25);
    }
    print("Unexpected status: "); print(label); print("\n");
    return 0;
}

// Optional host-side visual verification. The guest grants the Mac test
// process a bounded time to sample the window after each UI transition.
static int frame(const char *name) {
    Rect bounds;
    if (!owned(game) || !GetClientRect(game, &bounds)) return 0;
    if (bounds.right < 64 || bounds.bottom < 64) return 0;
    print("client="); number(bounds.right); print("x"); number(bounds.bottom);
    print(" frame="); print(name); print("\n");
    if (GetFileAttributesA("sample-frames") == 0xffffffff) return 1;
    U64 until = GetTickCount64() + 7000;
    while (GetTickCount64() < until) {
        if (GetFileAttributesA(name) != 0xffffffff) return 1;
        Sleep(20);
    }
    return 0;
}
static U32 play(void) {
    if (!expect("Moves: 0") || !frame("start.ready")) return 11;
    if (!owned(game) || !PostMessageA(game, WM_KEYDOWN, VK_LEFT, EXTENDED_LEFT)) return 13;
    if (!expect("COMPLETED! Moves: 1") || !frame("solved.ready")) return 14;
    if (!owned(game) || !PostMessageA(game, WM_CHAR, 26, 1)) return 16; // Ctrl+Z
    if (!expect("Moves: 0") || !frame("undo.ready")) return 17;
    return 0;
}
void start(void) {
    if (!locate()) { print("No matching Fifteen window.\n"); ExitProcess(10); return; }
    U32 result = play();
    if (!owned(game) || !PostMessageA(game, WM_CLOSE, 0, 0) ||
        WaitForSingleObject(process, 5000) != 0) {
        print("Game did not close cleanly.\n");
        if (!result) result = 19;
    }
    CloseHandle(process);
    if (!result) print("Verified one move, completion, undo and close.\n");
    ExitProcess(result);
}
