# Windows and Steam · 31 December 2026

## 161 · Garage paint and confirmation

Re-bake the Scene directory before running the updated adapter. Wardrobe exports paint-v1.json and paint-v1.bin with the ten-pose EKP meshes. The binary stores additive RGB changes relative to the kit, including mixed Prism ink. Only changed components are copied and uploaded. Keys use StudioFlow part IDs and ClubColour raw values. Only paints unlocked at zero stamps without a purchase are offered. New geometry must pass the mixed-colour comparison before staging. Measure memory and swap timing on Windows and extend earned colours when ownership is available.

## 155 · event formats

[Host validation](Validation/Portable/rounds/README.md) replaces earlier Sprint-only restrictions. Check all four presets in the native Windows build, including restoring a timed final after qualifying and a double-points final after two heats. Check controller-only navigation, saved options, genuine process restart and driver performance. No Steam or native Windows sign-off.

## Indoor catalogue and Garage

[Validation and staging](Validation/Portable/catalogue/README.md). Play.cmd now stages all 16 offline venues with 18 drivable layouts through the Mac authoring script. Shared world loading, per-part replacement, number glyphs, an inspection stage, preview and equip flow and controller repeat are integrated. Next validate native WGL device memory during repeated switches, saved preferences across process launches, eight-kart racing, physical controller reconnection and audio before Steam testing.


## Build 130 · simulation, indexed content and controller input

Native and portable vector paths agree within 0.001 across 40 Mac runs including Holden Hill, Kingston, the offline study and outdoor fixtures. Next run the same inputs on Windows and compare telemetry before input, renderer and audio sign-off. Keep [Steam build and store review](https://partner.steamgames.com/doc/store/releasing) separate from Apple packaging.

**Milestone 1 in progress.** No Windows installation, runtime, Windows GPU or Steam licence environment tested. Apple release gates remain independent.

## Windows 11 VM on Apple silicon

Use a local Windows 11 Arm guest as the first integration host. A VM is useful for the toolchain, content loading, repeat behaviour and input routing. Record guest architecture, Swift target triple, emulation state and graphics adapter. Keep a separate native x64 PC gate for Steam, GPU performance, controller latency and builds. See [Microsoft’s emulation overview](https://learn.microsoft.com/en-us/windows/arm/apps-on-arm-x86-emulation).

* On Mac run `bash Tools/Windows/stage-vm.sh`. Copy the folder `.build/Windows-Check` to the guest desktop. The folder contains source, the current Mac telemetry reference, eight meshes and a base atlas. Never share the full home directory or sign-in material with the guest.
* In Windows install [Swift and the required Windows SDK and C++ components](https://www.swift.org/install/windows/winget/). Confirm the controller appears in Windows Game Controllers (`joy.cpl`). If it stays paired to macOS, verify the VM's device routing or attach through supported USB passthrough. Avoid simultaneous native and Steam Input mappings.
* Open `Check.cmd` inside that folder. Choose the controller check when the pad is available. The script invokes the Windows compiler in the guest and removes the temporary test executable on exit. On managed machines use an approved PowerShell environment. Record compiler version, maximum deviation, controller prompts and any errors.
* The [XInput adapter](Tools/Windows/XInput/EmuXInput.h) reads [XInputGetState](https://learn.microsoft.com/en-us/windows/win32/api/xinput/nf-xinput-xinputgetstate) and maps [buttons and axes](https://learn.microsoft.com/en-us/windows/win32/api/xinput/ns-xinput-xinput_gamepad) to the shared PadState and PadDirection. The optional two-minute input check requires fresh presses and releases. Disconnect part way and verify that it waits for reconnection. No rumble or account access.
* Host evidence only. The staged portable sources compiled on Mac and matched all 40 rows within 0.0000485. A Mac test double for the C API exercised all 11 input steps with a disconnect. Windows headers, import library, command launcher, PowerShell, native controller and VM remain unverified. No Windows game executable yet.

## Simulation first

1. On Mac run `bash Tools/Windows/compare.sh`. It compiles RacingCore, the shared AKM1 decoder and [smoke runner](Tools/Windows/Smoke.swift) twice, using native simd and PORTABLE_VECTORS. It checks eight real meshes, base atlas size, qualifying, grids and points. The 18 offline indoor layouts including the study and two outdoor fixtures each run 240 ticks with stick and direct steering. No HID or full laps. The first 16 rows match the earlier harness on the same code. Maximum absolute native versus portable difference was 0.0000485.
2. On a clean x64 runner install [Swift for Windows](https://www.swift.org/install/windows/) and prerequisites. Copy `.build/vector-parity/native.txt` from the same Mac revision and run `.\Tools\Windows\Smoke.ps1 -Reference .\native.txt` from the repository root. Record OS, compiler, stdout and stderr. Rows give route index in source order, stick flag, length, peak and final m/s and final x/y metres. Require same scenarios and numeric error at most 0.001. Omitting the reference runs local assertions only. Repeat clean builds before adding CI.
3. Confirm mesh uploads, surface channels and terrain loading with explicit paths on Windows. Measure staging memory and reject corrupt content. Split event state, traffic, timing, save schema and replay from Apex where Apple imports block reuse. Keep this work independent of [future Nintendo access](NINTENDO_ROADMAP.md).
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

### Iteration 148 · venue and race administration probe

Run `EMU_VENUE_PROOF=.build/proof bash Tools/Windows/stage-vm.sh` on the Mac to regenerate the staged test kit and static SVGs. Compare the [small proof](Validation/Portable/review/picker-portable-568.jpg) with the [Apple size fixture](Validation/Portable/review/picker-picker-568.jpg). The optional environment variable also works with the Windows smoke executable. The shipping catalogue and outlines come from Tools/Validation/ParityReview.swift. Regenerate both together and compare to Validation/Portable before staging. No new driving geometry.

Check.cmd invokes the portable-vector build with the asset root and reference telemetry. Controller mode adds an interactive XInput venue chooser after the mapping probe. Release controls on entry or reconnection, use the D-pad to browse and Up to access alternate layouts or filters. A confirms, B returns. The live output is text. SVG generation is an offline proof. Mac exercised synthetic input only. Require an actual Windows compiler run, D-pad and stick capture, physical disconnect and selection before accepting the adapter. Next use the same action trace with Steam Input enabled and disabled, verifying one event per press and preserved selection across overlay focus changes. Steam integration and distribution remain pending.

### Iteration 149 · event runtime

Smoke.ps1 runs separate save and resume processes with a unique temporary file. compare.sh also transfers checkpoints in both directions between vector builds. The interactive Xbox path now continues after circuit selection. Release the controls, move vertically between custom rules, change via left/right or A, use B to revisit the circuit and select Done to finish. The text preview updates schedule and points. Synthetic host tests cover held confirm, disconnect, draft retention, Back and Done. This does not launch a Windows race. Run Check.cmd and repeat with Steam Input on and off before claiming Windows acceptance. See [probe results](Validation/Portable/events/portable.txt).

### Iteration 150 · interactive trial

[Setup, controls and evidence](Validation/Portable/trial/README.md). Play.cmd builds and launches the Hindmarsh time trial in a resizable Win32 window with buffered GDI drawing and keyboard or XInput controls. Check.cmd retains the separate diagnostics. Both paths are staged as source. The Mac scripted adapter verified the Swift loop. Native compilation and play remain the next gate, followed by connecting the venue picker, validating Steam Input and bringing up 3D presentation.

### After 150 · 3D driving trial

[3D validation](Validation/Portable/scene/README.md) · [Kit controls](Tools/Windows/Readme.txt)

Play.cmd now enters a 3D Hindmarsh Time Trial. WGL requests double buffering and depth, then loads OpenGL 3.3 calls from the installed driver. The GDI surface only carries the HUD. The former overhead drawing remains available for diagnostics. The shared GL renderer runs on a Mac offscreen ES context. Choosing OpenGL for this iteration let us execute the camera, material, visibility, animation and resolve passes before obtaining a Windows host. This does not settle the production backend choice.

Pending native gate for milestones 4 and 5 above. Compile in a clean Windows environment, record the console driver string and swap timings, compare both grid views, complete a lap, exercise focus, resize, Xbox and disconnect, then repeat under Steam Input. The temporary toolchain build in Play.cmd is for developers. Packaging a signed standalone player remains open.

### Interactive Hindmarsh race kit after 150

[Evidence and commands](Validation/Portable/weekend/README.md). Play.cmd now starts in a 3D menu. The Swift overlay replaces GDI text. Keyboard and XInput feed the same setup, pause, race, classification and Sprint standings state. The Windows sink queues four reusable 512-frame stereo buffers. Check.cmd also runs automated driving journeys. Windows compilation and execution are still open.

Next run the staged kit on a clean Windows machine. Capture compile output, GL driver and swap timings, check held controls on resume, confirm gap-free waveOut playback under load and test saved audio settings after relaunch. Compare the same grid cameras with the Mac reference files before enabling more venues and garage content.

## Local 152 · timed races and content

[Offscreen comparisons and tests](Validation/Portable/unified/README.md). Rebuild the source kit and EKU2 menu atlas together. The stage now exports current catalogue data with the scene and tests the actual packaged files. Quick Race and two-heat Sprint share length bounds and clock presentation with Apple. Next run Check.cmd and Play.cmd on Windows, compare the same setup and final lap, verify reconnect and audio, then close the live kart preview, settings, qualifying and responsive overlay gaps. Steam remains unvalidated.
