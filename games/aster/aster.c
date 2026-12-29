// Aster • Shard Patrol
// A freestanding Win64 game. The reference and live paths share the entire
// simulation and vertex builder. Only --logic and --title skip Direct3D.
#include "scene.h"
#include "draw9.h"

static int option(const char *name) {
    const char *p=GetCommandLineA();
    int first=1;
    while(*p) {
        while(*p==' '||*p=='\t') p++;
        int quoted=0, match=1, k=0;
        while(*p && (quoted||(*p!=' '&&*p!='\t'))) {
            char ch=*p++;
            if(ch=='"') quoted=!quoted;
            else if(match && name[k]==ch) k++;
            else match=0;
        }
        if(!first && match && !name[k]) return 1;
        first=0;
    }
    return 0;
}

static U mix(U h,U word) { return (h^word)*16777619u; }
// Include each field explicitly so compiler-specific struct padding is inert.
static U signature(U h) {
    h=mix(h,(U)game.score); h=mix(h,(U)game.shields); h=mix(h,game.random);
    h=mix(h,(U)game.x); h=mix(h,(U)game.y); h=mix(h,(U)game.ticks);
    h=mix(h,(U)count);
    for(int i=0;i<count;i++) {
        const Vertex *p=&batch[i];
        h=mix(h,p->x); h=mix(h,p->y); h=mix(h,p->z);
        h=mix(h,p->rhw); h=mix(h,p->color);
    }
    return h;
}
static int report(U sig) {
    static const char hex[]="0123456789abcdef";
    char label[]="ASTER 00000000\n";
    for(int i=0;i<8;i++) {
        label[13-i]=hex[sig&15];
        sig>>=4;
    }
    U done=0;
    return WriteFile(GetStdHandle((U)-11),label,15,&done,0)&&done==15?0:20;
}
static int main_game(void) {
    int quick=option("--quick")||option("--title");
    int logic=option("--logic")||option("--title");
    int check=quick||logic||option("--verify");
    int demo=option("--demo")&&!check;
    int script=demo||check;
    int limit=quick?1:(demo?180:120);
    coordinates();
    if(!logic) {
        int status=open_window(!check);
        if(status) return status;
    }
    U digest=2166136261u;
    for(int frame=0;!script||frame<limit;frame=(frame+1)%576000) {
        int input=logic?0:poll_input();
        if(input<0) return script?21:0;
        if(!quick) step(script?pilot(frame):input);
        render();
        if(overflow) return 22;
        if(!logic) {
            int status=present();
            if(status) return status;
        }
        if(check) digest=signature(digest);
        else Sleep(16);
    }
    return check?report(digest):0;
}
void start(void) {
    int result=main_game();
    close_window();
    ExitProcess((U)result);
}
