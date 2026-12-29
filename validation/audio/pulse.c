// Freestanding x64 Windows input for ArmArc. No CRT, assets or callbacks.
#define IMPORT __declspec(dllimport)
typedef unsigned int U32;
typedef unsigned long long Word;
typedef unsigned short U16;
typedef void *Device;

#pragma pack(push, 1)
typedef struct {
    U16 tag, channels;
    U32 rate, bytes_per_sec;
    U16 align, bits, extra;
} Format;
#pragma pack(pop)
typedef struct Header {
    void *data;
    U32 len, recorded;
    Word user;
    volatile U32 flags;
    U32 loops;
    struct Header *next;
    Word reserved;
} Header;
typedef struct { U32 type, value, reserved; } Position;
_Static_assert(sizeof(Format) == 18 && sizeof(Header) == 48 && sizeof(Position) == 12, "Win64 ABI");

IMPORT U32 waveOutGetNumDevs(void);
IMPORT U32 waveOutOpen(Device *, U32, const Format *, Word, Word, U32);
IMPORT U32 waveOutPrepareHeader(Device, Header *, U32);
IMPORT U32 waveOutWrite(Device, Header *, U32);
IMPORT U32 waveOutGetPosition(Device, Position *, U32);
IMPORT U32 waveOutPause(Device);
IMPORT U32 waveOutRestart(Device);
IMPORT U32 waveOutReset(Device);
IMPORT U32 waveOutUnprepareHeader(Device, Header *, U32);
IMPORT U32 waveOutClose(Device);
IMPORT void Sleep(U32);
IMPORT __declspec(noreturn) void ExitProcess(U32);

#define CHECK(expr) do { if (!(expr)) ExitProcess(__LINE__); } while (0)
enum { DONE = 1, PREPARED = 2, IN_QUEUE = 16, STILL_PLAYING = 33 };
static const Format format = {1, 2, 48000, 192000, 4, 16, 0};
static short pcm[4800][2];
static Header header;
static Position cursor;
static Device device;

void start(void) {
    // A single low-amplitude impulse in 100 ms of otherwise silent PCM.
    pcm[8][0] = 512;
    pcm[8][1] = -256;
    header.data = pcm;
    header.len = sizeof(pcm);
    header.user = 0x12345678;
    CHECK(waveOutGetNumDevs() > 0);
    CHECK(waveOutOpen(0, ~0u, &format, 0, 0, 1) == 0);
    CHECK(waveOutOpen(&device, ~0u, &format, 0, 0, 0) == 0 && device);
    CHECK(waveOutPrepareHeader(device, &header, sizeof(header)) == 0);
    CHECK(header.flags & PREPARED);
    CHECK(waveOutPause(device) == 0);
    CHECK(waveOutWrite(device, &header, sizeof(header)) == 0);
    CHECK((header.flags & (IN_QUEUE | DONE)) == IN_QUEUE);
    CHECK(waveOutUnprepareHeader(device, &header, sizeof(header)) == STILL_PLAYING);
    CHECK(waveOutClose(device) == STILL_PLAYING);
    CHECK(waveOutRestart(device) == 0);
    Sleep(250);
    // First read after Sleep must see completion without another API call.
    CHECK((header.flags & (IN_QUEUE | DONE)) == DONE);
    cursor.type = 2;
    CHECK(waveOutGetPosition(device, &cursor, sizeof(cursor)) == 0);
    CHECK(cursor.type == 2 && cursor.value == 4800);
    CHECK(waveOutPause(device) == 0);
    CHECK(waveOutWrite(device, &header, sizeof(header)) == 0);
    CHECK(waveOutReset(device) == 0);
    CHECK((header.flags & (IN_QUEUE | DONE)) == DONE);
    CHECK(waveOutGetPosition(device, &cursor, sizeof(cursor)) == 0 && cursor.value == 0);
    CHECK(waveOutUnprepareHeader(device, &header, sizeof(header)) == 0);
    CHECK(!(header.flags & PREPARED) && header.user == 0x12345678);
    CHECK(waveOutClose(device) == 0);
    ExitProcess(0);
}
