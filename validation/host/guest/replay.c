// Guest-only Win32 API stubs. The original start() function and its command
// parser, simulation, rendering, checksums and output paths all run unchanged.
#include <setjmp.h>
#include <unistd.h>

#define __stdcall
#define __declspec(x) HOST_##x
#define HOST_dllimport
#define HOST_noreturn _Noreturn
#if defined(PRISM)
#define _WIN32
#include "../../../games/skyline/prism.c"
#elif defined(ASTER)
#include "../../../games/aster/aster.c"
#else
#error Select PRISM or ASTER
#endif

static jmp_buf finished;
static const char *command;
static unsigned guest_exit;

// Each comparison process loads one game, runs its entry once and exits.
unsigned replay_guest(const char *line) {
    command = line;
    if (!setjmp(finished)) {
        start();
        return 90;
    }
    return guest_exit;
}

_Noreturn void ExitProcess(unsigned code) {
    guest_exit = code;
    longjmp(finished, 1);
}

const char *GetCommandLineA(void) { return command; }

Handle GetStdHandle(unsigned id) {
    return id == (unsigned)-11 ? (Handle)&guest_exit : 0;
}

int WriteFile(Handle out, const void *data, unsigned size, unsigned *done, void *async) {
    if (out != (Handle)&guest_exit || !done || async) return 0;
    ssize_t n = write(STDOUT_FILENO, data, size);
    if (n < 0) return 0;
    *done = (unsigned)n;
    return 1;
}

// Both headless workloads must fail if they ever request a window or sleep.
Handle CreateWindowExA(unsigned ex, const char *cls, const char *title, unsigned style,
        int x, int y, int w, int h, Handle parent, Handle menu, Handle instance, void *data) {
    (void)ex; (void)cls; (void)title; (void)style;
    (void)x; (void)y; (void)w; (void)h;
    (void)parent; (void)menu; (void)instance; (void)data;
    ExitProcess(91);
}

void Sleep(unsigned ms) {
    (void)ms;
    ExitProcess(92);
}

#ifdef ASTER
int AdjustWindowRect(WindowRect *rect, unsigned style, int menu) {
    (void)rect; (void)style; (void)menu;
    ExitProcess(93);
}
#endif
