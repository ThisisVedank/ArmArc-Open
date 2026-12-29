#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdio.h>

__declspec(dllimport) int next_value(void);

struct result {
    int first;
    int second;
};

static DWORD WINAPI worker(void *arg)
{
    struct result *r = arg;
    r->first = next_value();
    r->second = next_value();
    return 0;
}

int main(void)
{
    struct result r = {0};
    int first = next_value();

    HANDLE thread = CreateThread(NULL, 0, worker, &r, 0, NULL);
    if (!thread)
        return 2;

    DWORD wait = WaitForSingleObject(thread, 10000);
    CloseHandle(thread);
    if (wait != WAIT_OBJECT_0)
        ExitProcess(3);

    int second = next_value();

    printf("main=%d,%d\n", first, second);
    printf("worker=%d,%d\n", r.first, r.second);

    int ok = first == 17 && second == 18 &&
             r.first == 17 && r.second == 18;

    puts(ok ? "PASS" : "FAIL");
    return ok ? 0 : 1;
}
