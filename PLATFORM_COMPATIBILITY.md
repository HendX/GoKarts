# Compatibility matrix · build 105

Deployment targets are build settings. No minimum device has passed sustained play yet.

|Target|Evidence this cycle|Open gate|
|---|---|---|
|Apple Silicon Mac, macOS 14+|arm64 host release build, unpacked signature, P1 benchmarks, XCTest, SwiftUI previews at 1000×700 and 3840×2160|Launch in signed sandbox, Metal draw, window transitions, keyboard, mouse, controller, 4K TV and ultrawide|
|iPhone, iOS 17+, Metal, landscape|arm64 device and Simulator SDK 27.3 links and resource checks only|Small and large phones, both rotations, safe areas, simultaneous touch input, sustained load and suspending|
|iPad, iPadOS 17+, Metal, landscape|Same binary, family 2 in plist, tablet icon|Physical tablet, supported window sizing, graphics settings, controller and keyboard|
|Apple TV, tvOS 17+|Device and simulator SDK links, family 3 packages, layered icon and shelf compiled. Mac layout study only|[TV run sheet](Mobile/README.md), paired controller, interruption, storage, sustained frame pacing and signed device install|
|Windows|Mac portable vectors only|Native executable, graphics, sound and controls|
|Steam|No depot tested|Separate store review, install, overlay and entitlements|
|Xbox extended controller|Host control response and session tests only|Compare Monarto fast corrections and P1 braking, reconnect during play, restore menu focus|
|MOZA R3 on Mac|No physical testing or compatibility promise|Confirm centre and pedal calibration, start at low gain, check force sign, capture output rate, sample age and clipping. Stop if oscillation occurs. Verify pause and focus loss drop force before longer tests.|

No iOS device was exercised. CoreSimulatorService refused connection (61). Xcode generic iOS build exited 134 before compilation. Both SDK builds used the direct compiler fallback described in [mobile setup](Mobile/README.md). The test host had no accessible window server or Metal device. Offscreen SwiftUI images do not establish GPU performance.

## Device run sheet

Record model, OS, build, controls, layout, graphics, minimum frame rate, frame-time distribution, footprint and thermal state. Run P1 and Nuriootpa back to back for 20 minutes. Cycle exit and restart ten times. Test cancelled loading, phone interruption, lock, controller loss, background, return, audio route change and memory warning. Confirm pause clears controls, no uncommanded restart, local records survive relaunch and no continuous memory growth. Check both hand positions and all touch profiles. Inspect driver arms at neutral and both locks. Repeat the other routes before sign-off.

## 30 December 2026 · 0.43.1 (100)

Check driver name keyboard dismissal, number and rear view, locked colour preview, scroll access, controller back and no activation of the underlying screen. Repeat after refund and foregrounding. No physical device or StoreKit session was available.

## 30 December 2026 · 0.44.1 (103)

Mac host CPU captures and tests, both mobile SDKs linked. Simulator refused the connection. Windows unavailable. [Core comparison and Steam gates](WINDOWS_ROADMAP.md).

## [Indoor preview](Validation/IndoorPreview/README.md) · 30 December 2026

Mac local signature and iOS arm64 SDK link passed. Live device performance, touch and controller experience remain open.

### Event Preview
Mac release executable, ad hoc verification and scripted races on the host. iPhone/iPad arm64 minimum iOS 17 linked against SDK 27.3 device and simulator, with Metal library build. No UIKit, graphics performance, thermal, controller or physical device sign-off. Windows portable smoke on Mac only. Steam integration untested.

## Emu Karts preview · 30 December 2026

Mac preview built and ad-hoc signature verified. iOS 17 arm64 device and Simulator SDK links checked with Metal. No phone, tablet, physical controller or TV validation for this preview. [Preview evidence](Validation/Emu/README.md)
