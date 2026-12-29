// Win64 input for the two launchers. Include the unchanged game and its
// Win32 declarations, retaining this fixture's own entry point.
#define start prism_interactive_start
#include "../../games/skyline/prism.c"
#undef start

IMPORT int QueryPerformanceCounter(Word *value);
IMPORT int QueryPerformanceFrequency(Word *value);

enum { ROUNDS = 12, FRAMES = 120, TAGS = 4 * ROUNDS };

static void hex_digits(char *out, Word value, int digits) {
    static const char hex[] = "0123456789abcdef";
    while (digits) {
        out[--digits] = hex[value & 15];
        value >>= 4;
    }
}

// Use the second of two samples at each boundary. This also permits timing
// hosts that update their Windows clock only between service calls.
static Word counter(void) {
    Word sample;
    if (!QueryPerformanceCounter(&sample) || !QueryPerformanceCounter(&sample)) ExitProcess(9);
    return sample;
}

void start(void) {
    const char *args = argument();
    int timed = option(args, "--replay-qpc");
    if (!timed && !option(args, "--replay")) ExitProcess(2);
    prepare_sky();
    Word frequency = 0;
    if (timed && (!QueryPerformanceFrequency(&frequency) || !frequency)) ExitProcess(9);
    unsigned tags[TAGS];
    int count = 0;
    Word begin = timed ? counter() : 0;
    for (int round = 0; round < ROUNDS; ++round) {
        // Restore the zeroed game state of a fresh process. The static sky
        // and depth tables are reusable. Each draw repaints the whole image.
        unsigned char *state = (unsigned char *)&run;
        for (unsigned i = 0; i < sizeof run; ++i) state[i] = 0;
        for (int frame = 0; frame < FRAMES; ++frame) {
            tick(replay_keys(frame));
            draw();
            if (frame == 0 || frame == 1 || frame == 59 || frame == 119) {
                tags[count++] = frame_tag();
            }
        }
    }
    Word end = timed ? counter() : 0;
    if (count != TAGS) ExitProcess(10);
    char lines[TAGS * 9];
    for (int i = 0; i < TAGS; ++i) {
        hex_digits(lines + i * 9, tags[i], 8);
        lines[i * 9 + 8] = '\n';
    }
    output(lines, sizeof lines);
    if (timed) {
        if (end <= begin) ExitProcess(9);
        static char timing[] = "QPC 0000000000000000 0000000000000000\n";
        hex_digits(timing + 4, frequency, 16);
        hex_digits(timing + 21, end - begin, 16);
        output(timing, sizeof timing - 1);
    }
    ExitProcess(0);
}
