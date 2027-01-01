#pragma once
#include <stdbool.h>
#include <simd/simd.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef struct {
    simd_float4 paint, attribute, surface, face;
} ReviewPixel;
simd_float3 movingLeaf(simd_float3 point,float seed,simd_float4 eye,float seconds);
simd_float2 fanBlade(simd_float2 point,simd_float2 wall,float seconds);
bool branchMask(simd_float3 q);
// Intel macOS Swift cannot represent Float16. Exchange the exact IEEE
// binary16 payload with Swift and keep arithmetic on the C++ side.
static inline unsigned short halfBits(float value) {
    _Float16 halfValue = (_Float16)value;
    unsigned short bits;
    __builtin_memcpy(&bits, &halfValue, sizeof(bits));
    return bits;
}
static inline float unpackHalf(unsigned short bits) {
    _Float16 value;
    __builtin_memcpy(&value, &bits, sizeof(value));
    return (float)value;
}
void buildSky(simd_ushort4 *rgba, int width, int height);
void resolvePreview(unsigned int *pixels, const float *depth, const ReviewPixel *surface,
                    const simd_float4 *view, const unsigned char *atlas, const simd_ushort4 *sky,
                    int width, int height);
#ifdef __cplusplus
}
#endif
