# Apple device builds

Open `KartMobile.xcodeproj` in Xcode 27. The native JSON project in `project.xcproj` is the source of truth for KartMac, KartMobile and KartTV. Each app links its own platform build of the shared RacingCore module. There is no XcodeGen step.

For a Mac archive choose **KartMac** and **Any Mac** and use **Product → Archive**. Confirm the team and bundle identifier in Signing & Capabilities and review the version and build in the app target’s General tab before distribution. Archive uses the consumer catalogue and targets Apple silicon only (arm64). The standalone build script continues to use its local bundle identifier.

## Unsigned Xcode validation

Run `bash Mobile/generate.sh` after checkout to generate TV artwork. Check project membership with `python3 -B Tools/Validation/apple_resources.py`. From the repository root, build one arm64 destination or all five.

```sh
for sdk in macosx iphoneos iphonesimulator appletvos appletvsimulator; do
    bash Mobile/native-check.sh "$sdk" || exit 1
done
```

The script resolves the installed Metal toolchain using the selected Xcode, registers it for the child process and gives Metal a writable module cache. It runs native compile, catalog, resource and link phases and checks the packaged renderer assets in `.build/native-<sdk>`. No project or global toolchain settings change. If SDK lookup itself fails, install the matching Metal component in Xcode. On a restricted build host that denies nested Swift macro sandbox creation, use `EMU_RESTRICTED_HOST=1` only for trusted project sources. Leave this option off for ordinary builds.

Passing these checks establishes compilation and packaging only. Simulator launch requires CoreSimulator. Device installation, signing and archive validation remain separate.

## TestFlight builds

Keep the shared project setting MARKETING_VERSION at 1.0 throughout this release cycle. Before a fresh upload, check the latest uploaded build for that platform and increase **Build** in the app target’s General tab. Alternatively run `python3 Tools/Validation/apple_version.py --bump KartMac`, substituting KartMobile for iPhone and iPad or KartTV for Apple TV. Archive after incrementing. Commit the updated project. Local builds and archive retries do not change the counters. The numbered Mac playtest remains separate.

## Shared indoor catalogue

KartMac, KartMobile and KartTV use OfflineCircuits for single-player venue order. All three modes offer 16 tiles and 18 layouts including the Elizabeth South offline study. Moore Park has three fixed configurations. The 12 additional offline layouts do not grant online access or change the five mastery routes. Use a normal build to test these venues.

On a landscape phone, select Elizabeth South and scroll both ways. Check that the strip fills the display under the side insets, with full access to both end tiles. The back button, venue, Select and map stay inside the safe area. Check both orientations.

### Separate preview storage

After cross-checking an SDK, use `bash Mobile/stage.sh iphonesimulator --indoor-preview` or substitute appletvsimulator, iphoneos or appletvos. The default still stages the consumer build. verify.sh stages both for each SDK. Preview requires both the local.apex.kartlab.indoorpreview identifier and the EmuInternalCircuitReview boolean. Signing with another identifier falls back to consumer admission. Keep these review packages out of distribution.

On both iOS and TV, open Time Trial, Quick Race and Race Event from the home menu. Each should open the circuit strip first, focused on the last confirmed venue. Check that moving left/right previews without saving, Back returns to the mode and Select opens setup. Check alternate layouts under Layout where available. Reopen Circuit from setup and cancel to keep the selected layout. Back from setup returns to the strip. Verify compact phone map legibility, TV focus restoration, Reduce Motion and suspension after each result. The grey outlines show where pits appear on the supplied diagrams. They are closed.

## Starting lights

On iPhone, iPad and Apple TV check Time Trial, Quick Race and qualifying. Count three, two, then one red lamp in the HUD. The panel should clear when player control starts, even if the track gantry remains visible. Pause during the countdown, resume and then restart. Check the next event round starts with three lamps again. The hosted regression in GridLaunchTests keeps the same view mounted through release and checks the displayed lamps against elapsed time.

## Apple TV review

On a physical Apple TV, run KartTV in Debug and filter Xcode’s console for `[Drive]`. Device Debug builds use optimised Swift and C++ with logging enabled. Simulator Debug retains unoptimised code and cannot report actual presentation timing. Capture at least 20 seconds in a race. Record the camera and when a hitch occurred alongside the initial circuit, input and graphics lines and the five-second summaries. Compare submitted and presented FPS, gaps longer than 1.5 target frames, sample-to-display time, drawable wait, simulation, scene preparation, encoding, thermal state and GPU median/p95. Sample-to-display starts when the game samples controls and excludes wireless input and television processing. The TV drawable wait runs on the main thread. The HUD updates at about 30 Hz with immediate starting-light changes, independently of the 3D frame target.


Before the first KartTV build on a clean checkout, run `bash Mobile/generate.sh` to prepare the icon layers and Top Shelf catalogue in the ignored Mobile/Resources/TVAssets.xcassets directory. This only generates artwork. Use `bash Mobile/verify.sh` for the four mobile SDK link and staging checks. The simulator packages require a working simulator service.

The TV menu uses native focus and Back. Driving accepts an extended gamepad or an upright Siri Remote. With both paired, Settings → Controls → Prefer picks the device at the next start or resume. Disconnecting the driving device must pause, even if the other device is still connected.

Remote playtest — Hold the remote pointing at the TV with its buttons facing up. On a motion-capable [first-generation Siri Remote](https://developer.apple.com/documentation/gamecontroller/gcproductcategorysiriremote1stgen), lower one edge to steer in that direction. Check centre, light corrections, full lock near 30 degrees and coasting while turning. Settings → Controls → Remote steering can switch back to touch. Without motion sensors, slide horizontally from any starting point or hold a directional click for progressively more steering. Check the steering mode in the initial Debug trace. Throttle comes on automatically at green. Hold centre to coast and Play/Pause to brake. After stopping, release then press Play/Pause again within 0.4 seconds to reverse. Press Back once during the countdown and again in a separate run while steering. Each press should open Pause and keep the game in the foreground. Debug prints `[Drive] Back → paused` once per pause via Back. Press Back from Pause to resume and repeat after restarting. Check that Play/Pause still brakes. Check that outer-ring steering leaves throttle on and that the selection click cannot trigger early throttle. Check the [remote profiles](https://developer.apple.com/documentation/bundleresources/information-property-list/gcsupportedgamecontrollers) with both a touch-only remote and a clickpad remote, including click-only mode. Physical input routing and handling feel still need hardware testing.

Test the remote before connecting a pad, then all three modes, custom rules, studio and settings. Disconnect during acceleration. Require a pause, neutral controls and deliberate resume. Verify remote focus does not steal steering. Check TV safe areas and readable prompts at 1080p and 4K. Inspect audio over HDMI and interruption recovery. Measure median and slow frames, memory, heat and input latency on real hardware. On a 16:9 TV, Standard starts at 1440×810 and targets 60 fps. Its adaptive scene widths are 1088, 1280, 1440, 1600, 1760 and 1920. Detail starts at 1920×1080 with higher scenery and shadow settings. Both use up to a 1920×1080 Metal output even on a 4K television. The SwiftUI HUD is independent. Battery and thermal or memory fallback retain the 1152-wide output cap at 30 fps. Compare the same race camera and circuit in Standard and Detail. In the Debug trace, the dimensions before the arrow describe the 3D scene and those after it describe the drawable. Check for frame gaps during resolution changes. HDR is unverified.

TV ghosts are purgeable. Small records, progress and identity are local. Monitor defaults size against [Apple's limit](https://developer.apple.com/documentation/foundation/userdefaults/sizelimitexceedednotification?language=objc). No cloud recovery or downloadable course delivery is promised. Check [universal purchase](https://developer.apple.com/help/glossary/universal-purchase) in one app record, [restoration](https://developer.apple.com/documentation/storekit/appstore/sync%28%29) and sandbox ownership before enabling commerce. Review [controller guidance](https://developer.apple.com/design/human-interface-guidelines/game-controls) and test device-specific symbols.

Provisional TV listing copy — Race electric karts on Australian indoor circuits. Chase a personal best, start a quick race or compete for points across a race event. Drive with the Siri Remote or a compatible gamepad.

## Earlier phone and tablet notes

Open Garage from the main menu. On iPhone and iPad tap a category, then a part and an item. Drag the preview to rotate. Equip look saves the draft. With a gamepad try LB/RB for category, D-pad for part, A to browse and select, B to undo and X to rotate. Verify the native tvOS focus route separately. [Validation gates](../Validation/Consumer/README.md).

Open Settings from the grid or pause screen. Controls separates touch steering from gamepad response. Audio adjusts the kart, opponents and race cues. Assists sets the racing line. Display includes speed units, camera, graphics and cockpit motion.

Build 103 targets landscape on iPhone and iPad with iOS or iPadOS 17 and later. The Xcode app and Mac Swift package use the same RacingCore, circuit assets, kart models, Metal shaders, rival drivers, timing, telemetry sound synthesis and circuit admission data. The mobile interface starts a solo time trial or lap race with the recommended kart and standard direction. There are three AI rivals, Club through Pro, and 1–12 laps. Stored times are local. Mac wheel setup, full garage, weather settings and replay tools are outside this first mobile build.

## Run on hardware

1. Open [KartMobile.xcodeproj](../KartMobile.xcodeproj) in Xcode. Select **KartMac** for My Mac, **KartMobile** for iPhone or iPad, or **KartTV** for Apple TV.
2. In Signing & Capabilities select the team on each app target you plan to run. All three use automatic signing. The local identifier is `local.apex.kartlab`. Choose the final identifier before distributing.
3. Choose the attached device and Run. Use the Xcode scheme for signing and archiving. The unsigned device zip is a build diagnostic. It has no provisioning profile.

For a booted Apple Silicon Simulator, unzip the Simulator zip and drag the extracted app into Simulator. The simulator and device binaries target different platforms. A simulator cannot establish physical input latency or thermal performance.

## Controls

For iPhone and iPad playtests, Run on a physical device uses optimised Swift and C++ even in Debug. This can limit variable inspection. Simulator Debug keeps optimisation off. Standard targets 60 fps and starts at up to 1440 pixels across the scene. It can reach 1600 after 180 consecutive frames in six low-load windows. Two consecutive 30-frame windows averaging over 14 ms or with at least three late GPU frames trigger a reduction. Severe overload triggers it in one window. Recovery estimates pixel cost at the next level and requires six windows below 13.5 ms projected, each with at most one late frame. The two lowest Standard widths at full output are 1088 and 1184. Detail starts at up to 1920. Sustained GPU load reduces scene resolution while leaving the interface alone. Battery and thermal fallback still target 30 fps.

Check a clean launch after green. The lower 58% of the pedal half is split into two equal touch zones, accelerator outside and brake inside. Press anywhere in either zone for full pressure. Slide down to ease off, up to restore pressure and lift for zero. Start a drag anywhere on the steering half except Pause and Camera. Cross the midline while holding gas, then lift and touch down somewhere else. The new contact should start centred without disturbing the pedal. Drag beyond full lock, then reverse a few points while increasing throttle. Check that the wheel starts unwinding immediately. Release, interrupt and resume. Test both hand layouts. In Debug, `[Launch]` marks the entitlement check and showroom preparation. If a concurrency warning appears, keep the surrounding messages and any Xcode runtime issue backtrace. For the race, filter Xcode console output for `[Drive]`. When presentation gaps exceed 1.5 frames, the worst gap includes the frame interval, drawable wait and handoff measured for that same frame. Other maxima in a summary may come from different frames. Every five seconds the trace reports submitted and presented FPS, longest submission and display intervals, missed drawables, long stalls, thermal state and average/peak timings for drawable acquisition, main-thread handoff, simulation, scene and audio preparation, and Metal encoding. On iOS, drawable acquisition runs on a serial worker. The busy counter records display ticks skipped while a request is outstanding. Check it alongside presented FPS and touch delivery. Verify that pausing, resuming, resizing and restarting during heavy scenes never show a stale frame or leave the screen frozen. GPU median and p95 cover the most recent 120 samples at the current render size. GAS and BRAKE trace touch-down. STEER traces the first horizontal movement per gesture. Delivery measures the touch timestamp to the UIKit callback. Sample wait measures the delay until the game reads input. The trace includes the axis value and time to presentation of that frame when available. Start lights and neutral samples are labelled. A gesture swallowed entirely by the system has no touch callback. Presentation timing excludes panel response and does not imply visible kart movement during staging. Compare the same course, camera, field and thermal state. Simulator results cannot validate device latency.

Choose a venue, a layout and an event. Touch anywhere on the steering half and move horizontally from that point. Pause to change steering travel, switch hands or select Battery, Standard or Detail graphics. Release to centre. Hold Gas or Brake and slide down to ease off. Tap the camera to switch between chase and driver. Pause for restart, driving line, sound and exit. A time trial has an automatic rolling approach. Take control at green.

On iPhone and iPad, use the D-pad or left stick up/down to focus a row and left/right to adjust it. A opens the circuit strip. Use left/right to preview, Up for alternate layouts, A to select and B to cancel. From Start, move up to adjust setup. In Custom, switch Edit between Race settings and Event rules. In race setup the shoulders adjust distance and X changes difficulty. Steer with the left stick and use the triggers. Y changes camera. Menu pauses. A resumes or restarts at the finish, B exits the paused or finished session and X restarts. A hardware keyboard can drive using arrow keys.

### Shared race HUD

KartTV and KartMobile share the Mac race header, sector timing, instruments and map. TV uses the large HUD scale inside the safe area. On phones and tablets the map sits under timing and the speedometer stays above the controls. Compare the touch wheel to the fitted cockpit rim for all four styles. Check a completed lap with all sector values and a delta on the smallest phone. Pause and check the Time Trial personal best, last lap and best sectors. Test both steering hands. On hardware, complete a clean Time Trial lap and check the next lap for S1–S3 colours, split differences and live delta. Start Quick Race and a timed qualifying round. Check that the central lights give way to lap count or time remaining, the map shows traffic and the speed and pedal strips stay visible at the bottom.

The tvOS 17 device executable linked and the simulator sources type-checked. Canberra HUD previews at 1920×1080 used a Mac SwiftUI host and software scene preview. Television overscan, legibility and frame pacing still need device confirmation.

## Developer workflow

Edit targets, signing and file membership directly in Xcode. Use direct checkout-relative references. Use physical parents and synchronised folders. Mobile/Sources contains Swift, Mobile/Configuration the plists and Mobile/Resources the catalogues and privacy manifest. Shell scripts and documentation stay outside the navigator. Sources/Apex holds shared and Mac Swift, Shaders and Baked assets. Check the membership exceptions before adding platform-specific code. From the repository root run `bash Mobile/generate.sh` to prepare TV artwork, then `python3 -B Tools/Validation/apple_resources.py`. Inspect a target with `python3 -B Tools/Validation/apple_sources.py KartTV`. The standalone SDK checks read Swift membership from the native project and skip asset catalog compilation and signing. KartMac uses the full Apex source tree, the shared Optics library sources and Xcode’s default Metal library. Continue using `./build.sh playtest` for numbered local Mac tests with local playtest storage.

For SDK diagnostics without Xcode's build service run `bash Mobile/cross-check.sh iphonesimulator` then `bash Mobile/stage.sh iphonesimulator`. For a device link check substitute `iphoneos` in both commands. These scripts require Xcode, the Metal toolchain and Python 3. They compile and assemble local bundles only. The Xcode archive, team signing and device tests are separate release gates.

[Validation and open issues](../Validation/Release/README.md)

### Apple title screen and home coverage

On Mac, iOS and tvOS, cold launch in light and dark appearance. On Mac also check Space, Return, a click and the controller Menu and A buttons. Hold a button through the transition and verify the main menu stays on screen. Check that LaunchMark on LaunchGreen gives way to The Half Bakery presents with the rising loaf emblem, then dissolves into the green title. The cream kart should approach from the left, countersteer and slide off across the chequered line. Check the tyre squeal follows the slide and fades with the motor. The wordmark should emerge through the smoke. The chequer stripe should keep moving behind the settled title and the prompt arrow should pulse. Check the angled reveal into the menu, including Select and Play/Pause on Apple TV. With Reduce Motion, check for a still title, short dissolve and fixed race view. Check that changing tile focus leaves the camera sequence uninterrupted. In Time Trial setup change traffic and lighting, then relaunch and check the same choices, preview and map. Verify the Assists percentage persists and Off leaves manual lean available. Tap, press Return or use controller confirm during the credit to skip it. Use the same controls on the title to enter the main menu. Check that a held button does not also select a mode. Returning from a race or resuming the app after entering the menu should skip the title. With Reduce Motion enabled the credit should cut directly to the title without the drift or audio. Skip mid-slide and check that the audio stops.
