# Platform readiness · local playtest cycle 192

## 192 · Independent scene checks

macOS arm64 ran Studio, the offline SDK, cockpit recordings and the [103-direction comparison](Tracks/README.md). Local Mac playtest 1.0 (192) signed and menu checked. Unsigned Xcode builds passed for macOS, iOS/iPadOS and tvOS device and simulator SDKs. No mobile, TV or simulator execution this cycle. Both vector paths ran on Mac only. Windows, Steam, Android, handhelds and consoles have no new execution or certification evidence. No store or distribution change.

## 191 · Authoring host boundary

Unsigned macOS, iOS and tvOS device and simulator SDK builds passed. Mac playtest 1.0 (191) signature and host menu checked. Mac arm64 authoring kit tested locally with two sandboxed processes. No second-machine, distribution, notarisation, physical mobile, simulator runtime, Windows, Linux, Android or console claims. Portable Swift results below are host comparisons only.

## 190 · Shared scene components

Mac playtest 1.0 (190) passed strict signature verification and host menu capture. Native macOS, iOS device and simulator, tvOS device and simulator SDK builds passed. Mac Metal draw smoke, loopback and second-window tests passed outside the test sandbox. Native and portable Swift vectors ran on Mac. No new mobile or TV execution, Windows, Android, handheld, console, storefront or certification evidence. Production continues to use the existing catalogue.

## 189 · Track documents and Studio

Unsigned arm64 macOS, iOS device, iOS Simulator, tvOS device and tvOS Simulator builds and resource checks passed. Local Mac 1.0 (189) signature verified. CPU scene, driving and authoring tests ran on Mac. No simulator launch, GPU comparison, physical mobile or TV test. Windows vector checks ran on Mac. Android, Steam, handhelds and consoles have no new runtime evidence. No release promotion.

## 188 · Outdoor scene validation

Unsigned macOS, iOS and tvOS device and both mobile simulator SDK builds passed. Verified Mac playtest 1.0 (188). Exercised Studio, CPU rendering and both vector paths on Mac. Metal compiled and GLSL translated. No simulator launch, native Windows or Android run, console test, live GPU, physical device, distribution or certification evidence added.

## 187 · Shared scene and editor checks

Unsigned arm64 macOS, iPhoneOS, AppleTVOS, iOS Simulator and tvOS Simulator builds passed. Local Mac playtest 1.0 (187) signature and menu verified. Mac host Studio and both Swift vector paths exercised. Metal compiled and GLSL translated. No live GPU, simulator, physical mobile/TV, Windows, Android or console execution. Store, distribution and certification status unchanged.

## 186 · Seven independent host comparisons

Unsigned arm64 builds passed for macOS, iPhoneOS, AppleTVOS and both simulator SDKs. Signed local Mac playtest 1.0 (186) verified. Native and portable host vectors passed. No new simulator execution, Windows runtime, mobile hardware, console or store evidence. Production venue selection remains unchanged.

## 185 · Independent scene comparisons

Unsigned macOS, iOS and tvOS builds passed including both simulator SDKs. Mac host release, scene, event and portable vector checks passed. Signed local playtest 1.0 (185). Simulator execution, devices, Windows, other platforms and storefront status unchanged. Client and server production loading remains legacy.

## 184 · Venue data

Mac release tests, CPU inspection, qualifying and vector runs on the host. Unsigned macOS, iPhoneOS, iOS Simulator, Apple TV OS and tvOS Simulator builds passed. Signed local Mac playtest menu shows 1.0 (184). No simulator execution, hardware, Windows, storefront or certification result. The other platform gates below are unchanged. No client or server switches to venue.v4.

## 183 · Infrastructure profile

Release compiled unsigned on arm64 macOS, iOS and tvOS device and simulator SDKs. Seven Apple source and resource tests passed. 81 portable files checked. Mac host CPU preview and simulation only. Metal draw, second-window and local UDP tests skipped for unavailable device, window server and loopback access. No simulator execution, physical devices, Windows, Android, Linux, console or certification evidence added.

## 182 · Catalogue controls

Unsigned Release compilation succeeded on arm64 macOS and iOS/tvOS device and simulator SDKs. Seven resource tests passed. Mac host ran migration comparisons. Eighty portable inputs checked. GPU draw, second window and local UDP tests skipped. No new distribution, device, simulator execution, Windows, Linux, Android or console verification.

## 181 · Track documents

RacingCore compiled in unsigned Release for macOS, iOS and tvOS device and simulator SDKs. Only the Mac developer host exercised JSON, simulation and renderer previews. Windows input membership and vector comparisons are host checks. No new mobile runtime, server, Windows, Android, console, hardware or store evidence.

## 180 · Reorganised project and shared menus

KartMac, KartMobile (iOS/iPadOS) and KartTV compiled and packaged unsigned arm64 Release with the native project. Device and simulator SDKs passed for both mobile targets, version 1.0 build 106. No mobile execution, signing, TestFlight upload or certification. Windows setup and browser ran through the Mac adapter only. Android, Steam, Deck and console gates unchanged.

## 179 · Native Xcode build gate

Unsigned arm64 Release builds passed with packaged default.metallib, HireKart.mesh and Surfaces.rgba on KartMac, KartMobile (iOS device and simulator SDKs covering iPhone/iPad) and KartTV (tvOS device and simulator SDKs). Used Mobile/native-check.sh with EMU_RESTRICTED_HOST=1. This closes the CLI compile blocker on this host. Default launcher discovery, CoreSimulator execution, devices, distribution signing and archives remain separate checks. Portable runtime exercised on Mac only. Windows, Steam, Android and console hardware and certification status unchanged.

## 178 · Validation scope

Mac release tests passed. Clean checkout after TV artwork generation passed project audit and standalone arm64 links for iPhoneOS, iPhoneSimulator, AppleTVOS and AppleTVSimulator. Native iOS simulator scheme build still blocked by Metal tool resolution in XcodeDefault. Standalone checks could use the separate Metal toolchain. No simulator launch, signing or archive evidence from those checks. Windows changes exercised on Mac via portable compilation and baked scenes only. Steam, Android, handheld, TV hardware and console readiness unchanged.

## Validation delta · 177

Signed offline Mac build and main menu label 1.0 (177) verified. Before the compact width refinement the release suite passed 565 tests with three skipped. All 60 targeted release tests passed after refinement. Final SDK links passed for iOS and tvOS device and simulator after restarting checks interrupted by concurrent edits. StageReview is Mac-hosted. TrialAdapter rendered the Windows provisional grid and completed GP, Cup and Custom including restart and checkpoint checks. No native Windows, store, hardware controller, Android, console, GPU performance or certification evidence added.

## Validation delta · 176

Mac release suite rerun passed 565 with three skipped. The first run failed two assertions in one hosted Settings focus test. No fix claimed. Signed playtest menu 1.0 (176). Device and simulator SDK links for iOS and tvOS passed. Mobile and TV screens are host projections. Windows journeys on Mac TrialAdapter finished GP, Cup and Custom including checkpoint and restart checks. No native Windows, Steam, Android, handheld, console, store or certification evidence added.

## Validation delta · 175

Mac release tests ran 565 cases with three skips and zero failures. iOS and tvOS device and simulator links passed. Phone, tablet and TV evidence is Mac-hosted layout projection only. Windows code ran through the Mac TrialAdapter and rendered 18 layouts. Native Windows, Steam, Android and console readiness unchanged. No new hardware, commercial or certification claims.

## Validation delta · 174

Mac signed offline playtest built and version label checked. Release suite ran 562 tests with three skips and zero failures. iOS and tvOS device and simulator SDK links passed. iPhone, iPad and TV execution remains open. Windows journey evidence comes from the Mac adapter. No native Windows, Android, Steam or console run, distribution or certification change.

## Session matrix update · 173

Signed local Mac 1.0 (173), release tests and offscreen renders, iPhone/iPad and tvOS device and simulator SDK links, plus Mac-hosted Windows TrialAdapter journeys only. Apple layout projections omit native focus and device rendering. Windows native, Steam, Android, SteamOS, Switch 2, Xbox and PlayStation remain unverified this cycle. No change to distribution, certification or physical performance status.

Update this matrix every cycle with evidence and unresolved gates. Status applies to the specific environment named. T means tested within the stated scope, I implemented without that runtime test, P partial, L planned, B blocked by a prerequisite. Host tests for shared code never confer T on a target. A tested build does not imply shipping approval.

172 · Signed Mac menu 1.0 (172), mobile and TV device and simulator SDK links. CoreSimulatorService connection invalid, no simulator execution. Touch/pad callbacks on host, TV requested highlights projected only. Portable Mac adapter reloaded 11 wardrobe edits and rendered 18 layouts. No native Windows, store, console, Android or hardware input evidence. Grades unchanged.

171 · Signed Mac playtest, offscreen hosted Garage and four iOS/tvOS SDK links passed. Windows adapter on Mac exercised all eight colour channels, three style selectors and a mixed-kit reload. No native Windows, simulator runtime, hardware input, Android, Steam, console or storefront upgrade. Grades unchanged.

170 · Race Event setup. Mac arm64 playtest signature and menu label verified. iOS and tvOS device and simulator SDK links passed. Phone, tablet and TV images are host projections. Windows presentation and event journeys ran through the Mac adapter only. No new device, performance, store, Android, Steam or console evidence. Matrix grades unchanged.

|Target|Compile|Render|Gameplay|Input|Menus|Audio|Performance|Storage|Commerce and services|Distribution|Certification|
|---|---|---|---|---|---|---|---|---|---|---|---|
|macOS arm64|T|P|P|P|P|P|P|P|P|P|L|
|iPhone|T|I|I|P|P|I|L|I|P|P|L|
|iPad|T|I|I|P|P|I|L|I|P|P|L|
|Apple TV|T|I|I|P|P|I|L|P|P|P|L|
|Windows|B|P|P|P|P|P|L|P|L|L|L|
|Steam on Windows|B|P|P|P|P|P|L|P|L|L|L|
|Android phone|B|L|L|L|L|L|L|L|L|L|L|
|Android tablet|B|L|L|L|L|L|L|L|L|L|L|
|Android handheld|B|L|L|L|L|L|L|L|L|L|L|
|Android TV / Google TV|B|L|L|L|L|L|L|L|L|L|L|
|Steam Deck via Proton|B|L|L|L|L|L|L|L|L|L|L|
|Native SteamOS|B|L|L|L|L|L|L|L|L|L|L|
|Switch 2 handheld|B|L|L|L|L|L|L|L|B|B|B|
|Switch 2 docked|B|L|L|L|L|L|L|L|B|B|B|
|Xbox Series X|B|L|L|L|L|L|L|L|B|B|B|
|Xbox Series S|B|L|L|L|L|L|L|L|B|B|B|
|PlayStation 5|B|L|L|L|L|L|L|L|B|B|B|
|PS5 Pro|B|L|L|L|L|L|L|L|B|B|B|

## Evidence and gates

169 · Mac 551 tests passed, 3 environment skips. iOS and tvOS device and simulator SDK links passed. Reviewed projected controls, not physical taps or TV focus. Windows gameplay adapter on Mac exercised 18 layouts and 15 scripted journeys. One Infield upload plus offscreen capture took 146 ms on the Mac adapter, excluding course preparation and dwell. Measure native Windows frame stalls. No new device, store or console evidence.

168 · 549 Mac tests passed, three environment skips. iOS and tvOS device and simulator SDK links passed. Ten host viewport profiles and four portable browser captures checked. Portable adapter exercised 18 layouts on Mac. Windows hardware, Steam, Android, Deck and console status unchanged. Verify TV focus after scaling and actual phone insets before advancing release status.

167 · Browser. Mac release suite 547 passed, three skipped. Device and simulator links succeeded for iOS and tvOS. 41 host capture pairs passed. Portable journeys exercised the Windows UI on a Mac adapter, including alternate focus and Back. No native Windows, simulator or device run. Android, Steam, handheld and console gates unchanged.

166 · Mac release tests passed 545 with three skips (Metal, UDP, WindowServer). iOS and tvOS device and simulator SDK link checks passed. Two fixed runs across ten viewport configurations matched all 60 title and session states. The [visual matrix](Validation/ScreenTour/index.html) distinguishes Mac previews, mobile projections, portable captures and gaps. No Windows, Android, console, physical input or distribution status change.

165 · Signed Mac playtest 1.0 (165). 543 XCTest passes and three skips (Metal, UDP, WindowServer). Device and simulator SDK links for iOS and tvOS succeeded. Fixed projections and Mac-hosted portable adapter checks only. No native Windows, physical controller, mobile runtime, performance or distribution sign-off.

164 · 542 Mac XCTest passes, three skips (UDP, WindowServer, Metal). All five fleet tests passed separately including the new seat check. iOS and tvOS device and simulator SDK links passed. The Mac portable adapter rendered all 18 layouts, restored the mixed kit and completed GP, Cup and Custom. All eight kits passed colour checks with two cameras and five steering positions. Hardware motion, GPU cost and native Windows validation remain open.

163 · 542 Mac XCTest passes, 3 skips (UDP, window server, Metal). iOS and tvOS device and simulator SDK links passed. The Mac portable adapter rendered 18 layouts and restored number 28 with mixed kit. All eight team kits passed the two-camera, five-steering-position colour checks. No Windows hardware, new console or distribution evidence.

162 · Mac release XCTest passed 541 with 3 skips (Metal, window server and UDP bind). iOS and tvOS device and simulator targets linked. Mac software cockpit checks and shared pit drives passed. The host native and portable runs matched within the existing tolerances over 15 journeys, with a maximum finish difference of 4.197 ms. Both adapters restored 21 checkpoints. Windows hardware and store readiness unchanged.

161 · Signed Mac playtest. Release XCTest passed 540 with 3 skips. Four iOS and tvOS SDK links passed. [Host comparisons](Validation/ScreenTour/README.md) cover lap review and paint choices. Mac native and portable vector paths completed 15 journeys and exchanged 21 checkpoints each way. No native Windows, mobile, TV or console runtime grade change.

160 · Signed local Mac build. 540 XCTest passes, 3 skipped. iOS and tvOS device and simulator targets linked. The Mac portable adapter ran 15 journeys including setup return, grid restoration and mixed-kit checks. [Updated comparisons](Validation/ScreenTour/README.md). No new native mobile, Windows, Steam or console runtime evidence. Grades unchanged.

159 · Signed local Mac playtest, 540 tests passed and 3 skipped. iOS and tvOS device and simulator builds linked. [Host tour](Validation/ScreenTour/README.md) and 15 portable journeys cover presentation and scripted behaviour. No native mobile, TV, Windows or console runtime acceptance. Grades unchanged.

[158 screen tour](Validation/ScreenTour/README.md) adds Mac offscreen evidence, Apple size and source projections, and 15 portable host journeys through Pause → Settings → Back → Resume. Windows menu status stays partial. All native, simulator and commercial grades remain unchanged.

- [158 rival and Garage evidence](Validation/Portable/garage158/README.md) covers the local signed Mac playtest, Apple SDK links and portable head animation on the host. No native Windows, Android or console promotion.

- [157 Customise and steering](Validation/Portable/garage157/README.md) covers Apple SDK links, Mac regressions and offscreen renders. Native device navigation, driving and sustained performance remain open. No target promotion.

- [156 garage and cockpit evidence](Validation/Portable/garage156/README.md) covers the signed local Mac build, four Apple SDK links and portable host runs. No readiness grade changes. Native controller, Metal and Windows checks remain outstanding.

- [155 event journeys](Validation/Portable/rounds/README.md) cover all four presets with portable simulation on macOS, plus Apple regression tests and SDK links. Windows gameplay and menus remain partial pending target execution. No readiness grade change for any device or storefront.

- [Event continuity and portable package](Validation/Portable/event/README.md). Host-only SwiftPM regression runner. No installed Swift cross SDK, adb or sdkmanager in this environment. Android needs a matching [Swift Android SDK and NDK](https://www.swift.org/documentation/articles/swift-sdk-for-android-getting-started.html), ARM64 packaging and an actual runtime. Exercise touch, controller handoff, TV focus and lifecycle separately. Profile memory, driver behaviour, thermals, battery and sustained frame times across GPU families.
- Deck via Proton needs a runnable Windows build and Deck test environment. Native SteamOS needs a Linux compiler/runtime and its own graphics, storage and controller integration. Neither result transfers. Test [Valve compatibility criteria](https://partner.steamgames.com/doc/steamdeck/compat) on hardware.
- [Prior input and build checks](Validation/Portable/controller/README.md) and [prior race comparisons](Validation/Portable/unified/README.md). Mac has local signing, host simulation, scripted input and offscreen UI. Require actual Metal play, audio listening, physical controllers and wheel, save recovery, purchase restoration and signed distribution testing. No shipping clearance.
- Apple mobile T covers only arm64 SDK compile/link on device and simulator SDKs. iPad shares the iOS build. Validate compact touch, tablet windows and paired controller handoff separately. TV requires native focus, remote, TV distance, interruptions and durable storage checks. Packaging and purchase code still require end-to-end tests.
- Windows P describes portable source and host probes only. Steam inherits that source scope, with no tested Steam integration. [Windows gates](WINDOWS_ROADMAP.md) require a Windows development environment, native build, driver, audio and XInput runs, install, then Steam-specific validation.
- Console B requires verified owner access, authorised tools, private service environments and hardware for each family. None were available in this cycle. After access, prove compiler, runtime, redistribution and asset loading first. Then run a representative circuit and a full controller-only session before measuring each hardware profile and reviewing private submission requirements. [Nintendo gates](NINTENDO_ROADMAP.md) remain independent. Desktop Windows and an Xbox controller are not Xbox console evidence.

## Shared implementation and adapter boundaries

|Shared authority|Native boundary and acceptance|
|---|---|
|RacingCore, RaceMeeting, EventTiming and the shared circuit factory|Keep fixed-step gameplay independent of display cadence. Compare deterministic laps, contact traces and checkpoint exchange before accepting any runtime substitution.|
|VenueMenu, RaceSetupField, ControllerInput and shared presentation assets|Map logical actions to active devices and localised glyphs at the edge. Test every mode, Garage, settings, locked previews, pause, results and Back without touch or pointer. Test reconnect and user handoff without accidental confirmation.|
|Authored meshes, camera, materials, lighting intent and animation|Backend owns GPU resources, shader implementation, display and capability queries. Measure memory residency and CPU/GPU frame times per profile. Compare handheld and docked, Series S and X, PS5 and Pro independently. Test 4K TV readability independently of internal resolution. Target 16.67 ms at 60 Hz and 8.33 ms at 120 Hz where sustainable. Record p95/p99 pacing and steering latency before increasing effects.|
|Simulation events, sound mix and feedback intent|Adapters own output devices, haptics, adaptive triggers, wheel and pedal support. Discover capabilities and verify neutral force and silent output on pause, disconnect, focus loss and suspend.|
|Progression, achievement conditions, settings, checkpoint schema, inventory and product keys|Adapters bind active user, durable storage, cloud conflict handling, achievements or trophies and purchase verification. On user change pause, isolate saves, refresh rights and require fresh input. Test interrupted writes, offline restore and account switching. Never infer ownership across stores.|

Swift remains authoritative. RacingCore imports Foundation and conditionally simd. PORTABLE_VECTORS exercises alternate vector maths on the host. It still needs the Swift compiler, standard library, ARC, Foundation, Codable and compatible linking. SwiftUI, Metal, GameController and system audio remain native dependencies outside the simulation. The portable kit still uses Swift source extraction and Apple-authored artwork. Verify supported toolchains privately before choosing a narrow C boundary or replacing any component. Keep simulation goldens as acceptance tests. No speculative language port or console API is required.

## Historical compatibility checks through build 130

Deployment targets are build settings. No minimum device has passed sustained play yet.

|Target|Latest available evidence|Open gate|
|---|---|---|
|Apple Silicon Mac, macOS 14+|130 Mac playtest, prior arm64 host release build, unpacked signature, P1 benchmarks, XCTest, SwiftUI previews at 1000×700 and 3840×2160|Launch in signed sandbox, Metal draw, window transitions, keyboard, mouse, controller, 4K TV and ultrawide|
|iPhone, iOS 17+, Metal, landscape|arm64 device and Simulator SDK 27.3 links and resource checks only|Small and large phones, both rotations, safe areas, simultaneous touch input, sustained load and suspending|
|iPad, iPadOS 17+, Metal, landscape|Same binary, family 2 in plist, tablet icon|Physical tablet, supported window sizing, graphics settings, controller and keyboard|
|Apple TV, tvOS 17+|Device and simulator SDK links, family 3 packages, layered icon and shelf compiled. Mac layout study. Siri Remote driving implemented, SDK type-checked only|[TV run sheet](Mobile/README.md), physical remote and paired controller, interruption, storage, sustained frame pacing and signed device install|
|Windows|[VM check](WINDOWS_ROADMAP.md) staged, 40 host comparisons, eight meshes and simulated XInput only|Native PowerShell run against same-revision reference, graphics, sound and controls|
|Switch · future|[Public feasibility](NINTENDO_ROADMAP.md) only|Separate application, authorised toolchain, development hardware and full device testing|
|Switch 2 · future|[Public access notice](https://developer.nintendo.com/web/development/home/developing-for-switch2) closed to new requests at review|Recheck access, then independently validate tools, hardware and journeys|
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
