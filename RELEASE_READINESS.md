# Consumer release decision · 0.45.1 (105)

## 180 · Apple compilation

Native unsigned Release 1.0 (106) compiled for both KartMobile and KartTV device and simulator SDKs. Confirm build availability per platform before the next upload. Signing, archive validation, device smoke tests and distribution remain separate. Follow [TestFlight builds](Mobile/README.md#testflight-builds).

## Local playtest 1.0 (155)

[Race Event host evidence](Validation/Portable/rounds/README.md) closes the portable preset implementation gap. Native execution, real process restart, physical controller, performance, purchasing, licensing and storefront checks remain open. Distribution stays on hold.

## Local playtest 1.0 (154)

[Event recovery evidence](Validation/Portable/event/README.md) · [Target matrix](PLATFORM_COMPATIBILITY.md). Keep distribution on hold. Test forced termination immediately after classification, resumed grid and final cleanup on each device. Isolate local profiles and exercise failed writes before shipping.

- Google Play phone, tablet and handheld are primary. Verify signed ARM64 bundle, native dependencies and [page-size compatibility](https://developer.android.com/guide/practices/page-sizes), app-private storage, process recreation, offline launch, billing, restore and revocation, privacy, ratings, licensing, localisation and store media. Validate TV launcher, remote-only use and viewing distance separately.
- Steam Deck needs a clean install, first run without keyboard, glyphs, readability, sleep recovery and cloud save verification separately for Proton and native builds. No target submission or approval.
- Apple, Windows and Steam can proceed on their own gates independently of Android and future console access.

## Local playtest 1.0 (153)

[Current platform matrix](PLATFORM_COMPATIBILITY.md) · [Navigation evidence](Validation/Portable/controller/README.md). Mac signature verified. SDK links and host tests passed. Physical controller, sustained graphics, storefront and installation checks remain open. Xbox Series X and S, PS5 and PS5 Pro join Switch 2 as independent future targets. Their approval and hardware gates do not block Apple or Windows releases.

## Local playtest 1.0 (152) · separate from distribution

[Evidence](Validation/Portable/unified/README.md). No new release approval.

|Target|Current validation|Open gate|
|---|---|---|
|macOS|Signed playtest, offscreen UI and host tests|Windowed Metal race, frame pacing, purchases and distribution checks|
|iPhone|Device and simulator SDK links|Compact touch journey, controller, GPU and thermal measurements|
|iPad|Same iOS binary links|Tablet layout, controller handoff and hardware performance|
|Apple TV|Device and simulator SDK links|Physical remote focus and TV gameplay|
|Windows|Staged source kit, host software-rendered races|Native build, graphics, installation, controls, sound and saves|
|Steam|No new client validation|Packaging, ownership and storefront integration|
|Nintendo Switch 2|Host portability evidence only|Authorised access, target tools and hardware|

## Earlier evidence

[Windows indoor source kit](Validation/Portable/catalogue/README.md) passed host vector, lap, offscreen grid and mixed wardrobe tests. Native compilation, hardware, Steam and distribution are pending. Offline studies and unrestricted test cosmetics must stay in the development kit. Apple release evidence is unchanged.


**Build 105 RC review — distribution held.** [Quality scorecard](RELEASE_SCORECARD.md) covers Mac, iPhone, iPad, Apple TV and Windows with Steam. The toolchain clears [Apple's published SDK floor](https://developer.apple.com/support/upcoming-requirements/requirement-20260428a/). Capture real device images per [screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications), including Apple TV. No brand, commerce or submission approval inferred.

31 December 2026 · **Hold distribution on all platforms.** [Plan](RELEASE_ROADMAP.md) · [Device evidence](PLATFORM_COMPATIBILITY.md) · [Outstanding issues](KNOWN_ISSUES.md)

## VIC indoor review · 31 December

[Braybrook, Campbellfield and Moorabbin](Validation/Circuits/PowerPlay.md#victoria--31-december-2026) bring the local Mac Indoor Preview to twelve provisional venues and one separate study. Across indoor and outdoor development builds there are seventeen provisional physical venues with twenty-two layouts. Only five venues remain consumer eligible. Hold the Victorian courses for independent full laps, real scale, grid and deck checks, device playtests and usage clearance. No reverse, online racing or pit access for these diagrams.

## WA indoor review · 31 December

[Three WA diagram estimates](Validation/Circuits/PowerPlay.md) join Oxley in the Mac Indoor Preview only. Consumer eligibility stays at five. The preview covers nine provisional venues plus a separate study. A human driving review and independent checks of direction, deck transitions, grid placement and width are pending.

## Custom event scoring · 105

[Event review and test matrix](Validation/ProductionEvent/Scoring.md). Build 105 adds scoring choices and a separate event winner. The five-venue consumer roster and all distribution holds remain in force.

## Oxley · 31 December · local Mac preview only

The [May 2026 drawing](Validation/Circuits/Oxley.md) supports a provisional undirected loop. The Mac preview offers a custom clockwise drive alongside the five consumer candidates and separate offline study. Consumer count unchanged. Development now has eleven provisional venues and sixteen layouts plus the study. Unknown real direction blocks normal consumer eligibility. Do not distribute the review package. No change to the regular app identifier, signed store builds or pricing.

## Kingston · 104

[Indoor Sprint](Validation/Circuits/Kingston.md) brings the consumer roster to five provisional venues and layouts, plus the separate Elizabeth South offline study. National development inventory now contains ten provisional sites with fifteen layouts, plus that study. No verified layouts. The full site includes outdoor karting, but this configuration is indoor only. Check current operation, onboard alignment, rights and device performance before distribution.

## Earlier work · 103

[GP preview](Validation/ProductionEvent/GP.md) adds a third event preset. No venue admissions changed. Four provisional consumer venues plus one offline study remain selectable, each with one layout. Research inventory covers ten offline sites and fifteen layouts including the study. Zero verified. Do not add lab, reverse or alternate layouts to the launch venue count. Prioritise the Thomastown operator map, Kingston indoor plan, Moore Park Sprint, Belmont and Gold Coast, then resolve the NT gap. Require evidence before admission.

Holden Hill adds a fourth provisional indoor candidate alongside the existing offline Elizabeth South option. [Current checks](VALIDATION_RESULTS.md) cover the new map, menu focus and night rendering. Test passing in the narrow return, review source rights, and check GPU cost and legibility on physical devices. Earlier full-suite totals below apply to 103.

## Passed locally

- [x] Shipping mode, catalogue, restore and reverse guards. Developer and internal-test policies remain separate. Venue edition is reserved with consumer restrictions.
- [x] Mac release package and local signature, device and Simulator SDK links, Metal compilation and [unpacked bundle checks](Tools/Validation/release.py).
- [x] 427 passing XCTest cases, three environment skips, zero failures. Twelve circuit protocol tests passed. [Seven route diagnostics, 14 session journeys and Mac previews](Validation/Presentation/README.md).
- [x] Required-reason manifest files packaged for app-owned preferences and, on Mac, elapsed-time measurements. Review against the final archive before relying on them.

## Still required

- [ ] Xcode scheme build, signed archive, installs, real GPU and input testing and all [platform steps](PLATFORM_COMPATIBILITY.md). Test upgrade, settings and PB persistence with the final identifier.
- [ ] Confirm every shipped route and kart combination, include pit and recovery testing. Clear rights for distributed code, references, names, models, terrain, textures and data including dormant assets. Hidden menus do not remove bundled resources.
- [ ] Select Apple team, permanent bundle identifier and platform records. The local identifier is a placeholder. Decide [universal purchase](https://developer.apple.com/help/glossary/universal-purchase) before creating records. Decide price, storefronts and agreements. Test the optional Coast product through the [transaction matrix](Validation/Consumer/README.md) on all targets before enabling sales. Confirm refund handling, offline access and cross-device restoration. No store submission.
- [ ] Enable and exercise [App Sandbox](https://developer.apple.com/documentation/security/app-sandbox) for Mac App Store distribution. Check storage migration, controller and USB behaviour under minimum entitlements. The current local Mac app is ad hoc signed. Separate direct distribution would need its own signing and notarisation workflow.
- [ ] Review [required API reasons](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitypereasons) and Xcode privacy report, logs, dependencies and network activity. Complete [privacy answers](https://developer.apple.com/app-store/app-privacy-details/) and policy URL after audit. No data-collection declaration inferred from offline scope.
- [ ] Confirm icons, orientation and launch screen on devices. Supply genuine screenshots, accessibility claims with tests, support URL, age questionnaire, encryption questions, content rights, metadata and review notes. Archive validation, [TestFlight](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview/) and store actions require separate authorisation. Nothing uploaded.

## Draft review path

Launch without an account. Select Race, Hindmarsh and one lap. On Mac open Garage and start. On mobile use Start Race, drag to steer and hold Gas. Pause to restart or return. Select Time Trial to cross the timing line and set a local record. Reconstructions are provisional. Do not advertise verified scans, named device compatibility or a frame rate before acceptance.

## [Indoor preview](Validation/IndoorPreview/README.md) · 30 December 2026

Previous package evidence applies to the earlier roster. Hold the new build for physical device, live Metal, collision, licensing and distribution review.

## Event Preview · hold
[Evidence and limitations](Validation/ProductionEvent/README.md). Time Trial and Quick Race remain available. Mac and mobile now include Race Event preview. The Mac build passes scripted series but recovery, qualifying, finish policy and live device journeys remain open. iPhone and iPad have device and simulator link evidence only. Windows has portable logic only. No Steam release build. 5 candidate venues / 8 layouts towards 20 plus Elizabeth offline. The regular browser shows 6 / 9. No new playable venues. No StoreKit, legal, licensing or live store approval implied.

## Emu Karts preview · 30 December 2026

Hold distribution. Indoor-only scope supersedes previous consumer counts. Local preview only. Recheck name availability, package identity, device performance and store assets before signing for distribution. [Preview evidence](Validation/Emu/README.md)

### Post-103 custom preview

[Latest event and circuit review](Validation/ProductionEvent/Custom.md). Hold remains. No new admissions. Port Melbourne now excludes the unsupported flat service road. Custom event setup and mobile timed races are implemented. No production signing, distribution, new name approval, physical mobile journey, live hardware test, Windows execution or Steam build. Retain the separate test and production commerce policies.

## Cross-platform review · 1.0 (148) · local only

Current cycle evidence only. Prior device logs do not validate this build. All distribution and certification gates remain open.

|Target|Source and compilation|Simulator|Hardware and complete gameplay|Performance|Distribution / certification|
|---|---|---|---|---|---|
|macOS|Apple Silicon playtest packaged, strict local signature passed|N/A|Host tests and offscreen views. Live window and full race pending|CPU samples only|Local only / pending|
|iPhone|Shared sources linked arm64 iOS 17 device and simulator|Service unavailable|Pending / pending|Unmeasured|Unsigned / pending|
|iPad|Same universal iOS SDK link, tablet size fixture|Service unavailable|Pending / pending|Unmeasured|Unsigned / pending|
|Apple TV|arm64 tvOS 17 device and simulator links|Service unavailable|Remote and controller pending / pending|Unmeasured|Unsigned / pending|
|Windows|Portable subset built on Mac. Windows compilation pending|No VM|Pending / pending|Unmeasured|Pending / pending|
|Steam|Windows harness only. Client integration pending|N/A|Pending / pending|Unmeasured|Pending / pending|
|Switch 2|Portable design only. No approved toolchain|Unavailable|Pending / pending|Unmeasured|Access blocked / pending|

Mobile/cross-check.sh linked Swift, C++ and Metal against all four 27.3 SDKs. Tools/Validation/apple_resources.py passed. This excludes signed Xcode archives, installs and storefront validation. The Mac selected regression suite ran 251 tests, 249 passed and two required Metal or a window server. [Host CPU samples](Validation/Portable/review/host.csv) measure 144 iterations per condition after 12 warmups. Hindmarsh with three opponents measured 2.19 ms median and 2.21 ms p95 for CPU preparation including 2.17 ms median mesh work. Static vertex bytes exclude textures and other allocations. No measured GPU time, total memory, resolution, presentation cadence or thermal data this cycle. Capture these on actual devices before adjusting quality profiles.

See the [screen register](CROSS_PLATFORM_PARITY.md) and [Switch 2 gates](NINTENDO_ROADMAP.md). Preserve the current commercial hold pending on-device gameplay, content rights, accessibility, purchase restoration, platform lifecycle, performance and signing checks.

## Local update · 1.0 (149)

[Event validation](Validation/Portable/events/README.md). One Mac playtest packaged with strict local signature verification. Selected suite ran 266 tests with 264 passes and two skips for Metal and window server access. All four SDK links and apple_resources.py passed. iPhone and iPad share the iOS link. CoreSimulatorService refused connection. Apple hardware journeys, GPU data, distribution and certification remain open. Windows and Steam have host probe evidence only. Switch 2 still requires authorisation, toolchain and hardware. The target-by-target holds above remain in force.

### Local 1.0 (150)

[Evidence](Validation/Portable/trial/README.md). Distribution remains held.

| Target | Evidence this iteration | Still required |
|---|---|---|
| macOS | Playtest signed and verified, offscreen race and settings, CPU profile | Interactive Metal, controllers and distribution testing |
| iPhone | Device and simulator link | Touch and controller journeys, performance |
| iPad | Same universal iOS link | Tablet layout and hardware testing |
| Apple TV | Device and simulator link | Remote focus, gameplay and performance |
| Windows | Source kit, Mac-hosted simulation and loop tests | Native compilation, input, rendering and complete gameplay |
| Steam | No runtime validation | Client, overlay, input and distribution |
| Switch 2 | Portable host checks only | Authorised access, toolchain, runtime and certification |

### Windows 3D trial after local build 150

The [3D host review](Validation/Portable/scene/README.md) demonstrates shared scene export and offscreen rendering on macOS. Windows WGL, desktop shader compilation, GDI overlay composition, XInput hardware, distribution, Steam and Nintendo runtime remain unverified. No Apple app sources changed. The existing signed Mac playtest remains 1.0 (150). Apple release gates are unchanged.

### Interactive source kit after 150

[Portable race evidence](Validation/Portable/weekend/README.md) extends host-only testing through Time Trial, timed Quick Race and a two-heat Race Event. No platform readiness promotion. Apple delivery binaries are unchanged. Windows still needs native compilation, gamepad, audio and GPU execution. Steam integration and Nintendo toolchain access remain unverified.
