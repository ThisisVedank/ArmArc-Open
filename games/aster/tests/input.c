// Native reference for the guest's submitted vertices. This file is never
// linked into aster.exe. It needs neither the Windows SDK nor ArmArc.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../scene.h"

enum { QUIT=-2, INVALID=-1, EXIT_FRAME=292 };

static int buttons(char *p) {
    if(!strcmp(p,"-")) return 0;
    if(!strcmp(p,"27")) return QUIT;
    int value=0;
    long last=0;
    for(;;) {
        if(*p<'0' || *p>'9') return INVALID;
        char *end;
        long vk=strtol(p,&end,10);
        if(vk<=last || vk>255) return INVALID;
        switch(vk) {
        case 32: value|=SHOOT; break;
        case 37: case 'A': value|=LEFT; break;
        case 38: case 'W': value|=UP; break;
        case 39: case 'D': value|=RIGHT; break;
        case 40: case 'S': value|=DOWN; break;
        case 'P': value|=PAUSE; break;
        default: return INVALID;
        }
        if(!*end) return value;
        if(*end!=',') return INVALID;
        p=end+1;
        last=vk;
    }
}

// Mix complete 32-bit words, in submission order, including Z and RHW.
static U tag(void) {
    U h=2166136261u;
    for(int i=0;i<count;i++) {
        const Vertex *v=batch+i;
        h=(h^v->x)*16777619u; h=(h^v->y)*16777619u;
        h=(h^v->z)*16777619u; h=(h^v->rhw)*16777619u;
        h=(h^v->color)*16777619u;
    }
    return h;
}

int main(void) {
    static const int samples[]={0,1,30,55,76,81,82,88,126,182,210,237,246,291};
    const size_t length=sizeof samples/sizeof *samples;
    size_t sample=0;
    int input=INVALID, frame=0;
    char row[128];
    coordinates();
    while(fgets(row,sizeof row,stdin)) {
        char *end;
        long next=strtol(row,&end,10);
        if(*row<'0' || *row>'9' || *end!='\t' || next>EXIT_FRAME) return 1;
        if(input==INVALID ? next!=0 : next<=frame) return 1;
        // The previous keys remain held up to, but excluding, the next change.
        for(;frame<next;frame++) {
            step(input);
            render();
            if(overflow || !count || count%3) return 2;
            if(sample<length && samples[sample]==frame) {
                printf("%d\t%08x\n",frame,tag());
                sample++;
            }
        }
        row[strcspn(row,"\r\n")]=0;
        input=buttons(end+1);
        if(input==INVALID) return 3;
        if(input==QUIT) {
            if(frame!=EXIT_FRAME || sample!=length || getchar()!=EOF) return 4;
            return ferror(stdin) || fflush(stdout);
        }
    }
    return 5;
}
