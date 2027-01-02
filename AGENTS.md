# Emu Karts development loop

Review and update this file **every iteration**, including master programme runs. Consolidate confirmed decisions, remove stale instructions and link detailed procedures. Finish only after checking these rules against the changes, tests and records.

## Start and finish

- Read the latest [programme log](DEVELOPMENT_PROGRESS.md), [priorities](QUALITY_BACKLOG.md), [scorecard](RELEASE_SCORECARD.md), [parity](CROSS_PLATFORM_PARITY.md), [platform matrix](PLATFORM_COMPATIBILITY.md) and [release gates](RELEASE_READINESS.md). Preserve unrelated edits. Prioritise regressions, release blockers and a meaningful improvement to play.
- Build and test every accessible affected platform using comparable scenarios. Separate compilation, host projections, simulator execution, physical tests and distribution evidence. Record differences, metrics, unknowns, remaining risks and next work in existing records. Update parity and readiness each cycle. Record only demonstrated [ScadBox issues](SCADBOX_FEEDBACK.md) with reproduction, workaround and impact.
- Review the diff, comment non-obvious constraints and commit coherent changes. Keep generated products, local footage and credentials out of Git. Obtain approval for major migrations, agreements, purchases, submissions and publication.

## One game

- Find the authoritative shared implementation before editing. Share simulation, AI, content, rigs, materials, presentation, actions, audio behaviour, progression, versioned saves, entitlement definitions and test scenarios. Keep native rendering, devices, feedback, lifecycle, storage, identity and transactions in adapters. Preserve Swift unless measured evidence justifies a bounded migration.
- Ship Time Trial, Quick Race and Race Event first. Gate experiments, separate offline admission from release permission and preserve fair permanent unlocks. Prioritise Mac, iPhone, iPad, Apple TV, Windows/Steam and Android phones, tablets and handhelds. Account for Android/Google TV, Deck via Proton, native SteamOS, Switch 2 handheld/docked, Xbox Series X/S and PS5/Pro separately. No inferred console compatibility or speculative SDKs. Future access must not gate earlier releases.
- Target stable 60 FPS and responsive input. Scale by measured capabilities. Check pacing, memory, latency, image quality, handheld heat and battery, TV distance, safe areas, accessibility, suspension, user changes and device handoff where possible.

## Project and builds

- Follow [Apple build procedures](Mobile/README.md). Mirror real directory names in KartMobile.xcodeproj. Use synchronised source folders and physical parents. No skipped parents, symlink farms, duplicate sources or virtual implementation groups. Keep Mobile/Sources, Configuration and Resources separate. Build helpers stay outside app membership. Keep Metal and shared lighting in Sources/Apex/Shaders, generated meshes and atlas in Baked or Paddock. Preserve bundle-relative names.
- Run bash Mobile/generate.sh, python3 -B Tools/Validation/apple_resources.py and python3 -B -m unittest discover -s Tools/Validation -p test_apple_sources.py. Run Mobile/native-check.sh for each affected SDK. Do not change signing or upload without authorisation.
- Maintain complete Swift inputs in Tools/Windows/shared.sh. Never extract declarations by name or comment boundaries. Run Tools/Validation/check-portable-sources.sh. Check lighting with native Metal and fresh GLSL. Run Tools/Windows/compare.sh on both vector paths for simulation changes and inspect route differences before refreshing exports.
- Deliver one Mac playtest unless asked otherwise. Run ./build.sh playtest once per new build. Verify the signature and main-menu version of dist/Emu Karts.app. Keep the offline flag local and distribution builds separate. No extra playtest copies or ZIPs.

## Regression gates

Use the [screen tour](Validation/ScreenTour/README.md) for commands, evidence and profiles. Run release tests. Check controller-only flows, glyphs, disconnects, initial focus, scroll visibility and Back. Inspect captures before approving changes. Preserve missing cells. Run node Tools/Validation/check_tour.js.

- Browser and setup use MenuMasthead, RaceSetupField and SetupValueFace. Keep the consumer rail unfiltered and kart tuning hidden. Run BrowserReview twice and MenuReview --setup-tour with the browser, Mac and portable comparisons. Check Moore Park Infield → setup → Back, preview cancellation, Elizabeth South elevation, compact and HD/UHD layouts. Verify three to five laps by touch and pad, timed five-minute Hindmarsh, Cup Club four-kart three-lap setup, Custom group switching and eight-kart double final. Test actual remote focus separately.
- For Garage use GarageField, GarageExit and StudioReview --overview with compact and portable comparisons. Check mixed kits, locked colours, Done restoring Customise and Keep editing by default. Use hosting windows for native scrolling. For start and session changes run StageReview twice and --input including inactive launch. Check Settings from pause.
- Use EventMenuAction, RaceLapReader and LapSelection. Compare provisional and settled results. Test every meeting preset, retry grid and prior totals, checkpoint grid, no-time entry, timed final after lap qualifying and cleanup. A new preferences handle cannot prove a cold restart.
- For pits or proximity run PitReview --pack --sessions and tour comparisons. Check both sides of station zero, actual beam, out lap exclusion, safe merge, expiry, clean times, AI returns, missed-return order, timeout, coincident arrows and rear sweep. Compare both Hindmarsh directions with eight karts in GP and five-minute Custom.
- For camera, pose and lighting use CornerReview indoors/outdoors with --shoulders, PoseReview --reversal and StudioReview --attention with EMU_GAZE_CHECK=1. Keep neck anchors and reader versions together. Check live and baked instruments through lock. Use FleetReview --reference for guarded body, clearance, both HindmarshFleet plates and equipped wraps. Re-bake and verify portable kit colours after mesh or material changes.
- Follow the [circuit protocol](CIRCUIT_RESEARCH_PROTOCOL.md) before real venue changes. Record sources, rights, estimates and unknowns. Never invent layouts. Check pit junctions from approach through rejoin in both directions with actual rail endpoints and cockpit views. Update evidence, requests, export and audit together. Keep prototypes isolated and fiction explicit.
