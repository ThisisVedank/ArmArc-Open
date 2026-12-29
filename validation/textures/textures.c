// Freestanding x64 Windows D3D9 input. No host code, game assets or CRT.
// Read a small pattern back from the device and print raw X8R8G8B8 samples.
typedef unsigned int U;
typedef void *Handle;
typedef struct Object { void (__stdcall **table)(void); } Object;
typedef struct {
    U width, height, format, count, msaa, quality, effect;
    Handle window;
    U windowed, auto_depth, depth_format, flags, refresh, interval;
} Present;
typedef struct { int pitch; unsigned char *data; } Lock;
typedef struct { float x,y,z,rhw; U color; } Solid;
typedef struct { float x,y,z,rhw; U color; float u,v; } Textured;
_Static_assert(sizeof(Solid)==20 && sizeof(Textured)==28 && sizeof(Present)==64 && sizeof(Lock)==16, "Win64 ABI");

#define DLL __declspec(dllimport)
DLL Handle __stdcall CreateWindowExA(U,const char*,const char*,U,int,int,int,int,Handle,Handle,Handle,void*);
DLL Object *__stdcall Direct3DCreate9(U);
DLL Handle __stdcall GetStdHandle(U);
DLL int __stdcall WriteFile(Handle,const void*,U,U*,void*);
DLL __declspec(noreturn) void __stdcall ExitProcess(U);
int _fltused;

typedef U (__stdcall *Release)(Object*);
typedef int (__stdcall *Create)(Object*,U,U,Handle,U,Present*,Object**);
typedef int (__stdcall *CreateTexture)(Object*,U,U,U,U,U,U,Object**,Handle*);
typedef int (__stdcall *TextureLock)(Object*,U,Lock*,const void*,U);
typedef int (__stdcall *Bind)(Object*,U,Object*);
typedef int (__stdcall *State)(Object*,U,U);
typedef int (__stdcall *Stage)(Object*,U,U,U);
typedef int (__stdcall *Draw)(Object*,U,U,const void*,U);
typedef int (__stdcall *Indexed)(Object*,U,U,U,U,const void*,U,const void*,U);
typedef int (__stdcall *Clear)(Object*,U,void*,U,U,float,U);
typedef int (__stdcall *CreateSurface)(Object*,U,U,U,U,Object**,Handle*);
typedef int (__stdcall *Target)(Object*,U,Object**);
typedef int (__stdcall *Copy)(Object*,Object*,Object*);
typedef int (__stdcall *SurfaceLock)(Object*,Lock*,void*,U);
typedef int (__stdcall *One)(Object*,U);
typedef int (__stdcall *Simple)(Object*);
#define CALL(obj,i,T) ((T)(obj)->table[i])
#define DEVICE(i,T) CALL(device,i,T)
#define RS(k,v) DEVICE(57,State)(device,k,v)
#define TSS(k,v) DEVICE(67,Stage)(device,0,k,v)
#define SS(k,v) DEVICE(69,Stage)(device,0,k,v)

static Present pp;
static Object *root, *device, *texture, *target, *staging;
static const unsigned short order[]={0,1,2,2,1,3};

// Six textured rectangles followed by two diffuse-only rectangles. Screen
// coordinates are pretransformed. The first two rectangles deliberately
// use negative and repeated UV coordinates with different address modes.
#define UVQUAD(x,y,c,a,b) {{x,y,.5f,1,c,a,a},{x+24,y,.5f,1,c,b,a}, \
                             {x,y+32,.5f,1,c,a,b},{x+24,y+32,.5f,1,c,b,b}}
static const Textured tex[][4]={
    UVQUAD(0,0,0xffffffff,-.5f,1.5f),
    UVQUAD(24,0,0xffffffff,-.5f,1.5f),
    UVQUAD(48,0,0xffffffff,0,1),
    UVQUAD(72,0,0xffc08040,0,1),
    UVQUAD(0,32,0x80ffffff,0,1),
    UVQUAD(24,32,0xffffffff,0,1)
};
#define QUAD(x,c) {{x,32,.5f,1,c},{x+24,32,.5f,1,c},{x,64,.5f,1,c},{x+24,64,.5f,1,c}}
static const Solid color[][4]={QUAD(48,0x8040ec70),QUAD(72,0x80601140)};
static const U original[4]={0x80f02040,0xc020e040,0x404040f0,0xffe0c020};
static const U revised[4]={0xffb24499,0xffb24499,0xffb24499,0xffb24499};

static int upload(const U *pixels) {
    Lock lock;
    if (CALL(texture,19,TextureLock)(texture,0,&lock,0,0)<0) return 0;
    if (!lock.data || lock.pitch<8) return 0;
    U *first=(U*)lock.data, *second=(U*)(lock.data+lock.pitch);
    first[0]=pixels[0]; first[1]=pixels[1];
    second[0]=pixels[2]; second[1]=pixels[3];
    return CALL(texture,20,One)(texture,0)>=0;
}

static int rect(U i) {
    return DEVICE(84,Indexed)(device,4,0,4,2,order,101,tex[i],28)>=0;
}

static int draw(void) {
    if (DEVICE(23,CreateTexture)(device,2,2,1,0,21,1,&texture,0)<0 || !texture) return 20;
    if (!upload(original)) return 21;
    if (RS(22,1)<0 || RS(137,0)<0 || RS(7,0)<0) return 22;
    if (DEVICE(43,Clear)(device,0,0,1,0xff203040,1.0f,0)<0) return 23;
    if (DEVICE(89,One)(device,0x144)<0 || DEVICE(65,Bind)(device,0,texture)<0) return 24;
    if (TSS(1,4)<0 || TSS(2,2)<0 || TSS(3,0)<0 || TSS(4,2)<0 ||
        TSS(5,2)<0 || TSS(6,0)<0 || SS(7,0)<0) return 25;
    if (DEVICE(41,Simple)(device)<0) return 26;
    if (SS(1,1)<0 || SS(2,1)<0 || SS(5,1)<0 || SS(6,1)<0 || !rect(0)) return 27;
    if (SS(1,3)<0 || SS(2,3)<0 || !rect(1)) return 28;
    if (SS(5,2)<0 || SS(6,2)<0 || !rect(2)) return 29;
    if (SS(5,1)<0 || SS(6,1)<0 || !rect(3)) return 30;
    if (RS(19,5)<0 || RS(20,6)<0 || RS(27,1)<0 || TSS(4,4)<0 || !rect(4)) return 31;
    if (DEVICE(42,Simple)(device)<0 || DEVICE(65,Bind)(device,0,0)<0) return 32;

    // Change the same texture before readback. Earlier draws retain their
    // original pixels. No second clear occurs between these two scenes.
    if (!upload(revised)) return 33;
    if (DEVICE(65,Bind)(device,0,texture)<0 || DEVICE(41,Simple)(device)<0) return 34;
    if (RS(27,0)<0 || !rect(5) || DEVICE(65,Bind)(device,0,0)<0) return 35;
    if (DEVICE(89,One)(device,0x44)<0 || RS(27,1)<0) return 36;
    if (DEVICE(83,Draw)(device,5,2,color[0],20)<0) return 37;
    if (RS(19,2)<0 || DEVICE(83,Draw)(device,5,2,color[1],20)<0) return 38;
    if (DEVICE(42,Simple)(device)<0) return 39;
    return 0;
}

static int samples(void) {
    static const unsigned char xs[]={2,21,26,45,57,63,75,93};
    static const unsigned char ys[]={3,19,35,51};
    static const char hex[]="0123456789abcdef";
    static char report[4*8*9];
    if (DEVICE(38,Target)(device,0,&target)<0 || !target) return 40;
    if (DEVICE(36,CreateSurface)(device,96,64,22,2,&staging,0)<0 || !staging) return 41;
    if (DEVICE(32,Copy)(device,target,staging)<0) return 42;
    Lock lock;
    if (CALL(staging,13,SurfaceLock)(staging,&lock,0,0x10)<0) return 43;
    if (!lock.data || lock.pitch<384) return 44;
    U n=0,written=0;
    for (U y=0; y<4; ++y) {
        const U *row=(const U*)(lock.data+ys[y]*lock.pitch);
        for (U x=0; x<8; ++x) {
            U value=row[xs[x]];
            for (U i=0; i<8; ++i) { report[n+7-i]=hex[value&15]; value>>=4; }
            n+=8;
            report[n++]=x==7?'\n':' ';
        }
    }
    if (CALL(staging,14,Simple)(staging)<0) return 45;
    return WriteFile(GetStdHandle((U)-11),report,n,&written,0) && written==n ? 0 : 46;
}

static int run(void) {
    Handle window=CreateWindowExA(0,"STATIC","D3D9 texture validation",0x00ca0000u,
                                  100,100,240,180,0,0,0,0);
    if (!window) return 10;
    root=Direct3DCreate9(32);
    if (!root) return 11;
    pp.width=96; pp.height=64; pp.format=22; pp.count=1; pp.effect=1;
    pp.window=window; pp.windowed=1; pp.interval=0x80000000u;
    if (CALL(root,16,Create)(root,0,1,window,0x20,&pp,&device)<0 || !device) return 12;
    int status=draw();
    if (status) return status;
    return samples();
}

void start(void) {
    int status=run();
    if (staging) CALL(staging,2,Release)(staging);
    if (target) CALL(target,2,Release)(target);
    if (texture) CALL(texture,2,Release)(texture);
    if (device) CALL(device,2,Release)(device);
    if (root) CALL(root,2,Release)(root);
    ExitProcess((U)status);
}
