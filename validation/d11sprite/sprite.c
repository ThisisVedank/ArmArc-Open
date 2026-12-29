// Moonmoth. Hidden Win64 client exercising immutable textured triangles.
// Only the Windows ABI declarations are shared with the earlier D3D11 client.
#include "../d11/win64.h"
#include "atlas.h"
#include "shaders.h"

enum {
    FEATURE_11_0=0xb000, SDK_11=7, HARDWARE=1, WARP=5,
    RGBA8=28, FLOAT4=2, FLOAT2=16, SWAP_RENDER_TARGET=0x20,
    IMMUTABLE=1, STAGING=3, VERTEX_BUFFER=1, SHADER_RESOURCE=8,
    CPU_READ=0x20000, MAP_READ=1, TRIANGLE_LIST=4,
    POINT=0, WRAP=1, CLAMP=3, NEVER=1
};
typedef struct {
    U filter,address_u,address_v,address_w;
    float mip_bias;
    U anisotropy,comparison;
    float border[4],min_lod,max_lod;
} Sampler;
_Static_assert(sizeof(Sampler)==52,"D3D11_SAMPLER_DESC");
typedef int (__stdcall *CreateShaderResourceView)(Object*,Object*,const void*,Object**);
typedef int (__stdcall *CreateSamplerState)(Object*,const Sampler*,Object**);
typedef void (__stdcall *SetSlots)(Object*,U,U,Object*const*);
static Handle window;
static SwapDesc swap;
static Object *chain,*dev,*ctx,*surface,*rtv,*staging,*atlas_texture,*srv;
static Object *samplers[2],*vs,*ps,*vb,*layout;

static int option(const char *name) {
    const char *p=GetCommandLineA();
    int args=0;
    while(*p) {
        while(*p==' ' || *p=='\t') ++p;
        const char *q=name;
        int quoted=0,match=1;
        while(*p && (quoted || (*p!=' ' && *p!='\t'))) {
            if(*p=='"') quoted=!quoted;
            else if(*p==*q) ++q;
            else match=0;
            ++p;
        }
        if(args && match && !*q) return 1;
        args=1;
    }
    return 0;
}

static int open_target(void) {
    window=CreateWindowExA(0,"STATIC","Moonmoth",0x00ca0000u,
                           100,100,WIDTH,HEIGHT,0,0,0,0);
    if(!window) return 10;
    static const U drivers[]={HARDWARE,WARP};
    static const U level=FEATURE_11_0;
    U actual=0;
    swap.width=WIDTH; swap.height=HEIGHT; swap.format=RGBA8;
    swap.samples=1; swap.usage=SWAP_RENDER_TARGET; swap.count=1;
    swap.window=window; swap.windowed=1;
    for(U i=option("--warp")?1:0;i<2;i++) {
        int hr=D3D11CreateDeviceAndSwapChain(0,drivers[i],0,0,&level,1,SDK_11,
                                             &swap,&chain,&dev,&actual,&ctx);
        if(hr>=0) break;
        if(dev || chain || ctx) return 11;
    }
    if(!dev || !chain || !ctx || actual!=level) return 11;
    static const Guid texture2d={0x6f15aaf2,0xd208,0x4e89,{0x9a,0xb4,0x48,0x95,0x35,0xd3,0x4f,0x9c}};
    static const TextureDesc readback={WIDTH,HEIGHT,1,1,RGBA8,1,0,STAGING,0,CPU_READ,0};
    if(METHOD(chain,9,GetBuffer)(chain,0,&texture2d,&surface)<0 || !surface) return 12;
    if(METHOD(dev,9,CreateRenderTargetView)(dev,surface,0,&rtv)<0 || !rtv) return 13;
    if(METHOD(dev,5,CreateTexture2D)(dev,&readback,0,&staging)<0 || !staging) return 14;
    return 0;
}

static int upload(void) {
    static const TextureDesc desc={SIDE,SIDE,1,1,RGBA8,1,0,IMMUTABLE,SHADER_RESOURCE,0,0};
    static const InitialData pixels={atlas,sizeof atlas[0],0};
    static const Sampler modes[]={
        {POINT,CLAMP,CLAMP,CLAMP,0,1,NEVER,{0,0,0,0},0,0x1.fffffep127f},
        {POINT,WRAP,WRAP,WRAP,0,1,NEVER,{0,0,0,0},0,0x1.fffffep127f}
    };
    make_pixels();
    if(METHOD(dev,5,CreateTexture2D)(dev,&desc,&pixels,&atlas_texture)<0 || !atlas_texture) return 15;
    if(METHOD(dev,7,CreateShaderResourceView)(dev,atlas_texture,0,&srv)<0 || !srv) return 16;
    for(int i=0;i<2;i++)
        if(METHOD(dev,23,CreateSamplerState)(dev,modes+i,samplers+i)<0 || !samplers[i]) return 17+i;

    static const BufferDesc geometry={sizeof cards,IMMUTABLE,VERTEX_BUFFER,0,0,0};
    static const InitialData verts={cards,0,0};
    static const Element inputs[]={
        {"POSITION",0,FLOAT4,0,0,0,0},
        {"COLOR",0,FLOAT4,0,16,0,0},
        {"TEXCOORD",0,FLOAT2,0,32,0,0}
    };
    if(METHOD(dev,3,CreateBuffer)(dev,&geometry,&verts,&vb)<0 || !vb) return 19;
    if(METHOD(dev,12,CreateShader)(dev,vertex_dxbc,sizeof vertex_dxbc,0,&vs)<0 || !vs) return 20;
    if(METHOD(dev,15,CreateShader)(dev,pixel_dxbc,sizeof pixel_dxbc,0,&ps)<0 || !ps) return 21;
    if(METHOD(dev,11,CreateInputLayout)(dev,inputs,3,vertex_dxbc,sizeof vertex_dxbc,&layout)<0 || !layout) return 22;
    return 0;
}

static void render(void) {
    static const U stride=sizeof(Vertex),offset=0;
    static const Viewport viewport={0,0,WIDTH,HEIGHT,0,1};
    static const float background[]={8/255.0f,12/255.0f,32/255.0f,1};
    METHOD(ctx,33,OMSetRenderTargets)(ctx,1,&rtv,0);
    METHOD(ctx,44,RSSetViewports)(ctx,1,&viewport);
    METHOD(ctx,17,IASetInputLayout)(ctx,layout);
    METHOD(ctx,18,IASetVertexBuffers)(ctx,0,1,&vb,&stride,&offset);
    METHOD(ctx,24,IASetPrimitiveTopology)(ctx,TRIANGLE_LIST);
    METHOD(ctx,11,SetShader)(ctx,vs,0,0);
    METHOD(ctx,9,SetShader)(ctx,ps,0,0);
    METHOD(ctx,8,SetSlots)(ctx,0,1,&srv); // PSSetShaderResources(t0)
    METHOD(ctx,50,ClearRenderTargetView)(ctx,rtv,background);
    for(U i=0;i<2;i++) {
        METHOD(ctx,10,SetSlots)(ctx,0,1,&samplers[i]); // PSSetSamplers(s0)
        METHOD(ctx,13,Draw)(ctx,PER_DRAW,i*PER_DRAW);
    }
}

static int write_bytes(Handle output,const void *src,U len) {
    U done=0;
    return WriteFile(output,src,len,&done,0) && done==len;
}

static int report(const Mapping *image,int raw) {
    if(!image->data || image->row_pitch<WIDTH*4) return 24;
    Handle output=GetStdHandle((U)-11);
    if(raw) {
        for(Size i=0;i<HEIGHT;i++)
            if(!write_bytes(output,image->data+i*image->row_pitch,WIDTH*4)) return 25;
        return 0;
    }
    static const unsigned short coords[][2]={
        {2,2},{10,10},{100,10},{197,199},{16,16},{190,191},{41,47},{166,47},
        {59,78},{137,79},{42,119},{164,119},{98,146},{110,146},{97,53},{115,13},
        {209,9},{220,12},{214,44},{226,29},{286,86},{300,11},{314,29},{365,81},
        {209,97},{220,100},{214,132},{226,117},{286,174},{300,99},{314,117},{365,169},
        {208,188},{223,190},{247,192},{287,196},{296,196},{336,192},{360,190},{375,188},
        {9,210},{36,232},{57,234},{100,232},{172,213},{299,218},{370,242},{382,255}
    };
    enum { SAMPLES=sizeof coords/sizeof coords[0] };
    static const char hex[]="0123456789abcdef";
    static char result[SAMPLES*9];
    U pos=0;
    for(U i=0;i<SAMPLES;i++) {
        const unsigned char *pixel=image->data+(Size)coords[i][1]*image->row_pitch+4*coords[i][0];
        for(int k=3;k>=0;k--) {
            result[pos++]=hex[pixel[k]>>4]; result[pos++]=hex[pixel[k]&15];
        }
        result[pos++]=i%8==7?'\n':' ';
    }
    return write_bytes(output,result,pos)?0:25;
}

static int run(void) {
    int status=open_target();
    if(status) return status;
    status=upload();
    if(status) return status;
    render();
    METHOD(ctx,47,CopyResource)(ctx,staging,surface);
    Mapping image;
    if(METHOD(ctx,14,Map)(ctx,staging,0,MAP_READ,0,&image)<0) return 23;
    status=report(&image,option("--rgba"));
    METHOD(ctx,15,Unmap)(ctx,staging,0);
    if(status) return status;
    return METHOD(chain,8,Present)(chain,0,0)<0?26:0;
}

static void drop(Object *obj) { if(obj) METHOD(obj,2,Release)(obj); }
void start(void) {
    int status=run();
    if(ctx) METHOD(ctx,110,ClearState)(ctx);
    drop(layout); drop(ps); drop(vs); drop(vb); drop(samplers[1]); drop(samplers[0]);
    drop(srv); drop(atlas_texture); drop(staging); drop(rtv); drop(surface);
    drop(ctx); drop(chain); drop(dev);
    if(window && !DestroyWindow(window) && !status) status=27;
    ExitProcess((U)status);
}
