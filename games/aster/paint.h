// Aster emits Direct3D 9 triangle lists with transformed, diffuse-color vertices.
// Colors in the drawing routines are 0xRRGGBB. There are no external assets.
enum { W=768, H=432, TRIANGLES=8192, SKY=0x090b23 };
typedef unsigned int U;
typedef struct { U x, y, z, rhw, color; } Vertex;
_Static_assert(sizeof(Vertex)==20, "D3DFVF_XYZRHW | D3DFVF_DIFFUSE");
static Vertex batch[TRIANGLES*3];
static int count, overflow;
static U positive[2048];

// Coordinate components stay in the exactly representable integer range.
// Build IEEE 754 encodings once so the game needs no floating-point library.
static void coordinates(void) {
    U base=0x3f800000, step=0x00800000;
    unsigned boundary=2;
    for(unsigned x=1;x<2048;x++) {
        if(x==boundary) { step>>=1; boundary*=2; }
        positive[x]=base; base+=step;
    }
}
static int absi(int n) { return n<0?-n:n; }
static int clamp(int n,int a,int b) { return n<a?a:(n>b?b:n); }
static U coord(int n) {
    if((unsigned)(n+2047)>4094u) { overflow=1; return 0; }
    return positive[absi(n)] | ((U)n&0x80000000u);
}
static int sine(int angle) {
    static const int table[]={0,100,200,297,392,483,569,650,724,792,851,903,946,980,1004,1019,1024};
    int i=angle&15;
    int v=table[(angle&16)?16-i:i];
    return (angle&32)?-v:v;
}
static int cosine(int a) { return sine(a+16); }
static U blend(U a,U b,int t) {
    U k=(U)t, j=256u-k;
    return ((((a&0xff00ffu)*j+(b&0xff00ffu)*k)>>8)&0xff00ffu)
         | ((((a&0x00ff00u)*j+(b&0x00ff00u)*k)>>8)&0x00ff00u);
}
static void __attribute__((noinline)) tri3(int ax,int ay,U a,int bx,int by,U b,int cx,int cy,U c) {
    if(count>TRIANGLES*3-3) { overflow=1; return; }
    Vertex *v=batch+count; count+=3;
    v[0].x=coord(ax); v[0].y=coord(ay); v[0].color=0xff000000u|a;
    v[1].x=coord(bx); v[1].y=coord(by); v[1].color=0xff000000u|b;
    v[2].x=coord(cx); v[2].y=coord(cy); v[2].color=0xff000000u|c;
    v[0].z=v[1].z=v[2].z=0x3f000000u;
    v[0].rhw=v[1].rhw=v[2].rhw=0x3f800000u;
}
static void tri(int x,int y,int x2,int y2,int x3,int y3,U c) {
    tri3(x,y,c,x2,y2,c,x3,y3,c);
}
static void quad(int a,int b,int c,int d,int e,int f,int g,int h,U color) {
    tri(a,b,c,d,e,f,color); tri(a,b,e,f,g,h,color);
}
static void box(int x,int y,int w,int h,U color) {
    quad(x,y,x+w,y,x+w,y+h,x,y+h,color);
}
static void wash(int x,int y,int w,int h,U top,U bottom) {
    tri3(x,y,top,x+w,y,top,x+w,y+h,bottom);
    tri3(x,y,top,x+w,y+h,bottom,x,y+h,bottom);
}
static void line(int ax,int ay,int bx,int by,int w,U color) {
    int x=0,y=0;
    if(absi(bx-ax)>absi(by-ay)) y=w; else x=w;
    quad(ax,ay,bx,by,bx+x,by+y,ax+x,ay+y,color);
}
static void diamond(int x,int y,int w,int h,U color) {
    quad(x-w,y,x,y-h,x+w,y,x,y+h,color);
}
static void burst(int x,int y,int r,U color,U core) {
    diamond(x,y,r,2,color);
    diamond(x,y,2,r,color);
    diamond(x,y,3,3,core);
}
static void disk(int x,int y,int radius,U color) {
    int px=x+radius, py=y;
    for(int a=4;a<=64;a+=4) {
        int nx=x+cosine(a)*radius/1024, ny=y+sine(a)*radius/1024;
        tri(x,y,px,py,nx,ny,color); px=nx; py=ny;
    }
}

// Original 5-by-7 caps and numerals, stored in five top-to-bottom columns.
static const unsigned char glyph[][5]={
    {126,9,9,9,126}, {127,73,73,73,54}, {62,65,65,65,65}, {127,65,65,65,62},
    {127,73,73,73,65},{127,9,9,9,1}, {62,65,73,73,121}, {127,8,8,8,127},
    {65,65,127,65,65},{32,64,64,64,63}, {127,8,20,34,65}, {127,64,64,64,64},
    {127,2,12,2,127}, {127,4,8,16,127}, {62,65,65,65,62}, {127,9,9,9,6},
    {62,65,81,33,94}, {127,9,25,41,70}, {70,73,73,73,49}, {1,1,127,1,1},
    {63,64,64,64,63}, {31,32,64,32,31}, {127,32,24,32,127},{99,20,8,20,99},
    {3,4,120,4,3}, {97,81,73,69,67},
    {62,81,73,69,62}, {64,66,127,64,64}, {113,73,73,73,70}, {65,73,73,73,54},
    {15,8,8,8,127}, {79,73,73,73,49}, {62,73,73,73,49}, {1,1,121,5,3},
    {54,73,73,73,54}, {70,73,73,73,62}, {64,32,28,2,1}, {8,8,8,8,8},
    {0,0,54,0,0}, {0,0,64,0,0}
};
static void symbol(int x,int y,int s,int ch,U ink) {
    int id;
    if(ch>='A'&&ch<='Z') id=ch-'A';
    else if(ch>='0'&&ch<='9') id=ch-'0'+26;
    else if(ch=='/') id=36;
    else if(ch=='-') id=37;
    else if(ch==':') id=38;
    else if(ch=='.') id=39;
    else return;
    for(int i=0;i<5;++i) {
        unsigned bits=glyph[id][i];
        int b=0;
        while(bits) {
            while(!(bits&1)) { b++; bits>>=1; }
            int from=b;
            while(bits&1) { b++; bits>>=1; }
            box(x+i*s,y+from*s,s,(b-from)*s,ink);
        }
    }
}
static void text(int x,int y,int s,int gap,const char *p,U color) {
    while(*p) { symbol(x,y,s,*p++,color); x+=s*5+gap; }
}
static void number(int x,int y,int s,int digits,int n,U color) {
    x+=(digits-1)*(6*s);
    for(int i=0;i<digits;i++) {
        symbol(x,y,s,'0'+n%10,color); x-=6*s; n/=10;
    }
}
