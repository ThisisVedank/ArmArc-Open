// Win64 declarations used by the independent Direct3D 11 client.
typedef unsigned int U;
typedef unsigned long long Size;
typedef void *Handle;
typedef void (__stdcall *Function)(void);
typedef struct { Function *v; } Object;
typedef struct { U data1; unsigned short data2,data3; unsigned char data4[8]; } Guid;
typedef struct { int left,top,right,bottom; } Rect;
typedef struct { Handle hwnd; U message; Size wparam,lparam; U time; int x,y; U reserved; } Message;
typedef struct {
    U width,height,rate_numerator,rate_denominator,format,scanline,scaling;
    U samples,quality,usage,count;
    Handle window;
    U windowed,effect,flags;
} SwapDesc;
typedef struct {
    U width,height,levels,array_size,format,samples,quality,usage,bind,cpu,misc;
} TextureDesc;
typedef struct { U bytes,usage,bind,cpu,misc,stride; } BufferDesc;
typedef struct { const void *data; U pitch,slice; } InitialData;
typedef struct { const unsigned char *data; U row_pitch,depth_pitch; } Mapping;
typedef struct {
    const char *name;
    U index,format,slot,offset,classification,step;
} Element;
typedef struct { float x,y,width,height,near,far; } Viewport;
_Static_assert(sizeof(Size)==8 && sizeof(Message)==48 && sizeof(Guid)==16,"Win64 layout");
_Static_assert(sizeof(SwapDesc)==72 && sizeof(TextureDesc)==44 && sizeof(BufferDesc)==24,"D3D11 descriptors");
_Static_assert(sizeof(InitialData)==16 && sizeof(Mapping)==16 && sizeof(Element)==32 && sizeof(Viewport)==24,"D3D11 layout");

#define DLL __declspec(dllimport)
DLL __declspec(noreturn) void __stdcall ExitProcess(U);
DLL const char *__stdcall GetCommandLineA(void);
DLL Handle __stdcall GetStdHandle(U);
DLL int __stdcall WriteFile(Handle,const void*,U,U*,void*);
DLL void __stdcall Sleep(U);
DLL int __stdcall AdjustWindowRect(Rect*,U,int);
DLL Handle __stdcall CreateWindowExA(U,const char*,const char*,U,int,int,int,int,Handle,Handle,Handle,void*);
DLL int __stdcall DestroyWindow(Handle);
DLL int __stdcall IsWindow(Handle);
DLL short __stdcall GetAsyncKeyState(int);
DLL int __stdcall PeekMessageA(Message*,Handle,U,U,U);
DLL int __stdcall TranslateMessage(const Message*);
DLL long long __stdcall DispatchMessageA(const Message*);
DLL int __stdcall D3D11CreateDeviceAndSwapChain(Object*,U,Handle,U,const U*,U,U,
                                              const SwapDesc*,Object**,Object**,U*,Object**);
int _fltused;

#define METHOD(obj,slot,type) ((type)(obj)->v[slot])
typedef U (__stdcall *Release)(Object*);
typedef int (__stdcall *Present)(Object*,U,U);
typedef int (__stdcall *GetBuffer)(Object*,U,const Guid*,Object**);
typedef int (__stdcall *CreateBuffer)(Object*,const BufferDesc*,const InitialData*,Object**);
typedef int (__stdcall *CreateTexture2D)(Object*,const TextureDesc*,const InitialData*,Object**);
typedef int (__stdcall *CreateRenderTargetView)(Object*,Object*,const void*,Object**);
typedef int (__stdcall *CreateInputLayout)(Object*,const Element*,U,const void*,Size,Object**);
typedef int (__stdcall *CreateShader)(Object*,const void*,Size,Object*,Object**);
typedef void (__stdcall *SetShader)(Object*,Object*,Object*const*,U);
typedef void (__stdcall *Draw)(Object*,U,U);
typedef int (__stdcall *Map)(Object*,Object*,U,U,U,Mapping*);
typedef void (__stdcall *Unmap)(Object*,Object*,U);
typedef void (__stdcall *IASetInputLayout)(Object*,Object*);
typedef void (__stdcall *IASetVertexBuffers)(Object*,U,U,Object*const*,const U*,const U*);
typedef void (__stdcall *IASetPrimitiveTopology)(Object*,U);
typedef void (__stdcall *OMSetRenderTargets)(Object*,U,Object*const*,Object*);
typedef void (__stdcall *RSSetViewports)(Object*,U,const Viewport*);
typedef void (__stdcall *CopyResource)(Object*,Object*,Object*);
typedef void (__stdcall *ClearRenderTargetView)(Object*,Object*,const float*);
typedef void (__stdcall *ClearState)(Object*);
