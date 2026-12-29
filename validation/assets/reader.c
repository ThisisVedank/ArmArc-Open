// An original Windows x64 test input. No CRT, game assets or ArmArc code.
#define IMPORT __declspec(dllimport)
typedef unsigned int DWORD;
typedef void *Handle;
typedef unsigned long long Size;
typedef long long Offset;
IMPORT Handle CreateFileA(const char *, DWORD, DWORD, void *, DWORD, DWORD, Handle);
IMPORT Handle CreateFileW(const unsigned short *, DWORD, DWORD, void *, DWORD, DWORD, Handle);
IMPORT DWORD GetFileSize(Handle, DWORD *);
IMPORT int GetFileSizeEx(Handle, Size *);
IMPORT DWORD SetFilePointer(Handle, int, int *, DWORD);
IMPORT int SetFilePointerEx(Handle, Offset, Size *, DWORD);
IMPORT int ReadFile(Handle, void *, DWORD, DWORD *, void *);
IMPORT int WriteFile(Handle, const void *, DWORD, DWORD *, void *);
IMPORT Handle GetStdHandle(DWORD);
IMPORT DWORD GetLastError(void);
IMPORT int CloseHandle(Handle);
IMPORT __declspec(noreturn) void ExitProcess(DWORD);
#define CHECK(c) do { if (!(c)) ExitProcess(__LINE__); } while (0)
#define BAD ((Handle)-1)
#define READ 0x80000000u
#define NORMAL 0x80
#define EXISTING 3
static const char path[] = ".\\Data Files\\Mixed.bin";

void start(void) {
    Handle a = CreateFileA(path, READ, 1, 0, EXISTING, NORMAL, 0);
    if (a == BAD && GetLastError() == 3) ExitProcess(77);
    CHECK(a != BAD);
    Handle b = CreateFileW(L"data files/MIXED.bin", READ, 1, 0, EXISTING, NORMAL, 0);
    CHECK(b != BAD && b != a);
    CHECK(CreateFileA(path, READ, 0, 0, EXISTING, NORMAL, 0) == BAD && GetLastError() == 32);

    DWORD high = 41;
    Size n;
    CHECK(GetFileSize(a, &high) == 8 && high == 0);
    CHECK(GetFileSizeEx(b, &n) && n == 8);
    unsigned char data[16];
    DWORD got;
    CHECK(ReadFile(a, data, 3, &got, 0) && got == 3);
    CHECK(SetFilePointer(a, -1, 0, 1) == 2);
    CHECK(ReadFile(a, data + 2, 12, &got, 0) && got == 6);
    CHECK(ReadFile(a, data + 8, 2, &got, 0) && got == 0);
    CHECK(SetFilePointerEx(b, 0, &n, 1) && n == 0);
    CHECK(SetFilePointerEx(b, -2, &n, 2) && n == 6);
    CHECK(ReadFile(b, data + 8, 4, &got, 0) && got == 2);
    CHECK(data[8] == data[6] && data[9] == data[7]);
    CHECK(!SetFilePointerEx(b, -9, &n, 2) && GetLastError() == 131);
    CHECK(!WriteFile(b, "!", 1, &got, 0) && GetLastError() == 5);
    CHECK(CloseHandle(a) && CloseHandle(b));
    CHECK(!CloseHandle(b) && GetLastError() == 6);

    CHECK(CreateFileA(path, 0x40000000, 1, 0, 3, NORMAL, 0) == BAD && GetLastError() == 5);
    CHECK(CreateFileA(path, READ, 1, 0, 2, NORMAL, 0) == BAD && GetLastError() == 5);
    CHECK(CreateFileA("../outside", READ, 1, 0, 3, NORMAL, 0) == BAD && GetLastError() == 123);
    CHECK(CreateFileA("C:\\secret", READ, 1, 0, 3, NORMAL, 0) == BAD && GetLastError() == 123);
    CHECK(CreateFileA("file:stream", READ, 1, 0, 3, NORMAL, 0) == BAD && GetLastError() == 123);
    CHECK(CreateFileA("NUL.txt", READ, 1, 0, 3, NORMAL, 0) == BAD && GetLastError() == 123);
    CHECK(CreateFileA("absent", READ, 1, 0, 3, NORMAL, 0) == BAD && GetLastError() == 2);
    CHECK(WriteFile(GetStdHandle(-11), data, 8, &got, 0) && got == 8);
    ExitProcess(0);
}
