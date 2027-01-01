#pragma once
#include <windows.h>
#include <mmsystem.h>
#include <stdlib.h>

#include <GL/gl.h>
#include <stdint.h>
#include <stdio.h>

static void *lookup(const char *name) {
    PROC address=wglGetProcAddress(name);
    if ((uintptr_t)address<=3 || (intptr_t)address==-1)
        address=GetProcAddress(GetModuleHandleW(L"opengl32.dll"),name);
    return (void*)address;
}
#include "../Scene/SceneGL.h"

typedef struct {
    HWND window;
    HDC dc;
    HGLRC context;
    HWAVEOUT audio;
    WAVEHDR headers[4];
    short samples[4][1024];
    int next;
    ULONGLONG sampleStart, previous, longest;
    unsigned frames;

} EmuWindow;

static LRESULT CALLBACK emuWindowProc(HWND window, UINT message, WPARAM w, LPARAM l) {
    if (message == WM_CLOSE) { DestroyWindow(window); return 0; }
    if (message == WM_DESTROY) { PostQuitMessage(0); return 0; }
    if (message == WM_ERASEBKGND) return 1;
    return DefWindowProcW(window,message,w,l);
}

static inline void emuDispose(EmuWindow *app) {
    if(app->context){wglMakeCurrent(NULL,NULL); wglDeleteContext(app->context);}
    if(app->dc)ReleaseDC(app->window,app->dc);
    free(batches);batches=NULL;
    if(app->audio){
        waveOutReset(app->audio);
        for(int i=0;i<4;i++)waveOutUnprepareHeader(app->audio,&app->headers[i],sizeof(WAVEHDR));
        waveOutClose(app->audio);
    }
    if (IsWindow(app->window)) DestroyWindow(app->window);
    free(app);
}

static inline EmuWindow *emuCreate(void) {
    WNDCLASSW wc = {0};
    wc.style = CS_OWNDC;
    wc.hInstance = GetModuleHandleW(NULL);
    wc.lpfnWndProc = emuWindowProc;
    wc.hCursor = LoadCursorW(NULL,MAKEINTRESOURCEW(32512));
    wc.lpszClassName = L"EmuKartsTrial";
    if (!RegisterClassW(&wc)) return NULL;
    EmuWindow *app = (EmuWindow *)calloc(1,sizeof(EmuWindow));
    if (!app) return NULL;
    app->window = CreateWindowExW(0,wc.lpszClassName,L"Emu Karts | Windows development kit",
        WS_OVERLAPPEDWINDOW,CW_USEDEFAULT,CW_USEDEFAULT,1152,690,NULL,NULL,wc.hInstance,NULL);
    if (!app->window) { emuDispose(app); return NULL; }
    HDC dc = app->dc = GetDC(app->window);
    PIXELFORMATDESCRIPTOR fmt={0};
    fmt.nSize=sizeof(fmt);fmt.nVersion=1;
    fmt.dwFlags=PFD_DRAW_TO_WINDOW|PFD_SUPPORT_OPENGL|PFD_DOUBLEBUFFER;
    fmt.iPixelType=PFD_TYPE_RGBA;fmt.cColorBits=32;fmt.cDepthBits=24;
    int id=ChoosePixelFormat(dc,&fmt);
    if(!id||!SetPixelFormat(dc,id,&fmt)||!(app->context=wglCreateContext(dc))||!wglMakeCurrent(dc,app->context)){
        emuDispose(app);return NULL;
    }
    fprintf(stderr,"OpenGL %s, %s\n",glGetString(GL_VERSION),glGetString(GL_RENDERER));
    WAVEFORMATEX pcm={WAVE_FORMAT_PCM,2,48000,192000,4,16,0};
    if(waveOutOpen(&app->audio,WAVE_MAPPER,&pcm,0,0,CALLBACK_NULL)!=MMSYSERR_NOERROR){
        app->audio=NULL;
        fprintf(stderr,"PCM output unavailable\n");
    }
    ShowWindow(app->window,SW_SHOW);
    return app;
}

static inline int emuLoad(const char *vs,const char *fs,const unsigned char *data,size_t size) {
    return ekLink(vs,fs) && ekUpload(data,size);
}

static inline int emuWorld(const unsigned char *data,size_t size) {
    return size>=4 && !memcmp(data,"EKW2",4) && ekUpload(data,size);
}
static inline int emuKey(int key) { return (GetAsyncKeyState(key)&0x8000) != 0; }
static inline int emuPump(EmuWindow *app) {
    MSG msg;
    while (PeekMessageW(&msg,NULL,0,0,PM_REMOVE)) {
        if (msg.message==WM_QUIT) return -1;
        TranslateMessage(&msg);
        DispatchMessageW(&msg);
    }
    if (!IsWindow(app->window)) return -1;
    if (GetForegroundWindow()!=app->window || IsIconic(app->window)) return 0;
    return 1 | (emuKey('Q') ? 512:0) | (emuKey('E') ? 1024:0) | (emuKey(VK_ESCAPE) ? 256:0) | (emuKey('C') ? 128:0) | (emuKey(VK_RETURN)||emuKey(VK_SPACE) ? 2:0) | (emuKey('R') ? 4:0)
        | (emuKey(VK_LEFT)||emuKey('A') ? 8:0) | (emuKey(VK_RIGHT)||emuKey('D') ? 16:0)
        | (emuKey(VK_UP)||emuKey('W') ? 32:0) | (emuKey(VK_DOWN)||emuKey('S') ? 64:0);
}

static inline int emuAudioReady(EmuWindow *app){
    DWORD flags=app->headers[app->next].dwFlags;
    return app->audio && (!(flags & WHDR_PREPARED) || (flags & WHDR_DONE));
}
static inline void emuAudio(EmuWindow *app,const short *pcm){
    int i=app->next;
    WAVEHDR *header=&app->headers[i];
    if(!pcm){if(app->audio)waveOutReset(app->audio);return;}
    if(!emuAudioReady(app))return;
    memcpy(app->samples[i],pcm,sizeof(app->samples[i]));
    if(!(header->dwFlags & WHDR_PREPARED)){
        header->lpData=(LPSTR)app->samples[i];
        header->dwBufferLength=sizeof(app->samples[i]);
        if(waveOutPrepareHeader(app->audio,header,sizeof(*header)))return;
    }
    if(!waveOutWrite(app->audio,header,sizeof(*header)))app->next=(i+1)%4;
}
static inline int emuShow(EmuWindow *app,float x,float y,float fx,float fy,float steering,float elapsed,int chase,float speed) {
    RECT rect;
    if(!GetClientRect(app->window,&rect))return 0;
    int w=rect.right,h=rect.bottom;
    if(w<=0||h<=0)return 1;
    if(!ekDraw(w,h,x,y,fx,fy,steering,elapsed,chase,speed)||!SwapBuffers(app->dc))return 0;
    ULONGLONG now=GetTickCount64();
    if(!app->previous || now-app->previous>250){
        app->sampleStart=now;app->frames=0;app->longest=0;
    }else{
        app->frames++;
        if(now-app->previous>app->longest)app->longest=now-app->previous;
        if(now-app->sampleStart>=3000){
            fprintf(stderr,"[3D] %d x %d, %.1f swaps/s, longest %llu ms\n",w,h,
                    app->frames*1000.0/(now-app->sampleStart),app->longest);
            app->frames=0;app->sampleStart=now;app->longest=0;
        }
    }
    app->previous=now;
    return 1;
}
