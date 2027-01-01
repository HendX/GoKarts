# Apex Kart Lab development programme

Current commercial scope and iteration sequence follow [project instructions](AGENTS.md), [active backlog](QUALITY_BACKLOG.md) and [target gates](PLATFORM_COMPATIBILITY.md). Earlier release sections below are historical.

The starting point is the local 0.38.1 (66) application with the Metal, outdoor, indoor and cockpit work included. HEAD at intake was 240f5fa, which predates that work. Preserve that distinction in comparisons. Keep native macOS and Metal.

Read [progress](DEVELOPMENT_PROGRESS.md), [engineering decisions](TECHNICAL_DECISIONS.md) and [validation](VALIDATION_RESULTS.md) together. Use the current priorities below for subsequent passes. Each row states the existing system, the risk to investigate and the next acceptance test. Pending risks are hypotheses until measured.

## 0.42.0 · Consumer release

[Release plan](RELEASE_ROADMAP.md) takes precedence. Keep unsupported layouts and long-term venue work in the [post-release queue](POST_RELEASE_BACKLOG.md).

## 0.41.0 · Solo release first

Run the [device gates](Validation/Mobile/README.md) before broadening features. Confirm signed installs, GPU memory, interrupted sessions and Mac controller navigation. Keep two-player, network and practice disabled. Canberra width evidence can wait.

## 0.40.17 · Canberra scale

Anchor [local width estimates](Validation/Canberra/Scale.md) with measured paint or rail spans. Re-export both edges and repeat clean-lap and traffic checks before adopting variable width. Retain national expansion, TV and wheel priorities.

## 0.40.16 · Canberra driving

Use independent dimensions, surface and acceleration evidence before more Canberra tuning. Retain Hume, Dromeside, Albany, R3 and TV priorities.

## 0.40.15 · Canberra footage

Timed onboard and staging review complete. Retain provisional status. Seek independent dimensions and pit movements before any geometry change. National work continues with Hume, Dromeside and Albany. Maintain hardware follow-ups.

## 0.40.14 · Canberra

ACT map request fulfilled. Continue national work with Hume, Dromeside and Albany. Reuse the inverse image-frame diagnostic for future illustrated indoor plans. Keep the R3 and Port Elliot hardware follow-ups.

## 0.40.13 · National expansion

Prefer a complete loop with a dated map and calibrated geographic control over another tuning pass at Pooraka. First seek Hume and Dromeside. Continue Albany and Kingston in parallel with the Canberra plan request. Within the other jurisdictions locate Wingham, distinguish the Darwin dirt and sealed sites, and retain the SA evidence gates. Use the combined controller filters to exercise each new state. Do not release from length alone. Check the live TV and wheel after the offscreen review.

## 0.40.12 · 30 December 2026

Prioritise R3 return after pause, wet reverse recovery and the Port Elliot southern view on a real display. Check turn-in and passing cost with a human on the accepted Xbox profile. Require an independent course plan before modelling Wodonga. Keep the existing evidence and accessibility gates.

## 0.40.11 · Rival corner exits and circuit evidence

Replayed Pooraka and tested fresh races. Investigate the remaining forward wet contacts by pair and closing speed. Retain the same seed groups as controls. Preserve the accepted gamepad response, driver motion and pit changes. Next physical gates remain R3 resume and 4K Port Elliot south. Carry forward the two event references for Monarto B and keep Mildura outside the catalogue.

## 0.40.10 · Karting catalogue

Limit new circuits to kart venues. Preserve the 12 provisional layouts and the filmed offline study while improving the source evidence. Closed work on full-size car and motorcycle circuits.

## 0.40.9 · 30 December 2026 · Drift City offline study

[Inspect the filmed route](Validation/Rentals/DriftCity.md) before any new design. The relative trace is a partial reconstruction of motion. Keep it offline, labelled and separate from provisional or verified routes. Both incompatible prototype directions are retired. A two-level plan with shared supports, ramp ends and an independent dimension would help constrain the large placement uncertainty. Test unseen landmarks and investigate the bay separately. Continue the independent driving and hardware work below.

## Historical · 0.40.8 · Drift City evidence · 29 December 2026

1. Start with the [filmed sequence](Validation/Rentals/DriftCity.md). The onboard request is complete. Do not refine the disproved seven-turn loop. Require a common floor and deck frame before fitting new geometry. Preserve the travel, access, licensing and independent review gates.
2. Keep the normal catalogue unchanged. Resolve recorded conflicts before promotion. Retain the prototype label on both menus and live views in the offline lab.
3. Continue with Pooraka traffic and independent controls for the other estimates. The R3, Port Elliot south and physical TV checks remain open.

## 0.40.7 · Permanent research gate · 29 December 2026

Read [the protocol](CIRCUIT_RESEARCH_PROTOCOL.md) before circuit work. It supersedes historic release counts and research claims. [Audit](CIRCUIT_AUDIT.md) · [source requests](CIRCUIT_RESEARCH_REQUESTS.md) · [Australian index](AUSTRALIAN_CIRCUIT_REGISTRY.md).

1. Revalidate the release list whenever evidence, operating configuration or geometry changes. Review independent boundary controls for P1 and Auscarts, then common-frame joins and direction-specific access at Monarto, The Bend and Robinson Park. Retain historical scope at Port Elliot and seek Pooraka scale and direction.
2. Keep unsupported routes offline. Prioritise the Holden Hill diagram, Kartmania portals, X Karts plans, Bolivar extension and Mallala link. Drift City is parked by the player. Never promote it from a simulated lap or prompt again without new information.
3. In parallel with research, continue the Pooraka traffic investigation, coastward Port Elliot playtest, controller regression suite, R3 reset and HDMI checks, cockpit navigation and real Metal pacing tests. Preserve the player-approved changes. No new circuit based on a target length.

## 0.40.6 · 29 December 2026

[Pooraka](Validation/Pooraka/README.md) now follows a local aerial trace with separate return and launch points. Keep 38 venues and 20 registered game layouts. No extra configuration is implied by the infield.

1. Check the raw OSM extract with Tools/Validation/pooraka_osm.py. Distinguish a surface polygon from road ways. Cross-check the sequence, running direction, distance and workshop operation against a permitted lap before changing the frame again.
2. Compare rival lateral velocity and throttle on Pooraka T8–9 exits, including Pro 78. Retain the 192-race comparison. Keep the Mallala wet hairpin and Southern traffic checks open.
3. Retain the Drift City onboard comparison, Port Elliot south and hardware checks from the previous checkpoint.

## 0.40.5 · 29 December 2026

[Mallala Kartdrome](Validation/Mallala/README.md) adds one provisional South Australian route. The register now has 38 venues with 20 playable layouts at 13 sites. Preserve build 81's five layouts, mapped access and controller profiles. [Current priorities](QUALITY_BACKLOG.md) apply across releases.

1. Check the Mallala infield against a permitted lap. Pin both junctions, T7 through Clubhouse, the beam, pit openings, kerbs and operating direction before claiming geographic fidelity.
2. Reproduce closing speeds on the wet hairpins and the slow recovery in custom reverse. Retain the Southern sprint regressions. Compare pace, slow time and contact severity together.
3. Keep Port Elliot south, real R3 output, HDMI audio and fullscreen testing on a physical TV open.

## 0.40.4 · 29 December 2026

[Five practice routes](Validation/Northern/README.md) at three South Australian venues are playable. The register covers 37 sites, with 19 layouts available at 12 Australian venues. Use the latest [priority list](QUALITY_BACKLOG.md) when resuming.

1. Request or acquire permitted track plans or GPS for the two Southern loops, the operator's diagram at OZ EKARTS and separate X Karts runs. Register the beam and grid alongside the course. Preserve the shared geometry and independent timing records when refining the paths. Version the timing identity on incompatible changes.
2. Keep Classic clockwise Pro 113, 139 and 163 in the extended race suite. Check fast closing speeds around T3, the clockwise extension and near-contact behaviour in rental grids. Compare impacts and rival pace together.
3. Preserve accepted Xbox, driver and mapped gate work. Keep Port Elliot south, real R3 output and fullscreen hardware tests open. No new player judgement on these courses yet.

## 0.40.3 · 29 December 2026

Use the [latest driver feedback](PLAYTEST_FEEDBACK.md), [Adelaide measurements](Validation/Adelaide/README.md) and [current backlog](QUALITY_BACKLOG.md). Earlier sections describe prior builds.

1. Preserve accepted build 79 grid access, Xbox response and rack-driven pose. Keep the Port Elliot south view open for the first player check.
2. The three local rental studies now have playable paths. Obtain licensed floor plans or owner-provided laps. Prioritise the Kartmania building transition, both Drift City levels and Pooraka's switchbacks. Current directions and service roads remain provisional. No invented rain route.
3. Diagnose close traffic at Pooraka and the severe Kartmania wall report from the saved race seeds. A generic extension of indoor braking increased contacts in two sets and was removed.
4. Validate controller, R3, mixed acoustics, live 4K delivery and hardware timing on a connected Mac. Keep the existing contact model and benchmark controls until there is new evidence.

## 0.40.2 · 29 December 2026

Use the [playtest register](PLAYTEST_FEEDBACK.md), [current evidence](Validation/Playtest/README.md) and [backlog](QUALITY_BACKLOG.md). This supersedes the order below. Preserve the fixed physics, Low stick response and the independent direct-wheel path.

1. **Grid operation.** Shared geometry and driven tests are in place. Verify both Robinson Park openings and the transfer procedure with a dated trace or marshal. Verify Monarto gates per direction. The Bend GP and Sprint still have the largest measured Australian access discontinuities with a partial local plan.
2. **Player loop.** Collect matched outdoor Low/Circuit and R3 traces before adjusting gains. The renderer now follows the loaded rack. Review slow full-lock hand contact separately from high-speed inputs.
3. **Districts.** Maintain separate racing, access, elevation, built environment and skyline evidence for each venue. Seek a licensed bare-earth tile and matching historical view at Port Elliot. Confirm northern skyline and south yard on Metal before raising scene cost.
4. **Release checks.** Validate big-screen driving, force reset, physical controllers, GPU cost, sound switching, and multiplayer. Keep the indoor traffic seeds and circuit registry current. No expansion based on names or length alone.

## 0.40.1 · 29 December 2026

Build 78 evidence is in [Fieldwork](Validation/Fieldwork/README.md). The older milestones below remain historical.

|Area|Observed state|Next acceptance check|
|---|---|---|
|Traffic and driving|The old three-lap moving holdout stranded two P1 karts. All now finish. Earlier pass decisions also cut simulated player contacts. Some high closing speeds remain.|P1 Sport 208 and 242 now clear the walls. Review the six-race P1 grid increase and remaining Dock contacts above 4 m/s. Compare live starts with a real pad.|
|Controls and wheel|Stick, pedal, force and sample-clock outputs match 77. Direct-drive feel still lacks physical evidence.|Record an R3 run with rotation, firmware, torque limit and host timing. Compare real return and braking on two corners before changing output.|
|Menu and circuit accuracy|Hosted catalogue navigation now retains layout and direction while browsing. Six playable Australian sites and eleven layouts are separate from the 33-site register.|Check physical display scaling, D-pad use and the Monarto variant row on the rig. Resolve the remaining P1 island measurements. Source Emerald grid and pit geometry in both directions.|
|Driver, environments and performance|Reviewed actual software poses and race frames. Rigid hand silhouettes, sparse surroundings and repeated barriers remain. No Metal timing available.|Get GPU captures with the visible race field and an onboard reference. Use those to choose between asset, material and rendering work.|
|Reliability and sound|The relay tests and deterministic audio outputs pass. HDMI, live remote race and second window remain unproven.|Test device changes, a live rematch and a second window in a real desktop session.|

## 0.40.0 · 29 December 2026

Current checkpoint **77** · [Resume here](DEVELOPMENT_PROGRESS.md) · [Priorities](QUALITY_BACKLOG.md) · [Reproduce](Validation/Audit)

|Programme|Current evidence|Next gate|
|---|---|---|
|Steering and controls|Removed clock aliasing in both wheel profiles. Controlled wheel sweeps, interruption tests and separate Xbox regression tapes.|Measure physical reversals, firmware settings, cadence and pause recovery on the R3. Keep controller assistance independent.|
|Race presentation|Provisional standings, time and lap gaps, clean and invalid lap review, setup and rematch. Hosted 4K setup and six capture sizes.|Complete a physical two-device race on a television. Check distance readability, off-screen edges and live room handover.|
|Kart and driver|P1 guards, wrap, number hoop, rear deck and lamp fitted around the existing rig. Body and contact share an envelope. Reviewed lock, wheel clearance and a paired start.|Inspect actual Metal and close hand contact. Confirm seat and wheel sections separately before changing driver proportions.|
|Competition and sound|Preserved production physics, AI, controls and acoustics. Existing traffic contacts and hardware playback remain open.|Measure closing speed in the scripted incident cases, then compare human inputs with the same seeds. Check HDMI and the opponent mix while driving.|
|Australian venues|[30 sites](AUSTRALIAN_CIRCUIT_REGISTRY.md), eleven mapped layouts, P1 model checks and three new research records. [Remaining evidence](CIRCUIT_ACCURACY.md).|Acquire a dimensioned P1 barrier plan, confirm Monarto opposite edges and isolate the two named Oakleigh connectors.|
|Rendering and performance|Software review and CPU preparation only. High-resolution screenshots do not validate real-time performance.|Capture the Metal frame on Apple Silicon in motion at TV resolution, including dynamic geometry, shadows, timing display and frame pacing.|

## 0.39.9 · 29 December 2026

Previous checkpoint **76** · [Resume here](DEVELOPMENT_PROGRESS.md) · [Player priorities](QUALITY_BACKLOG.md) · [Results](VALIDATION_RESULTS.md)

|Programme|Implemented and checked|Next acceptance gate|
|---|---|---|
|Driver posture|Shared chest reach, individual clavicles, palm and wrist constraint, moving yoke and paired joint overlays. Reviewed in motion and through steering lock.|Check another real driver size and wrist shape against matched trackside views. Verify helmet clearance, sleeve thickness and finger wrap in live Metal.|
|Xbox, pedals and R3|Original driving and force tapes retained. Host timing begins at axis acquisition. Expired input is rejected before writing.|Measure actual R3 reversals and damping on the rig. Compare both refresh rates and play the equivalent Xbox session before retuning.|
|Race setup and TV|Recomposed garage, fixed focus return, six backing formats, two hosted garage journeys at three sizes.|Live fullscreen on the simulator TV. Include the largest font and HUD options, an indoor race, an outdoor race and a wheel reconnect.|
|Australian venues|Monarto strips and gaps on A through D in both directions. [27 sites](AUSTRALIAN_CIRCUIT_REGISTRY.md) and [source limits](CIRCUIT_ACCURACY.md).|Obtain an independent view of occluded edges and pit junctions, then reconcile Bolivar before enabling any further routes.|
|Competition|Per-kart traffic trace and extended Monarto field checks. Preserve collision and driver controls.|Review severity alongside counts. Separate scripted player decisions from AI planning and verify replays with actual player inputs.|
|Presentation and performance|Indoor and outdoor visual reviews, CPU scene timing and audio regressions.|Profile full Metal passes and display pacing on target hardware. Listen to tyres, drivetrain and spatial cues in P1 and outside, including the HDMI path.|

Previous milestones follow. Their outstanding items remain open unless superseded by later evidence.

## Previous checkpoint · 0.39.8 · December 29

Checkpoint **75** · [Resume here](DEVELOPMENT_PROGRESS.md) · [Player priorities](QUALITY_BACKLOG.md) · [Results](VALIDATION_RESULTS.md)

|Programme|Current evidence|Next acceptance gate|
|---|---|---|
|Seated driver|Matched lock sweeps, loaded wet corner and ripple crossing. The chest shares the reach and the collarbones retain their length. The forward RT8 elbow still spreads more than at the rear stop.|Check that stop on a second real driver, rig the fingers around the actual rim cross section and inspect live Metal occlusion and helmet movement.|
|R3, controls and TV|Bound the last HID call with a freshness check, made setup status explicit and separated output statistics by tuning. Preserved the controller tape.|Measure the secured R3 and Xbox on the same course at real TV distance. Compare contact cues and the rates at 60 and 120 Hz. Repeat hosted navigation on hardware.|
|Location accuracy and shared layouts|Monarto pit structure checked on eight routes. [24 venues](AUSTRALIAN_CIRCUIT_REGISTRY.md) and [shared plan residuals](CIRCUIT_ACCURACY.md).|Reconcile the common pit trace and documented distance conflicts with independent control points before moving the road or enabling new variants.|
|Interactive racing|Replayed the extra wet contacts. Cockpit overlap warnings now use both vehicle footprints. No driving policy changes.|Collect human avoidance reactions, side warnings through the two turns and subsequent centreline contacts. Check Dock slides and multiplayer latency.|
|Rendering, sound and frame delivery|Compared indoor and outdoor previews, measured repeated CPU costs, matched audio buffers and checked the bundle.|Profile GPU shadow, geometry, wet track and frame pacing costs on Apple silicon. Listen in both venues and via HDMI.|

The underlying controller feel, retail readiness, physical steering torque, visual comfort and survey fidelity remain open. The remaining programme below retains its original phase references.

## 0.39.7 · December 29

Current checkpoint **74** · [priorities](QUALITY_BACKLOG.md) · [Australian register](AUSTRALIAN_CIRCUIT_REGISTRY.md) · [measurement protocol](CIRCUIT_ACCURACY.md)

|Programme|Delivered in this pass|Next acceptance gate|
|---|---|---|
|Driver and camera|Shared seated skeleton, wrist and grip solve, jointed column, pedal and clearance checks, six-view comparison|Review live steering and vibration on Metal at both RT8 seat limits. Verify shoulder excursion and glove roll with a second anthropometric reference.|
|Wheel, pad and navigation|Reproduced a stale R3 allocation command. Rechecked controller command parity, settings journeys and route persistence.|Measure secured R3 output cadence across resume and real centre crossings. Compare Xbox and TV journeys on hardware without changing either profile.|
|Permanent site accuracy work|Evidence register, fitted endpoint residuals, per-edge contact, width and grade measurements. Eleven domestic layouts have evidence entries. All 40 selector definitions have a continuity audit.|Check the Robinson survey gaps, then resolve Monarto and The Bend branch junctions, width, dated directions, strips, pit merges and timing. Require independent control before adjusting slopes.|
|Driving and race quality|Replaced the failed whole-lap planning experiment with a closing-pair limit. Full deterministic and race checks pass.|Investigate additional middle-sector contacts in the start set. Include unseen grids, fixed command traces, transfer and recovery checks. Keep the four-contact experiment optional.|
|Presentation and performance|Route comparison in venue coordinates, software renders and CPU timings.|Check clipping, mirror angles, eye position, sight lines, HDR and pacing on the simulator display. Revisit indoor vertical detail, vegetation, reverb, spray and material response with comparable output.|

For expansion, prioritise measured multi-configuration venues and a different jurisdiction. Eastern Creek and Circuit Mark Webber are research candidates. Keep an evidence-linked national register through subsequent phases. Do not expose an unverified reverse or short option as a club event. ScadBox feedback still requires concrete asset-workflow evidence.

## 0.39.6 · December 29

Continue from [build 73](DEVELOPMENT_PROGRESS.md) and the [quality backlog](QUALITY_BACKLOG.md). The earlier phase table records history. The production vehicle model, gamepad response and Classic wheel profile stay in place. Hardware and on-screen testing remain open.

* **Connection to the kart** · Column reversal unloading, through-neutral timing and short R3 menu presses now have deterministic coverage. Use the low-limit A/B drive in the README to find out which part of the remaining delay comes from frame delivery, HID writes or the base. Compare actual Xbox laps before considering handling changes.
* **Race access** · [Room and venue comparisons](dist/Race%20Room%20Review/index.html) cover code entry, relay confirmation, seat and setup visibility. Test two physical machines through a real relay, including the native fields, a second race on another track and focus after a display change.
* **Traffic** · A recovering slide can invalidate a straight velocity projection. Keep the 107 and 151 regressions, the untouched independent player and all five cohorts. Next investigate the remaining Dock and P1 incidents using fresh starts.
* **Venue and performance** · The P1 briefing area, rental helmets, country slopes and Robinson Park stands have software comparisons. Shared rim emission reduces CPU work. Inspect the added scenery cost on Metal and check real 4K frame pacing before increasing scene density. No telemetry here establishes a GPU frame rate.
* **Systems kept under test** · Continue periodic checks on the experimental contact model, brakes, axle, kerbs, camera cadence, acoustics and weather. Keep audio output switching, accessibility, spectator activity and two-window operation on the device review list.

## 0.39.5 · December 29

Use [the current handoff](DEVELOPMENT_PROGRESS.md) and [ranked backlog](QUALITY_BACKLOG.md). The wet and dry Pro 100 wall strikes listed below were traced to the speed plan during a return to the racing line. The two regression cases now pass. The additional race grids improve overall, with exceptions in the original two seeds. Continue with the secured R3, Xbox and seated fullscreen checks. Keep the 120 Hz driver inputs and production solver fixed until real measurements justify changes. Follow with the remaining P1 wall strikes and dry Nuriootpa traffic in [the race evidence](Validation/Rejoin/checks.txt).

## 0.39.4 · December 29

Resume from the [current handoff](DEVELOPMENT_PROGRESS.md) and [ranked backlog](QUALITY_BACKLOG.md). The original phase numbers remain the index to earlier work. Build 70 and its source archive were the starting point for this iteration.

* **Input and driving** · A serial R3 output worker, reversal regression, host timing breakdown and wheel lock teaching are in place. Keep the existing production kart solver, gamepad processing and Classic defaults. Physical wheel direction, steering feel, hot-plug and Xbox enjoyment remain open.
* **Interaction** · Driving setup now has live profiles for wheel, pedals and gamepad. [Compare the captures](dist/Connection%20Review/index.html) at six viewport configurations. Continue with real fullscreen changes, long sessions and actual device handoffs.
* **Competition** · Assess cut-ins at initial lateral overlap. Sprint rivals unwind steering and pedals on rear breakaway. Preserve original race seeds, four additional control seeds, wall counts and the mirrored brake test. Investigate the remaining wet contact at Nuriootpa before retuning kart dynamics.
* **Venue and presentation** · P1 pit barrier modules now use joined sections and shared hardware. Robinson Park has a planted road boundary. Recheck both on Metal before spending further geometry or shading budget. The [validation record](VALIDATION_RESULTS.md) distinguishes offscreen output from display testing.

### Previous checkpoint · 0.39.3 · December 29

* The [quality backlog](QUALITY_BACKLOG.md) governs the next pass. The phase numbers below remain stable for archived evidence. The R3 column estimator, HID queue measurements, comparison panel, controller regression tape, responsive menus and contested-lane changes are implemented. See [validation](VALIDATION_RESULTS.md), [the menu comparison](dist/Rig%20Review/index.html) and [the force panel](Validation/Rig/forces.png).
* First collect a physical R3 comparison using [the test procedure](README.md#moza-r3-force-feedback--experimental) and a seated 4K controller run. Do not raise the force ceiling or promote the experimental contact solver from these simulations. Keep real Xbox enjoyment as a separate acceptance gate.
* While hardware is unavailable, review the remaining contact clusters with the new additional seed suite and assess the wet skidpad recovery branches. Retain device and start regression tests. Continue with the environment and performance gates below. [ScadBox evidence](SCADBOX_FEEDBACK.md) is tracked when the asset pipeline is used.

| Phase | Current system and risk | Work and acceptance | State |
|---|---|---|---|
| 1 · Physics Lab | Drive and Chassis expose axle summaries. No wheel-resolved regression record. | Instrument the live solver, add step and replay, freeze repeatable scenario measurements before dynamics changes. | Baseline frozen, paired replay and brake branches verified |
| 2 · Vehicle | Single track, blended low-speed yaw and pair-averaged surfaces hide asymmetry. | Resolve contact forces and yaw moments, validate transfer, power, braking, stability and pace against phase 1. | Fixed step accepted, contacts experimental |
| 3 · Controls | Device profiles, keyboard shaping and wheel feedback exist. Check latency and separation. | Trace device to rack, exercise calibration, persistence, steering and feedback headroom. | Software checked, hardware pending |
| 4 · Handling | Lap and corner benchmarks exist. Open-loop manoeuvres need driver context. | Reproduce handling faults, isolate causes, retest threshold, reversals, recovery and lap pace. | Rental, sprint and parking gates pass. Pre-lock slide isolated. Recovery open |
| 5 · Outdoor | Existing PBR and circuit scenery. Recheck driver-scale cues. | Rank matched trackside and driver captures against real imagery, improve and recapture. | Robinson Park recaptured, GPU pending |
| 6 · Indoor | Fitted halls and pit spaces. Review residual repetition and placement. | Rank bays and barriers at driver height, refine geometry and repeat photo comparison. | Matched P1 review, GPU pending |
| 7 · Assets | Procedural and baked meshes, instanced fixtures. Audit silhouettes and repeats. | Replace dominant weak assets with reusable families, record provenance, measure coverage and cost. | P1 stack geometry and spacing checked, GPU pending |
| 8 · Camera | Seat and chase transforms. Review scale, motion and time sampling. | Verify FOV, movement, replay and stability over matched speed and surface runs. | Lens, pause and fractional sampling verified, physical display pending |
| 9 · Audio | Existing synthesis and venue acoustics. Check transitions and spatial behaviour. | Drive sources from measured contacts, render and inspect controlled A/B signals and room response. | Separate rival voices and occlusion tested offline, listening pending |
| 10 · Opponents | RivalDriver and race systems. Check planning in traffic. | Run seeded dry and wet race scenarios, record contacts, pace, completion and fairness. | Short and three-lap scripted races verified |
| 11 · Environment | Weather, trails and particle paths. Check links to tyre states. | Review source rates, surfaces and dissipation against wet, dry and indoor runs. | Emission tests passed, GPU pending |
| 12 · Presentation | Grid, lights, timing, pits and results exist. Review transitions. | Exercise complete events, address readability and continuity, inspect actual views. | P1 and outdoor grid signals checked in software, Metal pending |
| 13 · Performance | Render telemetry and quality controls exist. Hardware coverage incomplete. | Time CPU and GPU stages, frame pacing and memory on supported Macs, retest changes at equal quality. | CPU measured, GPU blocked |
| 14 · Review | Regression suites and phase evidence. Cross-system gaps possible. | Rank remaining faults by player impact, fix, rerun and list unverified claims. | Sprint exits and parking improved. Skidpad recovery and hardware checks open |

A phase needs a successful app build, relevant tests, checks of existing behaviour, measured comparisons, applicable visual inspection and a written residual risk assessment. Track unavailable physical tests separately. Keep versioned evidence when a new run supersedes an old one.

## Next validation gates

1. Keep four contacts experimental. Preserve 64/64 dry and 64/64 wet sprint runs, both metered comparisons, the 120 Hz tape, 264 clean rental laps, 48 clean indoor laps and all 84 crawl cases. Investigate the rising-speed radius error and abrupt recovery from the [skidpad](Validation/Recovery/recovery.csv). Use [the brake panel](Validation/Recovery/braking.png) to compare slip, lateral force and load before lock. Keep the 72 branches and avoid compensating with changes to the benchmark driver. Obtain measured loads, steering torque and driver feedback before promotion. The pace gap remains open.
2. Check actual display pacing and Metal passes at 1440 × 810 and 3840 × 2160. Compare P1 grid and charging lane, Monarto turn one, outdoor grid lights from pole and last and the wet Nuriootpa hairpin. Check visual changes over a moving lap, particularly contact shadows, particle opacity, wheel rotation, shifts in detail and distant shimmer.
3. Test both gamepad windows, saved USB calibration, R3 feedback, HDMI playback and UDP delivery in an interactive session. Compare direct, screened and distant rivals in both halls by ear.
4. Check real starts and merges against the scripted three-lap player runs. Retain the fixed seeds as a control group. The [P1 barriers and Robinson Park tree line](dist/Recovery/index.html) have been reviewed in software. Check the tyre mesh switch in motion, spectator bays, workshop occupancy and the newly exposed low-detail hills next.

## 30 December 2026 · 0.43.1 (100)

Free first race and identity now precede monetisation. Finish device testing, Nuriootpa recovery, store eligibility and listening review before adding paid classes or packs. [Consumer validation](Validation/Consumer/README.md).

## 30 December 2026 · 0.44.1 (103)

Prioritise Apple hardware sign-off and the Holden Hill scale and sequence checks. Keep the [Windows milestones](WINDOWS_ROADMAP.md) independent. [Build 103 review](Validation/Presentation/README.md).

## [Indoor preview](Validation/IndoorPreview/README.md) · 30 December 2026

Prioritise a clean human Port Melbourne race and Elizabeth South crossing check, then dated indoor reference material for Braybrook and Holden Hill.

### Production programme
[Event Preview](Validation/ProductionEvent/README.md) starts the three-mode release milestone. Next close qualification, finish policy, event restoration and the controller/touch results journey. Continue evidence-supported indoor expansion towards 20, slow fleet exit response and barrier sound review. Keep network, split-screen, practice and venue services out of consumer builds.

## Emu Karts preview · 30 December 2026

Prioritise driving the four indoor choices in both light presets on physical hardware. Preserve the larger circuit library for development. [Preview evidence](Validation/Emu/README.md)
