// Freestanding Windows input program. All service implementations live in Blood.
#define IMPORT __declspec(dllimport)
typedef void *Handle;
typedef unsigned int DWORD;
typedef unsigned long long UINT64;
typedef struct {
    DWORD size;
    int w, h;
    unsigned short planes, depth;
    DWORD compression, image, x, y, palette, important;
} Bitmap;
IMPORT Handle CreateWindowExW(DWORD, const unsigned short *, const unsigned short *,
                              DWORD, int, int, int, int, Handle, Handle, Handle, Handle);
IMPORT Handle GetDC(Handle);
IMPORT Handle CreateCompatibleDC(Handle);
IMPORT Handle CreateCompatibleBitmap(Handle, int, int);
IMPORT Handle CreateDIBSection(Handle, const Bitmap *, DWORD, void **, Handle, DWORD);
IMPORT Handle SelectObject(Handle, Handle);
IMPORT int GetDIBits(Handle, Handle, DWORD, DWORD, void *, Bitmap *, DWORD);
IMPORT int GdiFlush(void);
IMPORT int DeleteObject(Handle);
IMPORT int DeleteDC(Handle);
IMPORT int DestroyWindow(Handle);
IMPORT int ReleaseDC(Handle, Handle);
IMPORT int BitBlt(Handle, int, int, int, int, Handle, int, int, DWORD);
IMPORT int StretchBlt(Handle, int, int, int, int, Handle, int, int, int, int, DWORD);
IMPORT Handle GetProcessHeap(void);
IMPORT void *HeapAlloc(Handle, DWORD, UINT64);
IMPORT UINT64 HeapSize(Handle, DWORD, void *);
IMPORT void *HeapReAlloc(Handle, DWORD, void *, UINT64);
IMPORT int HeapFree(Handle, DWORD, void *);
IMPORT int QueryPerformanceCounter(UINT64 *);
IMPORT int QueryPerformanceFrequency(UINT64 *);
IMPORT __declspec(noreturn) void ExitProcess(DWORD);

#define CHECK(c) do { if (!(c)) ExitProcess(__LINE__); } while (0)
#define SRCCOPY 0xcc0020
static const Bitmap info = {40, 3, 2, 1, 32, 0, 0, 0, 0, 0, 0};

static Bitmap readback = { .size = 40 };
static const char expected[] = "445566444556144553111223";

void start(void) {
    UINT64 t0, t1, freq;
    CHECK(QueryPerformanceCounter(&t0));
    CHECK(QueryPerformanceFrequency(&freq) && freq > 0);
    Handle heap = GetProcessHeap();
    DWORD *pixels = HeapAlloc(heap, 8, 24);
    CHECK(pixels && !pixels[0] && !pixels[5]);
    CHECK(HeapSize(heap, 0, pixels) >= 24);
    for (int i = 0; i != 6; i++) pixels[i] = (i + 1) * 0x030201;

    Handle hwnd = CreateWindowExW(0, L"STATIC", L"GDI \u00d7 2", 0x10cf0000, 0, 0, 6, 4, 0, 0, 0, 0);
    CHECK(hwnd);
    Handle window = GetDC(hwnd);
    Handle src = CreateCompatibleDC(window);
    Handle dst = CreateCompatibleDC(0);
    CHECK(src && dst && window);
    void *out = 0;
    Handle dib = CreateDIBSection(window, &info, 0, &out, 0, 0);
    CHECK(dib && out);
    Handle back = CreateCompatibleBitmap(window, 6, 4);
    CHECK(back);
    Handle s0 = SelectObject(src, dib);
    Handle d0 = SelectObject(dst, back);
    CHECK(s0 && d0);

    // Grow the block with live bitmaps, preserving all six original colors.
    pixels = HeapReAlloc(heap, 8, pixels, 64);
    CHECK(pixels && pixels[5] == 6 * 0x030201 && !pixels[15]);
    DWORD *dst_pixels = out;
    for (int i = 0; i != 6; i++) dst_pixels[i] = pixels[i];
    CHECK(HeapFree(heap, 0, pixels));

    CHECK(StretchBlt(dst, 0, 0, 6, 4, src, 0, 0, 3, 2, SRCCOPY));
    CHECK(BitBlt(window, 0, 0, 6, 4, dst, 0, 0, SRCCOPY));
    CHECK(BitBlt(dst, 1, 1, 4, 3, dst, 0, 0, SRCCOPY));
    CHECK(BitBlt(window, 0, 0, 6, 4, dst, 0, 0, SRCCOPY));

    CHECK(SelectObject(src, s0) == dib);
    CHECK(SelectObject(dst, d0) == back);
    CHECK(GdiFlush());
    CHECK(GetDIBits(window, back, 0, 0, 0, &readback, 0));
    CHECK(readback.w == 6 && readback.h == 4 && readback.depth == 32);
    readback.h = -4;
    DWORD actual[24];
    CHECK(GetDIBits(window, back, 0, 4, actual, &readback, 0) == 4);
    for (int i = 0; i != 24; i++)
        CHECK((actual[i] & 0xffffff) == (DWORD)(expected[i] - '0') * 0x030201);
    CHECK(DeleteDC(src) && DeleteDC(dst));
    CHECK(DeleteObject(dib) && DeleteObject(back));
    CHECK(ReleaseDC(hwnd, window));
    CHECK(DestroyWindow(hwnd));
    CHECK(QueryPerformanceCounter(&t1) && t1 >= t0);
    ExitProcess(0);
}
