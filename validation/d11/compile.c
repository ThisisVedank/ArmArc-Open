// Freestanding Win64 shader compiler client. The build supplies source.h, ENTRY and PROFILE.
typedef unsigned int U;
typedef unsigned long long Size;
typedef struct Blob Blob;
typedef struct {
    void *query, *retain;
    U (__stdcall *release)(Blob *);
    void *(__stdcall *data)(Blob *);
    Size (__stdcall *size)(Blob *);
} BlobMethods;
struct Blob { BlobMethods *methods; };
#define DLL __declspec(dllimport)
DLL int __stdcall D3DCompile(const void*,Size,const char*,void*,void*,const char*,const char*,U,U,Blob**,Blob**);
DLL void *__stdcall GetStdHandle(U);
DLL int __stdcall WriteFile(void *,const void *,U,U *,void *);
DLL __declspec(noreturn) void __stdcall ExitProcess(U);
#include "source.h"
static int output(Blob *data,int channel) {
    U done=0;
    Size size=data->methods->size(data);
    return size<=0xffffffffu && WriteFile(GetStdHandle((U)channel), data->methods->data(data),
                                        (U)size, &done, 0) && done==size;
}
void start(void) {
    Blob *code=0, *messages=0;
    int hr=D3DCompile(scene_hlsl,scene_hlsl_len,"scene.hlsl",0,0,ENTRY,PROFILE,0,0,&code,&messages);
    if(messages) { output(messages,-12); messages->methods->release(messages); }
    int success=hr>=0 && code && output(code,-11);
    if(code) code->methods->release(code);
    ExitProcess(success?0:1);
}
