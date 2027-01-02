"""Translate the shared Metal/CPU lighting functions to GLSL at asset build time."""
import re, subprocess, sys
from pathlib import Path
out = Path(sys.argv[1])
# ES does not promote integer literals to floating point in mixed expressions.
def numbers(line):
    if 'layer==' in line or 'strip%' in line or 'strip/' in line or 'struct ' in line or 'int ' in line or 'for(' in line or 'int(' in line or 'bay%' in line or 'pattern==' in line or 'bay<' in line or 'f.glow[' in line or 'f.brakes[' in line or 'f.emitters[' in line or 'readAtlas' in line:
        return line.replace('kind>=64 ', 'kind>=64.0 ').replace('brakes[1].w>0)', 'brakes[1].w>0.0)')
    return re.sub(r'(?<![\w.])([0-9]+)(?![\w.])',r'\1.0',line)

def lighting(*defines):
    # Let the shared header select the layout or full shading path. Function
    # names and declaration order must never delimit a shader stage.
    src = subprocess.check_output([
        'clang', '-E', '-P', '-x', 'c', '-DEMU_GLSL', *defines,
        '-include', 'Sources/Apex/Shaders/Lighting.h', '/dev/null'
    ], text=True)
    src = src.replace('inline ','').replace('atan2','atan').replace('patch','repairPatch')
    src = re.sub(r'\(float4\)\{(.*?)\}',r'vec4(\1)',src)
    src = re.sub(r'Finish s=\{(.*?)\};',r'Finish s=Finish(\1);',src)
    src = re.sub(r'float([234])',r'vec\1',src)
    src = re.sub(r'(?<=[0-9.])f\b','',src)
    return '\n'.join(map(numbers, src.splitlines()))

src = lighting()
common = """
#define RGB vec3
#define UV vec2
#define VIEW ViewState
#define ATLAS sampler2DArray
#define PROBE sampler2D
#define saturate(a) clamp(a,0.0,1.0)
vec4 readAtlas(ATLAS a,vec2 uv,float freq,int layer,float footprint){
    return textureLod(a,vec3(uv*freq,float(layer)),log2(max(1.0,footprint*freq*210.0)));
}
vec4 readSky(PROBE a,vec2 uv,float rough){return textureLod(a,uv,rough*7.0);}
"""
block = 'layout(std140) uniform SceneData { ViewState scene; };\n'
vert = lighting('-DEMU_LAYOUT_ONLY') + '\n' + block + """
layout(location=0) in vec4 pointA;
layout(location=1) in vec4 tint;
layout(location=2) in vec4 normalA;
layout(location=3) in vec4 pointB;
layout(location=4) in vec4 normalB;
layout(location=5) in vec2 packedUV;
uniform vec2 poseMix;
uniform vec4 rivalPose;
uniform vec4 neckPivot;
uniform vec4 helmetAxes[3];
uniform vec4 roadPlane;
uniform vec2 instruments;
out vec3 world;
out vec4 paint;
out vec4 attr;
out vec2 uv;
flat out int vehicle;
void main(){
    vec3 p=pointA.xyz;
    attr=normalA;
    vehicle=int(poseMix.x);
    if(vehicle!=0){
        if(attr.w<=-200.0){
            int code=int(-attr.w)-200;
            int number=int(roadPlane.w);
            int slot=code/10;
            int digit=number<10 ? (slot==2 ? number : -1)
                                : (slot==0 ? number/10 : slot==1 ? number%10 : -1);
            if(code%10!=digit){gl_Position=vec4(2,2,2,1);return;}
            attr.w=0.0;
        }else if(attr.w<=-100.0){
            int code=int(-attr.w)-100;
            int slot=code/10;
            int speed=int(instruments.x), tick=int(instruments.y);
            int digit[7]=int[7](speed<10 ? -1 : speed/10,speed%10,tick/6000%10,
                tick/1000%6,tick/100%10,tick/10%10,tick%10);
            if(digit[slot]!=code%10){gl_Position=vec4(2,2,2,1);return;}
            if(slot==1 && speed<10)p.x-=0.01457143;
            attr.w=0.0;
        }
        vec4 transform=vehicle==2 ? rivalPose : scene.contact;
        vec2 f=transform.zw;
        mat2 basis=mat2(f.y,-f.x,f.x,f.y);
        p=mix(p,pointB.xyz,poseMix.y);
        if(attr.w>0.0) attr.xyz=mix(attr.xyz,normalB.xyz,poseMix.y);
        if(vehicle==2 && float(gl_VertexID)>=neckPivot.w){
            mat3 head=mat3(helmetAxes[0].xyz,helmetAxes[1].xyz,helmetAxes[2].xyz);
            p=neckPivot.xyz+head*(p-neckPivot.xyz);
            if(attr.w>0.0) attr.xyz=head*attr.xyz;
        }
        p.z+=roadPlane.x+dot(roadPlane.yz,basis*p.xy);
        p.xy=basis*p.xy+transform.xy;
        if(attr.w>0.0) attr.xy=basis*attr.xy;
    }
    world=p;
    paint=tint;
    uv=packedUV;
    vec3 d=p-scene.eye.xyz;
    float z=dot(d,scene.ahead.xyz);
    vec2 xy=vec2(dot(d,scene.right.xyz)/scene.right.w,dot(d,scene.above.xyz));
    gl_Position=vec4(xy*scene.eye.w,z*1.00035-0.070012,z);
}
"""
frag=common+src+'\n'+block+"""
uniform ATLAS surfaces;
uniform PROBE sky;
uniform sampler2D occluders;
uniform vec4 lightAxes[3];
float visibilityAt(vec3 position){
    vec4 p=vec4(position,1.0);
    vec2 at=vec2(dot(p,lightAxes[0]),dot(p,lightAxes[1]))*1024.0+1023.5;
    ivec2 a=ivec2(floor(at));
    if(any(lessThan(a,ivec2(0)))||any(greaterThan(a,ivec2(2046))))return 1.0;
    vec2 t=fract(at);
    float depth=dot(p,lightAxes[2])-0.00021;
    vec4 d=vec4(texelFetch(occluders,a,0).r,texelFetch(occluders,a+ivec2(1,0),0).r,
                texelFetch(occluders,a+ivec2(0,1),0).r,texelFetch(occluders,a+ivec2(1),0).r);
    vec4 v=step(vec4(depth),d);
    return mix(mix(v.x,v.y,t.x),mix(v.z,v.w,t.x),t.y);
}
in vec3 world;
in vec4 paint;
in vec4 attr;
in vec2 uv;
flat in int vehicle;
layout(location=0) out vec4 pixel;
layout(location=1) out vec4 glow;
void main(){
    vec3 face=normalize(cross(dFdx(world),dFdy(world)));
    float stepSize=length(world-scene.eye.xyz)/(360.0*scene.eye.w);
    vec3 c=surfaceLight(paint,attr,uv,face,world,stepSize,visibilityAt(world),surfaces,sky,scene,vehicle!=0);
    c=max(c,vec3(0.0));
    pixel=vec4(c,1.0);
    glow=vec4(luminous(paint.w,attr.w,scene) ? lampEnergy(c,scene.optics.x*1.03,paint.w==24.0) : vec3(0.0),1.0);
}
"""
# Use the same display transform and lamp extraction as the Mac renderer.
screen = """
out vec2 coord;
void main(){
    coord=vec2((gl_VertexID<<1)&2,gl_VertexID&2);
    gl_Position=vec4(coord*2.0-1.0,0.0,1.0);
}
"""
resolve = common+src+'\n'+block+"""
in vec2 coord;
uniform sampler2D hdr;
uniform sampler2D lamps;
uniform sampler2D overlay;
out vec4 result;
void main(){
    vec3 c=texture(hdr,coord).rgb;
    vec3 glow=textureLod(lamps,coord,2.0).rgb*0.18
             +textureLod(lamps,coord,3.0).rgb*0.38
             +textureLod(lamps,coord,4.0).rgb*0.44;
    c=displayRGB((c+glow*scene.optics.z)*scene.optics.x*1.03);
    float a=scene.right.w*9.0/16.0;
    vec2 st=(coord-0.5)*max(vec2(a,1.0/a),vec2(1.0))+0.5;
    if(all(greaterThanEqual(st,vec2(0.0)))&&all(lessThanEqual(st,vec2(1.0)))){
        vec4 hud=texture(overlay,vec2(st.x,1.0-st.y));
        c=hud.rgb+c*(1.0-hud.a);
    }
    result=vec4(c,1.0);
}
"""
def passes(first,second):
    return '#ifdef RESOLVE\n'+second+'\n#else\n'+first+'\n#endif\n'
vert,frag=passes(vert,screen),passes(frag,resolve)
for name,code in [('track.vert',vert),('track.frag',frag)]:
    (out/name).write_text(code)
