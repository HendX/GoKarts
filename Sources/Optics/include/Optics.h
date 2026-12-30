#pragma once
#include <stdbool.h>
#include <simd/simd.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef struct {
    simd_float4 paint, attribute, surface, face;
} ReviewPixel;
bool branchMask(simd_float3 q);
void buildSky(simd_half4 *rgba, int width, int height);
void resolvePreview(unsigned int *pixels, const float *depth, const ReviewPixel *surface,
                    const simd_float4 *view, const unsigned char *atlas, const simd_half4 *sky,
                    int width, int height);
#ifdef __cplusplus
}
#endif
