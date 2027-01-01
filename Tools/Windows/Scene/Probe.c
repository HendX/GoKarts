// Offscreen ES 3 test using a locally installed ANGLE with software Vulkan.
#include <stdio.h>
#include <stdlib.h>
#include <dlfcn.h>
#include <assert.h>
typedef void* P;
static P (*lookup)(const char*);
static P display,context,buffer;
static void stop(void){
    void (*finish)(void)=lookup("glFinish");
    int (*use)(P,P,P,P)=lookup("eglMakeCurrent");
    int (*destroy)(P,P)=lookup("eglDestroyContext");
    int (*release)(P,P)=lookup("eglDestroySurface");
    int (*terminate)(P)=lookup("eglTerminate");
    finish();
    assert(use(display,NULL,NULL,NULL));
    assert(destroy(display,context));
    assert(release(display,buffer));
    assert(terminate(display));
}
static void start(char *library){
    P h=dlopen(library,2);
    if(!h){puts(dlerror());exit(1);}
    lookup=dlsym(h,"eglGetProcAddress");
    P(*disp)(int,P,int*)=lookup("eglGetPlatformDisplayEXT");
    int att[]={0x3203,0x3450,0x3209,0x3487,0x3038};
    P d=disp(0x3202,0,att),cfg;
    int (*init)(P,int*,int*)=lookup("eglInitialize");
    assert(init(d,0,0));
    int (*choose)(P,int*,P*,int,int*)=lookup("eglChooseConfig");
    int ca[]={0x3033,1,0x3040,64,0x3025,24,0x3024,8,0x3023,8,0x3022,8,0x3038},n;
    assert(choose(d,ca,&cfg,1,&n)&&n);
    P(*create)(P,P,P,int*)=lookup("eglCreateContext");
    P ctx=create(d,cfg,0,(int[]){0x3098,3,0x3038});
    P(*surface)(P,P,int*)=lookup("eglCreatePbufferSurface");
    P s=surface(d,cfg,(int[]){0x3057,960,0x3056,540,0x3038});
    int(*use)(P,P,P,P)=lookup("eglMakeCurrent");
    assert(use(d,s,s,ctx));
    display=d;context=ctx;buffer=s;
}
#include "SceneGL.h"
#ifndef TRIAL_ADAPTER
static char *readFile(const char *path){
    FILE *f=fopen(path,"rb");assert(f);
    fseek(f,0,SEEK_END); long n=ftell(f); rewind(f);
    char *data=calloc(n+1,1); assert(fread(data,1,n,f)==n); fclose(f); return data;
}
int main(int argc,char **argv){
    start(argv[1]);
    if(!ekLink(readFile("track.vert"),readFile("track.frag")))return 1;
    FILE *file=fopen("track.ek3","rb"); assert(file);
    fseek(file,0,SEEK_END); long size=ftell(file);fclose(file);
    char *blob=readFile("track.ek3");
    assert(ekUpload((unsigned char*)blob,size));free(blob);
    void(*readPixels)(int,int,int,int,unsigned,unsigned,void*)=lookup("glReadPixels");
    for(int i=0;i<2;i++){
        assert(ekDraw(960,540,0,-1.81,1,0,0,0,i,0));
        unsigned char *rgba=malloc(960*540*4);
        readPixels(0,0,960,540,0x1908,0x1401,rgba);
        assert(!ekGetError());
        FILE *out=fopen(i?"chase.rgba":"driver.rgba","wb");
        fwrite(rgba,4,960*540,out);fclose(out);free(rgba);
    }

    if(argc>2){
        float x,y,fx,fy,a,t,v;
        unsigned char *rgba=malloc(960*540*4);
        int i=0, frames=0, stride=atoi(argv[2]);
        assert(stride>0);
        FILE *trace=fopen("lap.trace","r");assert(trace);
        while(fscanf(trace,"%f %f %f %f %f %f %f",&x,&y,&fx,&fy,&a,&t,&v)==7){
            if(i++%stride)continue;
            assert(ekDraw(960,540,x,y,fx,fy,a,t,((int)t/8)%2,v));
            readPixels(0,0,960,540,0x1908,0x1401,rgba);
            assert(!ekGetError());
            assert(fwrite(rgba,4,960*540,stdout)==960*540);
            frames++;
        }
        fprintf(stderr,"%d inputs, %d frames\n",i,frames);
        fclose(trace);free(rgba);
    }
    stop();
}
#endif
