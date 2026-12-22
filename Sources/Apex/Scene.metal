#include <metal_stdlib>
using namespace metal;

struct Vertex { float4 position, color, normal; };
struct OutdoorLighting { float4 sun, horizon, zenith, tint; };
struct Frame { float4 eye, right, above, ahead, contact, wheels, surface, grid, fixtures; OutdoorLighting lighting; };
struct Out {
    float4 clip [[position]];
    float3 world;
    float4 color, normal;
    float2 garmentUV;
};

vertex Out project(uint id [[vertex_id]], device const Vertex *points [[buffer(0)]],
                   constant Frame &f [[buffer(1)]], constant uint *pedals [[buffer(2)]]) {
    Vertex v = points[id];
    if (v.normal.w == -2 && pedals[0] > 0) {
        uint offset = (uint(v.normal.x) + pedals[0] - pedals[1]) % pedals[0];
        uint at = (offset + uint(v.normal.y)) % pedals[0];
        uint c = at < pedals[2] ? pedals[3 + at] : 0x9da8ad;
        v.color.rgb = float3((c >> 16) & 255u, (c >> 8) & 255u, c & 255u) / 255.0;
    }
    float3 p = v.position.xyz - f.eye.xyz;
    float z = dot(p, f.ahead.xyz);
    float2 xy = float2(dot(p,f.right.xyz) / f.right.w, dot(p,f.above.xyz));
    return { float4(xy * f.eye.w, (z - 0.035f)*1.000006f, z), v.position.xyz, v.color, v.normal, float2(as_type<half2>(v.position.w)) };
}

struct RoadReflection { float4 plane, finish; };
struct MirrorOut { float4 clip [[position]]; float height; float4 tint; };
vertex MirrorOut reflectScene(uint id [[vertex_id]],device const Vertex *points [[buffer(0)]],
                              constant Frame &f [[buffer(1)]],constant RoadReflection &road [[buffer(2)]]) {
    Vertex v = points[id];
    float h = dot(float4(v.position.xyz,1),road.plane);
    float3 ray = v.position.xyz - 2*h*road.plane.xyz - f.eye.xyz;
    float z = dot(ray,f.ahead.xyz);
    float2 xy = float2(dot(ray,f.right.xyz)/f.right.w,dot(ray,f.above.xyz));
    float4 tint = v.color;
    if (tint.w == 3 || tint.w < 0 || v.normal.w < -0.5f) tint.w = -1;
    float light = f.above.w > 0 ? 0.92f : 1.0f;
    tint.rgb *= light*(f.above.w > 0 ? float3(1) : f.lighting.tint.xyz);
    return {float4(xy*f.eye.w,(z-0.035f)*1.000006f,z),h,tint};
}
fragment float4 reflectionColor(MirrorOut pixel [[stage_in]]) {
    if (pixel.height < 0.055f || pixel.tint.w < 0) discard_fragment();
    return float4(pixel.tint.rgb,1);
}

float hash21(float2 p) {
    float3 v = fract(p.xyx * float3(0.1031,0.1030,0.0973));
    v += dot(v,v.yzx+33.33);
    return fract((v.x+v.y)*v.z);
}

struct TrackShadow { float4 horizontal, vertical, depth; };
float3 lightPosition(float3 world, constant TrackShadow &s) {
    float4 p = float4(world,1);
    return float3(dot(p,s.horizontal),dot(p,s.vertical),dot(p,s.depth));
}
vertex float4 projectShadow(uint i [[vertex_id]], device const Vertex *verts [[buffer(0)]], constant TrackShadow &s [[buffer(1)]]) {
    Vertex v = verts[i];
    if (v.color.w < 0 || v.color.w == 3 || v.color.w == 8 || v.color.w == 15 || v.normal.w == -2) return float4(2,2,2,1);
    return float4(lightPosition(v.position.xyz,s),1);
}
float shadowVisibility(float3 coord, depth2d<float> map) {
    float edge = max(abs(coord.x),abs(coord.y));
    if (edge >= 1 || coord.z <= 0 || coord.z >= 1) return 1;
    float2 uv = coord.xy*float2(0.5f,-0.5f)+0.5f;
    constexpr sampler smp(coord::normalized,address::clamp_to_edge,filter::linear,compare_func::less_equal);
    float lit = 0;
    for (int j=-1;j<=1;j++) for (int i=-1;i<=1;i++)
        lit += map.sample_compare(smp,uv+float2(i,j)/float(map.get_width()),coord.z-0.00021f);
    return mix(lit/9,1.0f,smoothstep(0.81f,1.0f,edge));
}
// Diffusers form a finite grid. The same dimensions place their mesh in Swift.
float2 fixtureOffset(float2 p,constant Frame &f) {
    float2 cell = clamp(round((p-f.grid.xy)/f.grid.zw),0.0f,f.fixtures.xy);
    return p-f.grid.xy-cell*f.grid.zw;
}
float hallPool(float3 p,constant Frame &f) {
    float2 d = fixtureOffset(p.xy,f);
    float h = max(1.8f,f.fixtures.z-p.z);
    return h*h/(h*h+2.8f*dot(d,d));
}
float diffuserReflection(float3 p,float3 r,float blur,constant Frame &f) {
    if (r.z<0.025f || p.z>=f.fixtures.z) return 0;
    float travel = (f.fixtures.z-p.z)/r.z;
    float2 size = f.fixtures.w<0 ? float2(-f.fixtures.w,0.12f) : float2(0.12f,f.fixtures.w);
    float2 d = max(abs(fixtureOffset(p.xy+travel*r.xy,f))-size,0.0f);
    float width = 0.12f+blur*travel;
    return exp(-dot(d,d)/(width*width))/(1+width*1.5f);
}
fragment float4 paint(Out pixel [[stage_in]], constant Frame &f [[buffer(1)]],
                      depth2d<float> shadowMap [[texture(0)]],texture2d_array<float> materials [[texture(1)]],constant TrackShadow &shadow [[buffer(3)]],
                      texture2d<float> mirror [[texture(2)]],constant RoadReflection &road [[buffer(4)]],constant float2 &size [[buffer(2)]]) {
    if (pixel.color.w == 15) return float4(0.93f,0.96f,1,1);
    if (pixel.color.w == 4 && f.ahead.w == 1) discard_fragment();
    float3 rgb = pixel.color.rgb;
    // Screen-door coverage keeps the track visible through the ghost
    // without sorting translucent bodywork against the opaque depth pass.
    if (pixel.color.w < 0) {
        uint2 xy = uint2(pixel.clip.xy);
        constexpr float pattern[4] = {0.125f,0.625f,0.875f,0.375f};
        if (pattern[(xy.x & 1u)+2u*(xy.y & 1u)] > -pixel.color.w) discard_fragment();
    }
    float d = distance(pixel.world,f.eye.xyz);
    float2 p = pixel.world.xy;
    float aboveRoad = pixel.world.z - f.surface.z - dot(p-f.contact.xy,f.surface.xy);
    constexpr sampler materialSampler(coord::normalized,address::repeat,filter::linear,mip_filter::linear,max_anisotropy(8));
    if (pixel.color.w == 1 || pixel.color.w == 2 || pixel.color.w == 4 || pixel.color.w == 7 || pixel.color.w == 9) {
        float3 n = normalize(cross(dfdx(pixel.world),dfdy(pixel.world)));
        n *= dot(n,f.eye.xyz-pixel.world)<0 ? -1.0f : 1.0f;
        bool vertical = abs(n.z)<0.56f;
        float3 tangent = vertical ? normalize(cross(float3(0,0,1),n)) : float3(1,0,0);
        float3 bitangent = normalize(cross(n,tangent));
        uint layer = pixel.color.w == 7 ? 2 : pixel.color.w == 9 ? 3 :
                     pixel.color.w == 2 ? (rgb.r > rgb.g*1.045f ? 5 : 4) : f.above.w == 2 ? 0 : 1;
        float scale = layer == 2 ? 2.0f : layer == 3 ? 0.60f : layer == 0 ? 0.93f : 1.40f;
        // Project onto fixed world axes on the ground. Side faces take their
        // UVs from the dominant axis so a rounded wall never stretches grain.
        float2 uv = vertical ? float2(abs(n.x)>abs(n.y) ? p.y : p.x,pixel.world.z) : p;
        float4 grain = materials.sample(materialSampler,uv*scale,layer);
        float3 lamp = f.above.w>0 ? normalize(float3(-0.38f,-0.29f,0.88f)) : f.lighting.sun.xyz;
        float relief = dot(grain.gb-0.5f,float2(dot(lamp,tangent),dot(lamp,bitangent)));
        float wet = pixel.normal.w == -1 ? f.surface.w : 0;
        float intensity = layer == 3 ? 0.23f : layer == 0 ? 0.32f : layer == 2 ? 0.32f : 0.50f;
        rgb *= 1+(grain.r-0.5f)*intensity+relief*(0.19f+grain.a*0.24f)*(1-0.75f*wet);
    }
    if (pixel.color.w == 7 || pixel.color.w == 8 || pixel.color.w == 9) {
        // Surface-fixed detail with derivatives to suppress shimmer on the
        // far side of the circuit. Sloped shoulders pick up overhead light.
        float3 n = normalize(cross(dfdx(pixel.world),dfdy(pixel.world)));
        float3 v = normalize(f.eye.xyz-pixel.world);
        n *= dot(n,v) < 0 ? -1.0f : 1.0f;
        float3 lamp = f.above.w > 0 ? normalize(float3(-0.42,-0.25,0.87)) : f.lighting.sun.xyz;
        float shade = 0.73f+0.18f*n.z+0.19f*saturate(dot(n,lamp));
        float2 uv = float2(dot(p,float2(.827,.562)),pixel.world.z);
        if (pixel.color.w == 7) {
            float2 mark = float2(uv.x*0.90f+0.14f*sin(uv.y*27.0f),uv.y*47.0f);
            float fade = 1-smoothstep(0.15f,0.85f,max(fwidth(mark.x),fwidth(mark.y)));
            float scuff = smoothstep(0.75f,0.91f,hash21(floor(mark))) *
                          smoothstep(0.02f,0.21f,fract(mark.x))*(1-smoothstep(0.47f,0.96f,fract(mark.x))) *
                          (1-smoothstep(0.10f,0.49f,abs(fract(mark.y)-0.5f)));
            float pits = (hash21(floor((p+pixel.world.z)*430))-0.5f)*(1-smoothstep(1.0f,5.0f,d));
            float sheen = pow(saturate(dot(n,normalize(v+lamp))),19.0f)*0.045f;
            rgb = mix(rgb*shade,rgb*0.63f+float3(0.060f),scuff*fade*0.72f)+sheen+pits*0.016f;
        } else if (pixel.color.w == 8) {
            float across = p.x*5.9f;
            float rib = cos(across*6.283f)*(1-smoothstep(0.12f,0.60f,fwidth(across)));
            rgb *= 0.98f+0.085f*rib;
        } else {
            float2 cell = floor(uv*float2(0.18f,0.51f));
            float mottling = 0.025f*(hash21(cell)-0.5f)+0.012f*sin(uv.x*2.9f+uv.y);
            float bounce = 0.89f+0.11f*smoothstep(0.0f,2.3f,uv.y);
            rgb *= bounce+mottling;
        }
    } else if (pixel.color.w == 5 || pixel.color.w == 6) {
        float3 n = normalize(pixel.normal.xyz), v = normalize(f.eye.xyz-pixel.world);
        bool cloth = pixel.color.w == 5;
        float2 yarn = pixel.garmentUV * (cloth ? float2(460,590) : float2(710,820));
        float2 visible = 1-smoothstep(0.19f,0.6f,fwidth(yarn));
        float2 weave = sin(yarn*6.2831853f)*visible;
        float grain = cloth ? 0.045f*weave.x*weave.y : 0.025f*(weave.x+weave.y);
        float3 lamp = f.above.w > 0 ? normalize(float3(-0.38,-0.29,0.88)) : f.lighting.sun.xyz;
        float diffuse = 0.52f+0.34f*saturate(dot(n,lamp))+0.14f*n.z;
        float fresnel = pow(1-saturate(dot(v,n)),3.0f);
        float sheen = cloth ? 0.065f*fresnel : 0.105f*pow(saturate(dot(n,normalize(v+lamp))),13.0f);
        rgb = rgb*(diffuse+grain)+sheen*float3(0.79,0.85,0.90);
    } else if (pixel.normal.w > 0) {
        float3 n = normalize(pixel.normal.xyz), v = normalize(f.eye.xyz-pixel.world);
        float spec = pixel.normal.w;
        float3 sun = f.lighting.sun.xyz;
        float3 reflected = reflect(-v,n);
        float shade = 0.67+0.16*n.z+0.27*saturate(dot(n,sun));
        float sky = smoothstep(-0.11f,0.43f,reflected.z);
        float edge = pow(1-saturate(dot(v,n)),3.0f);
        float gleam = pow(saturate(dot(reflected,sun)),58.0f);
        float stripe = exp(-196.0f*(reflected.z-0.36f)*(reflected.z-0.36f));
        float env = (0.03+edge*0.31)*sky+gleam*0.61*f.lighting.sun.w+stripe*0.13;
        if (f.above.w > 0) {
            float strip = diffuserReflection(pixel.world,reflected,0.022f,f);
            env = sky*(0.04f+edge*0.26f)+strip*(0.53f+0.38f*edge);
            shade = 0.62f+0.20f*n.z+0.18f*hallPool(pixel.world,f);
        }
        rgb = rgb*shade + spec*env*float3(0.88,0.94,1);
        rgb *= 0.74+0.26*smoothstep(0.05f,0.29f,aboveRoad);
    }
    if (pixel.color.w == 11) {
        // The fine circumferential tooling and rubber grain travel with the
        // tyre. Fade the analogue detail once a pixel covers multiple marks.
        float2 uv = pixel.garmentUV;
        float bands = uv.y*430.0f;
        float shoulder = cos(bands*6.283f)*(1-smoothstep(0.12f,0.52f,fwidth(bands)));
        float grain = hash21(floor(uv*1900.0f))-0.5f;
        rgb *= 1.0f+shoulder*0.048f+grain*0.10f*(1-smoothstep(0.3f,2.7f,d));
    }
    if (pixel.color.w == 12 || pixel.color.w == 13 || pixel.color.w == 14) {
        float3 v = normalize(f.eye.xyz-pixel.world);
        float3 n = normalize(cross(dfdx(pixel.world),dfdy(pixel.world)));
        n *= dot(n,v)<0 ? -1.0f : 1.0f;
        bool tyre = pixel.color.w == 14, painted = pixel.color.w == 13;
        float2 uv = painted ? (abs(n.z)>0.65f ? p : float2(abs(n.x)>abs(n.y) ? p.y : p.x,pixel.world.z)) : pixel.garmentUV;
        uint layer = tyre ? 2 : painted ? 7 : 6;
        float4 grain = materials.sample(materialSampler,uv*(tyre ? float2(5,2) : painted ? float2(1.8,0.95) : float2(4,8)),layer);
        float pool = f.above.w>0 ? hallPool(pixel.world,f) : saturate(dot(n,f.lighting.sun.xyz));
        float3 reflected = reflect(-v,n);
        float shine = f.above.w>0 ? diffuserReflection(pixel.world,reflected,tyre ? 0.09f : 0.036f,f) :
                      pow(saturate(dot(reflected,f.lighting.sun.xyz)),42.0f);
        rgb *= 0.73f+0.16f*pool+0.13f*n.z+(grain.r-0.5f)*0.38f;
        if (tyre) {
            // Shoulder grooves wrap each carcass. The inner bead is smooth.
            float step = uv.x*49+abs(uv.y-0.31f)*11;
            float fade = 1-smoothstep(0.15f,0.67f,fwidth(step));
            float groove = (1-smoothstep(0.04f,0.21f,abs(fract(step)-0.5f)))*fade;
            float tread = smoothstep(0.07f,0.18f,uv.y)*(1-smoothstep(0.43f,0.57f,uv.y));
            rgb *= 1-0.36f*tread*groove;
            rgb += 0.085f*shine+0.030f*pow(1-saturate(dot(n,v)),3.0f);
        } else {
            float oxide = 0;
            if (painted) {
                float low = 1-smoothstep(0.0f,0.85f,pixel.world.z);
                float4 patch = materials.sample(materialSampler,uv*float2(0.57f,0.38f),7);
                oxide = smoothstep(0.53f,0.65f,0.66f*patch.r+0.34f*grain.r+0.13f*low);
                float3 rust = mix(float3(0.20,0.105,0.062),float3(0.58,0.286,0.126),grain.r);
                rgb = mix(rgb,rust*(0.70f+0.30f*pool),oxide);
            }
            float edge = pow(1-saturate(dot(n,v)),3.0f);
            rgb += float3(0.86f,0.92f,1)*(1-oxide)*(painted ? 0.32f : 0.8f)*
                   (shine+0.14f*edge+0.09f*smoothstep(-0.2f,0.6f,reflected.z));
        }
    }
    if (pixel.color.w == 9 && f.above.w>0 && f.ahead.w==0) {
        float dirt = exp(-max(0.0f,pixel.world.z)*1.6f);
        float streak = materials.sample(materialSampler,float2(p.x+p.y,pixel.world.z)*float2(1.65f,0.24f),3).r;
        rgb *= (0.76f+0.26f*hallPool(pixel.world,f))*(1-dirt*(0.095f+streak*0.22f));
    }
    if (pixel.color.w == 16) {
        float4 grit = materials.sample(materialSampler,p*1.6f,0);
        float4 exposed = materials.sample(materialSampler,p*0.50f,1);
        float chips = smoothstep(0.54f,0.67f,grit.r*0.64f+exposed.r*0.36f);
        rgb = mix(rgb*(0.91f+grit.r*0.18f),float3(0.40f,0.395f,0.37f),chips*0.80f);
        rgb *= 1-0.22f*f.surface.w;
    }
    if (pixel.color.w == 10) {
        float2 leaves = float2(dot(p,float2(0.89f,0.45f)),pixel.world.z+0.32f*p.y);
        float2 canopy = leaves*2.3f, cell = floor(canopy), t = smoothstep(0.0f,1.0f,fract(canopy));
        float cluster = mix(mix(hash21(cell),hash21(cell+float2(1,0)),t.x),
                            mix(hash21(cell+float2(0,1)),hash21(cell+1),t.x),t.y);
        float detail = (hash21(floor(leaves*21))-0.5f)*(1-smoothstep(8.0f,50.0f,d));
        rgb *= 0.83f+cluster*0.29f+0.17f*detail;
    }
    if (pixel.color.w == 3) {
        // Fade wires below pixel resolution to avoid a flickering fence on approach.
        float2 mesh = float2(pixel.normal.x+pixel.world.z,pixel.normal.x-pixel.world.z)*5.2;
        float2 footprint = max(fwidth(mesh),0.001f);
        float2 wire = abs(fract(mesh+0.5)-0.5)/footprint;
        if (min(wire.x,wire.y)>0.48 || max(footprint.x,footprint.y)>0.8) discard_fragment();
    } else if (pixel.color.w == 1 || pixel.color.w == 2 || pixel.color.w == 4) {
        float grain = hash21(floor(p*86))-0.5;
        rgb += grain * 0.024 * (1-smoothstep(4.0f,33.0f,d));
        rgb += (hash21(floor(p*21))-0.5)*0.029 * (1-smoothstep(8.0f,64.0f,d));
        if (pixel.normal.w < -0.5f) {
            if (f.above.w == 2) rgb *= 1-0.12*pow(saturate(abs(pixel.normal.y)/2.75f),9.0f);
            float wet = f.surface.w;
            float grazing = 1-saturate(normalize(f.eye.xyz-pixel.world).z);
            float3 reflected = reflect(normalize(pixel.world-f.eye.xyz),float3(0,0,1));
            float3 waterLight = mix(f.lighting.horizon.xyz,f.lighting.zenith.xyz,saturate(reflected.z));
            float glint = pow(saturate(dot(reflected,f.lighting.sun.xyz)),42.0f)*f.lighting.sun.w;
            rgb = rgb*(1-0.34f*wet)+waterLight*wet*(0.05f+pow(grazing,4.0f)*0.37f+glint*0.39f);
            float lane = pixel.normal.x;
            // A broad rubbered-in band with two darker wheel paths.
            float halfTrack = f.wheels.x;
            float grooves = abs(abs(lane)-halfTrack);
            float band = 1-smoothstep(halfTrack,halfTrack+0.85f,abs(lane));
            if (f.above.w != 1) rgb *= 1-0.105f*band;

            if (f.above.w == 0) {
                // Discarded rubber accumulates offline toward the outside of bends.
                float outside = saturate(-sign(pixel.normal.z)*lane/2.0f-0.53f);
                float bends = smoothstep(0.008f,0.040f,abs(pixel.normal.z));
                float2 cell = p*40;
                float coverage = smoothstep(0.83f,0.98f,hash21(floor(cell)));
                float fleck = 1-smoothstep(0.18f,0.47f,length(fract(cell)-0.5f));
                float fade = 1-smoothstep(0.25f,0.80f,max(fwidth(cell.x),fwidth(cell.y)));
                rgb *= 1-0.52f*outside*bends*coverage*fleck*fade;
            }
            float streak = 0.45+0.55*hash21(float2(floor(lane*54),1));
            float wear = (1-smoothstep(0.04f,0.46f,grooves))*streak;
            rgb *= 1-0.16*wear*(1-smoothstep(4.0f,35.0f,d));
        }
        if (pixel.color.w == 2) {
            float2 parcel = p*0.15;
            float2 cell = floor(parcel), t = smoothstep(0.0f,1.0f,fract(parcel));
            float variation = mix(mix(hash21(cell),hash21(cell+float2(1,0)),t.x),
                                  mix(hash21(cell+float2(0,1)),hash21(cell+1),t.x),t.y);
            rgb *= 0.91+0.14*variation+0.022*sin(dot(p,float2(0.55,0.28)));
        } else if (f.above.w == 2) {
            // Saw cuts and slab variation stay fixed in warehouse coordinates.
            float2 slab = float2(5.4,4.8), grid = (p+float2(1.2,2.4))/slab;
            float2 edge = abs(fract(grid+0.5f)-0.5f)*slab;
            float2 footprint = max(fwidth(p),0.004f);
            float2 joint = saturate((0.012f+footprint*0.5f-edge)/footprint);
            joint *= min(1.0f,0.024f/footprint);
            rgb *= 0.96f + 0.038f*hash21(floor(grid)) - 0.46f*max(joint.x,joint.y);
        }
        if (f.above.w > 0 && pixel.color.w != 2 && f.ahead.w == 0) {
            float3 ray = normalize(pixel.world-f.eye.xyz);
            float3 n = normalize(cross(dfdx(pixel.world),dfdy(pixel.world)));
            float coat = diffuserReflection(pixel.world,reflect(ray,n),0.065f,f);
            float bounce = 0.73f+0.38f*hallPool(pixel.world,f);
            float gloss = pixel.normal.w == -1 ? 0.16f+0.12f*exp(-pixel.normal.x*pixel.normal.x) : 0.12f;
            rgb = rgb*bounce + coat*gloss*(1-saturate(pixel.normal.z))*float3(0.88,0.94,1);
        } else if (f.above.w == 0 && pixel.color.w != 2) {
            float3 ray = normalize(pixel.world-f.eye.xyz);
            float sheen = pow(1-saturate(-ray.z),4.0f);
            rgb += float3(0.07,0.09,0.12)*sheen;
        }
    }
    // Soft contact patches under the four tyres and the floor keep the
    // silhouette grounded even where it crosses a painted line or kerb.
    if (aboveRoad <= 0.034f) {
        float2 delta = p-f.contact.xy, dir = f.contact.zw;
        float2 local = abs(float2(dot(delta,float2(dir.y,-dir.x)),dot(delta,dir)));
        float2 body = local/f.wheels.zw;
        float floorAO = 1-smoothstep(0.61f,1.19f,length(body*body));
        float2 tyre = (local-f.wheels.xy)/float2(0.22,0.28);
        float patch = 1-smoothstep(0.2f,1.0f,length(tyre));
        rgb *= (1-0.68*floorAO)*(1-0.6*patch);
    }
    if (f.ahead.w == 0 && pixel.normal.w != -2) {
        float light = shadowVisibility(lightPosition(pixel.world,shadow),shadowMap);
        float strength = f.above.w > 0 ? 0.26f : mix(0.12f,0.44f,f.lighting.sun.w);
        rgb *= mix(float3(1)-strength*float3(1.0f,0.90f,0.76f),float3(1),light);
    }
    if (f.above.w == 0 && pixel.normal.w != -2) {
        rgb *= f.lighting.tint.xyz;
        if (f.ahead.w == 0) {
            float mist = 0.0047f + f.lighting.zenith.w*0.009f;
            rgb = mix(rgb,f.lighting.horizon.xyz,0.69f*(1-exp(-max(0.0f,d-24.0f)*mist)));
        }
    }
    if (pixel.normal.w == -1 && road.finish.x > 0) {
        constexpr sampler gloss(coord::normalized,address::clamp_to_edge,filter::linear,mip_filter::linear);
        float wet = f.surface.w;
        float2 uv = pixel.clip.xy/size;
        float2 grain = materials.sample(materialSampler,p*1.2f,f.above.w==2 ? 0 : 1).gb-0.5f;
        uv += grain*float2(0.004f,0.003f);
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
        float4 echo = mirror.sample(gloss,uv,level(road.finish.y));
        float grazing = 1-saturate(dot(normalize(f.eye.xyz-pixel.world),road.plane.xyz));
        float weight = road.finish.x*(0.19f+0.81f*grazing*grazing)*
                       (1-smoothstep(0.08f,0.40f,abs(aboveRoad)))*(1-smoothstep(28.0f,56.0f,d));
        rgb += weight*(echo.rgb-rgb*echo.a);
    }
    return float4(rgb,1);
}

vertex float4 skyVertex(uint i [[vertex_id]]) {
    return float4(i == 1 ? 3 : -1,i == 2 ? 3 : -1,1,1);
}
fragment float4 sky(float4 pos [[position]], constant Frame &f [[buffer(1)]], constant float2 &size [[buffer(2)]]) {
    if (f.above.w > 0) return float4(0.065,0.074,0.12,1);
    float h = (1-2*pos.y/size.y)/f.eye.w + f.ahead.z;
    float2 uv = (pos.xy/size-0.5f)*float2(2,-2)/f.eye.w;
    float3 view = normalize(f.ahead.xyz+f.right.xyz*uv.x*f.right.w+f.above.xyz*uv.y);
    float sun = saturate(dot(view,f.lighting.sun.xyz));
    float3 blue = mix(f.lighting.horizon.xyz,f.lighting.zenith.xyz,smoothstep(-0.05f,0.53f,h));
    float2 p = view.xy*2.0f/max(0.025f,view.z);
    p += float2(0.010f,-0.005f)*f.lighting.tint.w;
    float cloud = 0;
    for (int i=0;i<4;i++) {
        float2 a = floor(p), t = smoothstep(0.0f,1.0f,fract(p));
        float n = mix(mix(hash21(a),hash21(a+float2(1,0)),t.x),
                      mix(hash21(a+float2(0,1)),hash21(a+1),t.x),t.y);
        cloud += (n-0.5f)*exp2(-float(i));
        p = p*2.03f+0.8f;
    }
    float density = smoothstep(0.04f,0.49f,cloud)*smoothstep(0.07f,0.3f,view.z);
    float cover = f.lighting.horizon.w;
    float3 cloudColor = mix(float3(1,0.99,0.97),f.lighting.horizon.xyz,cover);
    float3 color = mix(blue,cloudColor,density*(0.83f-0.4f*cover)) + cloud*cover*0.12f;
    color += (pow(sun,14.0f)*0.28f + smoothstep(0.99982f,0.99997f,sun))*f.lighting.sun.w*f.lighting.horizon.xyz;
    return float4(color,1);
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
