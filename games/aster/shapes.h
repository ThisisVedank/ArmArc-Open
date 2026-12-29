static void ship(int x,int y,int scale,int tilt,int frame,int firing) {
    int s=scale;
    int flame=8+(sine(frame*4)+1024)/350+(firing?4:0);
    // Angular world-space geometry, symmetric around the fuselage.
#define P(X,Y) (x+(X)*s),(y+(Y)*s-(((X)*tilt*s)>>4))
#define T(A,B,C,D,E,F,COLOR) tri(P(A,B),P(C,D),P(E,F),COLOR)
#define Q(A,B,C,D,E,F,G,H,COLOR) quad(P(A,B),P(C,D),P(E,F),P(G,H),COLOR)
    for(int j=0;j<2;j++) {
        int side=j?1:-1;
        int b=side*4;
        tri3(P(-13-flame,b),0x163359,P(-14,b-2),0x4ffde7,P(-14,b+2),0x4ffde7);
        T(-9-flame,b,-13,b-1,-13,b+1,0xbdfffa);
        T(-16,1*side,-18,16*side,12,3*side,0x121732);
        T(-14,2*side,-16,14*side,10,3*side,side<0?0x4e618f:0x37446c);
        Q(-12,2*side,-14,13*side,-7,10*side,10,3*side,side<0?0xb6d4ec:0x6d83ac);
        T(-14,13*side,-13,8*side,-2,7*side,0xeff9fa);
        Q(-12,10*side,-16,11*side,-17,15*side,-9,11*side,0xff6c47);
        T(-11,3*side,-10,9*side,5,3*side,0x303e66);
        Q(-15,3*side,-15,6*side,-9,7*side,7,3*side,0x192142);
        Q(-14,2*side,-13,5*side,-8,6*side,8,3*side,0xee5339);
        T(-12,2*side,-9,5*side,4,3*side,0xffba7d);
        Q(-16,3*side,-16,5*side,-13,5*side,-13,3*side,0x51ebf2);
        T(-14,2*side,-17,8*side,-6,4*side,0xfe8c47);
    }
    Q(-12,-3,5,-5,24,0,-9,4,0x11162c);
    Q(-11,-2,4,-4,23,0,-8,3,0x6879a4);
    T(-8,-2,4,-4,23,0,0xeaf8fb);
    T(-7,3,-8,-2,22,0,0xb8cce1);
    T(-9,2,10,1,4,4,0x4b507b);
    T(-10,0,1,-4,20,0,0xff6948);
    T(-12,1,-16,-1,0,-1,0xffcb8f);
    Q(-3,0,2,-3,6,-3,12,0,0x142547);
    T(-1,-1,3,-3,10,0,0x5adfe1);
    T(0,-1,3,-3,5,-2,0xe3ffff);
    T(7,-2,16,-1,19,0,0xff7b51);
    T(6,1,23,0,9,3,0xe75b3e);
#undef Q
#undef T
#undef P
}
static void rock(int x,int y,int r,int spin,U seed,int flash) {
    U top=flash?0xfff6b0:0xfda378, light=flash?0xffb06e:0xc75751;
    U face=flash?0xff7b60:0x773c55, dark=flash?0xac4562:0x352342;
    int prevx=0,prevy=0,innerx=0,innery=0;
    int slices=8;
    for(int j=0;j<=slices;j++) {
        int a=spin+8*j, f=j&7;
        int rad=r*(26+(int)((seed>>(4*f))&7))/32;
        int nx=x+rad*cosine(a)/1024,ny=y+rad*sine(a)/1024;
        int ix=(nx+x)/2+1,iy=(ny+y)/2;
        if(j) {
            int iso=sine(a-4)+cosine(a-4);
            U rim=iso<-570?top:(iso<385?light:dark);
            tri3(x+2,y+1,face,innerx,innery,(j&1)?dark:face,ix,iy,iso<0?light:face);
            tri3(prevx,prevy,rim,nx,ny,rim,ix,iy,(j&1)?face:light);
            tri3(prevx,prevy,rim,ix,iy,face,innerx,innery,iso>0?dark:face);
        }
        prevx=nx; prevy=ny; innerx=ix; innery=iy;
    }
    if(r>13) {
        tri(x-r/3,y-r/5,x,y-r/4,x-r/6,y+1,dark);
        tri(x+r/6,y+r/5,x+r/3,y-r/8,x+r/4,y+r/2,dark);
    }
}
static void shard(int x,int y,int tick) {
    int r=4+(sine(tick*2)+1024)/500;
    diamond(x,y,r+3,13,0x226675);
    diamond(x,y,r,10,0x4df5d2);
    tri(x-r,y,x,y-10,x,y,0xe3fff1);
    tri(x,y+10,x+r,y,x,y,0x11b997);
}
static void rail(int x,int y,int w,U c) {
    quad(x,y,x+5,y-6,x+w+5,y-6,x+w,y,c);
}
