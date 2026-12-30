# Consumer release decision · 0.45.1 (105)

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
