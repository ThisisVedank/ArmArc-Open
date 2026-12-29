#include "paint.h"
#include "sky.h"
#include "shapes.h"
#include "world.h"

enum { PAPER=0xe7f5ff, MINT=0x54ffda, CORAL=0xff794f, STEEL=0x7c90b5, INK=0x10152d };

// Each letter is built from slanted plates, separate from the HUD type.
static void wordmark(int x,int y,U c,U accent) {
#define L(a,b) (x+(a)+((72-(b))>>2)),(y+(b))
#define PLATE(a,b,d,e,f,g,h,i) quad(L(a,b),L(d,e),L(f,g),L(h,i),c)
    PLATE(0,72,19,0,42,0,17,72);
    PLATE(25,0,45,0,64,72,46,72);
    quad(L(24,45),L(42,45),L(46,58),L(20,58),accent);
    x+=69;
    PLATE(0,10,11,0,56,0,56,15);
    PLATE(0,10,18,10,18,36,0,28);
    PLATE(0,25,18,22,57,40,40,45);
    PLATE(40,33,57,39,57,62,40,62);
    PLATE(0,57,57,57,46,72,0,72);
    x+=65;
    PLATE(0,0,55,0,55,16,0,16); PLATE(18,10,37,10,37,72,18,72);
    x+=62;
    PLATE(0,0,17,0,17,72,0,72); PLATE(0,0,52,0,52,15,0,15);
    PLATE(12,29,47,29,47,43,12,43); PLATE(10,57,52,57,52,72,10,72);
    x+=60;
    PLATE(0,0,17,0,17,72,0,72); PLATE(0,0,46,0,57,15,0,15);
    PLATE(40,9,57,12,57,35,40,44); PLATE(11,30,55,30,42,45,11,45);
    PLATE(21,38,41,38,62,72,41,72);
#undef PLATE
#undef L
}
static void key(int x,int y,int w,const char *label,int letters,U shade) {
    box(x,y,w,19,shade); box(x+1,y+1,w-2,17,INK);
    text(x+(w-7*letters+2)/2,y+6,1,2,label,PAPER);
}
static void cover(int f) {
    starfield(f,1);
    rock(709,352,37,13+f/9,0xbda23435u,0);
    rock(681,309,12,1-f/5,0xe124ea6eu,0);
    rock(444,38,17,24+f/8,0xebd353afu,0);
    for(int i=0;i<7;i++) {
        int x=385+(int)(starbits(i*31+61)%283), y=255+(int)(starbits(i*19)%87);
        line(x,y,x+29+i*4,y-6-i,1,i%2?0x776aab:0x5bbdca);
    }
    ship(553,224+(sine(f/2)>>7),5,3,f,1);
}
static void title_scene(int f) {
    cover(f);
    // Three slashes and a line carry the same colors into the button.
    for(int i=0;i<3;i++) rail(54+i*12,101,7,i==2?0x5bead9:(i?0x518ba9:0x36466d));
    text(105,95,1,4,"SHARD PATROL",0xafd3e7);
    wordmark(46,135,0x413570,0x632e52);
    wordmark(46,129,PAPER,CORAL);
    rail(50,226,99,0xff784d);
    for(int i=0;i<3;i++) rail(154+i*11,226,6,i==0?0xd56256:(i==1?0x813e5c:0x513057));
    U pulse=blend(0x5bf2d2,0xb5ffe9,(sine(f/2)+1024)>>3);
    quad(50,265,280,265,266,311,36,311,0x1c4357);
    quad(54,260,284,260,270,306,40,306,pulse);
    key(61,274,55,"SPACE",5,INK);
    text(137,276,2,5,"LAUNCH",INK);
    tri(241,275,252,283,241,291,INK);
    line(42,365,726,365,1,0x354365);
    key(42,384,58,"ARROWS",6,0x6378a5); text(110,390,1,2,"MOVE",0xc1d6ee);
    key(165,384,51,"SPACE",5,0x6378a5); text(226,390,1,2,"FIRE",0xc1d6ee);
    key(282,384,20,"P",1,0x6378a5); text(312,390,1,2,"PAUSE",0xc1d6ee);
    key(376,384,35,"ESC",3,0x6378a5); text(421,390,1,2,"QUIT",0xc1d6ee);
    text(592,390,1,2,"BEST",STEEL); number(655,386,2,6,game.best,PAPER);
}
static void hud(void) {
    Run *g=&game;
    quad(0,0,W,0,W,48,0,48,0x090e24);
    box(0,48,W,1,0x314164);
    for(int i=0;i<3;i++) {
        int l=20+24*i;
        quad(l,31,l+5,16,l+25,16,l+20,31,i<g->shields?MINT:0x2f3b57);
    }
    box(108,12,1,23,0x354565);
    text(126,20,1,2,"WAVE",STEEL); number(165,17,2,2,g->wave,PAPER);
    box(209,22,100,3,0x253357); box(209,22,1+g->progress*99/899,3,0x7995d4);
    if(g->charge) {
        text(363,20,1,2,"TRIPLE",MINT);
        box(420,22,73,3,0x253357); box(420,22,1+g->charge*72/270,3,MINT);
    }
    if(g->streak>1) {
        text(560,17,2,1,"X",CORAL); number(574,17,2,1,g->streak,CORAL);
    }
    text(601,20,1,2,"SCORE",STEEL); number(647,13,3,6,g->score,PAPER);
}
static void banner(void) {
    int paused=game.mode==PAUSED;
    quad(201,146,590,146,558,294,169,294,0x36295a);
    quad(201,140,590,140,558,288,169,288,0x0a1029);
    line(201,140,590,140,3,paused?MINT:CORAL);
    if(paused) {
        text(288,185,5,8,"PAUSED",PAPER);
        text(292,247,2,4,"P TO RESUME",MINT);
    } else {
        text(253,170,4,7,"SHIP DOWN",PAPER);
        text(292,217,2,3,"SCORE",STEEL); number(381,217,2,6,game.score,PAPER);
        if(!game.respawn) text(237,257,2,4,"SPACE TO RESTART",CORAL);
    }
}
static void render(void) {
    Run *g=&game;
    count=0;
    int f=g->clock;
    if(g->mode==MENU) { title_scene(f); return; }
    starfield(f,0);
    for(int i=0;i<MAX_GEMS;i++) if(g->gems[i].life)
        shard(g->gems[i].x>>4,(g->gems[i].y>>4)+(sine(f)>>8),f);
    for(int i=0;i<MAX_SHOTS;i++) if(g->bolts[i].life) {
        int x=g->bolts[i].x,y=g->bolts[i].y;
        tri3(x-26,y,0x18305e,x,y-2,0x5effeb,x,y+2,0x5effeb);
        box(x-10,y-1,10,2,0xeeffff); diamond(x,y,3,2,MINT);
    }
    for(int i=0;i<MAX_ROCKS;i++) if(g->b[i].hp) {
        Boulder *b=&g->b[i];
        int angle=b->spin+(i&1?g->ticks/5:-(g->ticks/7));
        rock(b->x>>4,b->y>>4,b->r,angle,b->color,b->flash);
    }
    for(int i=0;i<MAX_SPARKS;i++) if(g->sparks[i].age) {
        Spark *p=&g->sparks[i]; int px=p->x>>4, py=p->y>>4;
        tri(px,py-p->size,px-p->size*2,py+1,px+2,py+1,p->shade);
    }
    if(g->shields && (!g->invulnerable||g->invulnerable%8<5))
        ship(g->x>>4,g->y>>4,1,-g->vy/16,f,g->cooldown);
    if(g->cooldown>=8) burst((g->x>>4)+25,g->y>>4,6,0x5afad9,0xf8fff1);
    hud();
    if(g->mode==LOST||g->mode==PAUSED) banner();
}
