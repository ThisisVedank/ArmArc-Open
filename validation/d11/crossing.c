// Dawn Crossing. A freestanding Windows x64 Direct3D 11 application.
// --verify samples the actual staging texture. --demo animates the same scene.
#include "win64.h"
#include "scene.h"
#include "shaders.h"

enum {
    HARDWARE=1, WARP=5, LEVEL_11_0=0xb000, SDK=7,
    RGBA8=28, FLOAT4=2, RENDER_TARGET_OUTPUT=0x20,
    IMMUTABLE=1, STAGING=3, VERTEX_BUFFER=1, CPU_READ=0x20000, MAP_READ=1,
    TRIANGLELIST=4
};
static Handle window;
static Object *chain,*device,*ctx,*target,*view,*staging,*layout,*buffer,*vs,*ps,*swizzle;
static Vertex vertices[VERTICES];
static SwapDesc swap;

static int argument(const char *name) {
    const char *p=GetCommandLineA();
    int first=1;
    while(*p) {
        while(*p==' ' || *p=='\t') ++p;
        int quoted=0, different=0;
        const char *n=name;
        while(*p && (quoted || (*p!=' ' && *p!='\t'))) {
            if(*p=='"') quoted=!quoted;
            else if(*n==*p) ++n;
            else different=1;
            ++p;
        }
        if(!first && !different && !*n) return 1;
        first=0;
    }
    return 0;
}

static int open_device(int show) {
    U style=0x00ca0000u|(show?0x10000000u:0);
    Rect rect={0,0,WIDTH,HEIGHT};
    if(!AdjustWindowRect(&rect,style,0)) return 10;
    window=CreateWindowExA(0,"STATIC","Dawn Crossing",style,100,100,
                           rect.right-rect.left,rect.bottom-rect.top,0,0,0,0);
    if(!window) return 11;

    swap.width=WIDTH; swap.height=HEIGHT; swap.format=RGBA8;
    swap.samples=1; swap.usage=RENDER_TARGET_OUTPUT; swap.count=1;
    swap.window=window; swap.windowed=1;
    static const U drivers[]={HARDWARE,WARP};
    static const U level=LEVEL_11_0;
    U actual=0;
    for(U i=argument("--warp")?1u:0u;i<LENGTH(drivers);i++) {
        int hr=D3D11CreateDeviceAndSwapChain(0,drivers[i],0,0,&level,1,SDK,
                                            &swap,&chain,&device,&actual,&ctx);
        if(hr>=0) return chain && device && ctx && actual==level ? 0 : 13;
        if(chain || device || ctx) break;
    }
    return 12;
}

static void append(U start,const Vertex *data,U length) {
    for(U i=0;i<length;i++) vertices[start+i]=data[i];
}

static int prepare(int readback) {
    static const Guid texture2d={0x6f15aaf2,0xd208,0x4e89,{0x9a,0xb4,0x48,0x95,0x35,0xd3,0x4f,0x9c}};
    static const TextureDesc staging_desc={WIDTH,HEIGHT,1,1,RGBA8,1,0,STAGING,0,CPU_READ,0};
    static const Element elements[]={
        {"POSITION",0,FLOAT4,0,0,0,0},
        {"COLOR",0,FLOAT4,0,16,0,0}
    };
    static const BufferDesc buffer_desc={sizeof vertices,IMMUTABLE,VERTEX_BUFFER,0,0,0};
    static const InitialData initial={vertices,0,0};
    if(METHOD(chain,9,GetBuffer)(chain,0,&texture2d,&target)<0 || !target) return 14;
    if(METHOD(device,9,CreateRenderTargetView)(device,target,0,&view)<0 || !view) return 15;
    if(readback && (METHOD(device,5,CreateTexture2D)(device,&staging_desc,0,&staging)<0 || !staging)) return 16;
    if(METHOD(device,12,CreateShader)(device,vertex_dxbc,sizeof vertex_dxbc,0,&vs)<0 || !vs) return 17;
    if(METHOD(device,15,CreateShader)(device,pixel_dxbc,sizeof pixel_dxbc,0,&ps)<0 || !ps) return 18;
    if(METHOD(device,15,CreateShader)(device,swizzle_dxbc,sizeof swizzle_dxbc,0,&swizzle)<0 || !swizzle) return 19;
    if(METHOD(device,11,CreateInputLayout)(device,elements,LENGTH(elements),
                                         vertex_dxbc,sizeof vertex_dxbc,&layout)<0 || !layout) return 20;
    append(SKY_START,sky,LENGTH(sky)); append(HILLS_START,hills,LENGTH(hills));
    append(SHORE_START,shore,LENGTH(shore)); append(MOTION_START,motion,LENGTH(motion));
    if(METHOD(device,3,CreateBuffer)(device,&buffer_desc,&initial,&buffer)<0 || !buffer) return 21;

    static const U stride=sizeof(Vertex), offset=0;
    static const Viewport viewport={0,0,WIDTH,HEIGHT,0,1};
    METHOD(ctx,33,OMSetRenderTargets)(ctx,1,&view,0);
    METHOD(ctx,44,RSSetViewports)(ctx,1,&viewport);
    METHOD(ctx,17,IASetInputLayout)(ctx,layout);
    METHOD(ctx,18,IASetVertexBuffers)(ctx,0,1,&buffer,&stride,&offset);
    METHOD(ctx,24,IASetPrimitiveTopology)(ctx,TRIANGLELIST);
    METHOD(ctx,11,SetShader)(ctx,vs,0,0);
    return 0;
}

static void paint(U frame) {
    static const float night[]={9/255.0f,13/255.0f,35/255.0f,1.0f};
    SetShader pixel=METHOD(ctx,9,SetShader);
    Draw draw=METHOD(ctx,13,Draw);
    METHOD(ctx,50,ClearRenderTargetView)(ctx,view,night);
    pixel(ctx,ps,0,0);
    draw(ctx,LENGTH(sky),SKY_START);
    pixel(ctx,swizzle,0,0);
    draw(ctx,LENGTH(hills),HILLS_START);
    pixel(ctx,ps,0,0);
    draw(ctx,LENGTH(shore),SHORE_START);
    draw(ctx,STEP,MOTION_START+frame*STEP);
}

static int capture(void) {
    // Points inside the clear border, sky, sun, hills, shore, glider and water.
    static const unsigned short samples[][2]={
        {3,2},{24,31},{238,99},{327,64},{328,110},{93,77},
        {111,74},{198,104},{245,121},{352,126},{436,85},{308,138},
        {32,148},{107,125},{229,143},{464,113},{482,152},{456,247},
        {239,70},{255,74},{252,84},{195,190},{298,158},{319,199},
        {120,184},{200,228},{360,262},{260,240},{28,259},{506,283},
    };
    static const char hex[]="0123456789abcdef";
    static char report[LENGTH(samples)*9];
    Mapping mapped;
    METHOD(ctx,47,CopyResource)(ctx,staging,target);
    if(METHOD(ctx,14,Map)(ctx,staging,0,MAP_READ,0,&mapped)<0) return 22;
    int valid=mapped.data && mapped.row_pitch>=WIDTH*4;
    U n=0;
    if(valid) for(U i=0;i<LENGTH(samples);i++) {
        const unsigned char *p=mapped.data+(Size)samples[i][1]*mapped.row_pitch+4*samples[i][0];
        for(int k=3;k>=0;k--) {
            report[n++]=hex[p[k]>>4];
            report[n++]=hex[p[k]&15];
        }
        report[n++]=i%6==5?'\n':' ';
    }
    METHOD(ctx,15,Unmap)(ctx,staging,0);
    if(!valid) return 23;
    U done=0;
    if(!WriteFile(GetStdHandle((U)-11),report,n,&done,0) || done!=n) return 24;
    return 0;
}

static int active(void) {
    Message msg;
    while(PeekMessageA(&msg,0,0,0,1)) {
        if(msg.message==18) return 0;
        TranslateMessage(&msg);
        DispatchMessageA(&msg);
    }
    return IsWindow(window) && GetAsyncKeyState(27)>=0;
}

static int run(void) {
    int demo=argument("--demo") && !argument("--verify");
    int status=open_device(demo);
    if(status) return status;
    status=prepare(!demo);
    if(status) return status;
    for(U frame=0;frame<(demo?FRAMES:1u);frame++) {
        if(demo && !active()) break;
        paint(demo?frame:FRAMES/2);
        if(!demo) {
            status=capture();
            if(status) return status;
        }
        if(METHOD(chain,8,Present)(chain,0,0)<0) return 25;
        if(demo) Sleep(16);
    }
    return 0;
}

static void drop(Object *p) { if(p) METHOD(p,2,Release)(p); }
void start(void) {
    int status=run();
    if(ctx) METHOD(ctx,110,ClearState)(ctx);
    drop(buffer); drop(layout); drop(swizzle); drop(ps); drop(vs);
    drop(staging); drop(view); drop(target); drop(ctx); drop(chain); drop(device);
    if(window && IsWindow(window) && !DestroyWindow(window) && !status) status=26;
    ExitProcess((U)status);
}
