# 0.41.0 (95) · 30 December 2026

**Local release candidate. Device acceptance pending.** [Build and controls](../../Mobile/README.md)

## Build evidence

* Apple Silicon macOS 14+ app packaged. Strict ad hoc signature verification passed after extraction. P1 checks matched before and after packaging. Distribution signing and notarisation remain open.
* Compiled and linked optimised arm64 Swift, Optics and separate Metal libraries with the iPhoneOS and iPhoneSimulator 27.3 SDKs. Checked both extracted bundles with vtool for platform and 17.0 minimum, plus icons, assets, notices, terrain and shaders. Simulator signature verified. Device binary is unsigned.
* CoreSimulatorService refused the connection and xcodebuild aborted before building here. Used the direct compiler path documented in Mobile, with Swift macro sandboxing disabled for this restricted build host. Project and plist syntax passed. Xcode scheme build, archive, install and launch remain unverified. No mobile frames, mobile benchmarks or physical input tests.

## Host checks

Release XCTest ran 420 tests with 417 passes, three skips and zero failures in 82.5 s. No UDP loopback bind, Metal device or window server. The circuit protocol suite passed 12 tests and the research and registry checks passed. Canberra corner timings, stick and rig control CSVs matched saved baselines byte for byte. These are control regressions only. Wheel feel and controller enjoyment remain open.

Mac SwiftUI offscreen shipping menu at 1000×700 and 3840×2160. The review executable uses a development build label. Both home screens showed Time Trial, Race and Settings. The wider capture run terminated partway through track selection. Full navigation and television viewing distance remain untested.

![Mac home at two review sizes](home.jpg)

## Route stress test

After release tests run `bash Tools/Validation/run.sh MobileReview 0.55`. Repeat with 0.60 and 0.75. Each row builds the normal direction and recommended kart, advances a four-second trial and tries a one-lap Club race against three rivals. Factors scale the test driver's target speed only. The test runs SoloRun on Mac, with 60 Hz updates and 120 Hz simulation. Impact counts matter. A finish can include collisions.

* [0.55](run55.csv) finished all 14 selections including the Drift City study. [0.60](run60.csv) missed Nuriootpa. [0.75](run75.csv) also missed Auscarts and Bend Sprint. Investigate path following and recovery before interpreting this as an AI or player failure.
* Compare [prior 0.60](before60.csv) and [prior 0.75](before75.csv). Only Nuriootpa changed. The old 31.19 s result crossed from station 377.71 to 111.30 on a 502 m loop in under 8 cm of actual travel. The 55.95 s result crossed over 9.4 m laterally from centre on an 8 m stripe. Both invalid finishes are rejected. Regression cases in ShippingTests.
* Static mesh vertex subtotal 9–135 MiB, highest at Port Elliot, followed by Nuriootpa at 86 MiB. Excludes other meshes, textures, upload copies and system overhead. Measure peak resident and GPU memory independently.

## Release gates

1. Team sign and run on a small iPhone and an iPad in both landscape orientations. Check safe areas, simultaneous steering and pedals, trigger travel, gamepad disconnect, audio interruption, background, resume and touch cancellation.
2. Drive P1 and Canberra trials, then a Nuriootpa race. Check stripe, best time persistence, finish, restart, cancel loading and return. Repeat Port Elliot loads with Instruments for memory, frame pacing and heat. Inspect both cameras and Metal validation output.
3. Confirm Mac cold launch, old saves, disabled invites, 4K navigation, Xbox and R3 on hardware. Review privacy declarations, content rights, distribution identifiers and signed archive validation before release.
