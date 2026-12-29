// Freestanding Win64 test input. The application reads back its own D3D9
// render target and prints the actual X8R8G8B8 words at 24 sample points.
typedef unsigned int Word;
typedef void *Handle;
typedef struct Object { void (__stdcall **methods)(void); } Object;
typedef struct {
    Word width, height, format, count, msaa, quality, effect;
    Handle window;
    Word windowed, auto_depth, depth_format, flags, refresh, interval;
} Presentation;
typedef struct { int pitch; const unsigned char *data; } Lock;
typedef struct { float x, y, z, rhw; Word diffuse; } Vertex;
_Static_assert(sizeof(Vertex)==20 && sizeof(Presentation)==64 && sizeof(Lock)==16, "Win64 ABI");

#define DLL __declspec(dllimport)
DLL Handle __stdcall CreateWindowExA(Word,const char*,const char*,Word,int,int,int,int,Handle,Handle,Handle,void*);
DLL Object *__stdcall Direct3DCreate9(Word);
DLL Handle __stdcall GetStdHandle(Word);
DLL int __stdcall WriteFile(Handle,const void*,Word,Word*,void*);
DLL __declspec(noreturn) void __stdcall ExitProcess(Word);
int _fltused;

typedef Word (__stdcall *Release)(Object*);
typedef int (__stdcall *Create)(Object*,Word,Word,Handle,Word,Presentation*,Object**);
typedef int (__stdcall *GetTarget)(Object*,Word,Object**);
typedef int (__stdcall *CreateSurface)(Object*,Word,Word,Word,Word,Object**,Handle*);
typedef int (__stdcall *Copy)(Object*,Object*,Object*);
typedef int (__stdcall *LockRect)(Object*,Lock*,void*,Word);
typedef int (__stdcall *Simple)(Object*);
typedef int (__stdcall *Clear)(Object*,Word,void*,Word,Word,float,Word);
typedef int (__stdcall *SetState)(Object*,Word,Word);
typedef int (__stdcall *SetFVF)(Object*,Word);
typedef int (__stdcall *Draw)(Object*,Word,Word,const Vertex*,Word);
typedef int (__stdcall *Indexed)(Object*,Word,Word,Word,Word,const void*,Word,const Vertex*,Word);
#define METHOD(obj,n,type) ((type)(obj)->methods[n])
#define WIDTH 80
#define HEIGHT 64

static Presentation pp;
static Object *root, *device, *target, *staging;
static const Vertex list[] = {
    {-8,0,.5f,1,0xffe24026}, {34,0,.5f,1,0xffe24026}, {-8,40,.5f,1,0xffe24026},
    {40,0,.5f,1,0xffff0000}, {80,0,.5f,1,0xff00ff00}, {40,32,.5f,1,0xff0000ff},
};
static const Vertex strip[] = {
    {38,30,.5f,1,0xff3da666}, {75,30,.5f,1,0xff3da666},
    {38,60,.5f,1,0xff3da666}, {75,60,.5f,1,0xff3da666},
};
static const Vertex fan[] = {
    {7,32,.5f,1,0xff458bd4}, {35,32,.5f,1,0xff458bd4},
    {35,60,.5f,1,0xff458bd4}, {7,60,.5f,1,0xff458bd4},
};
static const Vertex overlap[] = {
    {44,45,.5f,1,0xffc977eb}, {70,45,.5f,1,0xffc977eb}, {70,60,.5f,1,0xffc977eb},
};
static const unsigned short order16[] = {0,1,2,3};
static const Word order32[] = {0,1,2};

static int draw(void) {
    SetState state=METHOD(device,57,SetState);
    if (state(device,22,1)<0 || state(device,137,0)<0 || state(device,7,0)<0) return 14;
    if (METHOD(device,89,SetFVF)(device,0x44)<0) return 15;
    if (METHOD(device,43,Clear)(device,0,0,1,0xff132435,1.0f,0)<0) return 16;
    if (METHOD(device,41,Simple)(device)<0) return 17;
    Draw plain=METHOD(device,83,Draw);
    Indexed indexed=METHOD(device,84,Indexed);
    int failed=plain(device,4,2,list,20)<0 || plain(device,6,2,fan,20)<0 ||
               indexed(device,5,0,4,2,order16,101,strip,20)<0 ||
               indexed(device,4,0,3,1,order32,102,overlap,20)<0;
    if (METHOD(device,42,Simple)(device)<0 || failed) return 18;
    return 0;
}

static int output(const Lock *lock) {
    static const unsigned char xs[]={2,8,20,36,50,68};
    static const unsigned char ys[]={3,13,36,55};
    static const char hex[]="0123456789abcdef";
    static char report[4*6*9];
    Word n=0, written=0;
    if (!lock->data || lock->pitch<WIDTH*4) return 24;
    for (Word y=0; y<4; ++y) {
        const Word *row=(const Word*)(lock->data+ys[y]*lock->pitch);
        for (Word x=0; x<6; ++x) {
            Word v=row[xs[x]];
            for (Word i=0; i<8; ++i) {
                report[n+7-i]=hex[v&15];
                v>>=4;
            }
            n+=8;
            report[n++]=x==5?'\n':' ';
        }
    }
    return WriteFile(GetStdHandle((Word)-11),report,n,&written,0) && written==n ? 0 : 25;
}

static int run(void) {
    Handle window=CreateWindowExA(0,"STATIC","ArmArc D3D9 readback",0x00ca0000u,
                                  100,100,240,180,0,0,0,0);
    if (!window) return 10;
    root=Direct3DCreate9(32);
    if (!root) return 11;
    pp.width=WIDTH; pp.height=HEIGHT; pp.format=22; pp.count=1; pp.effect=1;
    pp.window=window; pp.windowed=1; pp.interval=0x80000000u;
    if (METHOD(root,16,Create)(root,0,1,window,0x20,&pp,&device)<0 || !device) return 12;
    int status=draw();
    if (status) return status;
    if (METHOD(device,38,GetTarget)(device,0,&target)<0 || !target) return 20;
    if (METHOD(device,36,CreateSurface)(device,WIDTH,HEIGHT,22,2,&staging,0)<0 || !staging) return 21;
    if (METHOD(device,32,Copy)(device,target,staging)<0) return 22;
    Lock lock;
    if (METHOD(staging,13,LockRect)(staging,&lock,0,0x10)<0) return 23;
    status=output(&lock);
    if (METHOD(staging,14,Simple)(staging)<0) return 26;
    return status;
}

void start(void) {
    int status=run();
    if (staging) METHOD(staging,2,Release)(staging);
    if (target) METHOD(target,2,Release)(target);
    if (device) METHOD(device,2,Release)(device);
    if (root) METHOD(root,2,Release)(root);
    ExitProcess((Word)status);
}
