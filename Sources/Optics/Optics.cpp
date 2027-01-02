#include <vector>
#include "Optics.h"
#include <algorithm>
#include <cmath>
#include <cstring>
using namespace simd;
inline float3 max(float3 a,float b){return simd_max(a,(float3)b);}
inline float2 max(float2 a,float b){return simd_max(a,(float2)b);}
inline float3 clamp(float3 a,float b,float c){return simd_clamp(a,(float3)b,(float3)c);}
inline float3 mix(float3 a,float3 b,float t){return a+(b-a)*t;}
inline float4 mix(float4 a,float4 b,float t){return a+(b-a)*t;}
inline float sign(float a){return (a>0)-(a<0);}
inline float fract(float a){return a-std::floor(a);}
inline float2 fract(float2 a){return a-floor(a);}
inline float3 fract(float3 a){return a-floor(a);}
inline float saturate(float a){return std::min(1.f,std::max(0.f,a));}
inline float3 saturate(float3 a){return clamp(a,0.f,1.f);}
inline float smoothstep(float a,float b,float x){float t=saturate((x-a)/(b-a));return t*t*(3-2*t);}
inline float mix(float a,float b,float t){return a+(b-a)*t;}
inline float clamp(float v,float a,float b){return min(b,max(a,v));}
inline float4 readSky(const simd_half4 *sky,float2 uv,float rough) {
    int lod=int(rough*7.f), w=512>>lod, h=w/2;
    sky+=(512*256-w*h)*4/3;
    float2 p=fract(uv)*float2{float(w),float(h)}-.5f;
    p.y=clamp(uv.y*h-.5f,0.f,float(h-1));
    int x=int(floor(p.x)),y=std::max(0,std::min(h-1,int(floor(p.y))));
    auto fetch=[&](int i,int j){return __builtin_convertvector(sky[j*w+(i&(w-1))],float4);};
    int b=std::min(y+1,h-1);
    return mix(mix(fetch(x,y),fetch(x+1,y),fract(p.x)),mix(fetch(x,b),fetch(x+1,b),fract(p.x)),fract(p.y));
}
inline float4 readAtlas(const unsigned char *bytes,float2 uv,float freq,int layer,float footprint) {
    int lod=std::min(8,int(log2f(std::max(1.f,footprint*freq*210.f))));
    int w=256>>lod;
    float2 p=fract(uv*freq)*float(w)-.5f;
    auto at=bytes+((256*256-w*w)*4/3*40+w*w*layer)*4;
    int x=int(floor(p.x)), y=int(floor(p.y));
    auto fetch=[&](int i,int j) {
        simd_uchar4 u;
        memcpy(&u,at+((j&(w-1))*w+(i&(w-1)))*4,4);
        return __builtin_convertvector(u,float4);
    };
    return mix(mix(fetch(x,y),fetch(x+1,y),fract(p.x)),mix(fetch(x,y+1),fetch(x+1,y+1),fract(p.x)),fract(p.y))/255.f;
}
#include "../Apex/Shaders/Lighting.h"

float3 movingLeaf(float3 p,float seed,float4 eye,float seconds) { return canopy(p,seed,eye,seconds); }
float2 fanBlade(float2 p,float2 wall,float seconds) { return impeller(p,wall,seconds); }

void buildSky(simd_ushort4 *storage, int width, int height) {
    auto rgba = reinterpret_cast<simd_half4 *>(storage);
    for(int y=0;y<height;y++) for(int x=0;x<width;x++) {
        float4 e=environmentTexel(UV((x+.5f)/width,(y+.5f)/height));
        *rgba++=__builtin_convertvector(e,simd_half4);
    }
    while(height>1){
        auto src=rgba-width*height;
        for(int y=0;y<height;y+=2) for(int x=0;x<width;x+=2) {
            auto t=src+y*width+x;
            *rgba++=(t[0]+t[1]+t[width]+t[width+1])*(_Float16).25f;
        }
        height/=2; width/=2;
    }
}

void resolvePreview(unsigned int *pixels, const float *depth, const ReviewPixel *surface,
                    const simd_float4 *view,const unsigned char *atlas, const simd_ushort4 *storage,
                    int width,int height) {
    auto sky = reinterpret_cast<const simd_half4 *>(storage);
    ViewState f;
    memcpy(&f,view,sizeof(f));
    int w=(width+3)/4,h=(height+3)/4;
    bool scatter=f.optics.z>0 && f.above.w>0 && f.ahead.w==0;
    float exposure=f.optics.x*(f.above.w>0 ? 1.03f : 1+.09f*f.lighting.horizon.w);
    std::vector<float3> light(scatter?w*h:0),temp(light.size());
    std::vector<float3> hdr(scatter?width*height:0);
    auto store=[&](int i,float3 c) {
        c=displayRGB(c*exposure)*255.f+.5f;
        pixels[i]=unsigned(c.x)|(unsigned(c.y)<<8)|(unsigned(c.z)<<16)|0xff000000;
    };
    for(int y=0;y<height;y++) for(int x=0;x<width;x++){
        int i=y*width+x;
        float2 uv=UV((x+.5f)/width,(y+.5f)/height);
        float3 ray=rayFor(uv,f), c;
        if(depth[i]>0) {
            auto s=surface[i];
            float3 world=f.eye.xyz+ray/depth[i];
            float step=2.f/(height*f.eye.w*depth[i]);
            c=surfaceLight(s.paint,s.attribute,s.surface.xy,s.face.xyz,world,step,s.surface.z,atlas,sky,f,s.face.w>0);
            if(!f.ahead.w && step<.12f){
                float ao=0;
                float3 n=s.attribute.w>0 ? s.attribute.xyz:s.face.xyz;
                if(dot(n,ray)>0) n=-n;
                for(int k=0;k<12;k++){
                    float t=k*2.4f;
                    float radius=std::min(46.f,.35f/step)*(.13f+.079f*k);
                    int a=x+int(cosf(t)*radius),b=y+int(sinf(t)*radius);
                    if(a<0||a>=width||b<0||b>=height) continue;
                    float z=depth[b*width+a];
                    if(z<=0) continue;
                    float3 d=rayFor(UV((a+.5f)/width,(b+.5f)/height),f)/z-ray/depth[i];
                    float r=length(d);
                    ao+=saturate((dot(n,d)-.0025f)/(r+.001f)-.07f)*saturate(1-r*1.8f);
                }
                c*=1-std::min(.50f,ao*.115f);
            }
        } else c=f.above.w>0 ? RGB(.01f,.012f,.02f) : radiance(sky,normalize(ray),0,f,true);
        if(!scatter) store(i,c);
        else {
            hdr[i]=c;
            if(depth[i]>0 && luminous(surface[i].paint.w,surface[i].attribute.w,f))
                light[(y/4)*w+x/4]+=lampEnergy(c,exposure,surface[i].paint.w==24)/16.f;
        }
    }
    if(!scatter) return;
    for(int axis=0;axis<2;axis++){
        for(int y=0;y<h;y++) for(int x=0;x<w;x++){
            float3 sum=0; float norm=0;
            for(int j=-4;j<=4;j++){
                int a=x+(axis?0:j), b=y+(axis?j:0);
                float k=glareWeight(j);
                if(a>=0 && a<w && b>=0 && b<h) sum+=k*light[b*w+a];
                norm+=k;
            }
            temp[y*w+x]=sum/norm;
        }
        light.swap(temp);
    }
    auto tap=[&](int x,int y) {return light[std::min(h-1,std::max(0,y))*w+std::min(w-1,std::max(0,x))];};
    for(int y=0;y<height;y++) for(int x=0;x<width;x++){
        float a=(x+.5f)*.25f-.5f,b=(y+.5f)*.25f-.5f;
        int u=int(floor(a)),v=int(floor(b)),i=y*width+x;
        float3 halo=mix(mix(tap(u,v),tap(u+1,v),a-u),mix(tap(u,v+1),tap(u+1,v+1),a-u),b-v);
        store(i,hdr[i]+halo*f.optics.z);
    }
}
bool branchMask(simd_float3 q) { return leafCoverage(q); }
