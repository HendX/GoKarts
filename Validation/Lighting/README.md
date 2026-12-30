# Indoor lighting preview · 0.44.1 local variant

The left image is the preceding release build, the right is the lighting preview. Brake input is fully applied on both sides. The second column of links isolates brake input within the new build.

| View | Before and after | Released and pressed |
| --- | --- | --- |
| Hindmarsh driver | [Lighting](hindmarsh-driver.jpg) | [Brakes](hindmarsh-driver-brakes.jpg) |
| Hindmarsh chase | [Lighting](hindmarsh-chase.jpg) | [Brakes](hindmarsh-chase-brakes.jpg) |
| Canberra driver | [Lighting](canberra-driver.jpg) | [Brakes](canberra-driver-brakes.jpg) |
| Canberra chase | [Lighting](canberra-chase.jpg) | [Brakes](canberra-chase-brakes.jpg) |

Run bash Tools/Validation/run.sh LightReview .build/light-review after native release tests. Fixed grid seed 78, three rivals, same camera and poses, brake override for all four karts. The PNGs are 1280×720 CPU rasterisations without the HUD. Comparison sheets are resized pairs. No added effects or grading. These are controlled optical tests, not AI driving or live Metal captures.

Indoor lighting now falls off across the ceiling bays. Red glare is thresholded from visible HDR radiance, filtered at quarter resolution before display transfer and excluded from Metal history. Local roadway spill and virtual images use up to four nearby braking karts, lens spacing, deck height, view direction, surface roughness and bump. They approximate local reflections without tracing intervening walls. Check adjacent hairpins for bleed, distance transitions and low-resolution shimmer. Initial images showed excess red wash. Corrected the virtual-image direction and tightened diffuse attenuation before capturing these pairs. White fixture highlights still look grainy in some offline views.

The Metal pass uses two R16Float targets, approximately 1.98 MiB combined at full 3840×2160. It skips extraction and blur when no light sources are active. GPU timings, readability during motion, thermal behaviour and physical displays remain untested. The offline path has different antialiasing, occlusion and no separate planar scene mirror.

Mac release executable linked, preview bundle ad hoc signed and verified. iOS 17 arm64 SDK link and both shader builds passed. Mobile cross-check used the Swift frontend sandbox flag used by the validation harness after the macro plugin failed in the default command. No physical device run. FleetTests, RenderTests and RealConditionsTests reported 28 passed, one Metal device skip, zero failures.
