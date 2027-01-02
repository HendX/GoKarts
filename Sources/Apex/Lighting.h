// Scene-linear shading shared by Metal and the offline rasteriser.
// Inputs are camera-relative directions, world metres and sRGB artist swatches.
// Reference exposure maps a normally lit 18% grey surface to mid-grey.
#pragma once
// The baked GLSL backend supplies its own resource and vector macros.
#ifndef EMU_GLSL
#ifdef __METAL_VERSION__
#define VIEW constant ViewState &
#define ATLAS texture2d_array<float>
#define PROBE texture2d<float>
#else
#define VIEW const ViewState &
#define ATLAS const unsigned char *
#define PROBE const simd_half4 *
#endif
#define RGB(x,y,z) ((float3){x,y,z})
#define UV(x,y) ((float2){x,y})
#endif
struct OutdoorLighting { float4 sun, horizon, zenith, tint; };
struct ViewState { float4 eye, right, above, ahead, contact, wheels, surface, grid, fixtures; OutdoorLighting lighting; float4 railLeft, railRight; float4 glow[8]; float4 brakes[8]; float4 optics, bounce; float4 emitters[8]; };
#ifndef EMU_GLSL
static_assert(sizeof(ViewState)==41*sizeof(float4), "Check Swift Frame layout");
#endif

#ifndef EMU_LAYOUT_ONLY
inline float hash21(float2 p) {
    float3 v=fract(p.xyx*RGB(.1031f,.1030f,.0973f));
    v+=dot(v,v.yzx+33.33f);
    return fract((v.x+v.y)*v.z);
}
// Wind travels in world space. Fade before subpixel flutter dominates.
inline float3 canopy(float3 p,float seed,float4 eye,float seconds) {
    float3 delta=p-eye.xyz;
    float d=dot(delta,delta);
    if(d>=6400.f) return p;
    float phase=dot(p.xy,UV(.32f,.17f))-seconds*1.71f;
    float bend=.057f*sin(phase)+.022f*sin(phase*.53f-seconds*.67f)
              +.013f*sin(phase+seed*2.3f-seconds*3.56f);
    return p+RGB(.86f,.49f,.14f)*(bend*(1.f-smoothstep(900.f,6400.f,d)));
}
// Large slow axial extractors. Turn the local impeller, leaving the cage fixed.
inline float2 impeller(float2 p,float2 wall,float seconds) {
    float k=fract(dot(wall,UV(.3571f,.7137f)));
    float a=k*6.283185f+seconds*(4.1f+k*1.4f);
    return p*cos(a)+UV(-p.y,p.x)*sin(a);
}
inline float field(float2 p) {
    float2 a=floor(p),u=p-a;
    u=u*u*(3-2*u);
    return mix(mix(hash21(a),hash21(a+UV(1,0)),u.x),mix(hash21(a+UV(0,1)),hash21(a+1),u.x),u.y);
}
inline float square(float f) { return f*f; }
inline float fifth(float f) { return f*f*f*f*f; }
inline float3 linearRGB(float3 c) { return c*(c*(c*.305306f+.682171f)+.012523f); }
inline float3 displayRGB(float3 c) {
    // A soft toe and a shoulder with a little highlight desaturation.
    c=max(c,0.f);
    float peak=max(c.r,max(c.g,c.b));
    float3 y=c*(1.52f*c+.27f)/(c*(1.42f*c+.90f)+.18f);
    y=mix(y,y*.82f+.18f,smoothstep(1.25f,6.f,peak));
    return saturate(1.055f*pow(y,RGB(.416667f,.416667f,.416667f))-.055f);
}
inline float3 rayFor(float2 uv, VIEW f) {
    return f.ahead.xyz + (f.right.xyz*((2*uv.x-1)*f.right.w)+f.above.xyz*(1-2*uv.y))/f.eye.w;
}

// Lat-long radiance probe. The mip chain integrates increasingly broad lobes.
// Clouds are stored separately from clear sky so weather can vary continuously.
inline float4 environmentTexel(float2 uv) {
    float az=uv.x*6.2831853f, h=cos(uv.y*3.14159265f);
    float2 p=UV(cos(az),sin(az))*sqrt(max(0.f,1-h*h))/max(.035f,h+.07f);
    float cloud=0,weight=.48f;
    p=p*2.5f+UV(1,9);
    for(int i=0;i<7;i++){
        cloud+=field(p)*weight;
        p=UV(.8f*p.x-.6f*p.y,.6f*p.x+.8f*p.y)*2.11f+1.76f;
        weight*=.53f;
    }
    float edge=field(UV(cos(az),sin(az))*12)*.12f+.04f*field(UV(cos(az),sin(az))*54);
    float land=mix(.18f,.045f,smoothstep(-.4f,0.f,h));
    float sky=smoothstep(edge-.02f,edge+.01f,h);
    return (float4){land,sky,cloud,h};
}
inline float3 radiance(PROBE env,float3 direction,float rough,VIEW f,bool background) {
    float2 uv=UV(atan2(direction.y,direction.x)*.15915494f,acos(clamp(direction.z,-1.f,1.f))*.31830989f);
    float4 e=readSky(env,uv,rough);
    if(f.above.w>0) return RGB(.045f,.061f,.095f)*(.38f+.9f*e.y);
    float h=direction.z, sun=saturate(dot(direction,f.lighting.sun.xyz));
    float cover=f.lighting.horizon.w;
    float3 horizon=linearRGB(f.lighting.horizon.xyz), zenith=linearRGB(f.lighting.zenith.xyz);
    float clear=(1-cover)*smoothstep(.20f,.55f,f.lighting.sun.z);
    float fade=smoothstep(-.05f,.46f,h);
    float3 blue=mix(horizon,zenith,mix(fade,saturate(.19f+fade),clear))*.93f;
    if(background && h>0) {
        float2 vapour=direction.xy*24/max(h+.07f,.09f);
        e.z+=.14f*(field(vapour)-.5f)+.052f*(field(vapour*2.81f)-.5f);
    }
    float density=smoothstep(.52f-.13f*cover,.70f,e.z)*smoothstep(.01f,.21f,h);
    float3 cloud=mix(horizon*1.42f,horizon*.78f,cover)*(.71f+e.z*.64f);
    float3 sky=mix(blue,cloud,density)+cover*(e.z-.48f)*.36f;
    // The disk is integrated separately by the direct light BRDF.
    float halo=pow(sun,14.f)*.18f+pow(sun,240.f)*.65f;
    if(background) halo+=smoothstep(.99994f,.999995f,sun)*18.f;
    sky+=horizon*halo*f.lighting.sun.w;
    return background ? sky : mix(e.x*RGB(1,.91f,.77f),sky,e.y);
}
inline float2 fixtureOffset(float2 p,VIEW f) {
    float2 d=p-f.grid.xy;
    return d-clamp(round(d/f.grid.zw),UV(0,0),f.fixtures.xy)*f.grid.zw;
}
inline float stripLight(float3 p,float3 ray,float blur,VIEW f) {
    if(ray.z<.025f || p.z>=f.fixtures.z) return 0;
    float t=(f.fixtures.z-p.z)/ray.z;
    float2 extent=f.fixtures.w<0 ? UV(-f.fixtures.w,.12f) : UV(.12f,f.fixtures.w);
    float2 d=max(abs(fixtureOffset(p.xy+t*ray.xy,f))-extent,0.f);
    float width=.14f+blur*t;
    return exp(-dot(d,d)/(width*width))/(1+width*1.5f);
}
struct Finish { float3 albedo, normal; float rough, metal, occlusion, coat; };
inline float3 illuminate(Finish s,float3 p,float3 v,float visibility,PROBE env,VIEW f) {
    bool hall=f.above.w>0;
    float3 n=s.normal;
    float3 l=hall ? normalize(RGB(-.35f,-.24f,.90f)) : f.lighting.sun.xyz;
    float3 h=normalize(l+v+RGB(.00001f,0,0));
    float nv=max(.001f,saturate(dot(n,v))),nl=saturate(dot(n,l)),nh=saturate(dot(n,h));
    float3 spec0=mix(RGB(.04f,.04f,.04f),s.albedo,s.metal);
    float3 F=spec0+(1-spec0)*fifth(1-saturate(dot(v,h)));
    // GGX distribution and height-correlated Smith visibility. Irradiance
    // below is expressed relative to a unit Lambertian reflector (E / pi).
    float a2=square(square(s.rough));
    float D=a2/square(1+(a2-1)*nh*nh);
    float G=.5f/max(.0001f,nl*sqrt(nv*nv*(1-a2)+a2)+nv*sqrt(nl*nl*(1-a2)+a2));
    float3 diffuse=s.albedo*(1-s.metal);
    float3 direct=((1-F)*diffuse+F*(D*G))*nl;
    float3 r=reflect(-v,n);
    float3 refl=radiance(env,r,s.rough,f,false);
    float3 key,ambient;
    if(hall) {
        float2 dx=fixtureOffset(p.xy,f);
        float height=max(1.8f,f.fixtures.z-p.z);
        // Batten footprint extends along its long axis. Fall off before
        // the next bay and keep the unlit roof out of the downlight cone.
        float2 span=f.fixtures.w<0 ? UV(-f.fixtures.w,0) : UV(0,f.fixtures.w);
        float2 d=max(abs(dx)-span*.73f,0.f);
        float pool=square(height*height/(height*height+5.8f*dot(d,d)));
        pool*=1-smoothstep(f.fixtures.z-.6f,f.fixtures.z+.1f,p.z);
        key=RGB(.72f,.85f,1.f)*(.042f+.84f*pool)*mix(.28f,1.f,visibility);
        ambient=RGB(.052f,.071f,.107f)*(.74f+.26f*n.z);
        if(f.above.w<=4) {
            // Broad neutral downlight and indirect fill between roof bays.
            // Leave the reflected fixture image at its original intensity.
            float soft=square(height*height/(height*height+3.4f*dot(d,d)));
            soft*=1-smoothstep(f.fixtures.z-.6f,f.fixtures.z+.1f,p.z);
            key=RGB(.92f,.965f,1.f)*(.11f+.98f*soft)*mix(.34f,1.f,visibility);
            ambient=RGB(.138f,.155f,.187f)*(.81f+.19f*n.z);
        }
        // Spread the batten image on worn pavement without dulling kart
        // paint or changing the brake echo, diffuse pool or road grip.
        float floorSheen=smoothstep(.72f,.96f,n.z)*smoothstep(.28f,.43f,s.rough);
        float blur=.009f+.088f*square(s.rough)+.033f*floorSheen;
        float stripGain=mix(.35f,1.f,1-smoothstep(.34f,.63f,s.rough))*(1-.71f*floorSheen);
        refl+=stripGain*RGB(3.3f,3.8f,4.5f)*stripLight(p,r,blur,f);
    } else {
        float cover=f.lighting.horizon.w, altitude=l.z;
        float3 warm=mix(RGB(1.35f,.65f,.31f),RGB(1.01f,.96f,.86f),smoothstep(.05f,.59f,altitude));
        key=warm*visibility*f.lighting.sun.w*1.12f;
        float3 sky=mix(RGB(.19f,.27f,.39f),RGB(.46f,.51f,.58f),cover);
        sky*=mix(RGB(.82f,.73f,.71f),RGB(1,1,1),smoothstep(.08f,.48f,altitude));
        ambient=mix(RGB(.145f,.116f,.089f),sky,.5f+.5f*n.z);
    }
    // Approximate the integral of the split-sum environment BRDF.
    float4 ab=(float4){-1,-.0275f,-.572f,.022f}*s.rough+(float4){1,.0425f,1.04f,-.04f};
    float a004=min(ab.x*ab.x,exp2(-9.28f*nv))*ab.x+ab.y;
    float2 scaleBias=UV(-1.04f,1.04f)*a004+ab.zw;
    float3 reflection=refl*max(spec0*scaleBias.x+scaleBias.y,0.f);
    float3 color=key*direct+(ambient*diffuse*(1-spec0)+reflection)*s.occlusion;
    if(s.coat>0) {
        float clear=(.04f+.96f*fifth(1-nv))*s.coat;
        color=mix(color,radiance(env,r,.15f,f,false),clear);
    }
    return color;
}

// Approximate the rear-facing emitters on local pavement. Evaluate a
// virtual image below the surface, broadened along the viewing direction.
// Reject other decks and keep diffuse spill in the rear half-space.
inline float3 brakeEcho(float3 p,float3 v,Finish s,VIEW f) {
    float3 energy=RGB(0,0,0);
    for(int i=0;i<8;i+=2) {
        float4 axis=f.brakes[i+1];
        if(axis.w==0) break;
        float4 lamp=f.brakes[i];
        float2 delta=p.xy-lamp.xy;
        float rear=dot(delta,axis.xy), h=lamp.z-p.z;
        if(rear<0 || rear>3.5f || abs(h-axis.z)>.14f || dot(delta,delta)>14.f) continue;
        float2 side=UV(-axis.y,axis.x);
        float2 q=delta-side*lamp.w*sign(dot(side,delta));
        float r2=dot(q,q);
        float mask=smoothstep(.02f,.24f,rear)*(1-smoothstep(2.f,3.5f,rear));
        float reach=h/max(.055f,v.z);
        float2 err=q-reach*(v.xy+0.48f*s.normal.xy);
        float transverse=dot(err,UV(v.y,-v.x));
        float width=(lamp.w>0 ? .067f : .135f)+s.rough*.10f*reach;
        float spread=.16f+reach*s.rough*.86f;
        float highlight=exp(-square(transverse/width)-dot(err,err)/square(spread));
        float spill=.095f*s.albedo.r/(.14f+r2)/(1+3.f*r2);
        energy+=(axis.w>1 ? RGB(.72f,.86f,1.f) : RGB(1,.022f,.009f))*mask*(spill+highlight*2.05f*square(1-s.rough)/(1+.48f*r2));
    }
    return energy;
}
// Only luminous materials enter the optical filter. Reflection and white
// paint can also exceed display white, so brightness alone is insufficient.
inline bool luminous(float k,float construction,VIEW f) {
    return k==15 || k==22 || k==24 || k==25 || (k>=26 && k<30)
        || (f.above.w>4 && ((k>=32 && k<64) || construction== -6));
}
inline float3 lampEnergy(float3 c,float exposure,bool brake) {
    if(brake) return c*.42f;
    float peak=max(c.r,max(c.g,c.b))*exposure;
    float knee=smoothstep(.72f,1.9f,peak);
    return c*(knee*min(1.f,9.f/max(peak,.01f))*.145f);
}

// Two non-red rail colours keep braking and start lights distinct.
inline float3 railHue(VIEW f,float side) {
    return side<0 ? f.railRight.xyz : f.railLeft.xyz;
}
inline float arrowDrive(float kind,float seconds) {
    float board=fract(kind)*64.f;
    float period=.90f+.12f*fract(board*.371f);
    float beat=fract(seconds/period+board*.618034f)*3.f;
    float start=float(int(kind)%2);
    return smoothstep(start,start+.10f,beat)*(1.f-smoothstep(1.90f,2.f,beat));
}

// Closest point on the emitting strip for irradiance. For the glint use
// the point nearest the reflected view ray, with a roughness-dependent lobe.
inline float3 localLight(float3 p,float3 v,Finish s,VIEW f) {
    float3 sum=RGB(0,0,0);
    float3 ray=reflect(-v,s.normal);
    for(int i=0;i<int(f.bounce.y);i++) {
        float4 source=f.emitters[i*2],axis=f.emitters[i*2+1];
        float3 delta=source.xyz-p;
        bool floorLamp=source.w==25, print=source.w>=32;
        if(abs(delta.z)>1.88f || dot(delta,delta)>square(axis.z+3.f)) continue;
        float3 along=RGB(axis.y,-axis.x,0);
        float across=dot(delta,along);
        float3 q=delta-along*clamp(across,-axis.z,axis.z);
        float r2=dot(q,q);
        if(r2>=9.f) continue;
        float facing=floorLamp ? -delta.z : dot(delta.xy,axis.xy);
        if(facing<-.09f) continue;
        float fade=axis.w*square(1-r2/9.f)*smoothstep(-.09f,.16f,facing);
        float3 energy=RGB(.63f,.84f,1.f);
        if(print) energy=.42f*railHue(f,int(source.w)/4%2==0 ? -1.f : 1.f);
        else if(!floorLamp) {
            float pulse=arrowDrive(source.w,f.lighting.tint.w)+arrowDrive(source.w+1,f.lighting.tint.w);
            float3 arrowTint=f.above.w>4 ? railHue(f,source.w<28 ? -1.f : 1.f) : RGB(.82f,.92f,1.f);
            energy=energy*.27f+arrowTint*(.36f*pulse);
        }
        float diffuse=saturate(dot(q,s.normal)/sqrt(.04f+r2));
        float a=dot(along,ray);
        float u=clamp((across-a*dot(delta,ray))/max(.01f,1-a*a),-axis.z,axis.z);
        float3 toLamp=delta-along*u;
        float t=max(0.f,dot(toLamp,ray));
        float3 miss=toLamp-ray*t;
        float width=(print ? .52f : .17f)+t*s.rough*.42f;
        float glint=square(saturate(1-dot(miss,miss)/square(width)))*square(1-s.rough);
        sum+=energy*fade*(f.optics.w*(.035f+s.albedo)*(.12f+diffuse)*.39f/(.28f+r2)
            +f.bounce.x*glint*.62f/(1+.55f*r2));
    }
    return sum*s.occlusion*f.optics.y;
}

inline float railLamp(float h,float aa) {
    float band=abs(h-.76f);
    return (1-smoothstep(.068f,.098f+aa,band))*.16f/(.16f+aa)+.36f*exp(-square(band/.21f));
}

// Inset strips on the front faces of the portal steel. The wall behind
// the fixtures receives a softer lobe, with no light painted over signage.
inline float3 bayLighting(float4 attr,float z,float kind,float footprint,VIEW f) {
    int code=int(attr.z+.5f), pattern=code/4, bay=code%4;
    bool column=kind==18 && attr.y<.2f;
    float x=abs(attr.x), edge=column ? x : attr.y-x;
    float rise=pattern==1 ? 2.4f : 1.45f;
    float upright=abs(z-3.24f)-rise;
    if(pattern==1) upright=max(upright,.14f-abs(z-3.24f));
    float run=edge-.24f;
    if(pattern==1) run=min(run,1.42f-edge);
    if(pattern==2) run=min(run,x-.44f);
    float sweep=(bay%2==0 ? f.railLeft.w : f.railRight.w)*(bay<2 ? 1.f : -1.f);
    float blend=.15f+.13f*sweep;
    float3 a=mix(f.railLeft.xyz,f.railRight.xyz,blend);
    float3 b=mix(f.railRight.xyz,f.railLeft.xyz,blend);
    if(pattern==2 && bay%2==1) { float3 tmp=a; a=b; b=tmp; }
    float dz=abs(z-3.24f);
    if(kind!=18) {
        float wash=exp(-4.f*(edge+max(0.f,upright)));
        float band=exp(-5.f*(dz+max(0.f,-run)));
        return .22f*(a*wash+b*band);
    }
    float aa=clamp(footprint*.52f,.004f,.16f);
    float distance=column ? (pattern==1 ? abs(x-.064f) : x) : dz;
    float radius=column && pattern==1 ? .024f : .041f;
    float mask=1.f-smoothstep(-aa,aa,column ? upright : -run);
    float tube=(1.f-smoothstep(radius-aa,radius+aa,distance))*min(1.f,2.f*radius/aa);
    return (column ? a : b)*mask*(.14f+1.55f*tube)*(.90f+.10f*sweep);
}

inline float3 surfaceLight(float4 paint,float4 attr,float2 uv,float3 face,float3 p,
                           float footprint,float visibility,ATLAS atlas,PROBE env,VIEW f,bool kart) {
    float kind=paint.w;
    float3 v=normalize(f.eye.xyz-p);
    bool hall=f.above.w>0,road=attr.w== -1;
    if(kind==24 && hall && f.ahead.w==0) return paint.b>.8f ? RGB(5.6f,6.8f,8.f) : RGB(13.f,.165f,.038f);
    if(attr.w== -2 || f.ahead.w==1 || kind<0) return linearRGB(paint.rgb)*.83f;
    float3 n=attr.w>0 && dot(attr.xyz,attr.xyz)>.00001f ? normalize(attr.xyz) : face;
    if(dot(n,v)<0) n=-n;
    float3 base=paint.xyz;
    float2 xy=p.xy;
    float d=length(f.eye.xyz-p);
    float rough=clamp(.69f-.55f*max(0.f,attr.w),.18f,.78f),metal=0,ao=1,coat=0;
    float wet=f.surface.w;
    if(kind==1 || kind==4 || kind==16 || kind==2) {
        bool soil=kind==2,painted=kind==16,concrete=f.above.w==2 || f.above.w==6;
        int layer=soil ? (base.r>base.g*1.045f ? 5:4) : hall ? 0:1;
        float2 rotated=UV(.8f*xy.x+.6f*xy.y,.8f*xy.y-.6f*xy.x);
        float4 grain=readAtlas(atlas,xy,1.13f,layer,footprint);
        float4 chips=readAtlas(atlas,rotated,.313f,layer,footprint);
        float broad=field(rotated*.142f);
        float fine=grain.r-.5f,mid=chips.r-.5f;
        base*=1+fine*.48f+mid*.31f+(broad-.5f)*.16f;
        float2 bump=grain.gb-.5f+.44f*(chips.gb-.5f);
        rough=.76f+(grain.a-.5f)*.22f+mid*.18f;
        if(hall && !painted && !soil && abs(n.z)>.65f) {
            // Saw cuts continue across lane, margins and pit slabs. Limit
            // subpixel cracks by their coverage, not a hard distance switch.
            float aa=max(.002f,footprint);
            float2 span=UV(5.4f,4.8f);
            float2 tile=(xy+UV(1.2f,2.4f))/span;
            float2 delta=(fract(tile)-.5f)*span;
            float2 edge=span*.5f-abs(delta);
            float id=hash21(floor(tile));
            float seam=1-smoothstep(.004f,.009f+aa,min(edge.x,edge.y));
            float trackSeal=concrete ? .48f:.34f;
            base*=.975f+id*.058f-trackSeal*seam*min(1.f,.022f/aa);
            float fissure=abs(delta.y+delta.x*(id-.5f)+.36f*mid+.04f*fine+.22f*sin(delta.x*3.f));
            float fracture=(1-smoothstep(.002f,.005f+aa,fissure))*smoothstep(.78f,.91f,id);
            base*=1-.39f*fracture*min(1.f,.012f/aa)*(1-smoothstep(1.47f,2.19f,abs(delta.x)));
            float2 offset=abs(delta-UV(.72f,-.54f));
            float repair=max(offset.x-1.05f,offset.y-.49f)+mid*.067f;
            float patch=smoothstep(.66f,.735f,id)*(1-smoothstep(.79f,.84f,id));
            float fill=patch*(1-smoothstep(-aa,aa,repair));
            base*=1-.13f*fill-.29f*patch*(1-smoothstep(.006f,.012f+aa,abs(repair)))*min(1.f,.026f/aa);
            rough=.52f+.12f*fill+.13f*mid+.067f*fine+.14f*(broad-.5f);
            bump*=.47f;
        }
        if(soil){
            float patch=field(xy*.47f)*.55f+.45f*broad;
            float3 tint=layer==5 ? RGB(.50f,.36f,.23f) : RGB(.45f,.43f,.24f);
            base=mix(base,tint,.12f+.42f*smoothstep(.32f,.81f,patch));
            base*=.92f+.20f*field(rotated*2.8f)+mid*.54f;
            rough=.91f;
        } else if(painted){
            float damage=smoothstep(.54f,.68f,grain.r*.65f+chips.r*.35f+.055f*(1-n.z));
            base=mix(base,RGB(.39f,.38f,.35f),damage*.9f);
            float stain=field(xy*1.8f)*.15f+smoothstep(.4f,.8f,broad)*.27f;
            base*=1-stain;
            rough=.48f+.36f*damage;
            ao=.79f+.21f*saturate(n.z);
        } else if(road){
            float lane=attr.x, bend=hall ? 0 : smoothstep(.008f,.055f,abs(attr.z));
            float track=f.wheels.x;
            float band=1-smoothstep(track*.82f,track+1.16f,abs(lane)+.27f*mid);
            float wheel=abs(abs(lane)-track);
            float streak=field(UV(lane*43.f,dot(xy,UV(.21f,.13f))));
            float stripe=1-smoothstep(.014f,.39f,wheel+.03f*mid);
            float deposit=band*(.21f+.17f*bend)+stripe*(.15f+.37f*streak);
            if(!hall){
                // UV carries continuous station and half-width, leaving dry
                // groove, signed distance and local curvature in attr.xyz.
                float edge=1-smoothstep(.06f,.72f,uv.y-abs(attr.y)+.24f*mid+.14f*(broad-.5f));
                float outside=saturate(-sign(attr.z)*lane*.48f-.48f);
                float2 cell=xy*42.f;
                float speck=smoothstep(.79f,.96f,hash21(floor(cell)))*
                    (1-smoothstep(.12f,.48f,length(fract(cell)-.5f)))*(1-smoothstep(.008f,.04f,footprint));
                base=mix(base,RGB(.57f,.47f,.36f),edge*(.18f+.29f*chips.r));
                base*=1-.49f*speck*max(edge,bend*outside);
                // Staggered resurfacing rectangles and tar seams. Break up
                // edges with world-space gravel, antialias in metres.
                float2 tile=rotated*UV(.102f,.237f);
                tile.x+=floor(tile.y)*.41f;
                float id=hash21(floor(tile));
                float2 boundary=abs(fract(tile)-.5f)*UV(9.8f,4.22f);
                float delta=max(boundary.x-3.56f,boundary.y-1.25f)+.08f*mid;
                float repair=smoothstep(.76f,.91f,id);
                float aa=max(.004f,footprint);
                float seam=(1-smoothstep(.01f,.013f+aa,abs(delta)))*min(1.f,.034f/aa);
                base*=1-repair*(.12f*(1-smoothstep(-aa,aa,delta))+.38f*seam);
                float join=abs(attr.y-.37f+.026f*mid+.07f*(broad-.5f));
                base*=1-.22f*(1-smoothstep(.004f,.012f+aa,join))*min(1.f,.02f/aa)*smoothstep(.18f,.75f,broad);
                float skid=abs(abs(lane+.23f*sin(uv.x*.45f))-.56f);
                deposit+=(1-smoothstep(.043f,.092f+aa,skid))*smoothstep(.52f,.78f,field(UV(uv.x*.11f,13)))*(.32f+.5f*bend);
            } else {
                float aa=max(.002f,footprint);
                float edge=uv.y-abs(attr.y);
                float dust=(1-smoothstep(.02f,.59f,edge+.24f*mid))*(.42f+.58f*broad);
                float grime=1-smoothstep(.04f,.32f,edge);
                base=mix(base,RGB(.58f,.535f,.45f),dust*.26f);
                ao*=1-.34f*grime;
                float lockup=smoothstep(.05f,.74f,attr.z);
                float wander=.13f*sin(uv.x*.42f)+.06f*sin(uv.x*1.03f);
                float skid=abs(abs(lane+wander+.09f)-.56f);
                float tread=(1-smoothstep(.038f,.089f+aa,skid))*(.56f+.44f*streak);
                float scrub=abs(edge-.136f-.087f*sin(uv.x*1.44f)+.048f*mid);
                float impact=(1-smoothstep(.01f,.055f+aa,scrub))*smoothstep(.44f,.79f,broad);
                deposit+=.17f*band+.32f*stripe*streak+.86f*lockup*tread+.65f*impact;
                rough+=dust*.15f+.036f*streak;
            }
            float water=saturate(wet*(1.05f+.9f*(broad-.5f))-.12f*band*wet);
            base*=1-.34f*saturate(deposit)-.29f*water;
            rough=mix(rough-.19f*saturate(deposit),.19f,water);
            if(hall) rough=clamp(rough*(concrete ? .63f : .79f),.32f,.78f);
            bump*=1-.76f*water;
        }
        if(!soil) rough-=.18f*wet;
        if(abs(n.z)>.48f) n=normalize(n+RGB(bump.x,bump.y,0)*(.22f+.17f*grain.a));
    } else if(kind==21) {
        // Integrate a six-spoke pattern over the angular distance swept
        // during a 1/120 s exposure. Local coordinates rotate with the hub.
        float angle=atan2(uv.y,uv.x);
        float rho=length(uv);
        float rim=smoothstep(.15f,.23f,rho)*(1-smoothstep(.41f,.48f,rho));
        float smear=0;
        for(int j=-3;j<=3;j++){
            float phi=angle+float(j)*attr.x*.05556f;
            smear+=1-smoothstep(.035f,.11f,abs(sin(phi*3))*rho);
        }
        base=mix(base,RGB(.51f,.54f,.56f),smear*rim*attr.x*.108f);
        rough=.48f;
        metal=.44f;
    } else if(kind==30) {
        // Wrapped grip. Millimetre-scale grain and a bonded seam follow the
        // rotating rim. Filter the grain away before it starts to shimmer.
        float close=1-smoothstep(.00065f,.0028f,footprint);
        float grain=field(uv*460)-.5f;
        float join=abs(uv.y-.080f);
        float bead=1-smoothstep(.0005f,.0019f+footprint,join);
        float rub=smoothstep(.58f,.96f,abs(cos(uv.x*6.545f)));
        base*=1+.23f*grain*close-.34f*bead;
        rough=.69f-.14f*rub+.11f*grain*close;
        coat=.06f+.08f*rub;
    } else if(kind==20) {
        coat=.90f;
        rough=.16f;
        metal=.35f;
    } else if(kind==5 || kind==6) {
        // UVs are arc lengths in metres. Keep seams attached to fabric when
        // the arms bend, and integrate out the yarn before it can alias.
        float weave=1-smoothstep(.00042f,.0013f,footprint);
        float close=1-smoothstep(.0015f,.0055f,footprint);
        float yarn=sin(uv.x*2970.f)*sin(uv.y*3720.f);
        float nap=field(uv*217)-.5f;
        float fold=field(uv*UV(39,64))-.5f;
        base*=1+.094f*yarn*weave+.17f*nap*close+.095f*fold;
        if(kind==5) {
            float2 bias=UV(uv.y+.44f*uv.x,uv.y-.44f*uv.x);
            float2 seam=abs(fract(bias/.052f+.5f)-.5f)*.052f;
            float join=min(seam.x,seam.y);
            float aa=.45f*footprint;
            float welt=1-smoothstep(.0008f,.0036f+aa,join);
            float hem=1-smoothstep(0.f,.0009f+aa,join);
            float stitch=smoothstep(.12f,.45f,fract(uv.x*235.f));
            base*=1+close*(.07f*welt+(.09f*stitch-.31f)*hem);
            ao*=1-.12f*hem*close;
        } else {
            // Punched leather on the coloured gauntlet panels.
            float2 punch=uv*145;
            punch.x+=.5f*floor(punch.y);
            float hole=1-smoothstep(.065f,.175f+.4f*footprint*145,length(fract(punch)-.5f));
            base*=1-.55f*hole*close;
        }
        rough=kind==5 ? .89f : .59f;
        rough+=.07f*nap*close+.06f*fold;
        base+=RGB(.067f,.081f,.10f)*fifth(1-saturate(dot(n,v)));
    } else if(kind==11 || kind==14 || kind==7 || kind==23) {
        float2 samplePoint=(kind==7 || kind==23) ? UV(p.x+p.y,p.z) : uv*UV(4,2);
        float4 pat=readAtlas(atlas,samplePoint,1.9f,2,footprint);
        base*=.90f+.2f*pat.r;
        if(hall && kind==23) {
            // Impact whitening and dark transfer streaks across the polymer
            // at rub-rail height. Keep seats, tyres and the kart untouched.
            float run=abs(n.x)>abs(n.y) ? p.y : p.x;
            float2 mark=UV(run*.48f,p.z*32.f+.6f*sin(run*1.8f));
            float drag=smoothstep(.57f,.86f,field(mark))*(1-abs(n.z));
            drag*=smoothstep(.39f,.73f,field(xy*.59f))*(1-smoothstep(.02f,.08f,footprint));
            base=mix(base,RGB(.48f,.455f,.425f),drag*.65f);
        }
        if(kind==14){
            float phase=uv.x*49+abs(uv.y-.31f)*11;
            float groove=1-smoothstep(.035f,.22f,abs(fract(phase)-.5f));
            float tread=smoothstep(.07f,.18f,uv.y)*(1-smoothstep(.43f,.57f,uv.y));
            base*=1-.35f*groove*tread*(1-smoothstep(.006f,.033f,footprint));
        }
        if(kind==11) base*=1+.065f*cos(uv.y*2701.f)*(1-smoothstep(.001f,.004f,footprint));
        rough=.73f+.19f*(pat.a-.5f)-wet*.22f;
    } else if(kind==10) {
        float t=field(xy*1.6f+p.z);
        base*=.76f+.39f*t+.24f*(hash21(floor((xy+p.z)*14))-.5f);
        float2 sway=attr.w == -3 ? attr.xy : n.xy;
        n=normalize(RGB(sway.x*.72f,sway.y*.58f,.72f));
        base*=.78f+.37f*t;
        rough=.93f;
    } else if(kind==12 || kind==13 || kind==17 || kind==18) {
        bool bare=kind==12 || kind==17;
        float2 coord=kind==12 ? uv : UV(p.x+p.y,p.z);
        float4 scuff=readAtlas(atlas,coord,3.f,bare ? 6:7,footprint);
        if(kind==13){
            float oxide=smoothstep(.59f,.71f,scuff.r+.08f*exp(-max(0.f,p.z)));
            base=mix(base,RGB(.41f,.20f,.095f),oxide);
        }
        base*=.94f+scuff.r*.12f;
        rough=(bare ? .32f:.41f)+.22f*(scuff.a-.5f);
        metal=bare ? .91f:.08f;
        coat=bare ? 0:.38f;
    } else if(kind>=32 && kind<96) {
        // The software sampler needs the print's texel density explicitly.
        // Metal obtains its gradients directly from the interpolated UV.
        base=readAtlas(atlas,uv,1.f,8+int(kind)%32,footprint*(kind>=64 ? 10.f : .68f)).rgb;
        rough=.72f;
    } else if(kind==8 || kind==9) {
        float2 wall=abs(n.z)>.6f ? xy:UV(abs(n.x)>abs(n.y) ? p.y:p.x,p.z);
        float4 grit=readAtlas(atlas,wall,.68f,3,footprint);
        base*=.92f+.17f*grit.r-.17f*exp(-max(p.z,0.f)*2);
        if(kind==8) base*=1+.08f*cos(wall.x*37)*(1-smoothstep(.025f,.13f,footprint));
        rough=kind==9 ? .87f:.54f;
    } else if(attr.w>0) {
        coat=saturate(attr.w-.13f);
    }
    float2 delta=xy-f.contact.xy;
    float height=p.z-f.surface.z-dot(delta,f.surface.xy);
    if(height<=.045f){
        float2 local=abs(UV(dot(delta,UV(f.contact.w,-f.contact.z)),dot(delta,f.contact.zw)));
        float2 body=local/f.wheels.zw;
        ao*=1-.81f*(1-smoothstep(.54f,1.22f,length(body*body)));
        ao*=1-.86f*(1-smoothstep(.21f,1.f,length((local-f.wheels.xy)/UV(.225f,.27f))));
    }
    Finish s={linearRGB(saturate(base)),n,clamp(rough,.16f,.97f),metal,ao,coat};
    float3 result=kind==19 ? s.albedo*.76f : illuminate(s,p,v,kind==10 ? mix(.55f,1.f,visibility) : visibility,env,f);
    // A reflective substrate remains visible with power removed. The lens
    // and the LED die use different colours and angular falloff.
    if(kind==15 || kind==22 || (kind>=26 && kind<30)) {
        bool arrow=kind>=26;
        float3 hue=arrow && f.above.w>4 ? railHue(f,kind<28 ? -1.f : 1.f) : linearRGB(saturate(paint.rgb));
        float drive=arrow ? arrowDrive(kind,f.lighting.tint.w) : 1.f;
        float gain=arrow ? 3.45f : kind==15 ? 3.9f : 2.65f;
        float diffuser=mix(arrow ? .63f : .76f,1.f,saturate(dot(n,v)));
        if(kart && kind==22) gain=1.65f;
        result=result*(arrow ? .065f : .23f)+hue*(f.optics.y*drive*gain*diffuser);
        return result;
    }
    if(f.above.w>4 && f.ahead.w==0) {
        result*=kind>=32 ? .87f : kind==19 ? .35f : kart ? .81f : .54f;
        // Only the wall prints use material IDs 32–63. Keep the small stickers
        // on the kart reflective and the dark ink on the sign dark.
        if(kind>=32 && kind<64 && !kart) {
            int strip=int(kind)-32;
            float3 ink=s.albedo;
            float peak=max(ink.r,max(ink.g,ink.b));
            float chroma=peak-min(ink.r,min(ink.g,ink.b));
            float3 hue=mix(railHue(f,-1.f),railHue(f,1.f),float(strip/4%2));
            float3 paper=mix(RGB(1.f,1.f,1.f),hue,.65f);
            result+=f.optics.y*ink*smoothstep(.015f,.12f,peak)*mix(paper*1.24f,RGB(1.65f,1.65f,1.65f),smoothstep(.08f,.48f,chroma));
            // Resolve one continuous light tube around the entire print.
            // The four UV tiles each have a 16-texel gutter on both sides.
            float2 tile=(uv-.0625f)/.875f;
            float x=float(strip%4)+tile.x;
            float border=min(min(x,4.f-x),min(tile.y,1.f-tile.y));
            float aa=clamp(footprint*.34f,.0015f,.08f);
            float tube=1.f-smoothstep(.004f,.008f+aa,abs(border-.014f));
            result+=f.optics.y*hue*(.49f*exp(-border*36.f)+tube*2.1f*.012f/(.012f+aa));
        }
        if(kart && kind!=24) {
            // Broad overhead fill and coloured edge light on the fleet only.
            float edge=square(square(1.f-abs(dot(n,v))));
            result+=s.albedo*(.082f+.123f*saturate(n.z))*ao+
                mix(railHue(f,-1.f),railHue(f,1.f),.5f+.5f*dot(n,f.right.xyz))*(.002f+.115f*edge);
        }
        if(attr.w== -6) {
            result+=f.optics.y*bayLighting(attr,p.z,kind,footprint,f);
        } else if(attr.w== -5) {
            // Keep the paint hue independent of the animated rails. Soften the
            // centre into the full stripe as it approaches subpixel widths.
            float blur=saturate(footprint/attr.y);
            float core=mix(exp(-4.f*square(attr.x)),.44f,blur);
            float3 dye=linearRGB(paint.rgb);
            result+=(dye*(.32f+1.42f*core)+.08f*core*core)*ao;
        } else if(attr.w== -4) {
            float aa=min(.35f,footprint*2.3f);
            float lamp=railLamp(attr.y,aa);
            result+=railHue(f,attr.x)*(.039f+1.85f*lamp)+RGB(.22f,.22f,.22f)*square(lamp);
        } else if(road && n.z>.7f) {
            // Integrate both spill lobes across narrow lanes. Worn concrete
            // breaks up the reflection while the light sources stay fixed.
            float left=max(0.f,uv.y+attr.y), right=max(0.f,uv.y-attr.y);
            float3 bounce=railHue(f,-1.f)*exp(-left*1.75f)+railHue(f,1.f)*exp(-right*1.75f);
            float texture=.58f+.42f*field(xy*UV(4.f,7.f));
            float grazing=1-saturate(dot(n,v));
            result+=bounce*texture*ao*(.28f+.29f*grazing);
        } else if(!kart && kind!=19 && kind!=24 && kind<32) {
            // Low, two-sided bounce on vertical scenery.
            float rim=square(1-abs(dot(n,v)));
            float3 fill=mix(railHue(f,-1.f),railHue(f,1.f),.5f+.5f*n.x);
            result+=fill*(.014f+.085f*rim)*saturate(1-n.z)*ao;
        }
    }
    // Translucent white timing tiles. Keep tyre and chassis occlusion
    // and leave the dark squares unlit for a readable chequer pattern.
    if(kind==25 && hall && n.z>.7f) result+=RGB(1.48f,1.89f,2.3f)*ao*f.optics.y;
    if(hall && d<21.f && f.bounce.y>0 && kind!=25)
        result+=localLight(p,v,s,f)*(1-smoothstep(16.f,21.f,d));
    if(hall && road && n.z>.7f && f.brakes[1].w>0) result+=brakeEcho(p,v,s,f);
    if(!hall) {
        // Optical depth in metres. Dry air keeps about 36% contrast
        // at 3.4 km. Return to the existing humid coefficient at the
        // damp preset, preserving the wet weather and rain response.
        float cloud=f.lighting.horizon.w;
        float air=mix(.00030f,.00116f,smoothstep(0.f,.62f,cloud));
        float fog=(air+.005f*f.lighting.zenith.w+.0011f*cloud)*max(0.f,d-11.f);
        result=mix(result,linearRGB(f.lighting.horizon.xyz)*.91f,1-exp(-fog));
    }
    // The fitted lamps work under normal indoor lighting as well as night rails.
    if(f.above.w>0 && f.ahead.w==0 && road && n.z>.7f) {
        float texture=.58f+.42f*field(xy*UV(4.f,7.f));
        // A recessed strip along the impact belt. Bound the work to nearby
        // floor fragments and reject the other floor of a stacked track.
        for(int i=0;i<8;i+=2) {
            float4 body=f.glow[i], lamp=f.glow[i+1];
            if(dot(lamp.yzw,lamp.yzw)==0.f) break;
            float2 d=p.xy-body.xy;
            if(dot(d,d)>2.25f || abs(p.z-lamp.x)>.33f) continue;
            float alongBody=dot(d,body.zw);
            float2 local=abs(UV(alongBody,dot(d,UV(-body.w,body.z))));
            // Nearest point on either recessed side rail, with wheel and skirt occlusion.
            float lateral=local.y-.63f;
            float beyond=max(local.x-.41f,0.f);
            float pool=square(.0361f/(.0361f+lateral*lateral+beyond*beyond));
            float skirt=1.f-smoothstep(.71f,.99f,local.y);
            float wheel=1.f-.80f*smoothstep(.34f,.56f,local.x);
            // Continue beneath the rear bumper so the strip reads from chase.
            float tail=square(.043f/(.043f+square(alongBody+.99f)+square(max(local.y-.43f,0.f))));
            float spill=max(pool*skirt*wheel,tail*.62f)*(1-smoothstep(1.14f,1.35f,length(d)));
            result+=lamp.yzw*((f.above.w>4 ? .92f : .61f)*spill*(.70f+.30f*texture)*ao);
        }
    }
    return result;
}

// The same branch mask is evaluated from the sun, mirror and eye. Coordinates
// are local to a spray so holes stay anchored when the camera moves.
inline bool leafCoverage(float3 q) {
    float2 xy=q.xy;
    float2 seed=UV(q.z*.47f,q.z);
    float envelope=1-dot(xy,xy);
    float cluster=field(xy*5+seed);
    float spray=field(xy*13+seed);
    float leaf=field(xy*UV(39,26)+seed);
    return envelope*.54f+cluster*.66f+spray*.55f+leaf*.61f>1.15f;
}

// Normalised nine-tap dual-width lens scatter at quarter resolution.
inline float glareWeight(int i) {
    float x=float(i);
    return .55f*exp(-.5f*x*x)+.45f*exp(-.075f*x*x);
}
#endif // EMU_LAYOUT_ONLY
