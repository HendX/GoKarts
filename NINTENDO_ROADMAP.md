# Nintendo feasibility · public information · 31 December 2026

**Decision — retain the Apple engine and prove portability on Windows first.** Switch and Switch 2 are independent future candidates. Neither is a 1.0 release gate or an announced edition. No access, hardware, build, minimum performance or certification is assumed. Keep Time Trial, Quick Race and Race Event, the existing free starter content and permanent upgrades. Keep experimental modes and research-only tracks out of distribution.

## Access gates

* The [Nintendo FAQ](https://developer.nintendo.com/faq) allows adult individuals and home offices without prior published work. Registration and tool downloads are free. Budget development hardware separately after obtaining authorised pricing.
* **Switch** — the project owner must register, review and accept the applicable NDA and terms, then separately apply for Switch access. Follow [Nintendo's process](https://developer.nintendo.com/the-process). Prepare the playable Apple demonstration, team background, content rights and a realistic product proposal. Approval remains open.
* **Switch 2** — the [public notice](https://developer.nintendo.com/web/development/home/developing-for-switch2) currently closes new development environment requests. Recheck before budgeting. Original Switch approval cannot establish eligibility here.
* For each approved target, obtain authorised development and test hardware, controllers, compiler, documentation, profiling tools and test accounts. Confirm permitted runtimes, middleware licences, signing, storage, network policies and test procedures with Nintendo before selecting a backend. Verify an offline build, suspend cycle and controller recovery on hardware before funding a full port.
* Restrict materials to authorised staff and approved machines. Keep SDKs, headers, captures, logs, kit identifiers and private requirements out of this public roadmap, general CI, AI services and external tools unless expressly permitted. Use a controlled private integration workspace. No access request, agreement or submission has been made here.
* Plan publishing agreement, rights review, regional ratings, Nintendo review, store art and post-launch support separately. Require owner approval before any submission.

## Source audit and cost drivers

Relative effort assumes one experienced engineer after access. Small means days, medium several weeks, large multiple months, very large multiple specialties over several months. These are planning bands with overlapping work, excluding queues, licensing and certification.

|Area and current dependency|Reuse and work required|Effort and principal risk|
|---|---|---|
|RacingCore · Swift value types, SIMD, Foundation maths, collections, Codable, ARC|Keep Drive, Circuit, Lap, KartReadout telemetry and StartingGrid RaceMeeting rules together wherever Swift is supported. PORTABLE_VECTORS removes Apple's simd module dependency. Compiler, runtime, libraries and redistribution still need approval.|Medium for a feasibility build, very large for a language port. Small numerical changes affect handling and ghosts.|
|Apex · EventTiming, SprintRace, RivalTraffic, RivalDriver, SoloRun and TimeTrial|Keep race order, AI, invalid laps, points and timing semantics. Separate scene callbacks, observation and record writes only as a second host consumes them. Test resume at qualifying, reverse grid and final classification.|Large. Core smoke alone misses traffic, restarts and rewards.|
|SwiftUI, AppKit/UIKit, GameMenu, Dashboard, PadNavigation, Mobile/PadMenu and TVConsole|Reuse navigation actions, focus order, labels and accessible settings. Rebuild layout and presentation in an approved UI layer. Replace GameController and IOKit acquisition with device adapters. Wheel transport is outside this console proposal.|Large. Check every modal, locked preview, reconnect and back action.|
|MetalKit, MetalRenderer, RenderVisibility, Scene.metal, Lighting.h, Optics|Reuse scene intent, mesh streams, cameras and test images. Replace bindings, draws, shaders and GPU resource handling. Optics.cpp uses Apple simd headers, half vectors and compiler intrinsics despite its language.|Very large. Material mismatch, transparency, streaming stalls and memory pressure.|
|Effects, Sound and Mobile/Audio · PCM synthesis, OSAllocatedUnfairLock, AVAudioEngine and AVAudioSourceNode|Retain mix rules, event parameters and cleared source sounds. Adapt device callbacks, locks, sample conversion, interruption and output routing. Check impact levels, latency and silent resume.|Medium to large. Keep allocation and blocking out of the audio callback.|
|DriverCollection, GameFlow, DriveView, TimeTrial · StoreKit, UserDefaults, property lists, Bundle and app lifecycle|Keep stable driver, colour, number, kart, circuit and class identifiers. Map native products, accounts, saves, downloads and preferences separately. Rebuild entitlement verification with approved services.|Large. Prevent cross-user leakage, double grants and broken offline saves.|

### When C++ earns its cost

First establish whether an approved toolchain can actually run and distribute the current Swift subset. [Swift C++ interoperability](https://www.swift.org/documentation/cxx-interop/status/) supports mixed code on supported Swift hosts. It establishes no Nintendo language support. Keep Swift authoritative unless a demonstrated Windows bottleneck or confirmed toolchain restriction justifies another implementation.

If needed, trial one pure numerical operation such as nearest-segment projection. Compare recorded controller traces through hairpins and stacked circuits against Swift. Use fixed-width fields, explicit units and coordinate axes, versioned C-compatible structs, caller-owned buffers and one batched call per step. Keep exceptions, object ownership, platform SIMD layout and Swift collections inside each language. Benchmark direct interop against a narrow C interface on supported hosts. Require matching level selection, lap validity, finishing order and points, plus bounded pose drift over complete races. The short smoke tolerance is insufficient for full-race acceptance. Drop the experiment if equivalence or frame cost regresses. Move further kernels only with independent evidence.

## Portable rendering and content

1. Windows currently has a headless harness. Follow the [Windows roadmap](WINDOWS_ROADMAP.md) for a window, one indexed kart and Hindmarsh in a native graphics prototype. Compare matched camera, depth, culling, normal orientation, daylight, neon and frame times against Metal. Keep the existing Apple backend. Evaluate a console backend only after permitted interfaces are known.
2. Share frame data where two consumers exist. Specify transforms, bounds, index types, colour space, material IDs, sampler intent, alpha, light ranges, shadow flags, animation timestamps and pivots. Start with a hand-matched shader and image comparisons. Consider offline shader generation only when duplicate variants create measurable maintenance cost. Avoid passing MSL or Apple buffer layouts as the asset contract.
3. Preserve source evidence, layout and physics versions, route direction, elevations, barriers, timing lines, kart anchors, decals and livery masks. Export procedural Swift circuits to versioned data only when required. Compare seams, upper/lower route selection, legal grids and lap splits. Bake static illumination where useful. Keep race signals, timing boards, fans, dynamic karts and their shadows separate.
4. Use lossless source assets and offline per-target packaging. Replace ImageIO mural decoding where unavailable. Select supported texture compression after checking small numbers, thin stripes, dark gradients and normals. Generate mips, distance LODs and lower-cost distant props without modifying collision or signage. Retain animation phase during LOD changes. Preserve audio loop points and sample metadata. Audit licences for each platform.
5. For downloads, verify version, integrity, entitlement and available space before atomic activation. Preserve the prior usable pack on interruption. Keep free starter tracks offline. Save progress per account with migration, rollback and missing-DLC handling. Never translate an Apple receipt into another storefront grant by assumption.

### Measurement baseline

[IndexedMesh.swift](Sources/Apex/IndexedMesh.swift) decodes little-endian AKM1 without Metal or Bundle. Eight resources occupy 319,534 bytes packed. Their 16,750 vertices and 50,844 indices would occupy 905,688 bytes at 48 bytes per vertex and 2 per index, versus 2,440,512 bytes expanded. Apple still expands in original order and temporarily holds both forms. No runtime memory saving claimed.

The 8-layer base atlas is 2 MiB. With 32 mural layers and nine levels, RGBA8 payload is 13,980,960 bytes per copy before alignment. Two full-size RGBA16F history textures alone cost about 126.6 MiB at 3840×2160. Measure peak staging, resident textures, depth, shadow, mirrors and histories separately. Existing Apple scene scales 0.68/0.88/1, shadow edges 1024/1536/2048 and mirror widths 512/960/1440 are comparison points. Set independent budgets from authorised hardware measurements.

## Go or hold

* **Now** — continue Apple playtesting and Windows parity. Both Mac vector paths loaded eight meshes and checked atlas size. Forty short input scenarios agreed within 0.0000485. Reproduce on Windows from the same revision. No console implementation is justified by this result alone.
* **After access, per target** — confirm approved language and graphics options, cost and staffing. Measure one kart, a busy indoor field with stacked track, night lighting and an outdoor scene. Record peak memory, cold load, frame-time percentiles, input latency and sustained behaviour in supported handheld and docked modes. Target 16.7 ms at 60 Hz where sustainable. Scale internal resolution, reflection cadence and distant detail independently of output UI and simulation. Hold if frame pacing or readability requires compromising the Apple game.
* **Before product commitment** — run all three journeys with controller alone. Map logical confirm, back, category and camera actions to authorised layouts and glyphs. Check repeat, remapping, focus restoration, safe areas, handheld text and TV distance. On disconnect or sleep, stop haptics and audio, neutralise input, pause timing, checkpoint safely and reacquire the correct user on resume. Test dock transitions, low storage, interrupted purchases, offline restart, DLC removal, restore and event results without duplicate rewards.
* **Before release** — repeat device tests independently on both candidates, complete platform-specific compliance and rights review, then obtain explicit publication approval. Record only permitted status in the [matrix](PLATFORM_COMPATIBILITY.md).

## Switch 2 milestones · iteration 148

Public prerequisites above still apply. This iteration advances host engineering only. No authorised console compiler, approved runtime or hardware was available. [Parity register](CROSS_PLATFORM_PARITY.md) and [host evidence](Validation/Portable/review/portable.txt).

|Gate|Evidence or outstanding acceptance criterion|
|---|---|
|1 Architecture|Source audit above. VenueMenu has no imports. RaceMeeting reconstruction moved out of the application adapter. Check Swift runtime support after access|
|2 Content|Exported stable existing site and layout keys with 192-point display outlines. Portable smoke verifies key coverage and loads eight meshes and a base atlas. Still need versioned rig, clips, cosmetics, material, sound and entitlement packages|
|3 Simulation|40 host comparisons using native and portable vectors. Maximum numeric difference 0.0000485. Add longer replay, contact and tyre traces before migration|
|4 Race administration|21 intermediate checkpoints reproduced per vector build, including qualifying, incomplete fields, points and grids. Validate complete live events, interrupted writes and save upgrades next|
|5 UI|VenueMenu and VenueMetrics drive a SwiftUI presenter and a Swift-only SVG proof. Compare screenshots and live interaction on Windows next|
|6 Graphics|CPU scene measurements only. Require a second backend rendering the same course, driver pose, lights and camera with timestamp and memory captures|
|7 Input|Scripted Xbox edge, disconnect, held confirm, layout and filter tests. Prove physical reconnect, sleep, glyphs and remapping on each supported device|
|8 Access|Blocked on owner authorisation and Nintendo approval for Switch 2. See public access gate above|
|9 Tools|After approval, private reproducible build environment and permitted runtime smoke test|
|10 Compile|Link and launch a signed minimal executable on authorised hardware|
|11 Course|Render one representative indoor circuit with correct materials and animation|
|12 Race|Complete a controller-only race with AI, valid timing, results, save and reload|
|13 Parity|Compare all three modes and Garage to the screen register in handheld and docked use|
|14 Performance|Profile sustained play, frame pacing, working set, load time, suspend and resume on hardware against approved budgets|
|15 Distribution|Private compliance checks, rights, commerce, ratings and submission approval|

### Next implementation decisions

Keep the shared reducer and adapt presentation. Native adapters cost least for Apple and preserve accessibility. The vector proof cheaply verifies hierarchy and content but lacks motion, clipping, font metrics and interactive rendering. A retained in-engine widget renderer costs more up front but can batch the same glyph and shape atlas for desktop and handheld and cache static cards. Prototype one interactive Windows strip before expanding. Evaluate licensed middleware only against actual supported targets, text quality, accessibility, frame cost, binary size and maintenance. No SwiftUI assumption outside Apple.

Keep Swift driving, collision response and race logic while deterministic checks pass. If runtime support blocks reuse, compare a bounded race classification kernel behind a fixed-width C interface against the same fixtures before moving physics. Keep hardware input, file I/O, platform identity and purchases outside it. AI, lap validity, replay sampling, animation and inventory still need data-only boundaries. Preserve existing identifiers and introduce versioned aliases before any rename.

Use immutable frame data for camera, visible mesh handles, transforms, skin pose, material and light parameters. Keep resource lifetime, pass scheduling, shader compilation and submission backend-specific. Compare shared material parameters through offline golden scenes with native shaders before adopting shader translation. Preserve Metal quality. Keep one source library and compile per-target texture formats, mesh detail and animation sampling after measuring memory and frame cost. Outlines are disposable UI previews and cannot drive physics. No new ScadBox issue was demonstrated.

### Iteration 149 · gates 3, 4, 5 and 7

[Event review](Validation/Portable/events/README.md). Implemented a portable RaceMeeting.Report derived from recorded finishers, awards, countback and grid rules. Shared typed custom-rule choices drive native Apple views and a controller-operated Windows diagnostic. Native and portable vector executables on the Mac each wrote 21 intermediate snapshots and completed a fresh process restore from the other build. Each remaining round matched the uninterrupted reference across all four presets and three field sizes. Truncated JSON was rejected. This probe covers race administration only. Production saves keep their existing format. Next test interrupted replacement and schema migration, then transfer the same trace across actual operating systems.

The controller probe now navigates from venue to rules, adjusts the draft, reconnects, returns and confirms. Windows hardware, Steam Input, console compilation, graphics and device lifecycle remain open. No authorised Switch 2 environment was available. No changes to access or certification status.

### Iteration 150 · gates 3, 5, 6 and 7

[Portable run and captures](Validation/Portable/trial/README.md). A fixed-step Drive session now emits projected circuit, kart, timing and minimap primitives without SwiftUI, Metal or window handles. The host verified a full lap in two vector modes and exercised the input loop with a scripted adapter. This establishes a small test surface for backend comparisons. Next compare actual GDI output and input latency against this recording and exercise transferable mesh and material submission. No approved Nintendo SDK, target compiler or hardware available here. Gate 8 and all target execution gates remain open.

### After 150 · gates 2, 3 and 6

[Hindmarsh 3D evidence](Validation/Portable/scene/README.md). Two independent authoring builds produced byte-identical EK33 geometry, shaders and reference images. The host consumed the scene outside SwiftUI and Metal, with the portable Drive trace, two camera frames, interpolated hand and wheel geometry, material atlas, environment and static shadow data. This is a bounded backend trial. No GL or Swift availability is assumed on Nintendo. The current 258 MiB scene expands repeated venue objects and five poses per view. Prioritise instancing, shared indices and sparse deformation data before growing the library. Approved target access, compilation, playable race, performance and certification gates remain open.

### Shared race kit · gates 2–7

[Host evidence](Validation/Portable/weekend/README.md). EK34 adds seven numbered three-pose rivals and EKUI carries independent raster components. A Foundation-only assembly now runs the Apple local race clock, AI, contact solver, rolling start, timing tower, order, Sprint scoring and effects mixer through portable state and input actions. Host journeys cover all three modes. The 3D backend and mixer were exercised without SwiftUI at runtime. Remaining platform-independent work includes reducing duplicate vertex storage and replacing source extraction with stable module boundaries. No approved Switch 2 SDK, target compiler or hardware was available. Gate 8 and all target-dependent gates remain open.

### Indoor catalogue and wardrobe • gates 2, 3, 5, 6 and 7

[Host evidence](Validation/Portable/catalogue/README.md). Runtime content now separates shared kart and texture resources, EKW2 venue meshes and shadows, studio geometry and independently replaceable garment, body and helmet vertex streams. The Mac author verifies reconstructed kit geometry before writing the streams. Host tests loaded 18 worlds and drove each layout in both vector paths. VenueMenu, PadDirection and the Garage actions run independently of SwiftUI. Next reduce repeated vertices across steering poses and measure peak residency on a native graphics backend. Gate 8 still requires authorised access. No Nintendo toolchain, API, compilation, execution or distribution result is implied.

## Local 152 · shared host checks

[Evidence](Validation/Portable/unified/README.md) advances gates 2–5 and 7. Authoring now generates the catalogue alongside the scene from the same circuit factory used at runtime. Both vector paths completed all 18 layouts. The portable menu uses shared setup fields and baked Apple choice tiles. Scripted actions exercised timed Quick Race and both reverse-grid Sprint weekend heats through the shared race clock. Full qualifying presentation, physical input, responsive layouts and native graphics remain open. Gate 8 is still blocked on authorised access. No target build or hardware result.
