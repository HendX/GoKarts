# Windows and Steam · 30 December 2026

## Build 105 · portable simulation

Native and portable vector paths agree within 0.001 across 16 Mac runs including Holden Hill, Kingston, the offline study and outdoor fixtures. Next run the same inputs on Windows and compare telemetry before input, renderer and audio sign-off. Keep [Steam build and store review](https://partner.steamgames.com/doc/store/releasing) separate from Apple packaging.

**Milestone 1 in progress.** No Windows installation, runtime, Windows GPU or Steam licence environment tested. Apple release gates remain independent.

## Simulation first

RacingCore now conditionally imports Apple's simd module. On other hosts planar operations use Swift SIMD2 and Float arithmetic. Foundation math imports are explicit. Apple targets keep native simd. Run `bash Tools/Windows/compare.sh` on Mac. It compiles the same core twice and checks forward travel, braking, finite poses and centreline seams on Hindmarsh, Canberra, Monarto A and Nuriootpa with stick and direct input flags. [Host baseline](Validation/Presentation/native.txt) and [portable path](Validation/Presentation/portable.txt) columns are route index in that order, stick flag, track length, peak and final m/s, then final x/y metres. Across eight 240-tick runs maximum absolute numeric difference was 0.0000097 against a 0.001 smoke threshold. No HID acquisition or full laps in this test.

2. Install [Swift for Windows](https://www.swift.org/install/windows/) and its build prerequisites on a clean x64 runner. Run [Smoke.ps1](Tools/Windows/Smoke.ps1) in PowerShell, record compiler and OS, compare against host baselines and fix platform differences. The standalone target excludes Apex and the Apple graphics toolchain. Require repeatable clean builds before adding CI.
3. Confirm the four embedded circuits there. Load terrain and mesh data using explicit resources. Check byte layout, alignment, endian conventions, normals, route direction, load failures and memory. Split event state, traffic, timing, save schema and replay from Apex where Apple imports block reuse.
4. Create a Win32 window and GPU swap chain. Prefer a [Direct3D 12](https://learn.microsoft.com/en-us/windows/win32/direct3d12/direct3d-12-graphics) spike for Windows with an isolated native bridge. Compare [Vulkan](https://docs.vulkan.org/guide/latest/what_is_vulkan.html) if another non-Apple platform is needed. Both require shader and resource work. A broader engine migration risks replacing working Metal paths without measured benefit.
5. Render Hindmarsh and one kart. Compare camera matrices, materials, depth, MSAA, lights and frame pacing with Metal. Scene.metal, Lighting.h, MetalRenderer, RenderVisibility and Apple vector layouts require a buffer and binding audit. Prototype one HLSL shader against the same mesh before choosing generated or maintained variants. Keep Apple Metal native.
6–9. Replace GameController acquisition with Windows keyboard and controller events, feed existing controls and run one complete solo race. Port AVFoundation audio output around shared PCM synthesis. Replace AppKit, UIKit, SwiftUI and lifecycle hooks with native host services and responsive game UI. Migrate UserDefaults into versioned per-user records and preserve raw route keys. Compare replays, menus, visibility and accessibility on real hardware.
10–12. Replace IOKit and macOS wheel transport. Test pedal calibration, disconnect, zero torque on focus loss, explicit arming and physical force limits. Require measured timing. Package with runtime dependencies, then verify install and upgrades on clean machines.

## Steam gates 13 and 14

Review [free-to-play](https://partner.steamgames.com/doc/store/freetoplay), [DLC](https://partner.steamgames.com/doc/store/application/dlc) and [microtransaction implementation](https://partner.steamgames.com/doc/features/microtransactions/implementation) before choosing products. Prefer durable DLC for a fixed collection. An in-game checkout requires separate Steam Wallet transaction authorisation, trusted fulfilment, reconciliation and refund testing. No backend credentials in the client. ContentGrant.coast is an internal content key. AppleCatalogue maps the existing StoreKit product. A future Steam adapter must prove its own grants. No cross-store transfer, account linking, price or venue-licence decision.

Use [Steam Input](https://partner.steamgames.com/doc/features/steam_controller) tests for prompts and duplicate input. Define [achievements](https://partner.steamgames.com/doc/features/achievements) from validated clean laps. Scope [Cloud](https://partner.steamgames.com/doc/features/cloud) to versioned progress with conflict handling. Keep hardware settings and grants out. Exercise [depot](https://partner.steamgames.com/doc/store/application/depots) separation, [SteamPipe builds](https://partner.steamgames.com/doc/sdk/uploading), private branch installation, [updates](https://partner.steamgames.com/doc/store/updates), downgrade and ownership loss. Check current [release process](https://partner.steamgames.com/doc/store/releasing), store page and build reviews before authorised launch. No live setup undertaken.

The portable core smoke now exercises reverse grids, points and standings as well as four driving scenarios. Passed with PORTABLE_VECTORS on macOS. Native Windows and Steam runtime remain untested.

### 30 December · Qualifying preview

RacingCore smoke now asserts mixed valid and missing times, the resulting starting grid and final order. Native and PORTABLE_VECTORS both passed on Mac with a maximum numeric gap of 0.0000097 over eight driving runs. Repeat on Windows with Smoke.ps1. No Windows rendering, installer, wheel, purchase or Steam runtime evidence from this run.

### Custom event check

Shared smoke now checks a partial reversal, points-seeded final and double award. Both vector paths passed on Mac with maximum driving difference 0.0000097. Still needs a Windows toolchain and runtime.
