#pragma once
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include <string.h>

// Required GL 3.3 or GLES 3.0 entry points, supplied by the host.
#define EK_FUNCS(F) \
 F(void,GenFramebuffers,int,unsigned*) F(void,BindFramebuffer,unsigned,unsigned) \
 F(void,FramebufferTexture2D,unsigned,unsigned,unsigned,unsigned,int) F(void,DrawBuffers,int,const unsigned*) \
 F(unsigned,CheckFramebufferStatus,unsigned) F(void,Disable,unsigned) \
 F(unsigned,CreateShader,unsigned) F(void,ShaderSource,unsigned,int,const char**,const int*) \
 F(void,CompileShader,unsigned) F(void,GetShaderiv,unsigned,unsigned,int*) \
 F(void,GetShaderInfoLog,unsigned,int,int*,char*) F(unsigned,CreateProgram,void) \
 F(void,AttachShader,unsigned,unsigned) F(void,LinkProgram,unsigned) \
 F(void,GetProgramiv,unsigned,unsigned,int*) F(void,GetProgramInfoLog,unsigned,int,int*,char*) \
 F(void,UseProgram,unsigned) F(void,DeleteShader,unsigned) \
 F(int,GetUniformLocation,unsigned,const char*) F(void,Uniform4fv,int,int,const float*) F(void,Uniform1i,int,int) F(void,Uniform2f,int,float,float) \
 F(void,GenBuffers,int,unsigned*) F(void,BindBuffer,unsigned,unsigned) \
 F(void,BufferData,unsigned,intptr_t,const void*,unsigned) F(void,BindBufferBase,unsigned,unsigned,unsigned) \
 F(void,VertexAttribPointer,unsigned,int,unsigned,unsigned char,int,const void*) \
 F(void,EnableVertexAttribArray,unsigned) F(void,Clear,unsigned) F(void,Enable,unsigned) \
 F(void,DrawArrays,unsigned,int,int) F(void,Viewport,int,int,int,int) \
 F(void,GenTextures,int,unsigned*) F(void,ActiveTexture,unsigned) F(void,BindTexture,unsigned,unsigned) \
 F(void,TexParameteri,unsigned,unsigned,int) F(void,TexImage3D,unsigned,int,int,int,int,int,int,unsigned,unsigned,const void*) \
 F(void,TexSubImage2D,unsigned,int,int,int,int,int,unsigned,unsigned,const void*) F(void,TexImage2D,unsigned,int,int,int,int,int,unsigned,unsigned,const void*) \
 F(void,GenerateMipmap,unsigned) F(unsigned,GetError,void)
#define DECL(R,N,...) static R (*ek##N)(__VA_ARGS__);
EK_FUNCS(DECL)
#undef DECL
static unsigned program, resolveProgram, buffers[64], framebuffer, targets[4];
static int targetWidth,targetHeight;
static int counts[64],slopeUniform,rivalUniform,poseUniform;
static int instruments,headUniform,neckUniform;
static float necks[32][4];
typedef struct { float x,y,z,r,first,count,limit,reserved; } EKBatch;
static EKBatch *batches;
static unsigned batchCount;
static float cameras[2][164];
static int ekLink(const char *vs,const char *fs){
#define LOAD(R,N,...) ek##N=(R(*)(__VA_ARGS__))lookup("gl"#N); if(!ek##N){fprintf(stderr,"Missing gl"#N"\n");return 0;}
    EK_FUNCS(LOAD)
#undef LOAD
    for(int pass=0;pass<2;pass++){
        program=ekCreateProgram();
        char error[8192]={0};
        int ok=0;
        for(int i=0;i<2;i++){
            unsigned shader=ekCreateShader(i?0x8b30:0x8b31);
#ifdef _WIN32
            const char *header="#version 330 core\n";
#else
            const char *header="#version 300 es\nprecision highp float; precision highp int; precision highp sampler2DArray; precision highp sampler2D;\n";
#endif
            const char *parts[]={header,pass?"":"#define RESOLVE 1\n",i?fs:vs};
            ekShaderSource(shader,3,parts,NULL);
            ekCompileShader(shader);
            ekGetShaderiv(shader,0x8b81,&ok);
            if(!ok){ekGetShaderInfoLog(shader,sizeof(error),NULL,error);fprintf(stderr,"%s\n",error);return 0;}
            ekAttachShader(program,shader);
            ekDeleteShader(shader);
        }
        ekLinkProgram(program);
        ekGetProgramiv(program,0x8b82,&ok);
        if(!ok){ekGetProgramInfoLog(program,sizeof(error),NULL,error);fprintf(stderr,"%s\n",error);return 0;}
        ekUseProgram(program);
        if(!pass){
            resolveProgram=program;
            ekUniform1i(ekGetUniformLocation(program,"hdr"),4);
            ekUniform1i(ekGetUniformLocation(program,"lamps"),5);
            ekUniform1i(ekGetUniformLocation(program,"overlay"),7);
        }
    }
    instruments=ekGetUniformLocation(program,"instruments");
    slopeUniform=ekGetUniformLocation(program,"roadPlane");
    headUniform=ekGetUniformLocation(program,"helmetAxes[0]");
    neckUniform=ekGetUniformLocation(program,"neckPivot");
    rivalUniform=ekGetUniformLocation(program,"rivalPose");
    poseUniform=ekGetUniformLocation(program,"poseMix");
    ekUniform1i(ekGetUniformLocation(program,"surfaces"),0);
    ekUniform1i(ekGetUniformLocation(program,"sky"),1);
    return rivalUniform>=0 && poseUniform>=0 && headUniform>=0 && neckUniform>=0;
}
// Reuse the shadow texture, programs and vehicle buffers across layout changes.
static unsigned shadow;
static float road[8][4],orbit;
static inline void ekRoad(int id,float height,float dx,float dy,float angle,int number) {
    if(id<0 || id>7)return;
    road[id][0]=height;road[id][1]=dx;road[id][2]=dy;road[id][3]=(float)number;
    if(id==0)orbit=angle;
}
static inline int ekPart(int group,const unsigned char *data,size_t length){
    if(group==3){
        if(length==0||length%144||length>16000000)return 0;
        counts[63]=(int)(length/48);
        ekBindBuffer(0x8892,buffers[63]);
        ekBufferData(0x8892,length,data,0x88e4);
        return !ekGetError();
    }
    if(group<0||group>2)return 0;
    size_t n=0;
    for(int i=0;i<10;i++){
        int a=33+10*group+i;
        if(length-n<4)return 0;
        unsigned size;
        memcpy(&size,data+n,4);n+=4;
        if(size%3 || size>(length-n)/48 || size>2000000 || (i%5 && size!=counts[a-1]))return 0;
        counts[a]=size;
        if(size){
            ekBindBuffer(0x8892,buffers[a]);
            ekBufferData(0x8892,size*48LL,data+n,0x88e4);
        }
        n+=size*48LL;
    }
    return n==length && !ekGetError();
}
static int ekUpload(const unsigned char *data,size_t length){
    const size_t atlasBytes=256*256*40*4, skyBytes=512*256*8;
    if(length<4)return 0;
    int swap=!memcmp(data,"EKW2",4);
    if(!swap && (length<4+atlasBytes+skyBytes || memcmp(data,"EK35",4)))return 0;
    size_t n=4;
    if(swap){
        if(!shadow || length-n<656)return 0;
        ekUseProgram(program);
        for(int i=0;i<2;i++){
            memcpy(cameras[i]+24,data+n+96,656-96);
            memcpy(cameras[i]+11,data+n+44,4);
        }
        n+=656;
    }else{
        unsigned textures[2];
        ekGenTextures(2,textures);
        ekActiveTexture(0x84c0);
        ekBindTexture(0x8c1a,textures[0]);
        ekTexImage3D(0x8c1a,0,0x8058,256,256,40,0,0x1908,0x1401,data+n);
        ekGenerateMipmap(0x8c1a);
        n+=atlasBytes;
        ekActiveTexture(0x84c1);
        ekBindTexture(0xde1,textures[1]);
        ekTexImage2D(0xde1,0,0x881a,512,256,0,0x1908,0x140b,data+n);
        ekGenerateMipmap(0xde1);
        n+=skyBytes;
    }
    const size_t shadowBytes=2048*2048*4;
    if(length-n<48+shadowBytes+4)return 0;
    float light[12];memcpy(light,data+n,48);n+=48;
    ekUniform4fv(ekGetUniformLocation(program,"lightAxes[0]"),3,light);
    ekUniform1i(ekGetUniformLocation(program,"occluders"),3);
    if(!swap)ekGenTextures(1,&shadow);
    ekActiveTexture(0x84c3);
    ekBindTexture(0xde1,shadow);
    ekTexImage2D(0xde1,0,0x822e,2048,2048,0,0x1903,0x1406,data+n);
    ekTexParameteri(0xde1,0x2800,0x2600);
    ekTexParameteri(0xde1,0x2801,0x2600);
    n+=shadowBytes;
    memcpy(&batchCount,data+n,4);n+=4;
    if(!batchCount||batchCount>(length-n)/sizeof(EKBatch))return 0;
    size_t bytes=batchCount*sizeof(EKBatch);
    free(batches);
    batches=(EKBatch*)malloc(bytes);
    if(!batches)return 0;
    memcpy(batches,data+n,bytes);n+=bytes;
    if(!swap)ekGenBuffers(64,buffers);
    for(int i=0;i<(swap?1:32);i++){
        if(i==1||i==6){
            if(length-n<656)return 0;
            memcpy(cameras[i==6],data+n,656);
            n+=656;
        }
        if(i>=11){
            if(length-n<16)return 0;
            memcpy(necks[i],data+n,16); n+=16;
            for(int j=0;j<4;j++)if(!isfinite(necks[i][j]))return 0;
        }
        if(length-n<4)return 0;
        memcpy(&counts[i],data+n,4);
        n+=4;
        if(counts[i]<=0||counts[i]%3||counts[i]>(length-n)/48)return 0;
        if(i>1&&i!=6&&(i<11||(i-11)%3!=0)&&counts[i]!=counts[i-1])return 0;
        if(i>=11){
            float first=necks[i][3];
            if(first<0 || first>=counts[i] || fmodf(first,3)!=0)return 0;
            if((i-11)%3 && first!=necks[i-1][3])return 0;
        }
        ekBindBuffer(0x8892,buffers[i]);
        ekBufferData(0x8892,counts[i]*48LL,data+n,0x88e4);
        n+=counts[i]*48LL;
    }
    int end=0;
    for(unsigned i=0;i<batchCount;i++){
        EKBatch b=batches[i];
        if(b.first!=end||!(b.count>0 && b.count<=1536)||b.count!=(int)b.count||((int)b.count)%3)return 0;
        end+=(int)b.count;
    }
    if(end!=counts[0])return 0;
    if(swap)return n==length && !ekGetError();
    for(int i=0;i<6;i++)ekEnableVertexAttribArray(i);
    ekGenFramebuffers(1,&framebuffer);
    ekGenTextures(4,targets);
    ekActiveTexture(0x84c7);
    ekBindTexture(0xde1,targets[3]);
    ekTexParameteri(0xde1,0x2801,0x2601);
    ekTexImage2D(0xde1,0,0x8058,1280,720,0,0x1908,0x1401,NULL);
    targetWidth=targetHeight=0;
    return n==length && !ekGetError();
}
static void ekBind(int a,int b){
    ekBindBuffer(0x8892,buffers[a]);
    for(int i=0;i<3;i++)ekVertexAttribPointer(i,4,0x1406,0,48,(void*)(intptr_t)(i*16));
    ekVertexAttribPointer(5,2,0x140b,0,48,(void*)12); // Two binary16 UVs in position.w
    ekBindBuffer(0x8892,buffers[b]);
    ekVertexAttribPointer(3,4,0x1406,0,48,NULL);
    ekVertexAttribPointer(4,4,0x1406,0,48,(void*)32);
}
static void ekTurn(float *p,float x,float y){
    float a=p[0],b=p[1];
    p[0]=x*a-y*b;p[1]=y*a+x*b;
}
static int ekBegin(int w,int h){
    ekBindFramebuffer(0x8d40,framebuffer);
    if(targetWidth==w&&targetHeight==h)return 1;
    for(int i=0;i<3;i++){
        ekActiveTexture(0x84c4+i);
        ekBindTexture(0xde1,targets[i]);
        ekTexParameteri(0xde1,0x2801,i==1 ? 0x2703 : 0x2600);
        ekTexParameteri(0xde1,0x2800,0x2600);
        ekTexParameteri(0xde1,0x2802,0x812f);
        ekTexParameteri(0xde1,0x2803,0x812f);
        ekTexImage2D(0xde1,0,i==2 ? 0x81a6 : 0x881a,w,h,0,i==2 ? 0x1902 : 0x1908,i==2 ? 0x1405 : 0x140b,NULL);
        ekFramebufferTexture2D(0x8d40,i==2 ? 0x8d00 : 0x8ce0+i,0xde1,targets[i],0);
    }
    const unsigned colors[]={0x8ce0,0x8ce1};
    ekDrawBuffers(2,colors);
    if(ekCheckFramebufferStatus(0x8d40)!=0x8cd5)return 0;
    targetWidth=w;targetHeight=h;
    return 1;
}
static struct { float pose[4],steer,axes[12]; int number; } grid[7];
static int gridCount;
static inline void ekOverlay(const unsigned *pixels) {
    ekActiveTexture(0x84c7);
    ekTexSubImage2D(0xde1,0,0,0,1280,720,0x1908,0x1401,pixels);
    gridCount=0;
}
static inline void ekRival(int number,float x,float y,float fx,float fy,float steer,const float *axes) {
    if(number<1 || number>7 || gridCount>=7)return;
    float pose[]={x,y,fx,fy};
    memcpy(grid[gridCount].pose,pose,sizeof(pose));
    static const float neutral[12]={1,0,0,0,0,1,0,0,0,0,1,0};
    memcpy(grid[gridCount].axes,axes?axes:neutral,sizeof(neutral));
    grid[gridCount].number=number;
    grid[gridCount++].steer=steer;
}
static int ekDraw(int w,int h,float x,float y,float fx,float fy,float steer,float time,int chase,float speed){
    if(!ekBegin(w,h))return 0;
    ekEnable(0xb71);
    float f[164];
    int broadcast=chase==2,studio=chase==3,inspect=chase>=3;
    chase=chase!=0 && chase!=4;
    memcpy(f,cameras[chase],sizeof(f));
    // Rotate the captured camera from the starting grid into the current kart basis.
    float c=fx*f[18]+fy*f[19],s=fy*f[18]-fx*f[19];
    f[0]-=f[16]; f[1]-=f[17];
    for(int i=0;i<16;i+=4)ekTurn(f+i,c,s);
    f[0]+=x; f[1]+=y; f[7]=(float)w/h;
    f[16]=x;f[17]=y;f[18]=fx;f[19]=fy;
    if(broadcast){
        // Elevated tracking view. Keep the lens inside the hall and above the barriers.
        float yaw=0.34f*sinf(time*0.31f), u=cosf(yaw),v=sinf(yaw);
        float dx=fx*u-fy*v,dy=fx*v+fy*u;
        f[0]=x-5*dx; f[1]=y-5*dy; f[2]=3.6f; f[3]=1.5f;
        f[4]=dy; f[5]=-dx; f[6]=0;
        f[8]=dx*0.48f; f[9]=dy*0.48f; f[10]=0.8772685f;
        f[12]=dx*0.8772685f; f[13]=dy*0.8772685f; f[14]=-0.48f;
    }
    if(inspect && !studio){
        f[0]-=0.24f*fy; f[1]+=0.24f*fx;
        f[4]=fy;f[5]=-fx;f[6]=0;
        f[8]=fx*0.71f;f[9]=fy*0.71f;f[10]=0.7042f;
        f[12]=fx*0.7042f;f[13]=fy*0.7042f;f[14]=-0.71f;
    }
    if(studio){
        // Orbit around the kart with the subject to the right of the category list.
        float dx=cosf(orbit),dy=sinf(orbit);
        f[0]=x-2.65f*dx-1.01f*dy; f[1]=y-2.65f*dy+1.01f*dx;
        f[2]=1.56f; f[3]=1.83f;
        f[4]=dy; f[5]=-dx; f[6]=0;
        f[8]=dx*0.37f; f[9]=dy*0.37f; f[10]=0.92903f;
        f[12]=dx*0.92903f;f[13]=dy*0.92903f;f[14]=-0.37f;
    }
    f[2]+=road[0][0];
    if(!broadcast && !studio){
        float grade=atanf(fx*road[0][1]+fy*road[0][2]),cs=cosf(grade),sn=sinf(grade);
        for(int i=8;i<=12;i+=4){
            float up=f[i+2],along=f[i]*fx+f[i+1]*fy;
            float change=(cs-1)*along-sn*up;
            f[i]+=fx*change; f[i+1]+=fy*change; f[i+2]=sn*along+cs*up;
        }
    }
    f[51]=time;
    ekViewport(0,0,w,h);
    ekClear(0x4100);
    ekUseProgram(program);
    ekBindBuffer(0x8a11,buffers[32]);
    ekBufferData(0x8a11,sizeof(f),f,0x88e0);
    ekBindBufferBase(0x8a11,0,buffers[32]);
    ekUniform2f(poseUniform,0,0);
    if(inspect){
        ekBind(63,63);
        ekDrawArrays(4,0,counts[63]);
    }else{
    ekBind(0,0);
    // Frustum test in world metres. Merge surviving adjacent spans.
    float sx=f[7]/f[3], sy=1/f[3],rx=sqrtf(1+sx*sx),ry=sqrtf(1+sy*sy);
    int first=0,count=0;
    for(unsigned i=0;i<batchCount;i++){
        EKBatch b=batches[i];
        float dx=b.x-f[0],dy=b.y-f[1],dz=b.z-f[2];
        float distance2=dx*dx+dy*dy+dz*dz;
        if(b.limit && (distance2>b.limit*b.limit)!=(b.limit<0))continue;
        float z=dx*f[12]+dy*f[13]+dz*f[14];
        if(z+b.r<0.035f || fabsf(dx*f[4]+dy*f[5]+dz*f[6])>z*sx+b.r*rx ||
            fabsf(dx*f[8]+dy*f[9]+dz*f[10])>z*sy+b.r*ry)continue;
        if(first+count!=(int)b.first){
            if(count)ekDrawArrays(4,first,count);
            first=(int)b.first;count=0;
        }
        count+=(int)b.count;
    }
    if(count)ekDrawArrays(4,first,count);
    }
    ekUniform2f(instruments,speed,floorf(time*100));
    for(int i=0;i<gridCount;i++){
        float t=fmaxf(0,fminf(2,grid[i].steer+1));
        int k=t>=1, a=11+3*(grid[i].number-1)+k;
        ekBind(a,a+1);
        ekUniform4fv(slopeUniform,1,road[grid[i].number]);
        ekUniform4fv(rivalUniform,1,grid[i].pose);
        // The collar moves with steering. Interpolate its origin with the
        // same blend as the vertices, then apply the live rigid head pose.
        float neck[4];
        for(int j=0;j<3;j++)neck[j]=necks[a][j]+(t-k)*(necks[a+1][j]-necks[a][j]);
        neck[3]=necks[a][3];
        ekUniform4fv(neckUniform,1,neck);
        ekUniform4fv(headUniform,3,grid[i].axes);
        ekUniform2f(poseUniform,2,t-k);
        ekDrawArrays(4,0,counts[a]);
    }
    float t=fmaxf(0,fminf(4,steer*2+2));
    int k=t>=4?3:(int)t;
    int a=1+5*chase+k;
    ekUniform4fv(slopeUniform,1,road[0]);
    ekUniform2f(poseUniform,1,t-k);
    if(counts[33]){
        for(int part=0;part<3;part++){
            int index=32+a+10*part;
            if(!counts[index])continue;
            ekBind(index,index+1);
            ekDrawArrays(4,0,counts[index]);
        }
    }else{
        ekBind(a,a+1);
        ekDrawArrays(4,0,counts[a]);
    }
    ekBindFramebuffer(0x8d40,0);
    ekActiveTexture(0x84c5);
    ekGenerateMipmap(0xde1);
    ekDisable(0xb71);
    ekUseProgram(resolveProgram);
    ekDrawArrays(4,0,3);
    return !ekGetError();
}
