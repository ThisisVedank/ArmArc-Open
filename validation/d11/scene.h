// Dawn Crossing. Compile-time geometry for a single immutable vertex buffer.
// Screen positions use a top-left origin. The GPU applies the actual viewport.
enum { WIDTH=512, HEIGHT=288, FRAMES=180 };
typedef struct { float x,y,z,w,r,g,b,a; } Vertex;
_Static_assert(sizeof(Vertex)==32,"POSITION and COLOR are two float4 values");

#define V(x,y,c) { (x)/256.0f-1.0f,1.0f-(y)/144.0f,0.5f,1.0f, \
                   (((c)>>16)&255)/255.0f,(((c)>>8)&255)/255.0f,((c)&255)/255.0f,1.0f }
#define TRI(x,y,u,v,a,b,c) V(x,y,c),V(u,v,c),V(a,b,c)
#define TILE(l,t,r,b,c) TRI(l,t,r,t,r,b,c),TRI(l,t,r,b,l,b,c)
#define WASH(l,t,r,b,c,d) V(l,t,c),V(r,t,c),V(r,b,d),V(l,t,c),V(r,b,d),V(l,b,d)
#define STAR(x,y,r,c) TRI((x)-(r),y,x,(y)-1,(x)+(r),y,c),TRI(x,(y)-(r),(x)+1,y,x,(y)+(r),c)
#define SUN(y) ((y)<-20?0xfff7ad:((y)>20?0xff754d:0xffcb6c))
#define ARC(x,y,u,v) V(325,94,0xffd674),V(325+(x),94+(y),SUN(y)),V(325+(u),94+(v),SUN(v))

static const Vertex sky[]={
    WASH(8,8,504,80,0x141b43,0x975686),
    WASH(8,80,504,156,0x975686,0xffaa67),
    WASH(8,156,504,226,0xbf5c79,0x48366c),
    WASH(8,226,504,280,0x48366c,0x202347),
    STAR(70,47,5,0xffd183), STAR(176,29,6,0xfff3c8), STAR(460,54,5,0xffcc91),
    STAR(300,28,4,0xb1bafa), STAR(118,62,3,0xecc5bd), STAR(249,69,4,0xffdbba),
    TILE(25,38,27,40,0xffdb9c), TILE(106,27,108,29,0xcaafea),
    TILE(207,46,209,48,0xffdecb), TILE(386,35,388,37,0xd4befb),
    TILE(222,24,223,25,0xd8bff9), TILE(408,58,410,60,0xfbc1be),
    ARC(0,-55,14,-53), ARC(14,-53,28,-48), ARC(28,-48,39,-39),
    ARC(39,-39,48,-28), ARC(48,-28,53,-14), ARC(53,-14,55,0),
    ARC(55,0,53,14), ARC(53,14,48,28), ARC(48,28,39,39),
    ARC(39,39,28,48), ARC(28,48,14,53), ARC(14,53,0,55),
    ARC(0,55,-14,53), ARC(-14,53,-28,48), ARC(-28,48,-39,39),
    ARC(-39,39,-48,28), ARC(-48,28,-53,14), ARC(-53,14,-55,0),
    ARC(-55,0,-53,-14), ARC(-53,-14,-48,-28), ARC(-48,-28,-39,-39),
    ARC(-39,-39,-28,-48), ARC(-28,-48,-14,-53), ARC(-14,-53,0,-55),
    TRI(226,89,286,86,340,89,0xffba83),
    TRI(291,99,380,96,413,99,0xff955f),
    TRI(350,85,383,81,449,85,0xe68675),
    TRI(108,96,144,91,245,96,0xeb8d7a),
    TRI(12,81,93,78,125,81,0xc4829f),
    TILE(275,157,373,160,0xffc472), TILE(297,161,355,164,0xffdd9c),
    TRI(250,167,344,165,387,167,0xff9560),
    TILE(279,169,335,171,0xffc676), TILE(328,172,362,174,0xffb161),
    TRI(272,179,311,176,370,179,0xff9664),
    TILE(301,182,347,184,0xffb76c), TILE(292,187,328,189,0xffb66e),
    TILE(317,193,368,195,0xe9786b), TILE(306,198,340,201,0xff9880),
    TRI(285,208,322,206,337,208,0xe77171),
    TILE(342,213,357,215,0xe26c72), TILE(283,220,300,222,0xc16682),
    TILE(321,228,339,230,0xc16c86), TILE(311,242,326,244,0x995078),
    TILE(108,184,182,186,0xcc6b83), TILE(173,189,200,191,0xd8798b),
    TILE(168,228,221,230,0x765180), TILE(235,215,262,217,0x9f5c87),
    TILE(391,203,413,205,0xc36b85), TILE(274,252,304,254,0x473875),
};

// These warm inputs become cool, dim hills in the second pixel shader.
static const Vertex hills[]={
    TILE(8,137,504,156,0xce70a8),
    TRI(8,152,110,54,219,152,0xe08ec6),
    TRI(118,153,211,83,297,153,0xd288c6),
    TRI(176,153,253,105,342,153,0xe67ece),
    TRI(267,153,354,112,431,153,0xd68cca),
    TRI(338,153,444,65,504,153,0xe28cb0),
    TRI(205,151,308,124,370,151,0xe87eac),
    TRI(320,149,407,104,474,149,0xd07e94),
};

#define FIR(x,y,s,c) TRI((x)-(s)*2,y,x,(y)-8*(s),(x)+(s)*2,y,c), \
                     TRI((x)-(s),(y)-4*(s),x,(y)-10*(s),(x)+(s),(y)-4*(s),c)
static const Vertex shore[]={
    // Near ridges, with a strip of peach light on their eastern faces.
    TRI(8,156,8,101,108,156,0x453363),
    TRI(8,156,86,68,190,156,0x342754),
    TRI(86,68,190,156,111,156,0x825079),
    TRI(86,68,135,109,111,100,0xffb18a),
    TRI(86,68,74,91,63,94,0xb47991),
    TRI(64,156,167,97,260,156,0x3b2b58),
    TRI(167,97,260,156,202,156,0x75406a),
    TRI(167,97,207,122,188,116,0xff997a),
    TRI(8,156,8,115,146,156,0x211e43),
    TRI(65,156,136,126,217,156,0x2d2348),
    TRI(355,156,461,87,504,156,0x352759),
    TRI(355,156,461,87,402,156,0x6e456b),
    TRI(420,114,461,87,441,108,0xf59680),
    TRI(399,156,504,97,504,156,0x201d44),
    TRI(361,156,422,134,504,156,0x2a1e46),
    TRI(8,156,171,156,8,202,0x38264d),
    TRI(8,156,88,157,8,193,0x241e41),
    TRI(397,156,504,156,504,184,0x392449),
    TILE(8,155,166,158,0x272045), TILE(411,155,504,158,0x241d3f),
    FIR(27,157,4,0x201c3d), FIR(43,157,2,0x221d40), FIR(89,158,3,0x241e40),
    FIR(118,157,2,0x221c3b), FIR(465,157,3,0x211c3d), FIR(488,159,4,0x201c3c),
    TRI(8,280,8,210,236,280,0x151631), TRI(8,280,8,246,144,280,0x0d1229),
    TRI(343,280,504,224,504,280,0x14162f),
    FIR(24,252,7,0x151631), FIR(49,257,5,0x151631), FIR(84,262,3,0x151631),
    FIR(412,267,3,0x161530), FIR(458,257,6,0x14152e), FIR(481,266,9,0x12132b),
    // The default rasterizer must discard this counterclockwise triangle.
    TRI(179,176,201,211,224,176,0x00ff00),
};

// A folded paper glider and its reflection travel in opposite vertical arcs.
// Draw selects one slice of this buffer for each frame. No CPU float arithmetic.
#define GX(i) (43+(i)*12/5)
#define GY(i) (102+(i)*((i)-FRAMES)/340)
#define PLANE(x,y,c) \
    TRI((x)-25,(y)-9,(x)+30,(y)-5,(x)-10,(y)+2,0xfff5d1), \
    TRI((x)-10,(y)+2,(x)+30,(y)-5,(x)-12,(y)+12,0x328da4), \
    TRI((x)-22,(y)+9,(x)+30,(y)-5,(x)-5,(y)+10,c), \
    TRI((x)-10,(y)+2,(x)+30,(y)-5,(x)-22,(y)+9,0xacf8ed), \
    TRI((x)-25,(y)-9,(x)-7,(y)-8,(x)-15,(y)-2,0xff664d), \
    TRI((x)-15,317-(y),(x)+16,315-(y),(x)-8,319-(y),0x825282)
#define FRAME(i) PLANE(GX(i),GY(i),((i)<90?0x62e4e6:0x55d1e2))
#define FIVE(i) FRAME(i),FRAME((i)+1),FRAME((i)+2),FRAME((i)+3),FRAME((i)+4)
#define THIRTY(i) FIVE(i),FIVE((i)+5),FIVE((i)+10),FIVE((i)+15),FIVE((i)+20),FIVE((i)+25)
static const Vertex motion[]={THIRTY(0),THIRTY(30),THIRTY(60),THIRTY(90),THIRTY(120),THIRTY(150)};

#define LENGTH(a) (sizeof(a)/sizeof(*(a)))
enum {
    SKY_START=0, HILLS_START=LENGTH(sky), SHORE_START=HILLS_START+LENGTH(hills),
    MOTION_START=SHORE_START+LENGTH(shore), VERTICES=MOTION_START+LENGTH(motion),
    STEP=LENGTH(motion)/FRAMES
};
_Static_assert(LENGTH(motion)==STEP*FRAMES && STEP%3==0,"one triangle list per animation frame");
