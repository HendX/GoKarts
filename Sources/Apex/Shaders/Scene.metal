#include <metal_stdlib>
using namespace metal;

inline float4 readAtlas(texture2d_array<float> atlas,float2 uv,float freq,int layer,float) {
    constexpr sampler filter(coord::normalized,address::repeat,filter::linear,mip_filter::linear,max_anisotropy(8));
    return atlas.sample(filter,uv*freq,layer);
}
inline float4 readSky(texture2d<float> env,float2 uv,float rough) {
    constexpr sampler filter(coord::normalized,s_address::repeat,t_address::clamp_to_edge,filter::linear,mip_filter::linear);
    return env.sample(filter,uv,level(rough*7.f));
}
#include "Lighting.h"
typedef ViewState Frame;
struct Vertex { float4 position, color, normal; };
struct HallPose { float4 origin, axis; };
inline Vertex placePart(Vertex v, constant HallPose &pose,float4 eye,float seconds) {
    if(v.normal.w == -7) v.position.xz=impeller(v.position.xz,pose.origin.xy,seconds);
    if(v.normal.w == -3) v.position.xyz=canopy(v.position.xyz,v.normal.z,eye,seconds);
    if (pose.origin.w != 0) {
        float2x2 basis(pose.axis.xy,pose.axis.zw);
        v.position.xy = basis*v.position.xy;
        v.position.xyz += pose.origin.xyz;
        if (v.normal.w > 0) v.normal.xy = basis*v.normal.xy;
    }
    return v;
}
struct Out {
    float4 clip [[position]];
    float3 world;
    float4 color, normal;
    float2 garmentUV;
    float2 material [[flat]];
    float dynamic [[flat]];
};
vertex Out project(uint id [[vertex_id]], device const Vertex *points [[buffer(0)]],
                   constant Frame &f [[buffer(1)]], constant uint *pedals [[buffer(2)]], constant float4 &lens [[buffer(3)]],
                   uint iid [[instance_id]], constant HallPose *parts [[buffer(5)]]) {
    Vertex v = placePart(points[id],parts[iid],f.eye,f.lighting.tint.w);
    if (v.normal.w == -2 && pedals[0] > 0) {
        uint offset = (uint(v.normal.x) + pedals[0] - pedals[1]) % pedals[0];
        uint at = (offset + uint(v.normal.y)) % pedals[0];
        uint c = at < pedals[2] ? pedals[3 + at] : 0x9da8ad;
        v.color.rgb = float3((c >> 16) & 255u, (c >> 8) & 255u, c & 255u) / 255.0;
    }
    float3 p = v.position.xyz - f.eye.xyz;
    float z = dot(p, f.ahead.xyz);
    float2 xy = float2(dot(p,f.right.xyz) / f.right.w, dot(p,f.above.xyz));
    return { float4(xy * f.eye.w+lens.xy*z, (z - 0.035f)*1.000006f, z), v.position.xyz, v.color, v.normal,
             float2(as_type<half2>(v.position.w)),float2(v.color.w,v.normal.w),lens.w };
}

struct RoadReflection { float4 plane, finish; };
struct MirrorOut { float4 clip [[position]]; float height; float4 tint [[flat]]; float3 world; float4 leaves; };
vertex MirrorOut reflectScene(uint id [[vertex_id]],device const Vertex *points [[buffer(0)]],
                              constant Frame &f [[buffer(1)]],constant RoadReflection &road [[buffer(2)]],
                   uint iid [[instance_id]], constant HallPose *parts [[buffer(5)]]) {
    Vertex v = placePart(points[id],parts[iid],f.eye,f.lighting.tint.w);
    float h = dot(float4(v.position.xyz,1),road.plane);
    float3 ray = v.position.xyz - 2*h*road.plane.xyz - f.eye.xyz;
    float z = dot(ray,f.ahead.xyz);
    float2 xy = float2(dot(ray,f.right.xyz)/f.right.w,dot(ray,f.above.xyz));
    float4 tint = v.color;
    if (tint.w == 3 || tint.w < 0 || (v.normal.w == -1 || v.normal.w == -2)) tint.w = -1;
    float light = f.above.w > 0 ? 0.92f : 1.0f;
    // Only attenuate high glazing and ceiling fixtures in the floor pass.
    if (f.above.w > 0 && v.position.z > 3 && (tint.w == 19 || tint.w == 15)) light *= .91f;
    tint.rgb *= light*(f.above.w > 0 ? float3(1) : f.lighting.tint.xyz);
    return {float4(xy*f.eye.w,(z-0.035f)*1.000006f,z),h,tint,v.position.xyz,v.normal};
}
fragment float4 reflectionColor(MirrorOut pixel [[stage_in]],constant Frame &f [[buffer(1)]]) {
    if(pixel.leaves.w == -3 && !leafCoverage(pixel.leaves.xyz)) discard_fragment();
    if (pixel.height < 0.055f || pixel.tint.w < 0) discard_fragment();
    if (f.above.w > 4 && pixel.leaves.w == -4)
        return float4(railHue(f,pixel.leaves.x)*(.05f+railLamp(pixel.leaves.y,.075f)),1);
    float k=pixel.tint.w;
    if(f.above.w>0 && k>=26 && k<30) {
        float3 hue=f.above.w>4 ? railHue(f,k<28 ? -1.f : 1.f) : linearRGB(pixel.tint.rgb);
        return float4(hue*(.035f+2.7f*arrowDrive(k,f.lighting.tint.w)*f.optics.y),1);
    }
    if(f.above.w>0 && (k==15 || k==22))
        return float4(linearRGB(pixel.tint.rgb)*(k==15 ? 3.f : 2.f)*f.optics.y,1);
    float3 n=normalize(cross(dfdx(pixel.world),dfdy(pixel.world)));
    if(dot(n,f.eye.xyz-pixel.world)<0) n=-n;
    float sun=max(0.f,dot(n,f.lighting.sun.xyz))*f.lighting.sun.w;
    return float4(linearRGB(pixel.tint.rgb)*(f.above.w>0?.61f:.32f+.84f*sun),1);
}

struct TrackShadow { float4 horizontal, vertical, depth; };
float3 lightPosition(float3 world, constant TrackShadow &s) {
    float4 p = float4(world,1);
    return float3(dot(p,s.horizontal),dot(p,s.vertical),dot(p,s.depth));
}
struct ShadowPixel { float4 clip [[position]]; float4 attr; };
vertex ShadowPixel projectShadow(uint i [[vertex_id]], device const Vertex *verts [[buffer(0)]], constant TrackShadow &s [[buffer(1)]], constant float4 &wind [[buffer(2)]],
                   uint iid [[instance_id]], constant HallPose *parts [[buffer(5)]]) {
    Vertex v = placePart(verts[i],parts[iid],wind,wind.w);
    if (v.color.w < 0 || v.color.w == 3 || v.color.w == 8 || v.color.w == 15 || v.normal.w == -2) return {float4(2,2,2,1),float4(0)};
    return {float4(lightPosition(v.position.xyz,s),1),v.normal};
}
fragment void castShadow(ShadowPixel pixel [[stage_in]]) {
    if(pixel.attr.w == -3 && !leafCoverage(pixel.attr.xyz)) discard_fragment();
}
struct Cascades { TrackShadow nearLight,farLight; };
float shadowVisibility(float3 coord,depth2d<float> map,float radius) {
    float2 uv=coord.xy*float2(.5f,-.5f)+.5f;
    constexpr sampler smp(coord::normalized,address::clamp_to_edge,filter::linear,compare_func::less_equal);
    constexpr float2 taps[]={float2(.35,.12),float2(-.54,.18),float2(.19,-.57),float2(-.11,.78),
        float2(.82,-.27),float2(-.48,-.69),float2(.68,.66),float2(-.92,-.24)};
    float lit=0;
    for(int j=0;j<8;j++) lit+=map.sample_compare(smp,uv+taps[j]*(radius/float(map.get_width())),coord.z-.000065f);
    return lit*.125f;
}
float coverage(float3 p) {
    return 1-smoothstep(.79f,.97f,max(max(abs(p.x),abs(p.y)),abs(p.z*2-1)));
}

fragment float4 paint(Out pixel [[stage_in]],constant Frame &f [[buffer(1)]],
                      depth2d<float> shadowMap [[texture(0)]], ATLAS materials [[texture(1)]],
                      constant Cascades &cascades [[buffer(3)]],texture2d<float> mirror [[texture(2)]],
                      constant RoadReflection &road [[buffer(4)]],constant float2 &size [[buffer(2)]],
                      depth2d<float> nearMap [[texture(3)]], PROBE env [[texture(4)]]) {
    // Perspective interpolation must never round a road, leaf or fabric tag.
    pixel.color.w=pixel.material.x;
    pixel.normal.w=pixel.material.y;
    float3 face=normalize(cross(dfdx(pixel.world),dfdy(pixel.world)));
    float d=length(pixel.world-f.eye.xyz);
    if(pixel.normal.w == -3 && !leafCoverage(pixel.normal.xyz)) discard_fragment();
    if(pixel.color.w==4 && f.ahead.w==1) discard_fragment();
    if(pixel.color.w<0){
        uint2 xy=uint2(pixel.clip.xy);
        constexpr float pattern[4]={.125f,.625f,.875f,.375f};
        if(pattern[(xy.x&1u)+2u*(xy.y&1u)] > -pixel.color.w) discard_fragment();
    }
    if(pixel.color.w==3){
        float2 mesh=float2(pixel.normal.x+pixel.world.z,pixel.normal.x-pixel.world.z)*5.2f;
        float2 footprint=max(fwidth(mesh),.001f);
        float2 wire=abs(fract(mesh+.5f)-.5f)/footprint;
        if(min(wire.x,wire.y)>.48f || max(footprint.x,footprint.y)>.8f) discard_fragment();
    }
    float shadow=1;
    if(f.ahead.w==0) {
        float3 close=lightPosition(pixel.world,cascades.nearLight);
        float3 wide=lightPosition(pixel.world,cascades.farLight);
        float a=coverage(close),b=coverage(wide);
        if(a<1 && b>0) shadow=mix(1.f,shadowVisibility(wide,shadowMap,1.33f),b);
        if(a>0) shadow=mix(shadow,shadowVisibility(close,nearMap,1.55f),a);
    }
    float3 rgb=surfaceLight(pixel.color,pixel.normal,pixel.garmentUV,face,pixel.world,
                         2*d/(size.y*f.eye.w),shadow,materials,env,f,pixel.dynamic>0);
    float2 p=pixel.world.xy;
    float aboveRoad=dot(float4(pixel.world,1),road.plane);
    if (pixel.normal.w == -1 && road.finish.x > 0) {
        constexpr sampler materialSampler(address::repeat,filter::linear,mip_filter::linear);
        constexpr sampler gloss(coord::normalized,address::clamp_to_edge,filter::linear,mip_filter::linear);
        float wet = f.surface.w;
        float2 uv = pixel.clip.xy/size;
        float2 grain = materials.sample(materialSampler,p*1.2f,(f.above.w==2 || f.above.w==6) ? 0 : 1).gb-0.5f;
        float pools=field(p*.72f);
        uv+=grain*float2(.007f,.005f)*(.47f+pools);
        if (f.lighting.zenith.w > 0 && d < 20 && wet > 0) {
            float2 cell = p*2.4f;
            float seed = hash21(floor(cell));
            float2 delta = fract(cell)-0.5f;
            float age = fract(f.lighting.tint.w*1.5f+seed);
            float radius = length(delta);
            float wave = (radius-age*0.47f)*32;
            float ring = exp(-wave*wave)*wave*(1-age);
            uv += delta/(radius+0.01f)*ring*0.003f*f.lighting.zenith.w*(1-smoothstep(10.0f,20.0f,d));
        }
        float4 echo = mirror.sample(gloss,uv,level(road.finish.y+.85f*pools));
        float grazing = 1-saturate(dot(normalize(f.eye.xyz-pixel.world),road.plane.xyz));
        float weight = road.finish.x*(0.19f+0.81f*grazing*grazing)*
                       (1-smoothstep(0.08f,0.40f,abs(aboveRoad)))*(1-smoothstep(28.0f,56.0f,d));
        rgb += weight*(echo.rgb-rgb*echo.a);
    }
    // Negative alpha tags emissive pixels. Retain the dynamic mask for TAA.
    float tag=pixel.color.w==24 ? -3.f : luminous(pixel.color.w,pixel.normal.w,f) ? -1.f-pixel.dynamic : pixel.dynamic;
    return float4(rgb,tag);
}
vertex float4 skyVertex(uint i [[vertex_id]]) {
    return float4(i == 1 ? 3 : -1,i == 2 ? 3 : -1,1,1);
}
fragment float4 sky(float4 pos [[position]], constant Frame &f [[buffer(1)]],constant float2 &size [[buffer(2)]],
                    PROBE env [[texture(4)]]) {
    float3 view=normalize(rayFor(pos.xy/size,f));
    return float4(f.above.w>0 ? float3(.01,.012,.02) : radiance(env,view,0,f,true),0);
}
struct RainOut { float4 clip [[position]]; float alpha; };

vertex RainOut rainVertex(uint i [[vertex_id]], uint drop [[instance_id]], device const float4 *heads [[buffer(0)]], constant Frame &f [[buffer(1)]]) {
    constexpr float2 corners[6] = { float2(-1,0),float2(1,0),float2(1,1),float2(-1,0),float2(1,1),float2(-1,1) };
    float4 head = heads[drop];
    float2 corner = corners[i];
    float3 p = head.xyz-f.eye.xyz + float3(0.0234f,-0.009f,0.18f)*corner.y;
    float z = dot(p,f.ahead.xyz);
    p += f.right.xyz*corner.x*max(0.0035f,z*0.00048f);
    float2 xy = float2(dot(p,f.right.xyz)/f.right.w,dot(p,f.above.xyz));
    return {float4(xy*f.eye.w,(z-0.035f)*1.000006f,z),head.w*(1-0.70f*corner.y)};
}
fragment float4 rainFragment(RainOut in [[stage_in]], constant Frame &f [[buffer(1)]]) {
    return float4(mix(f.lighting.horizon.xyz,float3(0.91,0.95,1),0.55f),in.alpha);
}

// History stores pre-exposure radiance plus linear camera depth. The main
// colour alpha distinguishes moving meshes, which cannot use static parallax.
struct Resolve {
    Frame previous;
    float4 jitter;  // current and previous NDC offsets
    float4 options; // history weight, AO taps, shutter fraction, exposure
    float4 exhaust;
};
struct Output { float4 display [[color(0)]]; float4 history [[color(1)]]; };
float metres(float z) { return .035f/max(.000006f,1-z/1.000006f); }
float3 cameraPoint(float2 uv,float z,constant Frame &f) {
    return rayFor(uv,f)*metres(z);
}
float3 shortAxis(float3 a,float3 b) { return dot(a,a)<dot(b,b) ? a:b; }
float ambientOcclusion(float2 uv,float2 texel,float3 center,depth2d<float> depth,
                       constant Frame &f,int taps) {
    constexpr sampler point(coord::normalized,address::clamp_to_edge,filter::nearest);
    float2 dx=float2(texel.x,0),dy=float2(0,texel.y);
    float3 left=center-cameraPoint(uv-dx,depth.sample(point,uv-dx),f);
    float3 right=cameraPoint(uv+dx,depth.sample(point,uv+dx),f)-center;
    float3 top=center-cameraPoint(uv-dy,depth.sample(point,uv-dy),f);
    float3 bottom=cameraPoint(uv+dy,depth.sample(point,uv+dy),f)-center;
    float3 n=normalize(cross(shortAxis(left,right),shortAxis(top,bottom)));
    float occ=0, radius=min(58.f,.21f*f.eye.w/(texel.y*length(center)));
    float theta=6.283185f*hash21(floor(uv/texel));
    float2 spin=float2(cos(theta),sin(theta));
    for(int i=0;i<taps;i++){
        float2 q=uv+round(spin*radius*((i+.65f)/taps))*texel;
        float3 d=cameraPoint(q,depth.sample(point,q),f)-center;
        float r=length(d);
        occ+=saturate((dot(n,d)-.0025f)/(r+.001f)-.08f)*saturate(1-r*1.8f);
        spin=float2(-.73739f*spin.x-.67549f*spin.y,.67549f*spin.x-.73739f*spin.y);
    }
    return 1-min(.51f,occ*(1.4f/taps));
}
// Filter visible HDR pixels only. Downsample after thresholding so a
// small exposed diode survives even when the rest of its tile is dark.
fragment half4 lightExtract(constant float &exposure [[buffer(0)]],float4 pixel [[position]],texture2d<float,access::read> src [[texture(0)]]) {
    uint2 start=uint2(pixel.xy)*4;
    float3 energy=0;
    for(uint y=0;y<4;y++) for(uint x=0;x<4;x++) {
        uint2 p=start+uint2(x,y);
        if(p.x<src.get_width() && p.y<src.get_height()) {
            float4 value=src.read(p);
            if(value.a<0) energy+=lampEnergy(value.rgb,exposure,value.a< -2.5f);
        }
    }
    return half4(half3(energy/16.f),0);
}
fragment half4 lightBlur(float4 pixel [[position]],texture2d<float,access::read> src [[texture(0)]],
                         constant int2 &axis [[buffer(0)]]) {
    float3 energy=0; float norm=0;
    for(int i=-4;i<=4;i++) {
        int2 p=int2(pixel.xy)+axis*i;
        float k=glareWeight(i);
        if(all(p>=0) && all(p<int2(src.get_width(),src.get_height()))) energy+=k*src.read(uint2(p)).rgb;
        norm+=k;
    }
    return half4(half3(energy/norm),0);
}
fragment Output resolveFrame(float4 pixel [[position]],constant Frame &f [[buffer(1)]],
                             constant Resolve &params [[buffer(2)]],texture2d<float> scene [[texture(0)]],
                             depth2d<float> depth [[texture(1)]],texture2d<float> history [[texture(2)]],texture2d<float> glare [[texture(3)]],
                             constant float2 &size [[buffer(3)]]) {
    constexpr sampler linearSample(coord::normalized,address::clamp_to_edge,filter::linear);
    constexpr sampler point(coord::normalized,address::clamp_to_edge,filter::nearest);
    float2 uv=pixel.xy/size,texel=1.f/float2(scene.get_width(),scene.get_height());
    float z=depth.sample(point,uv);
    if(params.exhaust.w>0) {
        float3 toTip=params.exhaust.xyz-f.eye.xyz;
        float tipZ=dot(toTip,f.ahead.xyz);
        if(tipZ>.1f && metres(z)>tipZ) {
            float2 q=float2(dot(toTip,f.right.xyz),dot(toTip,f.above.xyz));
            float2 metresAtTip=(uv-.5f)*float2(2*f.right.w,-2)*tipZ/f.eye.w-q;
            float plume=saturate(1-length((metresAtTip-float2(0,.114f))/float2(.074f,.17f)));
            float wave=field(metresAtTip*32.f-f.lighting.tint.w*float2(1,7))-.5f;
            uv.x+=texel.x*2.4f*wave*plume*params.exhaust.w;
        }
    }
    float4 sample=scene.sample(linearSample,uv);
    float3 c=sample.rgb;
    if(sample.a<0) sample.a=saturate(-sample.a-1.f);
    float viewDepth=metres(z);
    float3 p=cameraPoint(uv-params.jitter.xy*float2(.5,-.5),z,f);
    float ao=1;
    if(params.options.y>0 && viewDepth<38 && f.ahead.w==0)
        ao=ambientOcclusion(uv,texel,cameraPoint(uv,z,f),depth,f,int(params.options.y));
    c*=ao;
    if(params.options.x>0) {
        constant Frame &prev=params.previous;
        float3 old=p+f.eye.xyz-prev.eye.xyz;
        // Move player pixels through both chassis frames. Other dynamic
        // objects are reactive and use little history.
        bool player=sample.a>.5f && distance(f.eye.xy+p.xy,f.contact.xy)<1.75f;
        if(player) {
            float2 rel=f.eye.xy+p.xy-f.contact.xy;
            float2 d=prev.contact.zw;
            old.xy=prev.contact.xy-prev.eye.xy+d*dot(rel,f.contact.zw)+float2(d.y,-d.x)*dot(rel,float2(f.contact.w,-f.contact.z));
            old.z+=prev.surface.z-f.surface.z;
        }
        float oldZ=dot(old,prev.ahead.xyz);
        float2 oldUV=(float2(dot(old,prev.right.xyz)/prev.right.w,dot(old,prev.above.xyz))*prev.eye.w/max(.01f,oldZ)
                     +params.jitter.zw)*float2(.5,-.5)+.5;
        if(oldZ>.035f && all(oldUV>0) && all(oldUV<1)){
            float4 h=history.sample(linearSample,oldUV);
            float2 motion=oldUV-uv+(params.jitter.xy-params.jitter.zw)*float2(.5,-.5);
            float trust=saturate(1-abs(h.a-oldZ)/max(.04f,.035f*oldZ));
            float3 low=sample.rgb,high=sample.rgb;
            for(int i=0;i<4;i++){
                float2 off=i<2 ? float2(i*2-1,0) : float2(0,i*2-5);
                float3 next=scene.sample(linearSample,uv+off*texel).rgb;
                low=min(low,next); high=max(high,next);
            }
            float w=params.options.x*trust;
            if(sample.a>.03f) w*=player?.65f:.12f;
            c=mix(c,clamp(h.rgb,low*ao,high*ao),w);
            float speed=length(motion*size);
            if(sample.a<.02f && speed>1 && params.options.z>0 && z<1){
                float2 delta=motion*min(params.options.z,5.f/speed);
                float3 blur=0;
                for(int i=1;i<=3;i++) {
                    float2 q=uv+delta*(float(i)/3);
                    float weight=saturate(1-abs(metres(depth.sample(point,q))-viewDepth)/(.12f*viewDepth));
                    blur+=mix(c,scene.sample(linearSample,q).rgb*ao,weight);
                }
                c=mix(c,blur/3,.33f*smoothstep(.12f,.55f,length(uv-.5f)));
            }
        }
    }
    // Optical scatter belongs to this exposure only, never the temporal history.
    float3 exposed=c;
    if(f.optics.z>0 && f.above.w>0 && f.ahead.w==0) {
        float2 extent=float2(glare.get_width(),glare.get_height())*4;
        exposed+=f.optics.z*glare.sample(linearSample,uv/(texel*extent)).rgb;
    }
    return {float4(displayRGB(exposed*params.options.w*f.optics.x),1),float4(c,viewDepth)};
}

struct Particle { float4 centerRadius, tint; };
struct ParticlePixel { float4 clip [[position]]; float2 uv; float4 tint; };
vertex ParticlePixel particleVertex(uint i [[vertex_id]],uint id [[instance_id]],
             device const Particle *cloud [[buffer(0)]],constant Frame &f [[buffer(1)]]) {
    constexpr float2 quad[] = {{-1,-1},{1,-1},{1,1},{-1,-1},{1,1},{-1,1}};
    Particle drop=cloud[id];
    float3 ray=drop.centerRadius.xyz-f.eye.xyz;
    float z=dot(ray,f.ahead.xyz);
    float2 xy=float2(dot(ray,f.right.xyz),dot(ray,f.above.xyz))+quad[i]*drop.centerRadius.w;
    return {float4(xy*float2(1/f.right.w,1)*f.eye.w,(z-.035f)*1.000006f,z),quad[i],drop.tint};
}
fragment float4 particleColor(ParticlePixel in [[stage_in]]) {
    float falloff=saturate(1-dot(in.uv,in.uv));
    return float4(in.tint.xyz,in.tint.w*falloff*falloff);
}

// A black premultiplied tread imprint attenuates existing radiance, preserving
// the asphalt detail, cast shadows and dynamic-object mask underneath it.
struct TreadStrip { float4 corner[4]; };
struct TreadPixel { float4 clip [[position]]; float2 ground; float crossTrack, strength; };
vertex TreadPixel treadVertex(uint i [[vertex_id]], uint id [[instance_id]],
                             device const TreadStrip *strips [[buffer(0)]],
                             constant Frame &f [[buffer(1)]], constant float4 &lens [[buffer(3)]]) {
    constexpr uint indices[] = {0,1,2,2,3,0};
    uint k=indices[i];
    float4 p=strips[id].corner[k];
    float3 ray=p.xyz-f.eye.xyz;
    float z=dot(ray,f.ahead.xyz);
    float2 xy=float2(dot(ray,f.right.xyz)/f.right.w,dot(ray,f.above.xyz));
    return {float4(xy*f.eye.w+lens.xy*z,(z-.035f)*1.000006f,z),p.xy,(k==1||k==2)?1.f:-1.f,p.w};
}
fragment float4 treadColor(TreadPixel p [[stage_in]]) {
    float grain=field(p.ground*135);
    float u=p.crossTrack;
    float wear=(.79f+.26f*grain+.1f*sin(u*46))*(1-smoothstep(.68f,1.f,abs(u)));
    return float4(0,0,0,.46f*wear*p.strength);
}
