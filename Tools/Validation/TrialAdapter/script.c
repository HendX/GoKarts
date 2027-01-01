#include "EmuXInput.h"
#include <stdio.h>
#include <assert.h>
#include <string.h>
#define ekPart renderPart
#define ekRoad renderRoad
#define ekOverlay renderOverlay
#define ekRival renderRival
#include "../../Windows/Scene/Probe.c"
static int render;
int emuLoad(const char *vs,const char *fs,const unsigned char *data,size_t size){
    start(getenv("EMU_EGL"));
    assert(ekLink(vs,fs));
    assert(!ekUpload(data,3));
    assert(ekUpload(data,size));
    render=1;
    // Warm the software driver before starting the interactive simulation clock.
    return ekDraw(640,360,0,-1.81,1,0,0,0,0,0);
}
#undef ekPart
#undef ekRoad
int emuWorld(const unsigned char *p,size_t n){return !render||ekUpload(p,n);}
int ekPart(int i,const unsigned char *p,size_t n){return !render||renderPart(i,p,n);}
void ekRoad(int i,float z,float x,float y,float a,int n){renderRoad(i,z,x,y,a,n);}
#undef ekOverlay
#undef ekRival
static EmuWindow obj;
static int tick,frames,blocks,peak,rivals;
void ekOverlay(const unsigned *pixels) {
    assert(pixels);
    rivals=0;
    if(render)renderOverlay(pixels);
}
void ekRival(int n,float x,float y,float fx,float fy,float angle,const float *axes) {
    rivals++;
    if(render)renderRival(n,x,y,fx,fy,angle,axes);
}
int emuAudioReady(EmuWindow *o){return blocks<2;}
void emuAudio(EmuWindow *o,const short *pcm){
    if(!pcm)return;
    blocks++;
    for(int i=0;i<1024;i++)if(abs(pcm[i])>peak)peak=abs(pcm[i]);
}
EmuWindow *emuCreate(void) { return &obj; }
int emuPump(EmuWindow *o) {
    tick++;
    blocks=0;
    switch(tick){
    case 2:case 3:return 65;
    case 5:case 7:case 13:case 28:return 3;
    // Confirming a circuit now focuses Start directly.
    case 15:return 129;
    case 17:return 0;
    case 26:return 257;
    case 30:return -1;
    default:return 1;
    }
}
int emuReadPad(unsigned int slot,EmuPadSample *sample) {
    if (tick<18 || tick>23 || slot!=1) return 0;
    if (tick==20) sample->buttons=4096;
    sample->throttle=240;
    return 1;
}
static void capture(int tick){
    const char *dir=getenv("EMU_GAME_CAPTURE");
    if(dir && (tick>=30 || tick==1 || tick==5 || tick==11 || tick==13 || tick==16 || tick==18 || tick==22)){
        void(*readPixels)(int,int,int,int,unsigned,unsigned,void*)=lookup("glReadPixels");
        unsigned char *rgba=malloc(960*540*4);
        readPixels(0,0,960,540,0x1908,0x1401,rgba);
        char path[1024];snprintf(path,sizeof(path),"%s/frame-%02d.rgba",dir,tick);
        FILE *out=fopen(path,"wb");assert(out);
        assert(fwrite(rgba,4,960*540,out)==960*540);fclose(out);free(rgba);
    }
}
void emuCapture(int id,int camera,float x,float y,float fx,float fy,float steer,float seconds,float speed){
    assert(ekDraw(960,540,x,y,fx,fy,steer,seconds,camera,speed));
    capture(id);
}
int emuShow(EmuWindow *app,float x,float y,float fx,float fy,float steering,float elapsed,int chase,float speed) {
    assert(chase==(tick<13 ? 2 : tick>=15));
    assert(rivals==3 && blocks==2);
    frames++;
    if(!render)return 1;
    if(!ekDraw(960,540,x,y,fx,fy,steering,elapsed,chase,speed))return 0;
    capture(tick>=7 ? tick-2 : tick);
    return 1;
}
void emuDispose(EmuWindow *o) {
    if(render)stop();
    fprintf(stderr,"%d scripted frames, stereo peak %d\n",frames,peak);
    if(frames)assert(frames==28 && peak>0);
}
