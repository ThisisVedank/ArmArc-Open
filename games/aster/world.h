// Simulation advances one fixed step per rendered frame. Positions are in
// sixteenths of a pixel. The scripted pilot uses the same controls as a player.
enum { MENU, FLYING, PAUSED, LOST };
enum { LEFT=1, RIGHT=2, UP=4, DOWN=8, SHOOT=16, PAUSE=32 };
enum { MAX_ROCKS=14, MAX_SHOTS=28, MAX_SPARKS=80, MAX_GEMS=12 };
typedef struct { int x,y,vx,vy,age,size; U shade; } Spark;
typedef struct { int x,y,r,spin,vx,vy,hp,flash; U color; } Boulder;
typedef struct { int x,y,life; } Bolt;
typedef struct { int x,y,life; } Gem;
typedef struct {
    int mode, clock, ticks, best, score, shields, wave;
    int x,y,vx,vy,cooldown,invulnerable,charge,streak,streak_time,respawn;
    int next_spark, last_input, progress;
    U random;
    Boulder b[MAX_ROCKS]; Bolt bolts[MAX_SHOTS];
    Spark sparks[MAX_SPARKS]; Gem gems[MAX_GEMS];
} Run;
static Run game;

static U random_u32(void) {
    game.random=game.random*1664525u+1013904223u;
    return game.random;
}
static int random_range(int range) { return (int)((random_u32()>>8)%(U)range); }
static int hit(int x,int y,int radius) {
    return x*x+y*y<=radius*radius;
}
static void spray(int x,int y,int n,U c) {
    for(int i=0;i<n;i++) {
        Spark *sp=&game.sparks[game.next_spark];
        game.next_spark=(game.next_spark+1)%MAX_SPARKS;
        sp->x=x*16; sp->y=y*16;
        sp->vx=random_range(117)-70; sp->vy=random_range(105)-52;
        sp->age=8+random_range(24); sp->size=1+random_range(4);
        sp->shade=(i&1)?0xffdc9d:c;
    }
}
static void spawn(Boulder *b,int x,int y,int radius) {
    b->x=x*16; b->y=y*16; b->r=radius;
    b->spin=random_range(64); b->vx=31+random_range(28)+game.wave*5;
    b->vy=random_range(27)-13;
    b->hp=radius>26?3:(radius>17?2:1);
    b->flash=0; b->color=random_u32();
}
static void restart(void) {
    Run *g=&game;
    g->mode=FLYING; g->ticks=0; g->score=0; g->shields=3; g->wave=1;
    g->x=135*16; g->y=228*16; g->vx=0; g->vy=0;
    g->cooldown=0; g->invulnerable=0; g->charge=0;
    g->streak=0; g->streak_time=0; g->respawn=0; g->progress=0;
    g->next_spark=0; g->random=0xa5935c31u;
    for(int i=0;i<MAX_SHOTS;i++) g->bolts[i].life=0;
    for(int i=0;i<MAX_ROCKS;i++) g->b[i].hp=0;
    for(int i=0;i<MAX_SPARKS;i++) g->sparks[i].age=0;
    for(int i=0;i<MAX_GEMS;i++) g->gems[i].life=0;
    spawn(&g->b[0],392,235,18); spawn(&g->b[1],451,97,23);
    spawn(&g->b[2],549,320,33); spawn(&g->b[3],634,172,17);
    spawn(&g->b[4],708,269,24); spawn(&g->b[5],361,368,14);
    spawn(&g->b[6],798,386,21); spawn(&g->b[7],845,114,39);
}
static void award(int amount) {
    game.score=clamp(game.score+amount,0,999999);
    if(game.score>game.best) game.best=game.score;
}
static void fire(int x,int y) {
    for(int i=0;i<MAX_SHOTS;i++) if(!game.bolts[i].life) {
        game.bolts[i].x=x; game.bolts[i].y=y; game.bolts[i].life=70; return;
    }
}
static void destroy(Boulder *b) {
    Run *g=&game;
    spray(b->x>>4,b->y>>4,12,0xff654d);
    g->streak=clamp(g->streak+1,1,5); g->streak_time=105;
    award((b->r>26?75:50)*g->streak);
    for(int i=0;i<MAX_GEMS;i++) if(!g->gems[i].life) {
        Gem *m=&g->gems[i]; m->life=260; m->x=b->x; m->y=b->y; break;
    }
}
static void step(int input) {
    Run *g=&game;
    int pressed=input&~g->last_input;
    g->last_input=input;
    if(g->mode!=PAUSED) g->clock=(g->clock+1)%576000;
    if(g->mode==MENU || g->mode==LOST) {
        if(g->respawn>0) g->respawn--;
        if((pressed&SHOOT)&&!g->respawn) restart();
        return;
    }
    if(pressed&PAUSE) { g->mode=g->mode==PAUSED?FLYING:PAUSED; return; }
    if(g->mode==PAUSED) return;
    g->ticks=(g->ticks+1)%576000;
    if(g->ticks%900==0 && g->wave<15) g->wave++;
    g->progress=g->ticks%900;
    if(g->invulnerable) g->invulnerable--;
    if(g->cooldown) g->cooldown--;
    if(g->charge) g->charge--;
    if(g->streak_time) g->streak_time--; else g->streak=0;
    int dx=((input&RIGHT)!=0)-((input&LEFT)!=0);
    int dy=((input&DOWN)!=0)-((input&UP)!=0);
    int speed=dx&&dy?56:77;
    g->vx=(g->vx*3+dx*speed)/4; g->vy=(g->vy*3+dy*speed)/4;
    g->x=clamp(g->x+g->vx,34*16,(W-46)*16);
    g->y=clamp(g->y+g->vy,76*16,(H-34)*16);
    int hx=g->x>>4,hy=g->y>>4;
    if((input&SHOOT)&&!g->cooldown) {
        fire(hx+25,hy);
        if(g->charge) { fire(hx+12,hy-13); fire(hx+12,hy+13); }
        g->cooldown=g->charge?6:9;
    }
    for(int i=0;i<MAX_SPARKS;i++) if(g->sparks[i].age) {
        Spark *p=&g->sparks[i]; p->age--; p->x+=p->vx; p->y+=p->vy;
    }
    for(int i=0;i<MAX_GEMS;i++) if(g->gems[i].life) {
        Gem *m=&g->gems[i]; m->life--; m->x-=52;
        int mx=m->x>>4,my=m->y>>4;
        if(hit(hx-mx,hy-my,24)) {
            award(100); g->charge=270;
            spray(mx,my,9,0x64ffdc); m->life=0;
        } else if(mx<-20) m->life=0;
    }
    for(int i=0;i<MAX_SHOTS;i++) if(g->bolts[i].life) {
        Bolt *p=&g->bolts[i]; p->life--; p->x+=12;
        if(p->x>W+15) p->life=0;
    }
    for(int i=0;i<MAX_ROCKS;i++) {
        Boulder *b=&g->b[i];
        if(!b->hp) {
            if(i<8+g->wave/2) {
                int x=W+40+random_range(290),y=84+random_range(H-125);
                spawn(b,x,y,13+random_range(25));
            }
            continue;
        }
        b->x-=b->vx; b->y+=b->vy;
        if(b->flash) b->flash--;
        int bx=b->x>>4,by=b->y>>4;
        if((by<67+b->r && b->vy<0)||(by>H-15-b->r && b->vy>0)) b->vy=-b->vy;
        if(bx<-b->r) { b->hp=0; continue; }
        for(int j=0;j<MAX_SHOTS;j++) {
            Bolt *p=&g->bolts[j];
            if(p->life && hit(bx-p->x,by-p->y,b->r+1)) {
                p->life=0; b->flash=3; b->hp--;
                if(b->hp==0) { destroy(b); break; }
                spray(p->x,p->y,4,0xff6a52);
            }
        }
        if(b->hp && !g->invulnerable && hit(hx-bx,hy-by,b->r+8)) {
            b->hp=0; g->shields--; g->invulnerable=100; g->charge=0;
            g->streak=0; g->streak_time=0;
            spray(hx,hy,20,0xff5b57);
            if(!g->shields) { g->mode=LOST; g->respawn=30; return; }
        }
    }
}
static int pilot(int frame) {
    int x=147+cosine(frame/2)*50/1024;
    int y=230+sine(frame/2)*106/1024;
    int dx=x-(game.x>>4),dy=y-(game.y>>4);
    return SHOOT | (dx<-6?LEFT:(dx>6?RIGHT:0)) | (dy<-7?UP:(dy>7?DOWN:0));
}
