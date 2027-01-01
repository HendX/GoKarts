#include <stddef.h>
typedef struct {unsigned short buttons;short x,y; unsigned char brake,throttle;} EmuPadSample;
int emuReadPad(unsigned int,EmuPadSample *);
typedef struct { int placeholder; } EmuWindow;
void emuDispose(EmuWindow *app);
EmuWindow *emuCreate(void);
int emuPump(EmuWindow *app);
int emuShow(EmuWindow *app,float x,float y,float fx,float fy,float steering,float elapsed,int chase,float speed);
int emuLoad(const char *vs,const char *fs,const unsigned char *data,size_t size);
int emuAudioReady(EmuWindow *);
void emuAudio(EmuWindow *,const short *);
void ekOverlay(const unsigned *);
void ekRival(int,float,float,float,float,float,const float*);
void emuCapture(int,int,float,float,float,float,float,float,float);
int emuWorld(const unsigned char *,size_t);
int ekPart(int,const unsigned char *,size_t);
void ekRoad(int,float,float,float,float,int);
