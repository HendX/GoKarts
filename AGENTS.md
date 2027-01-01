# One game across platforms

Before changing behaviour, content or presentation, identify its authoritative shared implementation. Fix common causes there. Reuse the game rules, assets, screen composition and interaction state across Apple, Windows and future authorised console targets. Adapt to active input, dimensions, accessibility and measured hardware capabilities. Keep native APIs in adapters. Preserve fidelity and performance.

Check the affected platforms with comparable scenarios. Record justified differences, remaining gaps and validation evidence in [the parity register](CROSS_PLATFORM_PARITY.md). Distinguish host tests, SDK builds, simulator execution and hardware results. Keep the offline catalogue and release permissions separate. Never publish without explicit authorisation.

## Permanent development and release loop

Source Settings categories from the shared definitions and test focus on returning to a paused run. Capture provisional and settled results separately. For interface changes, compare the affected route across profiles and against adjacent screens in the [screen tour](Validation/ScreenTour/README.md). Use consumer configuration, record the active input and capture method, and preserve missing cells until there is evidence.

Primary commercial targets are macOS, iPhone, iPad, Apple TV, Windows, Steam and Android phones, tablets and gaming handhelds. Consider Android TV, Google TV, Steam Deck via Proton, native SteamOS, Nintendo Switch 2 handheld and docked, Xbox Series X, Xbox Series S, PlayStation 5 and PS5 Pro in every iteration. Future console access must never gate unrelated releases. Windows results prove nothing about Xbox execution. Validate each hardware profile separately.

1. Read [platform readiness and boundaries](PLATFORM_COMPATIBILITY.md), [release gates](RELEASE_READINESS.md) and the parity register. Trace existing and changed paths to their authoritative sources. Consolidate avoidable dependencies and duplicated rules when the benefit is concrete.
2. Improve the playable game each cycle. Share dynamics, contacts, AI, race administration, content and assets, materials and lighting, driver animation and cosmetics, screen structure, widgets, navigation, input actions, sound events and spatial mix, progression, achievement conditions, entitlements, unlocks, versioned saves and preferences. Use common regression scenarios and benchmarks. Verify a changed definition reaches each applicable consumer.
3. Keep native rendering, hardware discovery, physical controls, wheel and feedback output, audio devices, storage, lifecycle, identity, services and commerce behind adapters. Keep Swift where viable. Require a demonstrated constraint and deterministic comparisons before migrating a bounded component. Never fabricate SDKs, API support, performance or approval. Keep confidential tools and documents private.
4. Check controller-only journeys including glyphs, handoff, disconnection, user change and suspend/resume. Check handheld legibility and 4K TV viewing distance. Scale by measured GPU capability and memory. Target stable 60 FPS racing and responsive steering before optional effects. Test higher refresh where sustainable.
5. Build and test every accessible affected target. Compare equivalent scenes, controls, saves and journeys. Measure frame pacing, input responsiveness, CPU/GPU cost, memory and visual differences where possible. Fix regressions and high-impact disparities. Record unavailable environments and exact evidence limits.
6. Update [the readiness matrix](PLATFORM_COMPATIBILITY.md) and parity register each cycle. Keep implementation, compilation, host tests, simulator, physical device, storefront, distribution and certification evidence distinct. Record only demonstrated, verified ScadBox limitations in [ScadBox feedback](SCADBOX_FEEDBACK.md) with reproduction, workaround and impact. Do not change ScadBox without authorisation.

Start each invocation with the latest [programme log](DEVELOPMENT_PROGRESS.md), [backlog](QUALITY_BACKLOG.md), unresolved issues and [scorecard](RELEASE_SCORECARD.md). Choose a small set of high-impact fixes, prioritising regressions and commercial blockers. Preserve Time Trial, Quick Race and Race Event as V1. Keep experimental modes gated. Inspect results and record comparable evidence, remaining risks and next priorities in existing records. Include sustained handheld thermal and battery checks when hardware permits. Retain the free starter and fair permanent unlocks. Obtain explicit approval before purchases, agreements, submissions, publication or major engine migrations.

When changing Race Event, test all RaceMeeting presets through the shared scripted journeys. Include a timed final after lap qualifying, a restart, the next grid after a checkpoint, a no-time entry and final cleanup. Keep player rank, points and next starting position distinct. A fresh preferences handle in one process cannot prove a cold restart.

Reuse MenuMasthead for Apple mode and editor titles. Check detailed Garage changes with a custom starting outfit, locked colours and a return through Done. Use PoseReview --reversal for the fixed-camera rig comparison. For rival pose changes, compare StudioReview --attention and the portable adapter with EMU_GAZE_CHECK=1. Keep exported neck anchors and the scene reader version together.

For Garage changes, check the shared GarageField order and both preview and detailed editing paths. Run StudioReview with --overview and compare the portable adapter. For instrument changes, check live and baked digits through steering lock.

# Circuit changes

[Circuit research protocol](CIRCUIT_RESEARCH_PROTOCOL.md) applies to every real venue, configuration, direction and supporting feature. Research and record sources before editing geometry. Unknowns stay unknown. Never ship an invented layout under a venue name. Treat old implementation notes, generated previews, driving tests and distance matches as model information only. Update the evidence register, requests, geometry export and audit together. Run the protocol checks before release. Keep fictional circuits explicit and prototypes isolated. Preserve unrelated working changes.

# Local playtesting

During the current testing phase, deliver only a Mac build unless the user asks for another platform. Run `./build.sh playtest` once per new test build. This updates `dist/Emu Karts.app` in place with the offline indoor catalogue and increments the local build number. Verify its signature and report the version and build shown on the main menu. Keep this single path for testing and avoid extra app copies and ZIP exports. The test flag is for local use only. Keep distribution builds separate from playtests.
