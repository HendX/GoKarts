# Apex Kart Lab • Rendering review

Build 0.37.0 (64) · Baseline 240f5fa · Apple Silicon · macOS 14+

[Compare ten matched views](dist/Graphics/index.html) locally. The gallery and captures are build artefacts in `dist/Graphics`. The original software renderer produced the left side and the revised software renderer produced the right. Both render the game's meshes. The two camera manifests match exactly, including projection, eye, direction, weather clock, sun, sky and road state.

**Validation boundary.** This session compiled Metal shaders and ran the ARM64 game offscreen. macOS exposed zero Metal devices here. Metal images, temporal stability, GPU bottlenecks and sustained 60 FPS remain unverified. Software rendering shares the new material and illumination functions with Metal, but uses its own texture filtering, shadow and occlusion sampling. It omits the local mirror, wire mesh cutouts, live tyre trails, exhaust distortion, particles, temporal resolve and motion blur. The older software renderer approximated the original Metal shading more loosely. Differences in those approximations contribute to the comparison.

## Initial audit and priority

The ranking reflects how often a defect is visible, how much of the frame it affects and whether it breaks the impression of speed or scale. It combines inspection of existing previews and the original renderer. Motion and GPU-specific issues were inferred from the code.

| Rank | What stood out | Underlying cause | Planned phase |
|---|---|---|---|
| 1 | Flat illumination, harsh bright paint | Direct display-colour output to BGRA8 with limited highlight range and ad hoc material response | 1 |
| 2 | Uniform road and repeating ground pattern | Reused texture frequencies, little local variation in roughness, edge wear and repairs | 1 |
| 3 | Weak wheel contact and coarse nearby shadows | One 1536² map covering 116 m outdoors, plus local player contact darkening | 1 |
| 4 | Empty skyline and repeated faceted trees | Sparse backdrop and solid polygonal crowns | 2 |
| 5 | Rubber, paint, fabric and metal looked similar | Gloss encoded mainly by a scalar without a consistent metal or dielectric response | 2 |
| 6 | Thin or sharp-edged kerbs | Some circuits had flat paint. Monarto had a two-face ridge with a sharp crest | 2 |
| 7 | Risk of subpixel shimmer on distant detail | Up to 4× MSAA covered edges within one frame. It did little for moving highlights and textured cutouts | 3 |
| 8 | Thin wet reflections | Small display-range mirror with simplified tint and little response to the reflected surface | 3 |
| 9 | Simplified kart hardware in close views | Sparse axle mounts, brake surfaces, drive hardware and fasteners | 2 |
| 10 | Few cues for tyre load, slip and speed | Limited transfer of vehicle telemetry to tyre shape, camera and contact effects | 3 |

## Work delivered

**Phase 1 • Light, road and grounding.** Metal now shades into linear RGBA16F, keeps unexposed history and applies a filmic curve plus display transfer at presentation. Materials use Cook–Torrance with GGX, height-correlated Smith visibility and Schlick Fresnel. A generated latitude–longitude probe with roughness-dependent mip sampling supplies environmental reflections. Sun altitude, cloud, sky fill, ground bounce and haze use the existing weather and time controls. Indoor fixtures have their own response. Exposure is set by the lighting conditions. The HDR intermediate feeds an SDR display.

The road combines two rotated aggregate scales and broad variation with local normal and roughness changes. The shader uses the dry groove, bend curvature, station and changing width to place rubber, interrupted skid pairs, seams, repairs, marbles and dusty shoulders. Water darkens and smooths the surface unevenly. The material sampler retains 8× anisotropic filtering. Two texel-snapped shadow projections blend from a 20 m local span into a 168 m outdoor or 66 m indoor span. Comparison filtering, chassis and wheel contact darkening and depth-based screen-space occlusion complement each other.

**Phase 2 • Venue and kart.** Rounded cross sections have a shallow entry, a crown, a falloff, an outside return and end caps. Heights are visual estimates of 26 mm at Port Elliot, 36 mm at Nuriootpa and 46 mm on the other updated layouts. Kerb paint wears through to concrete. Recessed verges, grass, layered hills, branch silhouettes, new safety fence sections, marshals' shelters and service bays add scale. The detailed venue work focuses on the South Australian circuits. Pit access, barrier locations and track geometry used for driving remain unchanged.

The [Tony Kart Racer 401 TS](https://www.tonykart.com/telaio_en.php?m=racer401TS) informed the racing chassis and brake detail. The supplied Port Elliot photographs informed the hire-kart and venue treatment. The kart models are original approximations. New parts include axle collars, chassis joints, chain runs, sprocket, exhaust fittings and a ventilated brake assembly. The driver view shows stitched panels and perforated glove cuffs. Tyre bulge responds to the simulated load split. Wheel spokes integrate a short angular sweep at speed.

**Phase 3 • Time, weather and driving.** The Metal resolve uses jitter, camera and chassis reprojection, depth rejection, local colour bounds and reduced history for moving objects. Peripheral blur is depth-aware and capped at five pixels. A mipmapped linear mirror follows the road tangent and fades away from that plane. Dry, damp, wet, showers, morning, midday and dusk reuse the game's existing presets. Weather controls cloud cover. There is no separate cloud slider.

Vehicle telemetry controls smoke, loose dirt, spray, rubber fragments and two-stroke heat distortion. A bounded trail of up to 1,536 contact segments follows sliding or locked wheels, with loose ground, water, discontinuities and resets handled separately. The underlying road wear remains repeatable. Driver-eye motion adds up to 18 mm laterally and 24 mm longitudinally, plus small vertical vibration. The baseline Monarto driver eye is 0.922 m above level tarmac with a vertical field of view of about 79°. The fixed comparison views keep the existing lens and camera pose. No simulation step, controller mapping, track path or setup parameter changed.

**Phase 4 • Review and measurement.** The first comparisons showed a washed-out sky, excessive edge darkening, angular tree canopies and strong geometric repetition. The subsequent renders use a richer sky, narrower edge treatment, perforated leaf sprays, more varied backgrounds and revised driver textiles. Look at Monarto Turn 1 for the kerb, the Nuriootpa trackside shot for shadow breakup and Port Elliot morning for grazing highlights. The driver silhouette and foliage still show repetition at close range. Hand-authored venue assets, calibrated sky captures and high-resolution scanned materials would improve those areas. The generated probe approximates broad reflection lobes. Planar mirrors are local and disabled on multilevel tracks. History tracks the chassis as a whole without independent per-wheel motion vectors.

## Quality and performance

Choose **Driving preferences → Graphics quality**. Balanced is the default. The choice persists locally. The target is a complete frame every 16.67 ms. HUD and output resolution remain native. The internal scene width has a 960 px floor capped at the output width.

| Preset | Scene scale per dimension | Shadow size per cascade | AO samples | Maximum mirror long edge |
|---|---:|---:|---:|---:|
| Performance | 68% | 1024² | 0 | 512 px |
| Balanced | 88% | 1536² | 9 | 960 px |
| Ultra | 100% | 2048² | 16 | 1440 px |

The renderer rejects groups of static triangles outside each camera, reflected camera and shadow volume. Counts below are for the fixed views at Balanced quality. They exclude vehicles and overlay geometry. These are counts of submitted triangles before rasterisation, with no timing inference.

| View | Static landscape | Camera | Near shadow | Far shadow |
|---|---:|---:|---:|---:|
| Monarto grid | 242,144 | 73,568 | 36,864 | 142,688 |
| Nuriootpa bend | 550,031 | 303,744 | 36,096 | 452,736 |
| Port Elliot morning | 830,649 | 429,369 | 165,561 | 824,121 |
| Hindmarsh driver | 488,244 | 91,776 | 66,816 | 258,996 |

Port Elliot's morning far cascade still submits nearly the entire landscape. This makes it a useful first profiling case alongside the wet reflection pass at Nuriootpa and the native 4K resolve. Their relative costs are unknown until GPU timings are available.

### Reproduce the measurements

The settings diagnostics include the active device, preset, resolution, and rolling median and p95 GPU duration from up to 120 completed driving frames. For isolated measurements, run the release app from the project directory on a Metal Mac.

```sh
./build.sh
app="dist/Apex Kart Lab.app/Contents/MacOS/Apex"
"$app" --metal-review dist/Graphics/Metal -apex.renderQuality Balanced
"$app" --metal-review dist/Graphics/Ultra4K --4k -apex.renderQuality Ultra
"$app" --graphics-review dist/Graphics/After
```

Each Metal run writes ten PNGs, a camera manifest and `GPU.csv`. The benchmark warms up for eight frames, records 20 whole frames, then takes eight isolated samples of the shadow, reflection when active, HDR scene and resolve passes. A moving camera sweep precedes the fixed image in driving scenes. Each fixed image resets and settles temporal history. For the frame budget, check the whole GPU p95 and in-game timing separately. The split passes introduce scheduling boundaries, so adding them is misleading. The CPU + GPU serial figure includes an explicit wait. Neither measurement covers display pacing or all game logic.

The release test suite reported 277 passes, three environment-dependent skips and zero failures. Skips covered Metal rendering, a second macOS window and local UDP delivery. The remaining tests cover shader layouts, probe data, kerb profiles, visibility, timing, spray, skid continuity and existing gameplay. The comparison viewer is in `Tools/GraphicsReview.html` and reads sibling `Before` and `After` folders. Preserve the original baseline captures when regenerating the updated views.

## Indoor brake lighting

Use a visibility-based HDR bright pass for glare and an analytic local road reflection for nearby lamps. This keeps glare out of temporal history and lets roughness break up the reflected image. [Limits and matched comparisons](Validation/Lighting/README.md).
