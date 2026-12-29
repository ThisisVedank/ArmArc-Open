// Three layers move at different speeds. All animation reads the display
// clock, never the gameplay random stream.
static U starbits(U x) {
    x=(x^(x>>16))*0x7feb352du;
    x=(x^(x>>15))*0x846ca68bu;
    return x^(x>>16);
}
static void halo(int x,int y,int radius,U inner,U outer) {
    int px=x+radius, py=y;
    for(int a=2;a<=64;a+=2) {
        int nx=x+cosine(a)*radius/1024,ny=y+sine(a)*radius/1024;
        tri3(x,y,inner,px,py,outer,nx,ny,outer); px=nx; py=ny;
    }
}
static void orbital(int x,int y,int r,int start,int end,int width,U left,U right) {
    int px=0,py=0,ix=0,iy=0;
    for(int a=start;a<=end;a++) {
        int dx=cosine(a),dy=(sine(a)*170-cosine(a)*315)/1024;
        int nx=x+(dx*r>>10), ny=y+(dy*r>>10);
        int mx=x+(dx*(r+width)>>10), my=y+(dy*(r+width)>>10);
        if(a>start) {
            int k=(dx+1024)/8;
            U color=blend(left,right,k);
            tri(px,py,nx,ny,mx,my,color);
            tri(px,py,mx,my,ix,iy,color);
        }
        px=nx; py=ny; ix=mx; iy=my;
    }
}
static void rings(int x,int y,int r,int start,int end,int quiet) {
    U c=quiet?0x27345f:0x657ad0, d=quiet?0x213055:0x8264b4;
    orbital(x,y,r*15/10,start,end,8,c,d);
    orbital(x,y,r*15/10+12,start,end,2,quiet?0x35476f:0xb3ebff,c);
    orbital(x,y,r*15/10+23,start,end,4,d,c);
    orbital(x,y,r*15/10+31,start,end,1,c,d);
}
static void planet(int x,int y,int r,int quiet) {
    int px[5],py[5];
    U old[5];
    U dawn=quiet?0x335379:0x8dfce9;
    U dusk=quiet?0x252c58:0x7358ab;
    U day=quiet?0x2b4673:0x4887b9;
    U shade=quiet?0x141934:0x272751;
    U dark=quiet?0x10132d:0x181a3c;
    U glow=quiet?0x365778:0xffe2bd;
    rings(x,y,r,32,64,quiet);
    // Latitudes on the sphere form a crescent, shadow and bright atmosphere.
    for(int a=-16;a<=16;a++) {
        int radius=r*cosine(a)>>10;
        int yy=y+(r*sine(a)>>10);
        int v=(a+16)*8;
        int bound[5]={x-radius-2,x-radius,x-radius*3/4,x+radius/3,x+radius};
        U colors[5]={blend(glow,dusk,v),blend(dawn,dusk,v),blend(day,dusk,v),
                     blend(day,shade,clamp(v*2,0,256)),blend(shade,dark,v)};
        if(a>-13 && a<-9) colors[2]=blend(colors[2],dawn,100);
        if(a>=-6 && a<=-4) colors[2]=blend(colors[2],dawn,52);
        if(a>=3 && a<=6) colors[2]=blend(colors[2],shade,90);
        if(a>-16) for(int j=0;j<4;j++) {
            tri3(px[j],py[j],old[j],px[j+1],py[j+1],old[j+1],bound[j],yy,colors[j]);
            tri3(bound[j],yy,colors[j],px[j+1],py[j+1],old[j+1],bound[j+1],yy,colors[j+1]);
        }
        for(int j=0;j<5;j++) { px[j]=bound[j]; py[j]=yy; old[j]=colors[j]; }
    }
    rings(x,y,r,0,32,quiet);
}
static void starfield(int frame,int title) {
    wash(0,0,W,H,0x090b23,0x090b23);
    halo(554,147,350,title?0x362961:0x201d46,SKY);
    for(int i=0;i<175;++i) {
        U v=starbits(333+i*97);
        int x=(int)(((v&65535u)+800u-(U)(frame/(2+(i%14)))%800u)%800u)-16;
        int y=(int)((v>>16)%H);
        int tw=(sine(i+frame/3)+1024)>>4;
        U c=blend(0x374073,0xb7e2f9,tw+(int)(v&63));
        if(i<11) burst(x,y,3+(tw>>5),0x545d9a,c);
        else if(i<46) box(x,y,2,2,c);
        else box(x,y,1,1,c);
    }
    planet(title?557:521,title?160:153,title?116:101,!title);
    int moon=title?50:28;
    disk(702,88,moon/3+1,title?0xffc993:0x50527d);
    disk(706,88,moon/3,title?0x95587c:0x24244d);
    if(title) {
        disk(395,77,6,0x87dce5); disk(396,76,5,0x536da8);
        burst(463,105,11,0x9ae7f3,0xedffff);
        burst(659,242,6,0x626bbf,0xaacde7);
    }
}
