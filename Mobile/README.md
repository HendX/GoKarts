# Apple device builds

## Apple TV review · build 105

Run `bash Mobile/generate.sh` before opening KartTV.xcodeproj on a clean checkout. XcodeGen creates both projects and the TV icon layers and Top Shelf catalog under .build. Use `bash Mobile/verify.sh` for all four SDK link and staging checks. The simulator packages need a working simulator service. Device archives are unsigned local test inputs. Configure signing in Xcode for device work.

The TV menu uses native focus and Back. An extended controller is required to race. Test the remote before connecting a pad, then all three modes, custom rules, studio and settings. Disconnect during acceleration. Require a pause, neutral controls and deliberate resume. Verify remote focus does not steal steering. Check TV safe areas and readable prompts at 1080p and 4K. Inspect audio over HDMI and interruption recovery. Measure median and slow frames, memory, heat and input latency on real hardware. Internal width caps are 1152 at 30 fps, 1600 or 1920 at 60 fps. These are targets independent of output resolution. HDR is unverified.

TV ghosts are purgeable. Small records, progress and identity are local. Monitor defaults size against [Apple's limit](https://developer.apple.com/documentation/foundation/userdefaults/sizelimitexceedednotification?language=objc). No cloud recovery or downloadable course delivery is promised. Check [universal purchase](https://developer.apple.com/help/glossary/universal-purchase) in one app record, [restoration](https://developer.apple.com/documentation/storekit/appstore/sync%28%29) and sandbox ownership before enabling commerce. Review [controller guidance](https://developer.apple.com/design/human-interface-guidelines/game-controls) and test device-specific symbols.

Provisional TV listing copy — Race electric karts on Australian indoor circuits. Chase a personal best, start a quick race or compete for points across a race event. Game controller required for driving.

## Earlier phone and tablet notes

Open the profile icon or press Y on the grid. In Driver studio use the D-pad vertically to change parts and horizontally to change colour. Bumpers adjust the number, X switches view, A equips and B cancels. Use touch for name and store. [Validation gates](../Validation/Consumer/README.md).

Pause to select speed units, impact level, cockpit movement or camera. The view and units persist across launches.

Build 103 targets landscape on iPhone and iPad with iOS or iPadOS 17 and later. The Xcode app and Mac Swift package use the same RacingCore, circuit assets, kart models, Metal shaders, rival drivers, timing, telemetry sound synthesis and circuit admission data. The mobile interface starts a solo time trial or lap race with the recommended kart and standard direction. There are three AI rivals, Club through Pro, and 1–12 laps. Stored times are local. Mac wheel setup, full garage, weather settings and replay tools are outside this first mobile build.

## Run on hardware

1. Open [KartMobile.xcodeproj](../KartMobile.xcodeproj) in Xcode. Select the **KartMobile** scheme and connect an iPhone or iPad.
2. Set the app target's Signing & Capabilities team. The local identifier is `local.apex.kartlab`. Choose the final identifier before distributing.
3. Choose the attached device and Run. Use the Xcode scheme for signing and archiving. The unsigned device zip is a build diagnostic. It has no provisioning profile.

For a booted Apple Silicon Simulator, unzip the Simulator zip and drag the extracted app into Simulator. The simulator and device binaries target different platforms. A simulator cannot establish physical input latency or thermal performance.

## Controls

Choose a state or all states, a layout and an event. Touch anywhere on the steering strip and move horizontally from that point. Pause to change steering travel, switch hands or select Battery, Standard or Detail graphics. Release to centre. Hold Gas or Brake and slide down to ease off. Tap the camera to switch between chase and driver. Pause for restart, driving line, sound and exit. A time trial has an automatic rolling approach. Take control at green.

With an extended gamepad use D-pad up/down for circuits, left/right for event, shoulder buttons for laps, X for difficulty and A to start. Steer with the left stick and use the triggers. Y changes camera. Menu pauses. A resumes or restarts at the finish, B exits the paused or finished session and X restarts. A hardware keyboard can drive using arrow keys.

## Developer workflow

The generated Xcode project is included. Regenerate with `bash Mobile/generate.sh` using XcodeGen after editing Mobile/project.yml, Mobile/shared.txt or adding Swift files. Use the Xcode project to build mobile, and the existing Swift package for Mac. The shared file list excludes the Mac window, USB and multiplayer implementations.

For SDK diagnostics without Xcode's build service run `bash Mobile/cross-check.sh iphonesimulator` then `bash Mobile/stage.sh iphonesimulator`. For a device link check substitute `iphoneos` in both commands. These scripts require Xcode, the Metal toolchain and Python 3. They compile and assemble local bundles only. The Xcode archive, team signing and device tests are separate release gates.

[Validation and open issues](../Validation/Release/README.md)
