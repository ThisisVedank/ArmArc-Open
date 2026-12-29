// Moonmoth. An original asymmetric 32 by 32 pixel tile. Four extra pixels on
// each row are bright magenta padding and must never enter the sampled texture.
enum { WIDTH=384, HEIGHT=256, SIDE=32, PITCH=36 };
static const char wing[SIDE][17]={
    "................",
    "...........+....",
    "..#.............",
    "..###........o..",
    "..#ww##......oo.",
    "..#waaw##.....o.",
    "..#warnaw##...o.",
    "..#warrbnaw#..o.",
    "..#waarnnbaw#.oe",
    "..#wmaannbbawoee",
    "...#wmmaaaabwoeo",
    "...#wwmmaaabwopp",
    "....#wwmmmaawopo",
    "..+..##wwmmawopp",
    ".......##wwawopo",
    "......#waaaw#opp",
    "....##waabw#..po",
    "...#waabbbaw#.po",
    "..#wabrnnbaw#.po",
    "..#wabrnnbaaw#po",
    "..#waabbbamma#po",
    "...#waaaaamm#.po",
    "....#wwmmmw#..po",
    "......#ww#....po",
    ".....#ww#.....po",
    "....#ww#......p.",
    "....#w#.........",
    "...#w#....+.....",
    "...##...........",
    "...#............",
    "................",
    "................"
};
#define RGBA(c,a) (((c)>>16) | ((c)&0xff00u) | (((c)&255u)<<16) | ((U)(a)<<24))
#define RGB(c) RGBA(c,255)
static const U cool[128]={
    ['.']=RGB(0x101838), ['#']=RGB(0x182858), ['w']=RGB(0xb8f8e8),
    ['a']=RGB(0x48d8d8), ['b']=RGB(0x2858a8), ['m']=RGB(0x6878e0),
    ['n']=RGB(0x281848), ['r']=RGBA(0xf85878,192), ['+']=RGB(0xf8d898),
    ['o']=RGB(0xf8a050), ['p']=RGB(0x883858), ['e']=RGB(0xf8f8b0),
};
static const U warm[128]={
    ['.']=RGB(0x101838), ['#']=RGB(0x282058), ['w']=RGB(0xf8e098),
    ['a']=RGB(0xf87868), ['b']=RGB(0x984078), ['m']=RGB(0xf8a850),
    ['n']=RGB(0x301850), ['r']=RGBA(0x70e8e0,128), ['+']=RGB(0xf8d898),
    ['o']=RGB(0xf8a050), ['p']=RGB(0xb84868), ['e']=RGB(0xf8f8b0),
};
static U atlas[SIDE][PITCH];

static void make_pixels(void) {
    for(U y=0;y<SIDE;y++) {
        for(U x=0;x<SIDE/2;x++) {
            unsigned char c=wing[y][x];
            atlas[y][x]=cool[c];
            atlas[y][SIDE-1-x]=warm[c];
        }
        for(U x=SIDE;x<PITCH;x++) atlas[y][x]=RGB(0xff00ff);
    }
    // Edge texels distinguish a clamped UV from the opposite wrapped edge.
    for(U i=0;i<SIDE;i++) {
        atlas[0][i]=RGB(0x182050); atlas[SIDE-1][i]=RGB(0x281840);
        atlas[i][0]=RGB(0x183858); atlas[i][SIDE-1]=RGB(0x482040);
    }
    atlas[1][1]=RGB(0x6870b0); atlas[30][30]=RGB(0xb05860);
    atlas[21][13]=RGB(0x482058); atlas[6][27]=RGB(0xf8d898);
    atlas[28][26]=RGB(0xb0f8d0); atlas[4][23]=RGB(0x9890d8);
}

// D3D11 consumes normalized coordinates and RGBA modulation at each vertex.
typedef struct { float x,y,z,w,r,g,b,a,u,v; } Vertex;
_Static_assert(sizeof(Vertex)==40,"POSITION4 COLOR4 TEXCOORD2");
#define V(x,y,r,g,b,a,u,v) { (x)/192.0f-1,1-(y)/128.0f,0.5f,1,r,g,b,a,(u)/32.0f,(v)/32.0f }
#define QUAD(l,t,r,b,u,v,s,q,c,d) \
    V(l,t,c,u,v),V(r,t,d,s,v),V(r,b,d,s,q),V(l,t,c,u,v),V(r,b,d,s,q),V(l,b,c,u,q)
#define WHITE  1,1,1,1
#define PEARL  1,0.75f,0.625f,1
#define BLUE   0.5f,0.875f,1,0.75f
#define GREEN  0.625f,1,0.75f,0.875f
#define VIOLET 0.875f,0.625f,1,1
#define HOT    1,0.125f,0.25f,1
#define ICE    0.25f,0.625f,1,1
static const Vertex cards[]={
    // First draw. The small cards have four extra texels on all four sides.
    QUAD(8,8,200,200,0,0,32,32,WHITE,WHITE),
    QUAD(208,8,288,88,-4,-4,36,36,PEARL,PEARL),
    QUAD(296,8,376,88,-4,-4,36,36,BLUE,BLUE),
    QUAD(208,184,288,200,11.5f,1.5f,11.5f,1.5f,HOT,ICE),
    // Second draw. The gradients use the same source texel after wrapping.
    QUAD(208,96,288,176,-4,-4,36,36,GREEN,GREEN),
    QUAD(296,96,376,176,-36,28,4,68,VIOLET,VIOLET),
    QUAD(296,184,376,200,-20.5f,33.5f,-20.5f,33.5f,ICE,HOT),
    QUAD(8,208,376,248,-76,6,108,26,BLUE,BLUE)
};
enum { COUNT=sizeof(cards)/sizeof(*cards), PER_DRAW=COUNT/2 };
_Static_assert(COUNT==48,"eight textured rectangles");
