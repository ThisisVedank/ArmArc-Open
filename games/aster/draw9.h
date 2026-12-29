// Win64 ABI declarations needed by the standalone Windows guest. All methods
// are called through the interfaces Direct3DCreate9 and CreateDevice return.
typedef void *Handle;
typedef void (__stdcall *Method)(void);
typedef struct { Method *v; } Interface;
typedef struct { int left,top,right,bottom; } WindowRect;
typedef struct {
    Handle window; U message; unsigned long long wparam, lparam;
    U time; int x,y; U reserved;
} Message;
typedef struct {
    U width, height, format, count, msaa, quality, effect;
    Handle window;
    int windowed, autoDepth; U depthFormat, flags, refresh, interval;
} Swap;
_Static_assert(sizeof(Handle)==8 && sizeof(Message)==48 && sizeof(Swap)==64,"Win64 layout");
#define EXPORT __declspec(dllimport)
EXPORT Handle __stdcall CreateWindowExA(U,const char*,const char*,U,int,int,int,int,Handle,Handle,Handle,void*);
EXPORT int __stdcall AdjustWindowRect(WindowRect*,U,int);
EXPORT int __stdcall IsWindow(Handle);
EXPORT short __stdcall GetAsyncKeyState(int);
EXPORT int __stdcall PeekMessageA(Message*,Handle,U,U,U);
EXPORT int __stdcall TranslateMessage(const Message*);
EXPORT long long __stdcall DispatchMessageA(const Message*);
EXPORT __declspec(noreturn) void __stdcall ExitProcess(U);
EXPORT const char *__stdcall GetCommandLineA(void);
EXPORT Handle __stdcall GetStdHandle(U);
EXPORT int __stdcall WriteFile(Handle,const void*,U,U*,void*);
EXPORT void __stdcall Sleep(U);
EXPORT Interface *__stdcall Direct3DCreate9(U);

typedef U (__stdcall *ReleaseFn)(Interface*);
typedef int (__stdcall *CreateFn)(Interface*,U,U,Handle,U,Swap*,Interface**);
typedef int (__stdcall *PresentFn)(Interface*,void*,void*,Handle,void*);
typedef int (__stdcall *SceneFn)(Interface*);
typedef int (__stdcall *ClearFn)(Interface*,U,void*,U,U,float,U);
typedef int (__stdcall *RenderStateFn)(Interface*,U,U);
typedef int (__stdcall *FormatFn)(Interface*,U);
typedef int (__stdcall *DrawFn)(Interface*,U,U,const void*,U);

static Interface *api,*device;
static Handle window;
static Swap swap;
int _fltused;

static int open_window(int visible) {
    U style=0x00ca0000u|(visible?0x10000000u:0);
    WindowRect rect={0,0,W,H};
    if(!AdjustWindowRect(&rect,style,0)) return 10;
    window=CreateWindowExA(0,"STATIC","Aster - Shard Patrol",style,
        100,100,rect.right-rect.left,rect.bottom-rect.top,0,0,0,0);
    if(!window) return 11;
    api=Direct3DCreate9(32);
    if(!api) return 12;
    swap.width=W; swap.height=H; swap.count=1; swap.effect=1;
    swap.window=window; swap.windowed=1; swap.interval=0x80000000u;
    if(((CreateFn)api->v[16])(api,0,1,window,0x20,&swap,&device)<0 || !device) return 13;
    RenderStateFn state=(RenderStateFn)device->v[57];
    if(state(device,22,1)<0 || state(device,137,0)<0 || state(device,7,0)<0) return 14;
    if(((FormatFn)device->v[89])(device,0x44)<0) return 15;
    return 0;
}
static void close_window(void) {
    if(device) ((ReleaseFn)device->v[2])(device);
    if(api) ((ReleaseFn)api->v[2])(api);
}
static int present(void) {
    if(((ClearFn)device->v[43])(device,0,0,1,0xff000000u|SKY,1.0f,0)<0) return 16;
    if(((SceneFn)device->v[41])(device)<0) return 17;
    int result=((DrawFn)device->v[83])(device,4,(U)count/3,batch,20);
    if(((SceneFn)device->v[42])(device)<0 || result<0) return 18;
    if(((PresentFn)device->v[17])(device,0,0,0,0)<0) return 19;
    return 0;
}
static int held(int key) { return GetAsyncKeyState(key)<0; }
static int poll_input(void) {
    Message msg;
    while(PeekMessageA(&msg,0,0,0,1)) {
        if(msg.message==18) return -1;
        TranslateMessage(&msg);
        DispatchMessageA(&msg);
    }
    if(!IsWindow(window) || held(27)) return -1;
    int buttons=0;
    if(held(37)||held('A')) buttons|=LEFT;
    if(held(39)||held('D')) buttons|=RIGHT;
    if(held(38)||held('W')) buttons|=UP;
    if(held(40)||held('S')) buttons|=DOWN;
    if(held(32)) buttons|=SHOOT;
    if(held('P')) buttons|=PAUSE;
    return buttons;
}
