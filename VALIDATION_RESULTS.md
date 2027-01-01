# Validation ledger

## Build 105 · indoor preview across Apple targets

[Indoor preview evidence](Validation/IndoorPreview/README.md). Mac release host passed 75 targeted tests and 16 research checks. Route, sequence, study and apron exports matched. Registry and deck checks passed. Local Mac preview re-signed and zip tested. Device and simulator SDK links for iOS and tvOS succeeded. Inspected flags, IDs and device families in all eight staged archives. No CoreSimulator connection or hardware run. No change to public eligibility, evidence grades or physics.

## Build 105 · settings

A Mac release run passed 107 selected tests including wheel navigation, steering calibration, pause, sound mixing and saved settings. A separate hosted controller test at 1000 × 700 entered Controls, Audio, Assists and Display in sequence and verified Back returned focus to the selected tile and then the home menu. The audio test checks independent menu and timing output with the kart channel silenced. All four arm64 device and simulator SDK link and archive checks passed for iOS and tvOS. No physical controller or listening session was involved.

Reproduce the 24 Mac renders with `bash Tools/Validation/run.sh MenuReview .build/settings/screens --shipping --settings small tv wide` after building release tests. The initial focused selection lost contrast through inversion. The revision preserves the cream selection and adds an orange focus outline. See local `dist/RC review/Settings` for matched old and new screenshots. Check on a phone, a tablet and Apple TV before release, including steering response, settings persistence, audio balance and Back during pause.

## 31 December · event recovery follow-up to build 105

[Host telemetry](Validation/ProductionEvent/recovery.csv) covers Sprint, Cup, GP and Custom with one lap or one minute per race. Qualifying remains lap-based. Run MobileReview 0.75 --stick with --sprint, --meeting, --gp or --custom and repeat with --timed. The five eligible venues and separate offline study produced 48 completed events and 132 classified rounds. The shared checkpoint path reopened a UserDefaults suite and verified the entire meeting including grid, scores and results on 84 transitions. All 48 finals removed the matching save. This is same-process reload evidence. The synthetic pilot's frequent contacts at Port Melbourne warrant a separate human comparison.

88 selected Mac release tests passed. Device and simulator SDK links and staged package checks passed for iOS and tvOS. CoreSimulator still returned connection refused (61). Mac fixture renders in dist/RC review/Event recovery show the player row and next grid in the TV layout. Final TV text was enlarged after reviewing the first pass.

On hardware, press Back at the flag, disconnect and reconnect the pad, then terminate from results and resume after selecting a different circuit. Confirm final standings clear the resume entry. The single checkpoint is replaced by the next saved event. Termination before classification may lose the current round.

## 31 December · build 105 console and consumer review

87 selected Mac release tests passed. ConsumerReview exercised Time Trial and Quick Race setup, pause, resume, restart and exit at five eligible venues and the isolated offline study, with relaunch for eligible sites. Four simulated event phases at each of six sites produced 24 classification rows. These tests run session logic without interactive driving. Mac ImageRenderer comparison shows direct electric setup replacing the sole-choice picker. The ad hoc Mac review app passed strict signature and ZIP checks. Eight isolated contact outputs showed no clipped PCM samples. Indoor playback was reviewed outside the game.

Direct arm64 links, Metal compilation, asset compilation and staged ZIP checks passed twice for iphoneos, iphonesimulator, appletvos and appletvsimulator on SDK 27.3, minimum deployment 17. The final run includes TV split timing and event winner, and inline mobile kart identification. No successful Xcode archive or app launch inferred. CoreSimulator refused the connection. Windows vector comparison passed 16 runs on Mac, maximum absolute difference 0.0000401. See [scorecard](RELEASE_SCORECARD.md).

## 1 · Physics Lab

Intake baseline is 0.38.1, including uncommitted changes on top of 240f5fa. Calibration.md contains prior reference lap observations. Fresh runs from this programme follow. Hardware-dependent skips are not passes.

Baseline [summary](Validation/Baseline/summary.csv), [cadence](Validation/Baseline/cadence.csv), [lab panel](Validation/Baseline/lab.png), [P1](Validation/Baseline/p1.txt) and [performance](Validation/Baseline/performance.txt). The original app and the build with telemetry printed byte-identical P1 reports. Both clean flying laps took 27.216 s against a filmed session median of 27.396 s. Release suite passed 283 with 3 integration skips (GPU, UDP, window). The app built and signed locally.

56 experiments covered four kart classes. Saved and decoded inputs reproduced all 44 state channels exactly at every tick. The 28 cadence runs used a constant command for three seconds. Worst position divergence from 120 Hz was 28.54 mm at 240 Hz on the two-stroke. The electric stopped from 16 m/s in 20.38 m, held a 14 m circle to 0.010 m RMS at roughly 9 m/s and ran 7.60 m RMS wide on the increasing-speed demand. The kerb registered 0.887 on the contact channel yet produced essentially no lateral acceleration. Timings exclude recording and UI. The first headless panel capture showed missing native progress bars. Replaced those with vector bars, recaptured and checked the result. No interactive window or physical pedal test performed.

## 2 · Vehicle

Release suite passed 287 tests with three environment skips. Added conservation, lift, shared tread velocity, brake recovery, cadence and P1 scenario checks. Reviewed the [updated panel](Validation/Contacts/lab.png) with four measured model contacts. All 56 [runs](Validation/Contacts/summary.csv) replayed exactly. [Cadence](Validation/Contacts/cadence.csv) now shows zero final position and yaw-rate differences at 30, 60, 90, 120, 144, 165 and 240 Hz over 3 s. The unit test also exercises the production vehicle.

The [standard benchmark](Validation/Contacts/production.txt) still gives 27.216 s clean. The first experimental electric flying lap was 42.877 s with contact. After separating longitudinal stiffness from peak load scaling and bounding the low-speed constraint, the [same pilot](Validation/Contacts/original-pilot.txt) ran 31.202 s with contact. The [alternate pilot](Validation/Contacts/preview.txt) ran two clean 29.064 s flying laps. This is 1.668 s slower than the supplied onboard median. The original pilot remains an open regression on that model. The electric stop changed from 20.38 to 21.66 m. Steady radius RMS went from 0.010 to 0.111 m. Increasing-speed RMS went from 7.60 to 7.43 m. The test requests 16 m/s around a 14 m circle, which would require 18.3 m/s². The revised contact sampling uses the tyre centres so kerb overlap also changes. The runoff scenario now reaches the wall. Inspect the individual surface transition before promotion. No claim of validated real tyre or frame parameters.

## 3 · Controls

Release build and 293 tests, 290 passed, three hardware or sandbox skips. Standard P1 flying time unchanged. For a 0.80 accelerator and 0.65 brake command, the previous exponential filters produce approximately 0.187 and 0.184 after one 120 Hz tick. Direct pedals now report 0.80 and 0.65 on that tick. The interlock still stops the electric motor until brake release. The tests check simultaneous pedals, release, invalid samples, restored 1080° to 360° mapping, mirrored hub torque, stale dt and output limiting. Checked the [USB steering view](Validation/Controls/response.png) with SwiftUI ImageRenderer. Hardware latency, steering resistance, subjective feel and end stops were not measured.

## 4 · Handling

Open-loop [before](Validation/Handling/before.csv) and [after](Validation/Handling/after.csv) matrices cover 9 manoeuvres × 4 karts × 2 models. Each runs for up to 3 s or until rest. Check final speed before interpreting distance as a stopping distance. On experimental electric the steering sweep improved from 7.38 to 8.09 m/s² peak lateral acceleration, direct full braking from 15 m/s changed from 18.82 to 18.50 m with 186 ticks over 90% skid instead of 204. Reversal ended within 0.001 rad/s of zero. The [lab](Validation/Handling/summary.csv) reproduced 56 runs exactly. Increasing speed on the electric circle improved radial RMS from 7.43 to 1.16 m. Steady RMS improved from 0.111 to 0.081 m but still exceeds the initial 0.010 m.

The [six-circuit comparison](Validation/Handling/transfer.csv) uses the two P1 controllers without venue tuning for three laps per configuration. Both cleared P1. The first flying time improved from 31.202 s with contact to 29.604 s clean on the original driver. Preview improved from 29.064 to 27.993 clean. Experimental contacts also returned three clean laps with the original driver at Monarto, Nuriootpa and Port Elliot. The original driver failed to finish Dock 12 with contacts enabled. Neither model gave clean Melbourne laps with this generic pilot. These are not measured human lap times. The Nuriootpa sprint returned 35.78 s against the supplied TaG 125 Light race reference of 23.244 s. The generic two-stroke, pilot, path and venue configuration are not class matched.
Release build passed 291 tests with three integration skips and no failures. The original and preview P1 controllers both have clean-lap regression tests.

## 5 · Outdoor

The ten 1440 × 810 software view transforms and lighting parameters matched exactly. Inspected Monarto driver, Robinson Park trackside and chase views. The road and near canopy now frame the straight, the raked verge is visible at T2 and the Monarto driver's inside kerb now has a worn shoulder. The tree crowns farther away remain too even. Scenery at Port Elliot is an unchanged reference. Static triangle counts at Monarto went from 242,144 to 252,330, at Nuriootpa from 550,031 to 576,169. See [before](Validation/Outside/before.txt), [after](Validation/Outside/after.txt) and [transforms](Validation/Outside/frames.txt). No GPU timings. Metal review returned no device.
Compiled the updated application and ran 294 tests. 291 passed and the same three integrations were unavailable.

## 6 · P1

Release build and suite passed with 291 passes and the same 3 platform skips. All 22 software camera and lighting records matched. Inspected the grid, first turn, reception and charging lane. The pit entrance is easier to distinguish and the pad-mounted equipment occupies the former empty aisle. The low blue guide is less visible than in the onboard. The slab is closer in hue but still looks drier. Visible instance geometry for the grid rose from 60,593 to 60,977 triangles. See [original](Validation/Inside/before.csv), [bay revision](Validation/Inside/bays.csv) and [view parameters](Validation/Inside/frames.txt). Metal output remains unverified.

## 7 · Reusable assets

Inspected P1 grid, charging lane and Dock 12. In close views the handles and reflectors read as parts of the top and rub strips. The stands behind the fence still lose detail at distance. The phase 6 and 7 measurements show 60,977 → 62,321 visible instance triangles for P1 grid, and 112,356 → 127,272 for the charging view, with the same 29 prototypes. No additional per-instance draw path. See [after](Validation/Inside/assets.csv). All indoor transforms match the earlier manifests.
Release build passed 291 of 294 tests with 3 platform skips and no failures.

## 8 · Lens sweep

App built. 292 tests passed, 3 skipped. The regression creates a fresh session using the saved lens, checks all angles, horizon, chase isolation and exact eye continuity across pause under load. Reviewed the 45°, 65° and stock software images from P1 at 12 m. The 45° view cuts out most of the wheel as expected while 65° retains both gloves. See [lens sweep](Validation/Camera/frames.txt) and reproduce with Apex --indoor-review dist/Programme/Camera --lenses. Motion feel on a display has not been tested.

## 9 · Mixer

Built and ran 296 tests, 293 passed and 3 skipped. Impulse regression checks first arrival, inter-channel energy, directional reversal, stability and relative decay in P1 and Dock. Rendered 48 kHz stereo with the same speed ramp, throttle lift, impact at 1.2 s and motor off at 1.3 s. Active RMS stayed within 2% in both rooms. Dock tail RMS more than 400 ms after cutoff went from 2.42e-10 to 0.00177. P1 went from 0.000105 to 0.000842. Peaks stayed below 0.44 at 80% volume. See [before](Validation/Audio/before.txt), [after](Validation/Audio/after.txt), local WAVs in dist/Programme/Sound and Tools/Validation/Audio.swift. These are offline figures, not a listening test or validation of HDMI.

## 10 · Traffic

Across the two initial seeds at Club, Sport and Pro all 108 entries finished. Dock's 18 entries went from 20 to 2 recorded impacts and 35.54 to 34.56 s mean time. P1 went from 5 to 2 and 34.33 to 34.22 s. The 72 dry and wet outdoor entries agreed byte for byte. With six additional seeds, indoor impacts went from 44 to 15 and all 108 entries finished. See [initial](Validation/Traffic/before.csv), [revised](Validation/Traffic/after.csv), [holdout](Validation/Traffic/hold-before.csv) and [repeat](Validation/Traffic/hold-after.csv). Run bash Tools/Validation/run.sh Traffic with and without --holdout. The impact counter has a threshold and cooldown. It does not count every touch.
Release built, 294 tests passed and 3 skipped.

## 11 · Emissions

Release built, 296 passed, 3 skipped. Verified dry opponent sprites during a simulated slide and zero heat at rest, bounded contact output during a braking manoeuvre and the existing wet spray, pause and clock reset tests. The software renderer omits the Metal particle pass, so no visual approval or GPU cost claim.

## 12 · Grid

Captured four fixed cameras at station −14 m via Apex --indoor-review dist/Programme/Grid --grid-lights. [Transforms](Validation/Grid/frames.txt). Inspected one red, full red and lights out. Amber P1 boards turn green on release. The test verifies that only one luminous mesh is active at each count, and none on release. The race clock, scoring and cooldown are unchanged. Native Metal and simultaneous monitors remain untested.
Release built with 297 passed and the same 3 integration skips.

## 13 · CPU

The release application built and 298 tests passed with 3 integration skips. [Before](Validation/Performance/before.csv) and [after](Validation/Performance/after.csv) on this arm64 Mac are 144 samples per camera after 12 warm frames. Use bash Tools/Validation/run.sh Profile. The frame columns cover one vehicle tick, one field tick, scene setup, camera, vehicle geometry and landscape visibility. They exclude Metal encoding, upload, display, audio and SwiftUI. In the three-opponent driver view, median dynamic mesh construction went from 2.770 to 2.215 ms at P1 and 2.957 to 2.345 ms at Nuriootpa. P95 went from 2.809 to 2.251 ms and 3.331 to 3.108 ms. Both the counts and sampled vertex bits match. A separate regression byte-compares the combined mesh with independent kart builds. Solo medians also fell. Treat cold build times as noisy. Static bytes cover landscape, roof and hall prototype vertices only.

Matched indoor and outdoor transforms again after optimisation. Metal device creation remains unavailable, so GPU performance, memory occupancy, overdraw, temporal stability and the 60 FPS target have no sign-off. Run the existing --metal-review and indoor Metal review with --4k on a supported host before choosing GPU-side changes.

## 14 · Final review

**Local race timing.** Compare the [original field](Validation/Review/before.csv) with the [fixed clock](Validation/Review/after.csv). Seed 17, stationary player and three opponents, 3 s grid plus 15 s green. The maximum distance between samples of the same rival at different rates went from 0.1623 m to zero. Speed, station and clock match across 30, 60, 90, 120, 144, 165 and 240 Hz. Both traffic reports reproduced exactly. All 216 entries finished, including the 108 additional indoor entries with 15 per-kart impacts.

**Presentation.** A second launch test checked one second of driver-eye positions following one second of acceleration. At 144, 165 and 240 Hz, [before](Validation/Review/camera-before.csv) included 24, 45 and 120 stationary samples respectively. [After](Validation/Review/camera-after.csv) has zero in all seven runs. The scored endpoints stayed identical. At 90 Hz, the min and max visual travel per frame changed from 43–158 mm to 58–106 mm during the acceleration. Regression tests also checked the half-tick midpoint, pause continuity and reciprocal views in a two-driver session. This measures scene transforms on CPU. Metal presentation and window synchronisation remain unverified.

**Physics Lab.** All 56 paired runs produced exact per-tick replay for both solvers on this build. Both live input logs agreed. [Command-matched divergence](Validation/Review/paired.csv) is separate from [closed-loop test results](Validation/Review/summary.csv). On the electric slalom the two models finished 4.851 m apart after 6 s. Inspect [four contacts](Validation/Review/lab.png) and [standard](Validation/Review/standard.png) at tick 96. Exported both 720-row traces and verified rear ratios remain empty on the standard model. Replaced a segmented selector that failed to draw in ImageRenderer and rechecked the panel. All [vehicle cadence runs](Validation/Review/cadence.csv) matched.

The experimental electric stops from 16 m/s in 21.30 m versus 20.38 m at intake. Steady and ramped circle RMS errors were 0.081 and 1.178 m. The [handling grid](Validation/Review/handling.csv) includes 72 manoeuvres. The tests include zero-grip yaw at 1 m/s, 192 bumper configurations and releasing the brake before deliberately reversing. These checks validate numerical behaviour. They do not establish real tyre coefficients or human handling quality.

**Holdout circuits.** The [standard pilot report](Validation/Review/production.txt) remains byte-identical to intake at P1. The experimental [original](Validation/Review/original-pilot.txt) and [preview](Validation/Review/preview.txt) pilots returned clean 29.663 and 27.989 s flying laps. In the [transfer test](Validation/Review/transfer.csv) all four combinations cleared P1, Monarto, Nuriootpa and Port Elliot. Both experimental pilots completed Dock 12 with contact and failed to complete a Melbourne lap. The earlier low-speed steering approximation had helped them move away from walls. Both standard drivers also made contact at Melbourne. The [seven-speed sweep](Validation/Review/sweep.csv) preserved both steering profiles across 168 runs. At 75% of guide speed both experimental drivers cleared Melbourne. At 92% both cleared Dock 12. The gameplay defaults were not lowered. A repeated failure is still grounds to keep the model experimental.

**Release.** Built 0.39.0 (67) with the Metal library. The release suite ran 307 tests with 304 passes, three skips and zero failures. The skips were local UDP binding, Metal drawing and the secondary AppKit window. The interactive R3, dual displays, force levels, speaker listening and TV output remain untested. Both native GPU review commands returned no Metal device. The app and unzipped copy passed strict local signature verification. Signing was ad hoc. No Developer ID signing, notarisation or deployment took place.

**Footage.** The [P1 comparison](dist/Programme/P1-Comparison.mp4) compares the intake tree and this release on a 27.216 s driven electric lap. Each side is 960 × 540 at 30 fps. The 817-frame input manifests agreed byte for byte on station, camera vectors, speed, lighting and surface. Rendered with the game's software path. The soundtrack is the revised in-game mix, raised 18 dB for export with short endpoint fades. The decoded peak was −8.7 dBFS. Checked the opening and sampled cockpit and chase frames, decoded the file and scanned for blank frames and freezes. The largest changes in this lap are at the pit straight. In the central turns the visual difference is subtle. The [camera viewer](dist/Programme/index.html) includes 32 pairs, the lap and separate audio examples. It is for offline review and has no live game dependency.

## 0.39.1 · Dynamics checkpoint

Reproduced the 0.39.0 transfer CSV byte for byte before editing. The first release test run after the changes passed 308 of 311 with the same three platform skips. The [transfer report](Validation/Transfer/transfer.csv) has 36 clean laps from both four-contact pilots across six circuits at their original targets. Standard electric Melbourne still makes contact. The standard P1 benchmark is byte-identical to 0.39.0. The [sweep](Validation/Transfer/sweep.csv) includes 42 clean indoor experimental combinations at seven target fractions. At 0.97 the experimental original driver at Nuriootpa still makes contact and the Monarto preview still fails to finish three. These are above their nominal sprint targets.

The [indoor audit](Validation/Transfer/contacts.csv) uses the optional benchmark observer at 120 Hz. Both experimental electric pilots completed three clean laps in each of eight venues. Peak sideslip was 0.1063 rad. The four-stroke control in Melbourne still reports contacts for the original pilot. The axle reconstruction error was below 0.00001 m/s. A large inside-wheel slip can result from the two road speeds on a single axle. Sustained large slips at the multilevel venues still need wheel-speed data. The report samples both tyres above 10% of total weight at over 3 m/s with accelerator above 10%. It records model alignment before device filtering, not forces felt at the wheel.

[Bench](Validation/Transfer/summary.csv) and [direct commands](Validation/Transfer/handling.csv) compared with 0.39.0. The electric stop from 16 m/s changed from 21.301 to 21.044 m. Fixed and rising-speed circle RMS errors changed from 0.081 and 1.178 to 0.039 and 1.018 m. Peak rear slip angle in the ramp increased from 0.130 to 0.212 rad. The 17% pedal parking turn slows more, ending at 0.43 versus 0.91 m/s. Check parking and limit recovery before promotion. All 56 paired runs reproduced exactly per tick and all 28 vehicle cadence checks matched.

At Nuriootpa the original experimental pilot improved from 35.717 to 31.376 s. At 77 teeth and nominal 1.427 g the [previous path](Validation/Transfer/sprint-before.csv) took an estimated 30.499 s and the [revised path](Validation/Transfer/sprint.csv) takes 26.554 s. The latter is still 3.310 s above the race record even under optimistic assumptions. A raw curvature cap alone misses the time cost of reaccelerating. The fixed-seed [first race test](Validation/Transfer/traffic.csv) found 11 additional per-kart impacts on the faster guide. Most clustered around 82–87 m in traffic. This is a regression to investigate, not an accepted pace gain.

## 0.39.1 · Sprint traffic

The release suite passed 309 tests with three platform skips. [Original seed set](Validation/Passing/traffic.csv) now has four impacts in 108 finishes, down from 17 with the faster guide alone, and six at 0.39.0. Both outdoor fields are clean here. The [extra indoor seeds](Validation/Passing/holdout.csv) still have 15 impacts. The outdoor comparison below holds the revised guide, conditions, grid, difficulty and seeds constant. The extra seeds were used while comparing approaches.

| Recorded impacts per group | Before | After |
|---|---:|---:|
| [Additional outdoor one-lap races](Validation/Passing/sprints.csv), 216 finishes | 34 | 3 |
| Nuriootpa, three laps with player, 192 finishes | 276 | 201 |
| Monarto, three laps with player, 192 finishes | 224 | 167 |
| Two indoor venues, three laps with player, 48 finishes | 118 | 118 |

All 864 recorded driver runs finished across the five reports. For three laps compare [original seeds before](Validation/Passing/grid-before.csv) and [after](Validation/Passing/grid.csv), plus [additional seeds before](Validation/Passing/field-before.csv) and [after](Validation/Passing/field.csv). Counts include both participants when both register an impact. They are not unique crashes. Number zero is the scripted player. The [event trace](Validation/Passing/grid-impacts.csv) lists nearby drivers within 5 m, which does not assign fault. Starts and contested corners remain a problem. The Nuriootpa mean finish of the additional seeds rose from 116.2 to 117.1 seconds, while Monarto fell from 216.2 to 215.8. In single short CPU samples, three-rival Nuriootpa planning and contacts went from 7.67 to 8.92 µs per tick. This measures an opening segment only. No GPU claim.

## 0.39.1 · Opponent sound

Two electric opponents exchange distance rank midway through a synthetic pass at 48 kHz. [Before](Validation/Audio/pass-before.csv), right RMS in the second quarter was 0.00040, while left RMS was 0.03510. [After](Validation/Audio/pass-after.csv), levels were 0.02017 right and 0.02487 left. The left source stayed audible in the third quarter at 0.02150. The seven-source peak stayed below 0.12 and offline rendering took about 6.7 ms per second on this machine. This timing excludes per-frame geometry and device I/O. Repeated PCM was byte-identical. Both solo room renders matched their pre-change samples exactly.

The 315-test release run had three platform skips and no failures. Tests exercised independent two-stroke phases through a seat disconnect, spectral attenuation, the P1 annex and vertical rays at actual deck crossings. [Offline stereo A/B](dist/Programme/Sound/PassBy.wav) contains the old two-kart pass, the new pass and the new seven-kart field with identical export gain. Listen on the intended hardware before accepting mix balance.

## 0.39.1 · Rental transfer

[Before](Validation/Rentals/before.csv) and [after](Validation/Rentals/after.csv) compare both pilots in both directions on both models across 11 course and vehicle combinations. Of 264 laps, 221 and then 264 were contact free and within the road. Maximum absolute sideslip fell from 0.624 to 0.142 rad. The revised Melbourne electric guide takes 36.286 s versus 35.723. Forward experimental flying laps took 37.759 and 38.713 s versus 37.305 and 38.260. This is a pace cost, not evidence of better lap times. Experimental four-stroke Port Elliot changed from 40.254 to 39.867 s on the original pilot. Both standard Port Elliot pilots were unchanged.

The release run passed 313 of 316 tests with the same three platform skips. The expanded review passed all 56 paired replays and 28 cadence runs. P1 benchmarks, all five race CSVs and offline sounds were unchanged from the respective earlier 0.39.1 checkpoints. The [sweep](Validation/Rentals/sweep.csv) still shows the two high-target sprint faults. The [contact audit](Validation/Rentals/contacts.csv) still shows a peak loaded rear ratio of 0.83 in the Melbourne preview. Retain the experimental gate.

## 0.39.1 · Outdoor grid and first sprint audit

The [view transforms and lighting](Validation/Grid/outdoor.txt) matched byte for byte before and after. Compare the Robinson Park pole view [before](dist/Programme/Starts/Before/Barossa-0-3.png) and [after](dist/Programme/Starts/After/Barossa-0-3.png), and [lights out from fourth](dist/Programme/Starts/After/Barossa-3-0.png). Inspected 960 × 540 software views at Monarto A, The Bend GP and Robinson Park. The first Robinson Park pass placed the board closer to the track than the mapped tyres. The corrected pass uses the actual tyre wall. The P1 software renders for all four counts were byte-identical to the previous four frames. The grid test projects all lit face vertices from four boxes on eight layouts and both orientations at 16:9. This covers 64 frusta, not occlusion by moving drivers or hardware brightness.

The [raw observations](Validation/Sprint/observation.csv) and [pedal experiment](Validation/Sprint/metered.csv) use the same eight dry layouts in both directions. Reverse at Robinson Park is a test case only. Each of the two pilots runs two speed targets. A group must finish three laps, avoid contacts, stay on the road and keep peak absolute sideslip below 0.25 rad. The standard kart passed all 64 groups in both sets. Four contacts passed 21 without metering and 64 with it. On Monarto A the original 0.92 driver recorded three contact-free laps but only two within the road and 1.402 rad peak sideslip. At Nuriootpa the same driver's lap increased from 31.376 to 32.192 s with metering. This experiment isolates a controller contribution and cannot validate the physics.

The first packaged release run executed 317 tests with 314 passing and three platform skips. All 56 paired replays, 28 cadence runs, five race CSVs, both audio comparisons and the rental audit passed. The ad hoc signed ARM64 app and unzipped copy both reproduced all three P1 benchmarks. Metal review at both resolutions returned no device for both venue types.

## 0.39.1 · Sprint solver follow-up

At the same original speed targets with no throttle intervention, all 32 nominal dry groups passed. All 192 dry laps finished on the asphalt without contacts. Five higher-target groups exceeded the sideslip threshold. In the wet the two original-driver targets passed all 32 groups, while the preview pilot still lost control on some layouts. The standard model passed all 64 groups in each condition. Recompiling the earlier solver as a separate module for the wet control reproduced the initial dry CSV byte for byte.

| Three steady laps | Original 0.92 | Original 0.97 | Preview 0.94 | Preview 0.97 | Total |
|---|---:|---:|---:|---:|---:|
| [Dry before](Validation/Sprint/observation.csv) | 8 | 7 | 6 | 0 | 21/64 |
| [Dry after](Validation/Sprint/observation-after.csv) | 16 | 16 | 16 | 11 | 59/64 |
| [Wet before](Validation/Sprint/wet-before.csv) | 8 | 13 | 0 | 0 | 21/64 |
| [Wet after](Validation/Sprint/wet-after.csv) | 16 | 16 | 12 | 2 | 46/64 |
| [Dry, metered pilot after](Validation/Sprint/metered-after.csv) | 16 | 16 | 16 | 16 | 64/64 |
| [Wet, metered pilot after](Validation/Sprint/wet-metered.csv) | 16 | 16 | 16 | 16 | 64/64 |

The nominal experimental Nuriootpa lap changed from 31.376 to 31.266 s. The preview lap at 0.94 changed from 30.776 to 30.635 s. The [transfer report](Validation/Sprint/transfer.csv) and [speed sweep](Validation/Sprint/sweep.csv) count contact-free laps. Refer to the full audit above to identify excursions and lateral instability. The 23.244 s TaG 125 Light reference remains materially faster.

[Monarto input](Validation/Sprint/monarto-input.csv) replayed under six pedal ceilings, sampled every fifth tick from 1049 to 1324. For the unmodified input through tick 1154, before kerb contact, peak sampled absolute sideslip fell from 0.257 to 0.168 rad and loaded left-rear slip ratio from 0.728 to 0.340. Compare [before](Validation/Sprint/exit-before.csv) and [after](Validation/Sprint/exit-after.csv). Replaying the old recovery steering through tick 1324 increased peak absolute sideslip from 0.913 to 1.503 rad. The new response improves initial traction but does not guarantee recovery. The same preview pilot at 0.94 when allowed to respond to the new car completed three dry laps with peak sideslip 0.095 rad.

[Bench measurements](Validation/Sprint/summary.csv) compared with the [preceding build](Validation/Rentals/summary.csv) show the sprint stop from 16 m/s changing from 18.405 to 18.390 m. The steady circle RMS radius error improved from 0.029 to 0.021 m. [Breaking down the ramp](Validation/Sprint/circle.csv) shows lower RMS error through 10 s, then an increase from 0.898 to 1.379 m in the last two seconds. The requested 16 m/s on a 14 m radius would require 18.29 m/s² of lateral acceleration against a measured peak of 14.83. Overall ramp error worsened from 0.447 to 0.589 m. Retain this test for beyond-limit behaviour. [Direct control tests](Validation/Sprint/handling.csv) show the 17% parking turn ending at 0.964 versus 0.606 m/s for the two-stroke. The electric parking issue is unchanged. [Paired runs](Validation/Sprint/paired.csv) show no new contact counts against [the previous solver](Validation/Sprint/paired-before.csv).

## Build 68 acceptance

Release tests executed 318 cases, with 315 passes, zero failures and three skips. The unavailable cases require a Metal device, WindowServer and UDP loopback permission. The final run passed 56 paired replay tests and 28 cadence runs. All 864 race results, 264 rental laps, room samples, pass-by samples and three P1 benchmark reports were unchanged from the preceding checkpoints. Non-sprint handling metrics were unchanged except for CPU time. The expanded validation script was exercised with both wet and dry matrices, including the new fixed-input exit trace.

Rebuilt the arm64 package with the final sprint changes. Verified the ZIP, version 0.39.1 (68), strict ad hoc signature on the app and unpacked copy, three P1 benchmarks from both copies, and the four software grid frames from the final package. Both indoor and outdoor Metal checks returned no device at 1440 × 810 and 3840 × 2160. No GPU frame rate or real wheel, HDMI, listening, live opponent or online latency validation is claimed. The package is for local testing and has not been notarised.

## 0.39.2 · Sprint recovery and electric parking

[Archived results](Validation/Recovery) use the same pilots and controls as [0.39.1](Validation/Sprint). Load traces retain every tenth tick for the first passage. The full script records every tick. The pre-change branch and crawl probes used the archived core with its original coefficients. The measured outcomes are simulation comparisons, without rig calibration.

| Test | 0.39.1 | 0.39.2 |
| --- | ---: | ---: |
| Dry sprint, three clean on-road laps and peak absolute sideslip below 0.25 rad | 59/64 | 64/64 |
| Same in wet conditions | 46/64 | 64/64 |
| Monarto original tape, peak sampled absolute sideslip through tick 1154 / through 1324 | 0.168 / 1.503 rad | 0.0104 / 0.0976 rad |
| Fixed 14 m circle at 9 m/s, RMS radius error | 0.0205 m | 0.0247 m |
| Original 12 s increasing-speed circle, RMS radius error | 0.589 m | 1.777 m |
| Final 2 s of ramp, RMS radius error / peak absolute sideslip | 1.379 m / 0.268 rad | 4.234 m / 0.019 rad |
| Immediate 9 m/s demand, peak absolute sideslip / settling | 0.306 rad / 2.01 s | 0.812 rad / 3.38 s |
| Gradual 9 m/s demand, peak absolute sideslip / settling | 0.127 rad / 6.68 s | 0.020 rad / 6.68 s |
| Robinson Park original dry pilot at 0.92 | 31.266 s | 31.328 s |
| Electric, 17% rolling parking turn at 3 s | 0.427 m/s | 0.982 m/s |
| Electric, 17% straight from rest at 6 s with direct pedals | 0 m/s | 1.537 m/s |
| Electric full stop from 16 m/s | 21.044 m | 21.066 m |

The new contact kart runs wider even before 8 s, when RMS error rises from 0.051 to 0.096 m. The final 16 m/s demand requires 18.29 m/s² on a 14 m circle. The new model retains more speed while saturating the fronts. Full braking from that state produces 33 high-skid ticks and a larger recovery slide. A separate branch runs the same controller's speed ramp backwards at 1 m/s² and avoids lockup. Settling requires staying within 0.5 m, 0.5 m/s and 0.05 rad for the rest of the run, at least one second. The supplied 23.244 s TaG 125 Light race reference remains substantially faster than the pilot. No performance match is claimed.

Release tests executed 323 cases, with 320 passes and three unavailable platform checks (Metal, second window, UDP). The integrated review passed 56 paired replay cases, 28 vehicle cadence runs, camera sampling, all four sprint matrices on both models, 88 rental and 16 electric three-lap cases, audio checks and 864 scripted race entries. All five race result tables match the archived controls byte for byte. All 84 crawl cases end stationary, including the parked steering cases that exposed 1.5 mm/s of residual motion during development. A synthetic combined roll, pitch and kerb load verifies wheel lift in either direction. It does not establish actual lift frequency on track.

## 0.39.2 · Venue checks and packaged application

* [12 paired software views](dist/Recovery/index.html) at 1440 × 810. Indoor and outdoor settings files compared byte for byte. For the three [wet exit views](Validation/Recovery/station.csv), both runs used the same first passage through 319.40732 m, speed 8.629771 m/s, sideslip −0.02243 rad and rear loads 675.4 / 280.1 N. Both sides use the new dynamics. The overhead crop is a control view of the apex.
* P1 checks at −10, 12, 55, 112, 167 and 215 m. The largest visible defect against the onboard stills was a uniform stretched tyre behind the belt. The revised stacks separate at the shoulders in the 55 m view and leave clearance at the storage island at 215 m. The workshop and spectator areas still lack activity. The static vertex payload in the driver scene fell from 82,879,632 to 20,524,176 bytes. Instance data rose from 29,504 to 65,472 bytes. The [before](Validation/Recovery/indoor-before.csv) and [after](Validation/Recovery/indoor-after.csv) counts show fewer camera triangles at every sample, at the cost of 4–7 more instance draws. Map triangles fell from 489,844 to 118,284. These counts exclude render targets and other GPU memory.
* At Robinson Park the uniform ring of trunks obscured the open sightline down the access road. Inspected the dry, rainy, driver, chase and elevated views against the aerial. The new canopy breaks up the repeated silhouette. Distant hills still look planar. A second pass separated the chevrons from the leading zero on turn two. [Outdoor submission counts](Validation/Recovery/park.csv) fell from 254,208 to 243,072 camera triangles in the turn and 192,000 to 177,024 along the straight. No GPU timing inference.
* Final release suite after scenery changes ran 326 tests, 323 passed, zero failed. Metal device, second window and UDP loopback checks skipped. The integrated review in `.build/review.sZ5qsEZI` repeated the driving, replay, presentation, audio and race checks. The five traffic files matched the prior controls exactly. The new indoor geometry gate passed all 12 views.
* Built 0.39.2 (69) for arm64 with `./build.sh`. The ad hoc signed app and the extracted [archive](dist/Apex%20Kart%20Lab%200.39.2.zip) both passed strict signature, version and all three P1 benchmark comparisons. ZIP integrity passed. Both indoor and outdoor GPU commands at 810p and 2160p returned 2 with no Metal device. No live GPU, display pacing, R3, two-window, HDMI or real-player sign-off.

## 0.39.2 · Sprint brake response

[Physics Lab capture](Validation/Recovery/braking.png) · [72 branches](Validation/Recovery/pressure.csv) · [8,640 individual steps](Validation/Recovery/brake-sweep.csv)

All trials use the same four-contact sprint kart. In the 12 s branch the kart starts at 15.59 m/s and is already 5.86 m outside the target circle. Comparing end positions alone would conflate the earlier understeer with the braking event. The first filtered sample shows 0.188 rad front slip and near-unit peak front utilisation. The 8 s sample shows 0.063 rad and 0.973 respectively.

| Brake request cap at 12 s | First stopped axle, filtered / direct | Peak absolute sideslip over 1 s, filtered / direct |
| --- | --- | --- |
| 75% | Neither | 0.022 / 0.023 rad |
| 80% | Neither | 0.095 / 0.103 rad |
| 85% | Neither | 0.332 / 0.367 rad |
| 90% | 483 / 450 ms | 0.594 / 0.614 rad |
| 100% | 350 / 317 ms | 0.812 / 0.828 rad |

At full filtered demand, rear normal load fell from 977 N on tick 1 to 646 N on tick 36. Rear lateral force fell from 1,377 to 255 N while tread speed was still 2.48 m/s. The axle first stopped at tick 42 and remained stopped for 30 ticks. The original skid metric counted 33 ticks above 90%. At the same 350 ms the filtered 80% branch had 652 N rear load, 553 N lateral force and 8.47 m/s of tread speed. The load difference alone cannot account for the lost cornering force. Slide onset precedes complete lock. The large slide with both pedal modes rules out input filtering as the sole cause.

The sweep tests exact position and yaw replay of each reference, finite state, normal load conservation and all three approach times. The review script checks pedal response on the first step, no stopped axle or absolute sideslip above 0.05 rad for caps through 75%, and a regression ceiling of 0.85 rad on the adverse cases. These are simulator guardrails, not acceptance criteria for handling. The [live panel](Validation/Recovery/panel.png) and brake panel were inspected as SwiftUI renders. Hardware and mouse interaction remain unverified.

The final release run with the brake panel also passed 323 of 326 tests, with the same three platform skips and no failures. Integrated results in `.build/review.p7xEPMV2` matched both the previous full-resolution load trace and every tenth sample in the archived trace. The first file comparison used different sampling intervals. Matching the intervals resolved it. All 72 brake branches, four sprint matrices, P1 benchmarks, five race tables and indoor counts matched their controls. Negative tests rejected a deleted row, a delayed direct brake sample, an artificial moderate-pressure lock and a non-finite rear load. The packaged game reproduced all 22 indoor and 10 standard outdoor software PNGs and both settings files byte for byte. Package SHA-256 is `8ac5056aa30d83dad2a283557f7c1c93bb7b74e6f01cd3cbae4738b3d5fea10b`.

## 0.39.3 · 29 December 2026 · Controls and menus

The starting application was 0.39.2 (69). Preserved a [command and motion baseline](Validation/Rig/controls-0392.csv) before editing. A release run of [RigControl](Tools/Validation/RigControl.swift) matches all 2,160 sampled rows byte for byte across four kart types, three entry speeds and two control paths. It exercises reversal, modulated braking and acceleration after input acquisition. Physical stick feel and real pedal latency remain unmeasured.

[Physics Lab](Validation/Rig/forces.png) exports eight manoeuvres at 120 Hz with two dynamics models and two locks. The [first sweep](Validation/Rig/first-sweep.csv) and [revised sweep](Validation/Rig/forces.csv) cover 30,240 frames each. At 900° lock in the production slalom, RMS command was 12.744% initially and 23.762% after travel compensation. Classic was 32.389%. The aim is to preserve load variation. A larger RMS value alone does not indicate better feel. In the increasing-speed circle at 8.008 and 10.008 s the left pneumatic trail fell from about 7 mm to 1 mm while requested output fell from 32.7% to 28.2%. No simulated output exceeded the selected 40% cap. Stationary force was zero even when the production solver inferred lateral force at rest. No synthetic manoeuvre triggered the guard. Dedicated alternating-input tests exercise suppression and recovery.

The first Home layout occupied 440 points out of 3840. The new primary column occupies about 1423 points there. Captured Home, Settings, Circuits, Garage and Pause before and after at 1000 × 700, HD, QHD, ultrawide, UHD and 1920 × 1080 at 2×. Also captured Controls, Steering and the returning player state. Reviewed native SwiftUI stills with software game previews. A hosted R3 input journey caught stale focus on an immediate return. The revised entry animation and recreated page targets passed the same sequence. The hosted online journey verifies individual Home rows, code entry, room configuration and a simulated start. No live internet race, TV, physical controller or physical R3 was exercised.

The wider review passed 56 paired runs with exact replay, 28 display-rate runs and 72 braking branches with 8,640 observations. All four sprint matrices passed 64/64 on both solvers. P1 production flying laps were 27.216 s twice. Field scenarios still report 266 per-kart impacts among 288 finishers. These counts are not unique collisions. This warrants a separate investigation of the crowded races.

### 0.39.3 · Traffic and final release

The [repeatable race comparison](Validation/Rig/Traffic/) uses the same independent driver in grid slot three and three AI opponents. Each table contains individual results for three laps. The first two columns below count impacts across all karts. The last two count the scripted player alone.

| Group | Before | After | Player before | Player after |
|---|---:|---:|---:|---:|
| Grid, 144 finishes | 220 | 176 | 86 | 74 |
| Outdoor field, 288 finishes | 266 | 234 | 118 | 106 |
| Additional starts, 288 finishes | 406 | 374 | 178 | 170 |
| Total | 892 | 784 | 382 | 350 |

All 720 finished. The per-kart count fell 12.1% across equal fields. There are local regressions. Dock on the additional starts rose from 102 to 103, with the player rising from 43 to 54. Monarto player counts increased by one on Grid and four on Outdoor field. Do not interpret aggregate improvements as universal.

The extra starts used seeds 19, 32, 57 and 100. A trial failed on wet Monarto Pro 57 after a spin. Requiring only a rearward aim point caused long stops on tight sections. With the additional heading check the largest cumulative time below 1 m/s was 4.892 s on dry Nuriootpa Pro 100. The runner now rejects an unfinished race, 8 s or more of cumulative slow running per entrant or a group total higher than the original. Keep these four seeds in the regression set. They have been used for development. Another 432 opponent-only entries finished. See [review output](Validation/Rig/review.txt).

The final release test run took 45.865 s. Of 337 tests, 334 passed, zero failed and three were skipped for local UDP, Metal draw and the second AppKit window. The integrated runner passed again including exact controls, replay, brakes, sprint matrices, camera cadence and repeatable pass-by PCM. The arm64 release app and the copy extracted from the ZIP passed strict ad hoc signature verification, 0.39.3 (70) metadata checks and byte comparisons of the production, original four-contact and preview four-contact P1 benchmark output. ZIP SHA-256 is `cbb7a9370ab244c7ae8de2c50468fd18c761034cef7246880fe820aac2ab1003`. Both indoor and outdoor GPU reviews at standard size and 4K returned Metal unavailable. No new hardware frame rate or Metal image comparison is claimed. Verified all 78 SwiftUI gallery PNG sizes and end markers.

### Linked corners · separating wall and kart impacts

Rebuilt 0.39.2 in isolation with the new seed list. All 288 original rows reproduced byte for byte. On those starts the [original incidents](Validation/Rig/Traffic/incidents-before.csv) show 329 per-kart contacts with another kart and 77 wall strikes. The [updated incidents](Validation/Rig/Traffic/incidents.csv) show 295 and 79 respectively. Dock's scripted driver had 33 → 31 kart contacts and 10 → 23 wall strikes. Club 100 hit another kart at 5.117 s near station 37 m, then hit nine walls between 6.10 s and 23.49 s, including several with no rival within 5 m. These observations do not establish who caused the initial contact. The scripted driver follows a single guide and has no explicit spin recovery. Keep it fixed for comparisons.

Two isolated preview variants were rejected. Shortening the horizon as yaw rate rose moved the indoor Grid and additional starts total from 267 to 269. Converting local speeds with the length of a 4 m chord at each lateral offset gave 276. That lowered Dock additional impacts from 103 to 88 but increased the matching P1 total from 84 to 96. Neither variant is in the app. The [contact check](Tools/Validation/traffic_check.py) reconciles each driver's event count to the finish table and reports both categories. Negative tests rejected a dropped event, an unknown source and a non-finite closing speed.

A separate 0.39.3 release build with testing enabled passed the full runner with the new incident check. Its grid, field, starts, incident, control and force summary tables and all three P1 benchmark outputs matched the archived run byte for byte.

## 0.39.4 · 29 December 2026 · Build 71

Compared with the complete 0.39.3 build 70 working copy. The original Git commit is older. Hardware reported by System Information was a Mac Studio with Apple M5 Max. The tests exercised native arm64 code, SwiftUI hosting and the shared software rasteriser. No physical wheel or controller, window server or Metal device was available to this process.

### Input and feedback

* The new blocked-write test first failed against build 70. With the first nonzero magnitude held and the main thread occupied, the last configuration byte was 192 instead of 64 and the last magnitude was 180 instead of 441. The worker had started the previous direction. These are synthetic descriptor values. [The regression test](Tests/RacingCoreTests/FeedbackTests.swift) now requires one play in the latest direction with no main-thread callback needed to send it. Coverage includes a cancelled allocation, expiry, stop, suspension, storage and a simulated disconnect.
* A deterministic timing test injected an 82 ms reversal, an intentional interruption and a 500 ms game stall. It counted two long output intervals and one long game interval, excluding the pause. Only one of four nonzero commands reached 95% of its own limit. These are fixtures. Real USB return time, shaft torque, steering connection, clipping, oscillation, restoration and firmware behaviour remain unmeasured.
* The [2,160-row input baseline](Validation/Rig/controls-0392.csv) compared byte for byte, including the controller, USB, Classic, pose and yaw outputs. [Column force scenarios](Validation/Connection/force-summary.csv) also matched the previous summary exactly over 30,240 samples. The simulated production skidpad compressed all 1,440 requests at 270° lock and 12 at 900°. Compression denotes soft limiting. It is one reason to compare at the configured wheel range and avoid blindly increasing gain.
* [Hosted journeys](Tests/RacingCoreTests/RigJourneyTests.swift) exercise directional input, race setup, rematch, settings, lock persistence, Back, editing without leaving the row and a wheel confirm starting from keyboard mode. The no-device tests exercise the hat and button decoder, not a live HID connection. Initial capture review caught a truncated R3 heading and duplicated hints. Rechecked after correction. Separately captured the test-ready, direction and armed layouts with a simulated transport. The actual left and right actions now have distinct regions and a separate rest prompt.

### Display and venue review

[36 matched pairs](dist/Connection%20Review/index.html) include five native setup states across 1000 × 700, 1920 × 1080, 2560 × 1440, 3440 × 1440, 3840 × 2160 and 1920 × 1080 at 2×. The gamepad values are scripted. Verified image dimensions and completed PNGs. Visually inspected examples across all sizes including steering, wheel mapping, Classic, keyboard and gamepad. The steering profiles and brake endpoint remain visible without scrolling. This does not validate physical TV readability, accessibility speech, fullscreen transitions or input latency.

The six scene pairs are 1440 × 810. Matched all 32 camera records and compared the rendered files. Changes were confined to three Robinson Park and three P1 views. In the trackside view, fencing and low foliage break the bare shoulder along the access road. The added mass is less conspicuous from turn 02. The distant slopes are still too smooth relative to the supplied aerial. At P1 the charging lane and pit corner now show panel joins and fill hardware where the rail previously read as one long strip. The installed hall stays at 29 prototypes and 86,845 unique triangles. Placements rose from 789 to 848, and the pit camera went from 36,075 to 41,507 visible triangles in the [geometry report](Validation/Connection/Views/indoor-after.csv). Tests cover mitres, joint placement, rail alignment in both directions and clearance from track, road and pits. There was no new photographic survey of the hall.

### Race and handling investigation

At Dock, Club seed 100, the [original trace](Validation/Connection/Traffic/dock100-before.csv) at 5 s shows a 1.424 m station gap and 2.215 m/s lateral closing speed. The scripted kart was pulling away at 2.618 m/s, so the 580 ms endpoint missed the earlier overlap. Compared the endpoint check, entering overlap, and a swept rectangle approximation. Entering overlap reduced the extra-start totals to 324 versus 368 for the swept alternative in isolation. [The subsequent trace](Validation/Connection/Traffic/dock100-after.csv) still contains kart contact. The linked sequence of wall hits was avoidable.

On the first candidate, Monarto rival wall contacts went from seven to eight in the extra starts. At 140.8 s in dry Pro 100, kart 1 had 0.50 rad body slip while still carrying 16% brake. Releasing only the brake left a non-finisher elsewhere. A mirrored [braking test](Validation/Connection/Traffic/brake-catch.csv) at 24 m/s, 26% steer and 98% brake used 30–36 ticks of initial braking then one second to return to a target lane. For the 36-tick case, peak slip fell from 0.261 to 0.120 rad and maximum centreline displacement from 4.653 to 2.248 m. Tests gate the signed manoeuvre in both directions. The driver changes commands only.

Checking the second seed group separately exposed 26 Dock rival wall hits versus 16 on build 70. Sport 65 kart 1 hit a wall at 23.44 s, crossed the lane with over 0.4 rad of slip and continued into a series of impacts. Compared throttle lift, lifting both pedals and coordinating steering with the lift. Retained the coordinated response and checked for resumed drive after left and right deflections. The additional incident report is reconciled against all 288 driver totals independently of the earlier group.

[Three-lap results](Validation/Connection/Traffic/comparison.csv) · 252 races, four drivers per race, all 1,008 finishers in each build. Counts are per driver. One kart-to-kart encounter can contribute to both drivers. Station and contact traces refer to the scripted driver as number zero. The 0.39.3 reserve CSV was reproduced with the unmodified earlier release module and the new seed list, then compared byte for byte.

| Group | Drivers | All contacts, 70 → 71 | Scripted driver, 70 → 71 | Mean finish in seconds, 70 → 71 |
|---|---:|---:|---:|---:|
| Two original seeds | 144 | 176 → 122 | 74 → 55 | 142.582 → 142.317 |
| Outdoor field | 288 | 234 → 190 | 106 → 90 | 166.042 → 165.235 |
| Extra starts | 288 | 374 → 285 | 170 → 135 | 141.413 → 140.831 |
| Reserve starts | 288 | 388 → 261 | 177 → 118 | 141.793 → 141.867 |
| Total | 1,008 | 1,172 → 858 | 527 → 398 | |

The [breakdown](Validation/Connection/Traffic/contacts.txt) and [incident log](Validation/Connection/Traffic/incidents.csv) show Dock player wall counts 23 → 3 and Monarto rival wall counts 7 → 0 in extra starts. Dock rival walls in the [reserve group](Validation/Connection/Traffic/reserve-incidents.csv) fell from 16 to 10 after reaching 26 in the intermediate candidate. The longest accumulated sub-1 m/s time in that group was 1.758 s, down from 2.933 s in build 70 and 4.833 s in the intermediate pass.

**Residual regressions.** In extra starts the P1 player had one additional kart contact and the largest individual recorded impact speed increased from 11.562 to 12.081 m/s. Inspect Dock dry Pro seed 100, driver 1 at 34.283 s and wet Nuriootpa Pro seed 100, driver 1 at 17.966 s. In reserve starts the Monarto player had two wall contacts versus one. Counts in aggregate do not establish good on-track etiquette. These seeds now belong to regression testing. Use unseen grids and human opponents for independent judgement.

### Build, regression and CPU evidence

* Release XCTest completed in 52.341 s. **347 discovered, 344 passed, zero failures, three skipped.** The sandbox denied the loopback UDP bind, no Metal device was available, and the second-window test requires a window server. SwiftPM warned about the native build system option and the existing mesh trailing closures. The [full review](Validation/Connection/review.txt) passed 56 exact replay pairs, 28 display-rate cases, 72 brake branches with 8,640 samples, all three-lap groups, the one-lap suites and all eight 64-case sprint comparisons. The 120 Hz driving path and [cadence results](Validation/Connection/cadence.csv) are preserved.
* [P1 benchmark](Validation/Connection/p1.txt) produced two clean 27.216 s flying laps. The supplied 27.396 s onboard median and 25.777 s separate best are contextual references with unknown operating settings. [Room responses](Validation/Connection/acoustics.txt) and [opponent pass-by](Validation/Connection/pass.csv) ran offline. The pass-by PCM repeated byte for byte. The indoor 400 ms tail RMS was 0.000842 at P1 and 0.001765 at Dock. No physical listening, HDMI, multiplayer, thermal or long-session test was possible.
* Paired release [CPU harness](Tools/Validation/Profile.swift) with 12 warmup and 144 measured samples per case. Median of three runs per build on the M5 Max, alternating before and after. The interval includes vehicle and rival simulation, scene setup, vehicle mesh generation and camera visibility. It excludes Metal execution, command submission, display and input latency. Raw CSVs are in [Validation/Connection](Validation/Connection/).

| Scene | CPU preparation p50 ms, 70 → 71 | CPU preparation p95 ms, 70 → 71 | Mesh p95 ms, 71 |
|---|---:|---:|---:|
| P1 solo | 0.665 → 0.668 | 0.767 → 0.826 | 0.823 |
| P1 + three | 2.374 → 2.399 | 2.767 → 2.783 | 2.762 |
| Robinson Park solo | 0.702 → 0.703 | 0.812 → 0.821 | 0.811 |
| Robinson Park + three | 2.471 → 2.475 | 2.820 → 2.866 | 2.843 |

The largest measured CPU component was building vehicle vertices. P1 solo p95 rose by about 0.060 ms. Small timing differences need a longer interactive run. Three-rival AI tick medians were 10.875 µs and 9.000 µs respectively. Robinson Park static vertex data rose by 2,506,176 bytes to 85,455,216. P1 fell by 12,096 bytes to 19,815,120. These totals exclude textures and instance transforms. No inference about 60 FPS or GPU headroom is warranted.

The local [release check](Validation/Connection/package.txt) covers the arm64 app, ZIP integrity, strict code signature checks on both copies and production plus two experimental P1 benchmark comparisons. Local ad-hoc signing does not provide notarisation. Both indoor and outdoor Metal attempts at 1440 × 810 and 3840 × 2160 returned 2. The original and extracted binaries were checked without enabling any hardware force output.

Compared all 32 software-rendered PNGs from the final packaged application and both camera manifests byte for byte with the reviewed candidate. The gallery script exercised all 72 links, the slider and the active selection with a simulated DOM. The [local ZIP](dist/Apex%20Kart%20Lab%200.39.4.zip) has SHA-256 `05266a43959bc2f20e08217f3704a21a9eb7409e45fc1e4c14db592abb3a8a6a`.

## 0.39.5 · 29 December 2026 · Build 72

### Closing the two Pro 100 incidents

The [before](Validation/Rejoin/approach-before.csv) and [after](Validation/Rejoin/approach.csv) traces give the first rival's position, control inputs and vehicle motion at 20 Hz. The originals were retained at three decimal places. The new capture starts earlier. Compared the last 36 samples in the 1.8 s windows before 34.28 s at Dock and 17.96 s in the wet at Nuriootpa. This compares race time, not identical kart positions. The peak absolute cross-track speed fell from 5.22 to 2.59 m/s at Dock and from 12.00 to 6.51 m/s at Nuriootpa. Neither driver hit a wall in those races in build 72. The Nuriootpa driver still exceeded the nominal lane limit by 0.07 m in that window. The lane includes a kart clearance allowance.

The [new mirrored test](Tests/RacingCoreTests/TrafficPreviewTests.swift) failed with the original plan still asking for 15 m/s while returning from 3 m off line at 12 m/s. It now requests a speed below 12 m/s there and still asks for 15 m/s on line. A synthetic 12 m/s incident injected into a separate CSV copy was rejected by the peak speed check.

### Three-lap results

[Race comparison](Validation/Rejoin/summary.csv) and [incident totals](Validation/Rejoin/checks.txt). Each comparison counts a recorded contact once for each affected driver. The same incident can count twice. There are 252 established races plus 108 challenge races. **All 1,440 drivers finished in both builds.** The earlier comparison with build 70 covers only the first 252 races.

| Group | All contacts, 71 → 72 | Scripted player, 71 → 72 | Mean finish in seconds, 71 → 72 |
|---|---:|---:|---:|
| Original two seeds | 122 → 131 | 55 → 60 | 142.317 → 142.120 |
| Outdoor field | 190 → 186 | 90 → 89 | 165.235 → 165.356 |
| Extra starts | 285 → 260 | 135 → 127 | 140.831 → 140.390 |
| Reserve starts | 261 → 228 | 118 → 110 | 141.867 → 141.515 |
| Independent challenge | 406 → 385 | 184 → 175 | 140.830 → 140.845 |

The original four sets changed from 1,172 in build 70 to 858 in 71 and 805 in 72. The scripted player recorded 527, 398 and 386. Extra-start peak closing speed fell from 12.081 to 7.118 m/s since 71. In the separate [challenge](Validation/Rejoin/unseen-incidents.csv), seeds 107, 113, 128, 139, 151 and 163 were run after choosing the approach. Peak closing speed went from 10.527 to 7.317 m/s. Observed regressions include nine additional contacts in the first group versus 71, an increase in maximum accumulated slow time in the new group from 2.075 to 2.358 s, and one more rival wall hit each at Monarto and P1 in that group. The toughest new incident involved the scripted player at Nuriootpa. The script is fixed and cannot establish the judgement of a real opponent.

### Regression and performance

Release XCTest found 348 tests. **345 passed, zero failed, three skipped** in 49.678 s including the same UDP, Metal and second-window limitations. The [full review](Validation/Rejoin/review.txt) passed. The input tape, force summary and production P1 benchmark match 71 byte for byte. The release review tools reproduced the trial race tables and the six challenge grids. The 30 new hosted SwiftUI setup PNGs also match the [gallery](dist/Connection%20Review/index.html) byte for byte.

Repeated the earlier CPU comparison against build 70. Median p95 preparation with three rivals was 2.914 → 2.786 ms at P1 and 2.862 → 2.856 ms at Nuriootpa. Three-rival AI tick medians were 11.083 → 11.208 µs and 9.375 → 9.708 µs. See [raw measurements](Validation/Rejoin/). This run does not establish a frame rate or an interactive speedup. Physical controls, real display switching, device audio, Metal rendering and multiplayer still require validation on the rig.

The [build 72 ZIP](dist/Apex%20Kart%20Lab%200.39.5.zip) passed integrity checks. Its SHA-256 is `74f668c775d53a3ddd657bf2bc34136b525b44e06294afa451eb60723d30eafb`. Both the original and extracted arm64 apps passed [strict local signature checks and all three P1 comparisons](Validation/Rejoin/package.txt). All 32 software-rendered venue PNGs and both camera manifests from the final app matched the reviewed candidate exactly. All four Metal probes reported unavailable. This is an ad-hoc local build without notarisation.

## 0.39.6 · Wheel and controller baseline

All 486 source and measurement files in the build 72 archive matched at intake. The first focused test run passed 34 cases. New tests then failed ten assertions on the old column ramp. A 60 Hz step fixture requested force on the old side for 33.33 ms. These are force model samples, not measured motor behaviour.

[Before](Validation/Seat/rim-before.csv) and [after](Validation/Seat/rim.csv) use two karts, two travel settings, mirrored inputs and 30, 60 and 120 Hz force updates over 120 Hz physics. Of 6,048 samples the number requesting a magnitude of at least 0.1% against the filtered torque fell from 100 to zero. The breakdown was 64 in the isolated step, 34 in the fast reversal and two in the sweep. Time to the first command on the new side can still be one update. The separate 30,240-sample [Physics Lab](Validation/Seat/summary.csv) suite fell from 27 such samples to zero. The pre-existing Xbox, USB and Classic command tape remained byte-identical. The second focused release run passed 45 tests, including short taps, single camera change, held inputs, stale events, mapping and reattachment. A real rim may feel the neutral transition. Check it at low power on secured hardware.

### 0.39.6 · Player journeys and environment review

* [Interactive before and after](dist/Race%20Room%20Review/index.html) includes online entry, keypad, setup, trust prompt, host and full guest roster. Six configurations cover 1000 × 700, HD, QHD, 3440 × 1440, 3840 × 2160 and 1920 × 1080 at 2×. These are native SwiftUI images with example data and offscreen hosted navigation. A missing editor symbol in an older capture reflects ImageRenderer limitations. The new server capture substitutes placeholder text for the editors. The keypad, invitation, driver list and circuit use the game views. Inspected examples include a small invitation, HD server, QHD guest, ultrawide entry, Retina keypad and 4K host. Checked the comparison slider and links against all 80 files.
* The first host design failed four existing navigation assertions. After regrouping, the small hosted pad test again traverses Home, code entry, setup, garage and start. The wheel test drives two HID edges between simulated polls at a 4K viewport, enters twelve characters, accepts Continue and backs through missing-server setup with the same code. Isolate the empty relay setting from another test’s process-wide registered default. Malformed paste retains partial progress. A full invite waits for confirmation. No internet relay, HID hardware or physical TV was exercised.
* The first rural review showed abrupt rectangular tree lines and an unchanged secondary stand. The revised slopes taper the tree lines, break up scaffold branches and vary canopy heights. The anchored circuit, dry verge, ripple strips and open centre remain. The P1 pit view showed blank room frontage and identical spherical helmets. The revised view shows the layout behind the glazing, guide to flags, shelf sizes and visor shapes. The window mullions partly obscure counter lettering. In the reviewed P1 driver views the arms are above the legs. Some bare straight trunks, stylised distant fields, unoccupied seating and open aprons remain visible.
* The new geometry is assessed with the software rasteriser and the shared materials. Both camera manifests matched across all 32 poses. No inference about temporal filtering, Metal shading at speed or 4K presentation should be drawn from these stills.

### 0.39.6 · Recovering slide

The first release run passed 353 tests with three skips. All five race cohorts matched 0.39.5 exactly at that point. See the 120 Hz [earlier trace](Validation/Seat/merge-before.csv) and [revised trace](Validation/Seat/merge.csv). This is a scripted player with three rivals. At 9.0 s, the player had roughly −0.40 rad of sideslip. The closing rival previously used 43% throttle at 14.48 m/s. It now uses 47% brake at 12.83 m/s. Two earlier contacts at 8.03 s and 8.66 s remain. The 7.32 m/s contact at 10.17 s, the next bump at 10.72 s and the player’s wall strike at 11.93 s no longer occur. At 11.5 s the rival went from 0.16 to 10.58 m/s.

The first isolated test incorrectly assumed that aiming at the proving ground guide would hold a parallel lane. The guide actually leads toward the other kart from one side. Measured clean traffic using the same offset at the other kart’s station, verified acceleration in both directions and checked small yaw against that clean pass before asserting the speed drop for the larger slide.

The first revision cut the 432-driver challenge set from 385 to 373 incident records, but introduced a dry Monarto Pro 151 player wall strike at 702.62 m and 5.07 m/s. That driver lost 5.47 seconds. Inspecting the earlier encounter showed the other kart’s separation increasing rapidly while the driver still treated its large slip as a potential return. The revised prediction accounts for relative lane drift and bounds the recovery by available lateral acceleration. The complete Monarto 151 incident sequence matches build 72 again. A new guard in `traffic_check.py` failed on the discarded run and passed on the revised one.

Across [1,440 finishers](Validation/Seat/races.csv), build 72 to 73, per-driver impact counts went from 1,190 to 1,177 and scripted-player counts from 561 to 556. An impact between two karts can contribute two records. The challenge cohort finished at 374, including 170 on the player. In the [three cohorts with incident details](Validation/Seat/contacts.csv), records above 5 m/s dropped from 12 to 7 and the Nuriootpa challenge peak fell from 7.32 to 4.15 m/s. The starts cohort gained two records at Nuriootpa, one involving the player. Its local peak dropped from 3.85 to 2.82 m/s. In the field cohort the player gained one record at unchanged total. The largest change in cohort mean finish time was 0.074 s. All drivers finished. The most serious remaining challenge contact is a 7.20 m/s Dock wall strike by the scripted Sport 107 driver. The evidence supports the targeted recovery change. Additional starts and human assessment are required before claiming general improvements in racecraft.

### Build 73 validation and performance

[Final release tests](Validation/Seat/tests.txt) ran 357 cases with 354 passes, zero failures and three platform skips. The sandbox denied loopback UDP, Metal returned no device and a live second window needs a window server. [Full review](Validation/Seat/review.txt) covered 56 exact paired replays, 28 cadence runs, 72 brake branches with 8,640 samples and 64 three-lap passes in each of eight sprint configurations. The final rerun ran independent traffic commands concurrently and measured CPU preparation separately after those jobs finished. [Build 72 comparisons](Validation/Seat/checks.txt) matched the controller, handling, contact, load, camera and sprint traces. Only output and slew flags changed in the 30,240 force records. Both room audio and pass-by PCM were identical. Timing varied in the pass-by CSV. No HDMI listening, real HID, on-screen GPU or internet validation took place.

[CPU measurements](Validation/Seat/profile.txt) are medians of three alternating optimized runs, 12 warm-up ticks and 144 measured ticks per venue and field size. Columns are build group, venue, opponent count, median drive and race step in µs, preparation median and p95 in ms, mesh p95 in ms and static mesh bytes. The six corresponding CSV files include the full headers. Preparation includes the scripted 120 Hz tick, camera, vehicle mesh and CPU visibility, excluding Metal, display, HUD and audio.

| Venue and opponents | Build 72 mesh p95 ms | Build 73 mesh p95 ms | Preparation p95 ms before → after |
|---|---:|---:|---:|
| P1 solo | 0.693 | 0.513 | 0.695 → 0.515 |
| P1 + 3 | 2.268 | 1.789 | 2.281 → 1.802 |
| Nuriootpa solo | 0.664 | 0.521 | 0.669 → 0.526 |
| Nuriootpa + 3 | 2.495 | 1.924 | 2.516 → 1.939 |

The initial full digest matched before the scenery changes. After those changes it differed on Nuriootpa because the historical sampler also folded in the visible static batch count. Rebuilt the verified 0.39.5 archive with the new `Profile --all-vertices` mode to isolate the dynamic stream. All positions, colours and normals contributed to matching rolling checksums in all four [before](Validation/Seat/vertices-before.csv) and [after](Validation/Seat/vertices-after.csv) cases. The tube reference test compares actual bytes for 72 combinations. Static geometry grew by 331,776 bytes on P1 and 3,775,104 bytes at Nuriootpa. In the [P1 frustum audit](Validation/Seat/indoor-geometry.csv), submitted driver-view triangle deltas ranged from −1,152 to +4,396. These CPU timings do not establish a GPU frame rate.

The [local package](Validation/Seat/package.txt) is arm64, ad-hoc signed and unnotarised. ZIP integrity, strict signature checks, version and three P1 benchmark comparisons passed for the app and its extracted copy. SHA-256 is `cae23777733e413de325004ecd14ac753b78451647ec806d85646863041cbde7`. The four standard and 4K indoor and outdoor Metal probes returned unavailable. The build still reports Swift warnings including legacy trailing-closure matching and a deprecated native build-system flag.

All 32 PNGs and both frame manifests from the final app matched the reviewed software candidate byte for byte. The additional 48 offscreen menu captures included circuits and garage at 4K. Their backgrounds reflect the updated venue. Hardware viewing comfort, real motion, speakers, network conditions and physical handling remain open checks.

## 0.39.7 (74) · Driver reach, strip contact, route selection and R3 freshness

29 December 2026. Intake was the 0.39.6 working tree. [Release tests](Validation/Posture/tests.txt) · [scenario checks](Validation/Posture/checks.txt) · [previous build comparison](Validation/Posture/comparison.txt) · [package](Validation/Posture/package.txt).

### Driver inspection

Use the [offline viewer](dist/Driver%20Review/index.html), [12-second sweep](dist/Driver%20Review/Steering.mp4) or the [previous](Validation/Posture/Before.csv) and [revised](Validation/Posture/After.csv) arm samples. The left panel is the earlier rig. Both revisions use the same kart spawn, environment, input sequence and external camera transforms. The eye camera follows each head. Captures isolate posture before the kerb edit. The film pairs two views of sampled steering, brake, throttle and lateral load, with 25 source poses per view played forward and backward. These are native Scene software previews, not real-time GPU video.

Inspected side, front, three-quarter, overhead, driver and chase renders at centre, half and full steering both ways on a two-stroke kart, forward-stop RT8 and P1 electric kart. Reviewed both complete 25-frame club sweeps and inspected the comparison film at one-second intervals. Each build provides 130 images. The earlier neutral front view has the elbows nearly at the shoulders. The new forearms reach forward from lower elbows, the torso sits back into the bucket and more of the front wheels are visible. No elbow reversal appeared in these samples. Full lock still occludes part of the lower view. Gloves and rigid suit contours are visibly simplified. An 84 mm extreme shoulder excursion needs corroboration.

|Neutral club pose|73|74|
|---|---:|---:|
|Upper arm lateral spread per side|174.6 mm|80.8 mm|
|Elbow below shoulder|31.9 mm|161.4 mm|
|Included elbow angle|94.65°|118.51°|
|Forearm to grip deflection|51.59°|7.74°|

DriverRigTests sampled 25,974 arms across 481 inputs, both sides, three seat stops, three loads and three braking states. Max elbow or wrist change 3.076 mm per 0.4125° of wheel rotation. Included angle 93.76–147.93°, maximum wrist proxy 24.59°, maximum shoulder travel 84.22 mm, peak length or grip error 1.2e−7 m. The separate padded-leg check exceeded 145 mm centreline clearance at three pedal pressures. These are continuity and construction tests. They do not validate individual comfort or all mesh intersections.

### Circuit and race checks

[Measured geometry](CIRCUIT_ACCURACY.md) · [exit replay](Validation/Posture/sweeper.csv) · [race metrics](Validation/Posture/races.csv). Checked 40 catalogue entries and 39 reverse variants for finite paths and speed plans including the closing edge. Registry matching covers 21 venues across eight jurisdictions, six playable sites and eleven named layouts. Verified selected direction through time trial for Monarto A–D and Bend GP, Sprint and Challenge. Nuriootpa suppresses reversal. Reviewed both software angles nine metres before all seven Robinson Park apexes against the same stations before mapping. Short outboard cues appear on exits, and paint terminates before several unworn entries. The model is a plan fit. No survey, GNSS or independent edge capture was available.

The first mapped four-contact test crossed the dry edge by 0.876 m at 473.03 m. With blended tread contact alone the largest departure became 1.571 m. The whole-lap speed experiment brought player contacts in the field set to 107 against a ceiling of 106. A single-bend correction missed the reverse wet edge by 0.630 m. Discarded both. The final linked-pair solution reduced the largest absolute dry offset over the closing sector to 3.026 m. At 0.97 the original diagnostic pilot’s dry four-contact flying lap changed from 30.163 to 30.206 seconds. All 512 nominal, metered, dry and wet sprint cases completed three on-road laps with both contact models and both drivers. Changed sweep and transfer results were confined to Robinson Park. The Monarto load trace matched. Three wet Robinson load traces changed by one sample each.

All race sets met existing guards. Player contacts in grid/field/starts/reserve/unseen changed from 59/90/128/109/170 to 56/90/132/109/169. Per-driver impacts count each participant. Across those sets the player total stayed at 556. Overall per-driver impacts increased from 1,177 to 1,185. Compare [previous starts](Validation/Posture/incident-Before.csv) and [new starts](Validation/Posture/incident-After.csv). At Robinson Park the net increase in starts was three player contacts in the 100–200 m band and one at 200–300 m. All were kart contacts, with player peak closing speed unchanged at 2.82 m/s. Investigate the additional mid-lap traffic before changing further speed plans.

### Hardware, interaction and complete release

359 passed, three skipped, zero failures. The [three separate relay tests](Validation/Posture/relay.txt) passed with mock sockets covering eight seats, routing and rematches. Loopback UDP was denied, a second native window requires a window server and no Metal device was visible. Mock delayed allocation reproduced an obsolete first nonzero force report with bytes 32/4/90/0 instead of the latest 32/4/185/1. The regression now passes. Matched all 2,160 control rows, 30,240 force samples, rim report, recovery, handling, camera cadence, brake branches and acoustic buffers. The broader suite checked 56 paired replay runs, 28 display-rate runs and 8,640 brake samples. Hardware feel and listening quality remain untested.

Reviewed SwiftUI software captures of eight major screens at 1000×700, 1920×1080, 2560×1440, 3840×2160, 3440×1440 and 1920×1080 at 2×, plus 21 matched route-picker pairs at small, wide and 4K sizes. Hosted pad and simulated wheel journeys covered preview, start, pause, tuning, lobby and rematch paths. The site diagram retains the unused loops in grey while the coloured route and start arrow change. Short routes are smaller. Secondary text needs a seating-distance check. No gross cropping seen in the inspection sheets. Tested the offline viewer’s 260 references and 18 selections with simulated DOM events. No physical fullscreen TV, HDMI output, accessibility reader, force wheel, Xbox pad or real relay test was available.

[Before CPU sample](Validation/Posture/profile-before.csv) · [After CPU sample](Validation/Posture/profile-after.csv). A single paired release run on arm64, with three opponents, took 1.85 → 1.93 ms at the 95th percentile for P1 CPU frame construction, and 1.96 → 2.01 ms at Robinson Park. Solo 0.51 → 0.54 and 0.53 → 0.55 ms respectively. Dynamic vertices rose by 1,320 solo and 5,712 with three opponents. Static data increased by 5,904 bytes at Robinson. Allow for timing variation. These timings exclude display, shader and GPU cost.

The arm64 app and unpacked ZIP passed strict local code-signature checks, version and ZIP integrity checks and all three P1 benchmark comparisons. Local ad-hoc signing only. Reviewed matched packaged software renders of P1, Dock, Melbourne, Monarto, Robinson, paddock and trackside scenes. Both GPU modes at low and 4K reported unavailable. No real presentation cadence or GPU quality claim. The build still emits Swift trailing-closure and build-system deprecation warnings.

### Reproduction

Use a release test build with testability before compiling review tools. Run the repository review script or its equivalent with independent race cases in parallel. The latter was used here. Review output paths are local and can be regenerated. Use a fresh destination to retain the matched pairs.

```sh
export CLANG_MODULE_CACHE_PATH="$PWD/.build/cache"
swift test --build-system native --disable-sandbox --cache-path "$PWD/.build/cache" -c release
bash Tools/Validation/review.sh
bash Tools/Validation/run.sh PoseReview .build/new-poses
bash Tools/Validation/run.sh CircuitReview .build/new-circuit
bash Tools/Validation/run.sh MenuReview .build/new-picker --layout small tv wide
bash Tools/Validation/run.sh MenuReview .build/new-menu
python3 Tools/Validation/registry.py .build/new-circuit/routes.csv
bash Tools/Validation/run.sh Profile
```

For an offline comparison use two PoseReview outputs named Before and After in a common directory, then pass the directory to Tools/Validation/steering_review.sh (FFmpeg and rsvg-convert) and Tools/Validation/driver_review.py. The 73 baseline required a diagnostic adapter for the old elbow solve. Its original measurements and image pairs are retained.

## 0.39.8 (75) · 29 December 2026

Baseline 0.39.7 (74). The [release log](Validation/Reach/package.txt) covers native arm64 build, ZIP integrity, strict verification of both ad hoc signatures and packaged P1 runs in production, original four-contact and preview modes. No Developer ID, notarisation or clean-machine installation test. [Final Swift tests](Validation/Reach/tests.txt) ran 367 tests with zero failures and three skips. UDP binding, a live Metal device and the independent second window were unavailable. [Relay](Validation/Reach/relay.txt) ran three passing tests. No real peer, HID wheel or physical pad was used.

### Driver

* Compared [200 arm records per revision](Validation/Reach/Before.csv) with [the revised rig](Validation/Reach/After.csv). The [viewer](dist/Reach%20Review/index.html) includes both RT8 stops, electric P1 and two-stroke Robinson Park. Inspected rendered driver-eye, front, side, three-quarter, overhead and chase views, at rest and during steering. Both stops and electric have five poses per camera. Club also has 25-frame eye and three-quarter sweeps from −99° to +99°. Corrected a P1 divider occlusion in the comparison camera and rerendered the same view from the baseline. A simulated DOM traversal exercised all 24 camera and kart selections and resolved 320 image paths.
* [Lock-to-lock film](dist/Reach%20Review/Steering.mp4). The club driver now keeps a smaller elbow spread and a more rising forearm in profile. At rest, shoulder-to-elbow drop rose from 161 to 176 mm and lateral spread fell from 81 to 67 mm. The forward RT8 spread increased from 139 to 140 mm. The neutral shoulder-to-knee relationship and the grip silhouette are improved in the sampled views. The forward seat remains the most crowded and the glove shape at lock needs a second observer. No claim of anatomical certification or universal comfort.
* Across 25,974 arm samples per sweep the maximum shoulder excursion relative to the chest fell from 84.22 to 38.69 mm. Elbow included angles changed from 93.76–147.93° to 91.14–148.05°. Peak wrist deflection rose from 24.59 to 25.04°. Maximum sampled joint movement rose from 3.076 to 3.106 mm per 0.4125° input increment. Largest link or grip residual was 1.2e−7 m. Static viewer elbow-to-thigh axis minimum decreased from 166.8 to 157.3 mm. These are skeletal distances. There is no triangle-level intersection guarantee. New tests check rigid collarbone, pedal reach and cuff continuity.
* [Wet corner](dist/Reach%20Review/Loaded.mp4) isolates the player in both cameras. Club 19 from 12 s at 120 Hz, every fifth tick, 120 frames at 24 fps. [Sampled loads](Validation/Reach/loads.csv) matched byte for byte. Lateral acceleration ranged from −9.79 to +9.85 m/s² with braking up to 5.27 m/s². There was no kerb hit in that clip. [Separate kerb](dist/Reach%20Review/Kerb.mp4) used the four-stroke test at 12 m/s and two-tick sampling, 24 frames slowed fivefold. [Kerb samples](Validation/Reach/kerb.csv) also matched, including a peak 15.96 mm chassis input. Inspected sampled frames of each clip. Both use the software rasteriser and game meshes. The remaining live-depth, camera and suit-twist tests need Metal.

### Driving, controls and race awareness

* [Full checks](Validation/Reach/checks.txt) included 56 exact replay pairs, 28 rate runs, 72 braking branches, handling, controller transfer, optional four-contact laps and audio. [Parity](Validation/Reach/comparison.txt) includes byte-identical controller, steering force, rim, handling, contact, recovery, timing, acoustics and pass-by results. The Xbox control tape still matches its earlier reference. Steering and tyre models were left alone.
* [Five race sets](Validation/Reach/races.csv) matched across 1,440 driver records. The starts set retained 132 player and 270 total recorded impacts. [Kart 2 trace](Validation/Reach/pair.csv) samples at 20 Hz plus transitions, with directions in the player frame for cues and the rival frame for gap and offset. In wet Club 19, kart 2 was around −2.7 m from centre when the scripted driver approached from the left. In Sport 19 the outside kart also exhausted its lane. The player script follows the line and brakes for forward traffic. It does not watch the screen. No reduction in contact count is attributed to the HUD.
* Right cue went urgent at 14.308 and 20.125 s before first pair impacts at 14.842 and 20.575 s. Follow-up impacts at 15.983 and 21.191 s occurred as the rival crossed the forward sector with no side cue. Reviewed five [pairs of side-warning captures](dist/Reach%20Review/Side/1776-on.png) with and without the overlay including a 3840 × 2160 pair. Tests cover queue suppression, disjoint crossing times, wrap, prioritisation and both sides. The latency to a human reaction is unknown.
* Replayed [synthetic wheel output](Validation/Reach/synthetic-wheel.txt) on both profiles. Each received 40 mock writes. The test varied the cap between profiles, so the percentages do not compare strengths. Checked clearing on limit change and zero/stop on expired play completion. Automated tests also include settings, calibration, hosted wheel and pad journeys, pause, room and race flows. No prediction of rim feel follows.
* Generated 48 base menu captures and 36 rig captures covering 1000×700, HD, QHD, Retina 1920×1080 at 2×, 3440×1440 and 3840×2160. Inspected representative home, track, pause, wheel, keyboard and pad views. Mock armed readouts and inactive guidance fit the reviewed layouts. These are SwiftUI offscreen frames, without a live fullscreen or accessibility session.

### Sites and CPU cost

* The 79 directional model rows are unchanged from [the archived export](Validation/Circuits/routes-After.csv). [Site fit](Validation/Reach/site-fit.csv) compares seven route projections and the four opposite-direction Monarto passes. Monarto adds 16,548 static vertices per active configuration. The Bend site count is unchanged. Checked paired views from A clockwise and D anticlockwise. The stair and undercroft clear the lane in the revised pit views. Roof, glass and fencing still require a shadow and temporal stability check. Also inspected packaged comparisons of Robinson Park, Monarto, paddock, P1, P1 pit, Melbourne and Dock. Distant trees and repeated indoor barriers remain visible limitations.
* Three paired host Profile passes. Median of each run's CPU frame median and p95, in milliseconds. [First baseline](Validation/Reach/profile-before.csv) and [first revision](Validation/Reach/profile-after.csv) sit alongside repeat 2 and 3 exports. These runs exercise scene preparation, with no GPU timestamps or display waits. Differences are small and the runs are too short to assert an improvement.

|Course and opponents|74 median / p95|75 median / p95|
|---|---:|---:|
|P1 solo|0.561 / 0.644|0.542 / 0.651|
|P1 plus three|2.013 / 2.256|2.025 / 2.277|
|Robinson Park solo|0.588 / 0.652|0.588 / 0.664|
|Robinson Park plus three|2.153 / 2.334|2.147 / 2.366|

All four GPU review requests, indoor and outdoor at normal and 4K settings, returned Metal unavailable. No FPS estimate is inferred. HDMI routing, driver comfort, actual R3 timing and physical controls, network jitter, longer races and high-refresh pacing remain open.

### Reproduction

After a testable release build use Tools/Validation/run.sh with PoseReview and a separate output folder per build. Use the same tool against the previous meshes with the former grip expression for the archived comparison. Traffic --pair reproduces the full contact trace. Traffic --pair --images folder captures the warning pairs. Traffic --sequence folder runs the loaded corner. Add --kerb for the second motion capture. Use loaded_review.sh with old and new sequence directories and the destination MP4, adding --kerb for the slowed film. steering_review.sh and driver_review.py use dist/Reach Review by default. See [circuit procedure](CIRCUIT_ACCURACY.md) for the registry and site audit. Finish with build.sh after the testable developer exports.

## 0.39.9 (76) · 29 December 2026

Baseline is the local build 75 source archive. The [validation folder](Validation/Fit) distinguishes isolated interventions from the combined build.

### Driver, cameras and motion

Compared six software-rendered cameras at corresponding stations with the wheel centred, partly turned and at both ends of travel. Inspected overhead, driver-eye, side, front, three-quarter and chase views for the rental at both seat stops, the electric kart and the club sprint kart. Scrub the [paired driver viewer](dist/Fit%20Review/index.html) or open [steering](dist/Fit%20Review/Steering.mp4), [wet corner](dist/Fit%20Review/Loaded.mp4) and [kerb](dist/Fit%20Review/Kerb.mp4). These are offline renders. The latter clips isolate the rig with the same inputs and traffic policy on both sides. The 120 and 24 load samples respectively matched before encoding. Reviewed the projected joint traces on the rendered frames, including the near hand at full lock. A simulated DOM exercised 24 combinations and all 320 image references.

|Neutral right arm|Elbow angle before → after|Distance outboard of shoulder in mm|Wrist deviation in degrees|
|---|---|---|---|
|RT8 forward|102.2 → 119.0|140.1 → 89.7|11.2 → 7.4|
|RT8 rear|124.1 → 128.2|45.0 → 42.4|7.0 → 5.8|
|Club and electric|112.6 → 124.3|66.7 → 47.3|8.7 → 6.3|

The full RT8 sweep sampled 481 steering positions × 3 seat settings × 3 lateral loads × 3 braking states × 2 arms. Elbow included angles changed from 91.14–148.05° to 106.07–147.78°. Peak wrist deviation fell from 25.04° to 14.57°. Peak socket travel remained 38.69 mm. Maximum link error was 0.00012 mm. Worst adjacent elbow step increased from 3.11 to 3.32 mm. The constrained sweeps showed no branch flip. See [before](Validation/Fit/Before.csv) and [after](Validation/Fit/After.csv) for the smaller camera sample. The visible change is most apparent from above the forward seat and in the sleeve line from the side. At lock the forearms still obscure part of the wheel. The glove shapes remain stiff. No second body size, physical driver comfort or live Metal pass was tested.

### Controls, sound and menus

The targeted wheel suite ran 32 tests including stale poll rejection and recovery, separated timing stages and opposite-direction writes. The 26 targeted navigation checks include the hosted garage journey. From the 99 minute limit on P1 and Robinson Park at 1000 × 700, 3440 × 1440 and 3840 × 2160, traversed 12 indoor and 21 outdoor enabled targets, changed vehicle, confirmed and started. The [paired garage](dist/Garage%20Review/index.html) also covers 1080p, 1440p and a 1920 × 1080 Retina layout at 2×. Generated 48 menu and 30 input panel images. Reviewed representative home, repeat drive, pause, circuits, steering, bindings and settings views and all garage sizes. The race controls now occupy the lower grid without the former gap between small choices and the start button. SwiftUI ImageRenderer uses a preview image. Live compositing, actual display overscan, pointer tracking and device switching on the TV remain open.

Checked the original controller tape, force scenarios, driving sequences, audio renders and race benchmarks against the prior build. See [file comparisons](Validation/Fit/comparison.txt). The relay passed three Node tests. No Xbox, pedals, secured R3, real HDMI playback or remote multiplayer session was exercised. For an R3 run, use the existing direction test on a secured base, then compare a slow corner, direction change, strip crossing and pause/resume at a comfortable limit. Copy diagnostics after each refresh-rate run. Note which manoeuvre lost weight, delay or direction and keep the same wheel profile.

### Track and race experiments

The [Monarto comparison](dist/Strips%20Review/index.html) covers 24 paired driver views of all eight routes. Checked the strip repeat capture against the accepted one, including the station CSV. The physical response fix left those images unchanged. Verified masks, paint continuity under reversal and the exit, gap and diagonal at model stations 347, 374 and 410 m. The [registry](AUSTRALIAN_CIRCUIT_REGISTRY.md) validates 27 sites, 11 mapped layouts and 79 directional model checks. This measures internal coverage. Source confidence, limitations and the local video observations are in [circuit accuracy](CIRCUIT_ACCURACY.md).

* A prototype that coupled strip placement to the Robinson Park footprint caused a dry Monarto Pro seed 151 wall strike at 50.87 s, 5.09 m/s. Matched scripts first departed at tick 4263 on the rival's paint sample. With the old footprint retained and only the strips changed, the first 6,301 ticks matched the old trace. See [selected states](Validation/Fit/regression.csv).
* Isolated edge changes exposed a new wet D clockwise Pro 78 rear impact at 36.33 s and 2.96 m/s. The preceding divergence at tick 3740 was a real change of paint occupancy. The following driver still closed at over 4 m/s near tick 4270. Retained the new strip and evaluated the driver. [Per-kart trace](Validation/Fit/wet-follow.csv).
* Rejected general slowing prediction despite lower total counts. It introduced a wet Sport 151 wall strike at 7.31 m/s. A variable window reintroduced the dry Pro 151 strike at 5.21 m/s. A closing-time threshold still produced six driver impacts across the primary short runs and worsened the challenge field. The accepted projected closure test retained the benefit without those strikes. See [trial summary](Validation/Fit/trials.csv).
* Across four routes, both directions, dry and wet, three levels and eight seeds, 384 one-lap races yielded 1,152 AI finishes. Primary and additional driver impact counts went from 4 and 4 to 0 and 0. Mean time went from 59.593 to 59.513 s. These are deterministic three-kart fields without a player. Six of the seeds were additional checks. They are no longer blind validation data.
* Across five three-lap groups the [results](Validation/Fit/races.csv) contain 1,440 driver results per build. Recorded driver impacts went from 1,185 to 1,149 and scripted player impacts from 556 to 541. One group increased from 123 to 124, and its mean time rose 0.27 s. The other groups had fewer impacts. In the three groups with detailed incident logs, Monarto wall records went from four to one and the highest Monarto closing speed from 5.70 to 3.76 m/s. Other venues still have serious contacts up to 7.20 m/s. An incident can count against multiple drivers.

### Build, timing and performance

Release tests executed 374 with zero failures. Three were skipped because the sandbox denied loopback binding, no Metal device was available and there was no window server for the independent second window. Confirmed 56 paired exact tick replays, 28 display-rate cases and 72 brake branches with 8,640 samples. Original and four-contact wet and dry pilot runs passed the steady three-lap gate. The original controller reference and the 22 previous drive, feedback, scene cadence, audio and benchmark files matched. These checks do not measure subjective response.

[CPU samples](Validation/Fit/costs.csv) are medians across three release trials per build, each with 12 warm-up and 144 measured frames. Times in ms cover simulation, scene, dynamic mesh and visibility on the host.

|Venue and rivals|Median 75 → 76|p95 75 → 76|
|---|---|---|
|P1 solo|0.499 → 0.515|0.596 → 0.645|
|P1 plus three|1.936 → 1.853|2.221 → 2.228|
|Nuriootpa solo|0.558 → 0.549|0.644 → 0.643|
|Nuriootpa plus three|1.978 → 1.948|2.294 → 2.307|

Dynamic geometry remained the largest measured CPU component. Three-rival median mesh preparation was 1.839 ms and 1.932 ms respectively. Solo P1 and several p95 values rose. The samples do not establish a general speedup. No GPU work, scanout or 4K frame rate is included. The Swift compiler continues to warn about legacy trailing closure matching and actor isolation in LineComparison.

### Packaged review

Built the arm64 app and ZIP. Verified archive integrity, strict ad hoc signatures, build numbers and matching production, original pilot and preview pilot P1 runs for the bundle and extracted copy. See [package log](Validation/Fit/package.txt). All four GPU requests returned unavailable, including 4K. Inspected matched software views of P1 turn one, P1 pits, Melbourne, Dock, Monarto, Nuriootpa, the paddock and trackside. In these views the more vertical forearms at neutral leave the hub and sightline clear and the shoulders stay inside the kart silhouette. Repeated tyre modules, sparse pit activity and the open foreground beyond the Monarto straight remain visible. The software views cannot settle material highlights, motion stability or the real display's black level.

## 0.40.0 (77) · 29 December 2026

[Reproduction and raw measurements](Validation/Audit) · [Finish review](dist/Results%20Review/index.html) · [Kart review](dist/Fleet%20Review/index.html) · [Matched race start](dist/P1%20Fleet%20Comparison.mp4)

### Independent assessment

The initial review identified three separate problems. The display and steering clocks disagreed, the final screen gave little feedback on what happened in a race, and the P1 fleet did not match the commercial kart seen from the driver's seat. Further generic steering gain changes, another global arm shift or a new lighting treatment would not address those causes. The [GT7 Sport Mode manual](https://www.gran-turismo.com/us/gt7/manual/sportmode/01) supplied interaction context only. No comparable live build of another simulator was available. The real driving reference was the local P1 onboard and the supplied Port Elliot photographs.

### Force, driving and competition

The old rate calculation gave 1.20–2.40 rad/s at 90 Hz and 1.50–3.00 at 144 Hz for a constant 1.8 rad/s sweep. At 144 Hz the modelled friction range was 0.095375 N m. The corrected sweep gave 1.799973–1.800041 rad/s and a 0.000005 N m range. Maximum RMS error was 0.000012 rad/s across eighteen regular and irregular schedules from 30 to 240 Hz. Stable 60 and 120 Hz already tracked the ideal motion closely. Both model profiles passed stale and repeated sample tests, including the next fresh read. Sweep rates are host estimates. No physical motor, sensor latency or subjective feel measurement was possible.

Release XCTest executed 380 tests with 377 passes, zero failures and three platform skips. The 374-case baseline had the same skips. Three separate mocked relay tests passed. The [broad run](Validation/Audit/regression.txt) included 56 paired replays, 28 display schedules, 72 brake branches, 8,640 brake samples, nominal and wet driving, starts, passing, force and acoustic cases. All 27 selected outputs matched build 76, including the 2,160-row input file, 30,240-row offline force file and two raw audio buffers. These protect against unplanned changes to existing behaviour. They cannot establish that every existing response is correct. Traffic contacts remain and headset, HDMI, real Xbox haptics and wheel feel were not assessed.

### Race journey

The simulated player took the P1 flag at 89.772 s with two clean laps and one contact lap. The first version showed two bright selections, an apparent 0.000 loss and corner results from a different lap. The revised captures separate driver tint from action focus, show a tie at millisecond precision and follow the selected lap. The changed action order broke the old one-step exit test. The updated test visits setup, then exits on the next row. The hosted journey verifies left and right wrapping, unchanged action focus, wheel hat and button selection of setup, and pad confirmation of a fresh race through actual garage focus.

Inspected small window, Full HD, QHD, Retina, 4K and ultrawide layouts. The active command remains distinct and the eight entries, leader gap and legend are visible in the reviewed samples. Checked 18 paired gallery states plus clean and invalid lap pages. The simulated eight-seat result includes a guest, a tie, a lap deficit and a retirement. No physical TV, full-screen transition, distant readability, live relay or second display claim follows from these SwiftUI images.

### Kart and circuit inspection

A narrow first rail intersected the estimated steering cylinder. A wider revision exceeded the operator's published dimensions. The final shape fits the pre-existing 2.036 m by 1.410 m contact envelope within 0.1 mm in the mesh test. This tolerance describes code consistency only. The [sampled panel check](Validation/Audit/clearance.csv) recorded a minimum 17.36 mm at the front and 14.99 mm at the rear using the revised wheel sections. The seat and rig data in PoseReview were unchanged from build 76.

Inspected 30 P1 views across five steering positions in the cockpit, front, side, overhead, three-quarter and chase cameras. The guards now cover the wheel crowns, the rear plate reads once, and the wrap continues around the ends. The lower glove passes near the rim at full lock, fingers still move as groups, and the suit shoulder seam stands out. The [150-frame comparison](Validation/Audit/start.csv) retained identical station, speed, steering and brake samples. No new posture correction is claimed. Compared packaged P1 turn one, pit lane and Dock views and checked Monarto, Nuriootpa and trackside. Repeated tyre surfaces and sparse paddock activity persist. All 79 route rows matched. See [circuit evidence](CIRCUIT_ACCURACY.md) for the T8–9 discrepancy and the new venue records.

### CPU and release

Median of three paired runs on the local arm64 host, in milliseconds of mesh preparation. Each row shows median and p95 within the run.

|Scene|76 median|77 median|76 p95|77 p95|Dynamic vertices 76 → 77|
|---|---:|---:|---:|---:|---:|
|P1 solo|0.593|0.590|0.647|0.659|100632 → 100764|
|P1 and three rivals|2.146|2.111|2.315|2.264|370002 → 363888|
|Nuriootpa solo|0.633|0.647|0.654|0.664|117138 → 117138|
|Nuriootpa and three rivals|2.271|2.284|2.419|2.454|432588 → 432588|

Small changes in both directions include slower solo tails and a slower unchanged outdoor scene. There is no demonstrated general speedup or GPU benchmark. The [package check](Validation/Audit/package.txt) verified the ZIP, strict ad hoc signatures, version and three P1 runs in both the packaged and extracted arm64 executables. GPU requests at normal and 4K resolution returned unavailable. The window server and UDP loopback checks were skipped. Compiler warnings remain in earlier code. The release renderer inspection used software output.

**Next physical check.** On a secured R3 with a known direction and low limit, drive Monarto at fixed refresh, do small corrections and a single left-right transition, cross a kerb, pause and repeat. Record refresh, wheel rotation, profile and base settings, then use Option–Command–C immediately. Check host age, gaps, reversals, force use and whether the wheel went light. Repeat the same route with the Xbox pad. Check the 4K focus, raised HUD and lap review from the seat.

## 0.40.1 (78) · Indoor race behaviour and catalogue

29 December 2026 · [Measurements, captures and rerun instructions](Validation/Fieldwork/README.md) · Base 0.40.0 (77), reconstructed from the matching archived source. Both releases used the same automated driver and the same scenario definitions. The driver responds to events, so controls diverge after the first changed interaction.

### Traffic

A moving P1 Club field on seed 3 exposed a gap in the previous results. A kart stalled near 42.34 m and a follower near 40.11 m prevented its attempted reverse. They spent about 354 seconds each below 1 m/s, including launch. Both finish in 105.934 and 106.773 s in the new [replay](dist/Traffic%20Review/P1%20Club%20comparison.mp4). Earlier passing choices also changed. The blocked-reverse test separately exercises the escape decision.

|Matched indoor races|Finishers before → after|All driver reports|Player reports|Longest cumulative time below 1 m/s|
|---|---|---|---|---|
|[720 development starts](Validation/Fieldwork/starts.csv)|2,880 → 2,880|3,605 → 2,564|1,658 → 1,205|11.192 → 2.075 s|
|[360 extra starts](Validation/Fieldwork/unseen.csv), held back until the final policy|1,440 → 1,440|1,870 → 1,256|875 → 591|12.700 → 1.933 s|
|[132 three-lap races](Validation/Fieldwork/distance.csv)|526 → 528|650 → 479|286 → 212|354.094 → 1.933 s|

Each driver logs a report, so an incident can appear twice. Counts include walls. On development starts, player wall reports fell from 146 to 21. Player reports above 4 m/s fell from 79 to 13. Across the extra starts, all reports above 4 m/s fell from 96 to 12. Winner medians moved by at most 0.104 s per 180-race group. These are dry electric P1 and Dock races, with three computer opponents. Enjoyment and human reaction remain unmeasured.

**Regression and retest.** An intermediate solution raised P1 rival reports above 4 m/s from 3 to 9. The turn-rate experiment left all nine. After adjusting reserved lanes only when clear, there were two. [Sport 208 and 242](Validation/Fieldwork/walls.csv) each show zero impacts in the inspected final windows, down from two and one. The six-race P1 grid subset remains worse overall at 31 vs 27, despite fewer player hits. The Dock 72-driver challenge gained one player hit. All 840 checked outdoor race rows matched. No pace or player grip adjustment.

### Controls, simulation and motion

[Regression output](Validation/Fieldwork/regression.txt) and [matched outputs](Validation/Fieldwork/parity.txt) cover 56 deterministic pairs, 28 display-rate runs, 72 braking branches and 8,640 brake samples. All four dry, wet and metered sprint matrices returned 64 of 64 three-lap on-road cases per contact model. The electric and rental runs remain clean. These are continuity checks. The experimental four-contact model still needs tyre data, and the emergency slide test still peaks at 0.812 rad with 3.38 s to settle.

The input, force, steering clock and offline audio measurements matched. At 270° and 900° simulated rotation, nominal slalom column RMS was 26.369% and 23.762%. Of 720 samples each, 461 and 364 entered the compression range. Neither triggered the oscillation guard. Compression is distinct from hard clipping. Host samples cannot settle the R3 firmware, torque or USB latency questions. Listen for pass-by direction and room reflections on a working output. No HDMI, physical wheel, pad or haptics judgement here.

### Presentation

Reviewed the scheduled cockpit, overhead and chase cuts (108 software-rendered frames per release) and representative P1, Dock, Monarto and Nuriootpa views. The close overhead cut shows the earlier queue forming and the revised field clearing the same area. Compared the five steering positions with the P1 onboard and close reference stills. Across 160 pose renders and 200 arm samples the included elbow angles ranged from 114.55° to 145.76° and wrist deviations from 5.79° to 14.10°. No obvious flipping in the inspected views. Rigid fingers, angular sleeve seams, repeated barriers, planar distant vegetation and sparse floor variation remain visible. One driver size cannot establish population fit. No rig or lighting change, matched professional game capture or live Metal comparison this round.

[Selector before](dist/Catalogue%20Review/Before/tracks-tv.png) · [after](dist/Catalogue%20Review/After/tracks-tv.png) · [Australia](dist/Catalogue%20Review/After/monarto-tv.png) · [P1 results](dist/Traffic%20Review/Results/classified-tv.png). Captured four selector states each at 1000×700, 1080p, 1440p, 3840×2160, 3440×1440 and 1920×1080 at 2×. Focus and layout selection are distinct and visible in the inspected hosted images. The smaller location and hint text needs a viewing-distance check. Hosted navigation at three sizes covered the transition from Killarney to Australia, Monarto B, garage, return, another venue and back. The P1 Sport session finished three laps in 89.781 s, two clean. Synthetic wheel and pad actions cycled both ways through the results and started another race. Actual fullscreen changes, TV overscan, input device transitions and sitting behind the wheel remain open.

### Release, performance and open gates

[Release tests](Validation/Fieldwork/tests.txt) ran 386 Swift tests, 383 passed, three skipped and no failures. All three relay tests passed. The three skips were the Metal render, local UDP and distinct second window. The indoor field guard rejected both a removed report and a new high-speed report in a temporary fixture. The registry reconciled 33 sites, 11 playable Australian layouts and 79 directional model checks. The [application](dist/Apex%20Kart%20Lab%200.40.1.zip) and the copy extracted from its ZIP passed strict code signature verification and all three P1 benchmark comparisons. It is an ad-hoc signed arm64 build for local testing. The [package log](Validation/Fieldwork/package.txt) records four unsuccessful GPU probes. All 22 indoor and 10 outdoor software reference PNGs matched build 77 byte for byte.

[Race cost](Validation/Fieldwork/traffic-cost.csv) measured three pairs of 25,920 ticks per venue per build. Median run p95 for four drivers at P1 changed from 12.708 to 12.542 µs and Dock from 11.792 to 11.916 µs. [CPU mesh preparation](Validation/Fieldwork/costs.csv) with three opponents changed from 1.839 to 1.876 ms p95 at P1 and 2.022 to 2.085 ms at Nuriootpa, with unchanged dynamic vertex counts. The modest increases also occurred in unchanged outdoor code. These wall-clock samples vary with host workload. GPU cost, actual frame pacing, hardware response and sustained 4K performance remain unknown.

**Next rig check.** Use the same P1 and Monarto corners on pad and R3. Keep the tested force direction and a low limit. Record the rotation, firmware settings, small left/right reversal, release under braking and whether steering feedback survives pause and resume. Copy diagnostics immediately after. Check that the active filter, layout name and results prompts can be read with the wheel between the driver and the TV.

## 0.40.2 (79) · 29 December 2026 · Player feedback

[Results, local plans and methods](Validation/Playtest/README.md) · [Comparison viewer](dist/Playtest%20Review/index.html) · [Test register](PLAYTEST_FEEDBACK.md)

**Build.** Compiled native release and Metal library. The final Swift release test run executed 390 tests in 60.306 s, including three skips and zero failures. Skips were GPU rendering, a window-server-dependent second display and UDP loopback binding. OnlineRelay passed all three Node tests. Validated the arm64 bundle and the unzipped copy with strict codesign checks and executed production, original-pilot and preview-pilot P1 benchmarks from each. All six results were byte-identical to the corresponding build 78 outputs. The app has a local ad hoc signature. Developer ID and notarisation are outstanding.

**Access.** All 79 directional exports reconcile against the older route export with only the pit sample count changed. No swept hits on the 73 access configurations at the tested envelope. The Monarto A–D CW/ACW and Robinson Park driving test includes both joins, brake-hold cancellation, false lap checks and the unpaved gap. Two old tests in one aerial landmark case initially asserted a continuous hairpin spur. Kept the two race landmarks as point-to-segment tests with a 0.08 m resampling tolerance and added four link anchors at 0.05 m model tolerance. Neither tolerance is a claim of physical accuracy. Reviewed the plan overlays, fixed eye views and overhead comparisons. The western return still needs independent confirmation.

**Geography and rendering.** All 1,089 foreground height samples at Port Elliot match. The online elevation grid still round-trips in the control message. The wide district alone had 181,364 triangles including 101,920 terrain triangles. A single build with height data resident took 25.21 ms and 26,116,416 bytes of vertex payload on this arm64 host. These are construction costs, excluding the foreground and GPU, not per-frame costs. The initial stripped-back view lost the northern tree line. Reintroduced mapped cover and followed the slope to its northern crest. Reviewed the compass renders, driving views, the previous and new wet and dry runs and the archived east and trade-yard photographs. Clear air preserves distant detail. The rain image matched byte for byte. The packaged outdoor software set matched the candidate. Indoor software captures matched the prior extinction pass. The standalone general graphics harness constructs flat Monarto and Robinson Park courses. Use AccessReview with loaded tiles for geography. Both low and 4K Metal attempts reported no device. No GPU timing, gameplay FPS, display latency or physical TV claim.

**Steering.** The established 2,160-row stick and direct wheel baseline still matches byte for byte. Simulated telemetry only. Tested 80 additional cases on the two-stroke and P1 electric, including dead zone and sign reversal. In the 33-frame paired arm replay the steering input, road angle, lateral acceleration, speed, braking and impact count matched on every recorded tick. Reviewed matched frames and the 25-step full-travel sweep for club, electric and both rental seat extremes. Repeated pose CSV matched. Full-lock sleeve clearance still passed. The manual sweep and real-frame inputs answer different questions. Cockpit feel and human joint motion remain subjective.

**Other regressions.** Ran the existing grouped release checks through the equivalent of Tools/Validation/review.sh. Verified 56 deterministic replay pairs, 28 display-rate cases, 72 braking branches, default controls, rim and force traces, sprint and traffic scenarios and audio checks. The slalom trace on the standard 270° simulated column peaked at 6.191 Nm before processing, 6.189 Nm filtered. No guard events there. This is internal model torque. No R3 was attached. P1 and Dock retain two and sixteen driver impact reports above 4 m/s respectively in the indoor stress set. No claim of optimal traffic.

**Presentation.** Generated settings and gamepad captures at 1000×700, HD, QHD, 3440×1440, 3840×2160 and 1920×1080 at 2×. Inspected the small and TV layouts, including the five-button row and explanatory text. The 3-lap scripted P1 run finished in 89.78135 s with two clean laps. Synthetic pad and wheel lap selection wrapped both ways and a repeat race started. Reviewed finish, classified and room screens. No physical controller, HDMI, HID latency, live online room, fullscreen transition or cockpit-distance test here.

## 0.40.3 (80) · 29 December 2026

**Release.** 394 XCTest cases executed, 391 passed, three skipped, zero failures. Skipped local UDP bind, a physical secondary window and Metal drawing because those capabilities were unavailable. Three relay tests passed. Built the arm64 macOS app and metallib. The original and unpacked ad-hoc app both passed strict code-signature verification and all three P1 benchmark comparisons. The distribution ZIP passed its integrity test. No notarisation or external distribution performed.

**Driving and UI.** [Evidence and exact runs](Validation/Adelaide/README.md). All 18 scripted solo laps passed. All four karts finished each of 144 scripted races. Reported traffic contacts remain a quality risk, including the zero-clean-lap Pooraka race in the actual Session run. Command replay matched all 2,160 rows in Validation/Rig/controls-0392.csv. Hosted focus traversal and garage return passed at 1000×700, 3840×2160 and 3440×1440. Inspected the software frames and desktop and 4K offscreen compositions. First-pass tests exposed a changed Australian row order, outdated filter expectations and the Drift City switchback. Preserved original row order, included the hybrid in both filters and corrected the route. Registry validation covers 85 directional models. Only reference scale and selected features are supported at the three new venues.

**Open checks.** Metal device unavailable in both indoor and outdoor GPU reviews at both sizes. No GPU timing, hardware controller, R3 delivery, HDMI, live multi-Mac or subjective outdoor steering claim. Recheck portal sound, directions and real-world corner sequences by driving. Monitor CPU separately from rendering costs. Port Elliot remains untested by the player.

## 0.40.4 (81) · 29 December 2026

**Release checks.** 399 XCTest cases, 396 passed and three skipped. UDP bind was denied, the window server was unavailable for the second-player window and the process had no Metal device. Three relay tests passed. The [reference commands](Validation/Rig/controls-0392.csv) reproduced exactly across 2,160 inputs. No physical Xbox, MOZA R3, HDMI, network race or TV test was performed.

**Playable content.** [Five routes, replay excerpts, complete tables and commands](Validation/Northern/README.md) · [Offline gallery](dist/Northern%20Adelaide%20Review/index.html). The national index covers 37 sites and 19 playable layouts at 12 venues. All 95 game direction checks reconciled, including all five forward and five reverse options here. All 30 guide laps were clean, all ten service path sweeps cleared and 2,592 entries finished 648 races. All 384 drivers finished another 96 Monarto races. See the local comparison table for the slower sprint race pace, remaining contacts and limits of these results.

**UI and visual checks.** Inspected driver, chase, overhead, 1,000 × 700 and 3,840 × 2,160 software captures. Replaced the first fit's shared generic scenery, corrected an absent Z, white-only rail lighting, and the Junior row's petrol label. The layout hint now appears on paired sites. Hosted navigation tests traversed to the final entry and back, selected the paired layouts and checked garage handoff at 1,000 × 700, 3,840 × 2,160 and 3,440 × 1,440. The capture harness separately selected each route, entered the garage, ran three laps, inspected results and restarted. The outdoor horizon remains generic. Screen size and navigation were simulated. The inspection does not establish Metal output, display latency, cockpit readability or real-world geographic accuracy.

**Runtime checks.** The first sprint preview increased the 108-race standard command from 17.49 s to 21.53 s. Reusing the Hermite calculation without interpolating controls and ending the scan when no stricter speed bound was possible brought this to 18.73 s. Single elapsed runs via /usr/bin/time -p, no frame-rate inference. Compared full CSV results byte for byte before and after optimisation across 648 races and 96 Monarto races. The 48 standard build 80 rental races matched their prior CSV. Position-only lookups also matched full poses on both sides of the seam. All five sets of software track images matched the pre-optimisation pass. The [four-kart CPU sample](Validation/Northern/race-cost.csv) covers 25,920 ticks per layout and excludes GPU work. The decision and integration p95 range was 11.33 to 11.88 µs per tick.

**Package.** Built 0.40.4 (81) for arm64, compiled the Metal library and verified the ad hoc signature on the app and a fresh extraction of the [ZIP](dist/Apex%20Kart%20Lab%200.40.4.zip). Both copies reproduced the production, original four-contact pilot and preview pilot P1 references. Low and 4K indoor and outdoor GPU review requests each returned Metal unavailable. The portable [review ZIP](dist/Northern%20Adelaide%20Review.zip) passed archive checks. Distribution signing and notarisation are outside this local build.

## 0.40.5 (82) · Mallala Kartdrome · 29 December 2026

[Route, access, traffic, CPU and reproduction](Validation/Mallala/README.md) · [Review gallery](dist/Mallala%20Review/index.html).

* **Route.** The initial fit omitted a final change of direction. Discarded its lap and traffic results. The revised plan has six infield turns, a shared hairpin and a left-right finish. Both directions closed and passed the access sweep. The other 95 route records match the 0.40.4 checkpoint byte for byte. National reconciliation found 38 entries, 20 playable layouts across 13 Australian venues and 97 directional checks in the full game.
* **Driving.** Six clean solo laps with zero impacts, 576 finishers in 144 races. See the linked trace for hard contacts and slow recovery in rain. All five earlier northern route benchmark exports match build 81, including reverse checks. The 2,160 simulated stick and wheel command rows matched controls-0392.csv. No physical test or revised controller tune.
* **Visual and navigation.** Inspected the first and final grid, driver and chase captures, plan, approach to the esses and the revised shared Southern stand. The first environment was generic. Revised the grid building, stand, lights and closed approaches, then replaced evenly spaced trees with grouped field boundaries. Captured circuit selection, garage and results at 1000×700, HD, QHD, ultrawide, Retina 2× and 3840×2160. The automated garage run finished three laps in 171.231 s with two clean laps, restarted and left the event. Hosted navigation checked focus at the last row, confirm and return. Offscreen rendering cannot verify a physical TV or GPU frame pacing.
* **Build.** Release XCTest executed 401 tests, 398 passed and three skipped for loopback binding, Metal device and window server availability. All three relay tests passed. The arm64 app and extracted zip both passed strict signature checks and all three P1 benchmark comparisons. Low and 4K indoor and outdoor Metal probes reported no device. No new GPU measurement, signed distribution identity, live Xbox, MOZA or HDMI result.
* **Cockpit replay.** [Silent H.264 film](dist/Mallala%20Review/Mallala.mp4) · [Portable review](dist/Mallala%20Review.zip). Verified 1,232 frames at 1280×720, 24 fps, 51.333 s. Decoded the clip and inspected frames at the grid, link hairpin, shared approach, through the final changes of direction and back to the stripe. All 17 gallery assets resolved. The compressed review passed integrity testing.

## Drift City · model comparison baseline · 29 December 2026

Release build and 10 selected AdelaideRentalTests and DeckRouteTests passed. The exported road, service and height samples match the original Adelaide review. Six clean automated laps, zero contacts and seven apex gates each. Other Adelaide rental benchmark rows remained identical. The operator's published approximate length and width constrain scale only.

To reproduce the [simulator comparison](dist/Drift%20City%20Review/Drift%20City%20model.mp4) from the project root on macOS with Pillow and ffmpeg installed, use the release test modules before packaging. Capture at a new path to avoid reusing older frames.

```sh
d=$(mktemp -d .build/drift.XXXXXX)
swift test -c release --disable-sandbox --filter 'DeckRouteTests|AdelaideRentalTests'
bash Tools/Validation/run.sh RentalPlans > "$d/plan.json"
bash Tools/Validation/run.sh AdelaideReview "$d" --drift --flying-lap
python3 Tools/Validation/drift_review.py "$d" "$d/review"
```

The software preview export contains 457 frames at 24 fps. Checked all 14 MP4 chapter times against the [frame log landmarks](Validation/Rentals/drift-landmarks.csv) and inspected six decoded frames, including the upper crossing at 10.792 s and the lower passage at 18.042 s. These are simulator times, with no timing or geometry comparison against a real lap.

## 0.40.6 (83) · Pooraka · 29 December 2026

[Plan, replay and incident tables](Validation/Pooraka/README.md) · [Visual review](dist/Pooraka%20Review/index.html)

* Final release suite executed 403 tests, 400 passed, 3 skipped, 0 failures. Metal draw, local UDP delivery and second native window were skipped. All 3 Node relay tests and 2 synthetic OSM reader tests passed. The real Port Elliot extract was correctly rejected for Pooraka. Neither raw OSM way geometry nor independent GPS control was available.
* Registry regenerated for 38 venues and 20 mapped layouts. Only the two Pooraka directions changed among 97 sampled route rows. Both service branches were driven, including stop, interrupted transfer and rejoin. The 41 visual picks have a maximum deviation of 6.22 pixels from the sampled line on the same image. No independent real-world positional error established.
* Six solo laps were clean. All 192 Pooraka races finished for all four drivers. The first 144 matched fields went from 1,130 impact reports on the first aerial fit to 325. The longest individual cumulative slow time rose from 1.67 to 2.02 s. Another braking trial reduced wall reports but raised impacts over all 192 races to 637 versus 482, so it was removed. Pro 78 exit contacts are open. The primary race CSV and solo lap summary reproduced exactly on the final build.
* The 2,160 stick and wheel command samples matched the retained baseline byte for byte. The three Adelaide rental sessions reached results and restarted. Inspected 1000 × 700 and 3840 × 2160 offscreen selections, garage and results for Pooraka. Reviewed matched station captures, access views and sampled frames of the 986-frame software lap. No physical pad, R3, TV or live Metal judgement. CPU driving microbenchmark median 1.326 µs per step, p95 batch mean 1.638 µs.
* Native arm64 release built. ZIP integrity and strict signature verification passed on the app and extracted copy. All three P1 benchmark modes matched on both. Four Metal review launches reported no GPU available. No native GPU timings or live window validation.

## 0.40.7 (84) · trust audit · 29 December 2026

* Release XCTest completed 407 cases, 404 passed, three skipped, zero failures. The skips were Metal drawing, a second player window and loopback UDP binding. Three Node relay tests and seven Python policy checks passed. Swift and Metal compiled. The arm64 app and unpacked [ZIP](dist/Apex%20Kart%20Lab%200.40.7.zip) passed strict ad-hoc signature checks and all three archived P1 benchmark comparisons. This is a local build without Developer ID notarisation.
* Live CircuitReview reproduced the previous 97-row route export byte for byte. The new [sequence file](Validation/Circuits/sequences.csv) includes the ordered sign, station and radius of every model coaching zone. All 48 reversed sequences invert handedness and order. No new geometry. RigControl matched controls-0392.csv exactly. Neither result establishes physical steering feel or route authenticity.
* Simulated older host, saved prototype, explicit lab entry, normal-site filtering, controller return from the garage and timing-seam survey tests passed. A first run exposed navigation tests expecting unavailable sites. The hosted journey now covers both release and research lists. The scroll regression checks restoration at the actual bottom after the list shortened. A zero-distance seam initially failed for a 7 m fixture. Final 8 m and 7 m fixtures gave 0.00 m and 1.00 m span residuals against the same 8 m simulated section.
* Inspected offscreen native menu captures. [4K Pooraka before](dist/Circuit%20Audit/before/pooraka-tv.png) and [after](dist/Circuit%20Audit/public/pooraka-tv.png) use the same site and different prompt devices. [Old Drift City](dist/Circuit%20Audit/before/drift-small.png) and [developer study](dist/Circuit%20Audit/lab/drift-small.png) show the change of status. [Normal small](dist/Circuit%20Audit/public/barossa-small.png), [1080p](dist/Circuit%20Audit/public/p1-hd.png), [1440p](dist/Circuit%20Audit/public/monarto-qhd.png), [Retina](dist/Circuit%20Audit/public/tracks-retina.png) and [ultrawide](dist/Circuit%20Audit/public/tracks-wide.png) show the new rows. First captures wrapped the fleet and environment on multi-layout rows. Replaced the redundant fleet label on those rows with the layout count and checked again. Offline three-lap menu reviews reached results on Pooraka, plus Kartmania and Drift City as marked lab studies.
* [Illustration checks](Validation/Circuits/illustration-residuals.svg) reproduced on the packaged executable. No valid independent survey comparison. Three local videos sampled offline. No external footage or map image bundled. Archived references remain individually marked where the original could not be accessed. See [audit](CIRCUIT_AUDIT.md) and [limitations](CIRCUIT_ACCURACY.md). Actual indoor/outdoor GPU review attempts at low and 4K reported no Metal device. No hardware FPS, real fullscreen transition, TV seating-distance, Xbox, R3 or HDMI claims.

## 0.40.8 (85) · Drift City, 29 December 2026

* **Reference.** [Recorded views and procedure](Validation/Rentals/DriftCity.md) and [machine matches](Validation/Rentals/drift-matches.csv). Inspected three detailed return windows plus the contact sheets for 26 stripe approaches, with 25 intervals in consistent landmark order. One recording. The developer model fails the comparison at the first turn, climb and covered return. Evidence coverage increased from 13.16% to 37.41%. Independent metric test weight is still 0%, accuracy unknown. No real-world positional or model timing claims.
* **Audit.** Ten Python tests passed. They include an otherwise eligible trace with a blocking contradiction, out-of-order frames and the repeat index. Recomputed both national and model audits. Release CircuitReview exports before and after matched the archived route and turn CSVs byte for byte across all 97 directions. Still 38 Australian sites in research, 20 Australian base models, 12 selectable Australian estimates and no verified circuits.
* **Application.** Two release test runs, each with 404 passes, zero failures and three skips from 407 tests. Unavailable checks were local UDP delivery, Metal drawing and the second movable window. The native release app and extracted 0.40.8 ZIP passed version, arm64, archive and signature checks. All three P1 command-line benchmark outputs matched the earlier fixtures on both copies. These are regression comparisons only.
* **Visual.** [Lab warning before and after](dist/Drift%20City%20Review/Lab%20before%20and%20after.jpg) uses offscreen native catalogue captures. At 1000 × 700 the previous bottom warning crowded the input prompts. At 3840 × 2160 its fixed font remained small. Inspected both updated frames with the scaled header, model statistics and conflict note. Drift City absent in the normal catalogue, present only in offline lab. All ten normal picker captures across those two sizes had identical RGB pixels before and after. Re-encoded the archived model-only lap with a rejection label. Its 457 frames at 24 fps and landmark CSV were preserved. No player footage in the package.
* **Limits.** The outdoor and indoor GPU review commands at low and 4K found no Metal device. No new GPU timings, physical TV, controller, wheel or live driving validation. Earlier historical simulator captures remain illustrative only. No independent plan locating the two decks and bay was found.

## 30 December 2026 · Drift City camera reconstruction after build 85

* **Source and method.** SHA-256 matched the registered 1920 × 1080 60 Hz local encode. [Method and full table](Validation/Rentals/DriftCity.md). Used seven disjoint windows, two solves each. Corrected unintended mutation of the initial lens and discarded the contaminated results. Re-ran the three fit windows in the sensitivity test. Their nominal shapes reproduced within 0.001 plan unit.
* **Relative checks.** Four comparison laps gave 0.832, 1.263, 1.033 and 0.869 plan RMS units per 100 units of camera travel. Unconstrained return gaps across the seven windows were 3.186–7.235. After the soft tie, gaps were 0.053–0.104. The apparent improvement is partly by construction. Reducing the travel prior increased variation to 2.70–4.33 RMS units against the three default fits. No justified metric accuracy, certified direction, track edge or physical crossing station.
* **Regression.** Re-exported the native CircuitReview geometry. Both route and turn CSVs matched all 97 directions byte for byte. Eleven Python checks passed, including recomputed normalisation, return gaps, offsets, media clocks, disjoint windows and generated viewer consistency. Audit freshness and diff whitespace checks passed. Re-exporting the numerical data, SVG, PNG and HTML from the solved windows produced identical files. The legacy model remains rejected, weighted coverage 37.41%, independently measured weight 0%. No change to the game, its build or its availability.
* **Viewer.** Inspected the rendered level diagram. Node tested all seven selections, six matched views per selection, the overlays, playback clock and simulated local video events. Headless Firefox and WebKit exited on launch, and the browser host was unavailable. Real browser decoding and file selection remain untested.
* **Local comparison.** Generated a silent private comparison of the supplied 18.80–39.35 s interval with its camera marker over the mean path. FFprobe confirmed 1,233 frames at 60 fps, 1920 × 884, 20.55 s. Inspected output at frames 0, 96, 240, 492, 702, 885, 1032 and 1221 including both stripe approaches, the right by the shutters, ascent, upper straight, right wrap, descent and covered return. This checks temporal presentation against the same recording only. No media in the source checkpoint. No new game build or hardware tests for this offline study.

## 0.40.9 (86) · Drift City offline study · 30 December 2026

* The [reviewed camera path](Validation/Rentals/drift-path.csv) and Swift import agree at all 101 samples including the closing observation. The [road](Validation/Circuits/drift-study.csv) is 171.91 m long with a maximum model grade of 21.65%. The first bend is right and the covered turn is left. Six coaching zones, no pit and no reverse. No survey or independent scale. [Evidence](CIRCUIT_AUDIT.md) covers 37.41% of the weighted criteria. Zero independently tested weight and unknown accuracy. All other route and sequence rows were preserved.
* Corrected a practice crash on a final bend ending at the stripe. The petrol benchmark clipped the shutters after applying an extra apex offset. Fairing the camera guide once cleared the benchmark. The unsteered strip test now uses the upper straight in its own frame for this venue. The catalogue test verifies that forward-only models reject reverse. 408 release XCTest cases, 405 passed and three skipped (sandboxed UDP bind, unavailable Metal device and second window). All 12 Python protocol tests passed. Fresh CircuitReview inventory matches all three reviewed CSVs. Both app and unpacked ZIP passed signature and version checks. The three P1 benchmark variants matched the saved baselines on both copies.
* [Solo](Validation/Rentals/drift-study-runs.csv) finished 19.50, 18.51 and 18.51 s, six apexes each and zero recorded impacts. [Traffic](Validation/Rentals/drift-study-traffic.csv) completed all 24 car runs in six four-kart three-lap races across Club, Sport and Pro, seeds 1 and 78, zero recorded impacts. These are automated game results. They cannot establish real pace or handling.
* Reviewed [eight driver views](dist/Drift%20City%20Review/Onboard%20driver%20views.jpg), [4K picker](dist/Drift%20City%20Review/Onboard%20study.png), small picker, garage and finish. Offscreen preview and SwiftUI captures at 1000 × 700 and 3840 × 2160. The menu exercise completed three laps in 61.06 s then restarted. The study warning remains visible. No physical TV, wheel, gamepad or live Metal evaluation. The indoor and outdoor GPU review attempts at both resolutions reported Metal unavailable.

## 0.40.10 (87) · Kart-only catalogue · 30 December 2026

* Reviewed the all-venues picker offscreen at 1000 × 700 and 3840 × 2160. Eight venues including Drift City. No old Formula switch or removed rows. No physical display or controller check.
* Ran a temporary preferences suite with ApexFormulaTracks enabled and individual legacy event records for the six removed names. All six remained stored and unavailable for replay. Lab selection and both online directions excluded each one.
* The current route, sequence and Drift City exports matched CircuitReview byte for byte. The 43 remaining models cover 84 driving directions including lab and custom drives. All 12 Python protocol checks passed. No new geographic claims.
* Release build and extracted archive passed signature, ZIP, version and three P1 benchmark comparisons. The production build used a separate SwiftPM scratch directory.
* Final release XCTest run passed 405 tests with zero failures. Three checks skipped for unavailable loopback binding, Metal device and window server.

## 0.40.11 (88) · 30 December 2026

[Traffic evidence and limitations](Validation/Pooraka/exit/README.md). Inspected the 13 matched positions on each side of the simulated T9 comparison. Confirmed 84 directional rows and sequence exports and the Drift study export match. All 12 policy tests passed. No newly verified layout. Added Mildura to research. Documented event sources for Monarto B.

409 release XCTest cases, 406 passed. UDP loopback, Metal device and second-window checks skipped. All 2,160 rig command rows and 80 stick scenarios match earlier baselines byte for byte. The 18 simulated host timing cases at 30–240 Hz showed worst RMS velocity error 0.000012 rad/s under the scripted 1.8 rad/s input. No real device measurement. Race picker through results and restart exercised for Pooraka and Drift City. Reviewed small and 3840 × 2160 offscreen captures. No new live GPU, audio, human driving, physical wheel, TV or subjective posture validation. Build retried after stopping an unchanged generator rewrite. Release app and extracted ZIP passed version, signature and P1 benchmark checks.

## 0.40.12 (89) · 30 December 2026

408 release tests passed, zero failures. Loopback binding, Metal and second window skipped. Build and ZIP extraction passed signatures, version and three P1 replays. Rig commands (2,160) and stick scenarios (80) matched byte for byte. Simulated feedback timing covers supersession, interrupted pickup and 23 and 4 ms synthetic samples. No physical latency result.

[336 Pooraka races](Validation/Pooraka/following/README.md). CPU p95 per four-kart step measured 10.375 µs dry and 10.458 µs wet. Inspected offscreen picker and results samples across 1000×700 and 3840×2160. Study label, focus and retry visible. Dry Pro 78 exit frames 253–265 matched build 88, inspected four spaced poses. No live Metal animation, TV distance, physical controls, audio or subjective driving check. All three geometry exports matched across 84 directions and 12 protocol tests passed.

## 0.40.13 (90) · 30 December 2026

410 release tests passed in a suite of 413. Three skips for loopback, Metal and window server. A hosted navigation test at 1000×700 and 3840×2160 exercised Australia, SA, Club, Outdoor, Monarto B, garage and back to Nuriootpa. Selection tests include VIC, power, study-only access and transition online. Ran MenuReview --national across small, hd, retina, qhd, tv and wide. Inspected [representative offscreen renders](Validation/National/browser.jpg) across all six sizes. Revised the initial count to separate the offline study and fixed singular labels. Sparse VIC results retain unused space. No physical controller, trackpad, HDMI, cockpit-distance, live Metal or GPU timing result.

All 80 stick and 2,160 rig samples identical. 18 steering clock simulations completed. Full directional, turn and Drift exports identical, 12 protocol tests passed. Release and unpacked ZIP passed signature checks and three P1 comparisons. P1 and Melbourne reports matched build 89 exactly. Centre RMS stayed 18.04 and 8.92 percent of illustration width respectively. No new accuracy credit. OSM API hostname resolution failed, image search was rate limited and the Canberra diagram did not render. No new footage inspected.

## 0.40.14 (91) · 30 December 2026

412 passed, three skipped for Metal, second window and local UDP. Twelve protocol checks passed. All prior 84 directional rows and turn sequences preserved. Canberra adds one. Rig and stick baselines matched. [Driving and frame checks](Validation/Canberra/README.md). Three clean solo laps in 40.140, 39.160 and 39.160 s. MenuReview completed three clean laps and restart, with small, HD, ultrawide and 4K offscreen output. RaceCost measured 15.166 µs p95 over 151,200 four-kart ticks during capture. Unpacked and local release signatures, versions and P1 comparisons passed. No physical device, TV, live Metal, geographic survey or human handling validation.

Build 91 timing follow-up · [Canberra leaderboard and controlled sweep](Validation/Canberra/README.md#leaderboard-snapshot). Nine displayed times and all eight deltas checked. The released executable reproduced 39.160 s. No game changes or new geographic verification.

## 0.40.15 (92) · 30 December 2026

* Power Kart Canberra. Reviewed both user videos and the adult results frame. [Clock method and limitations](Validation/Canberra/Video.md). 27.739 s versus 39.160 s scripted. No speed, grip or layout correction.
* Release XCTest 415 cases, 412 passed and three skipped (UDP, live Metal, second window), zero failures. All 12 protocol tests passed. Regenerated audit and registry passed the stale check. CircuitReview routes, sequences, Drift City and ACT sample and frame exports identical. Illustration centre and span RMS remain 3.15% and 21.51%.
* StickReview, RigControl and six three-lap Canberra race logs matched their stored baselines byte for byte. SteeringCadence ran. [RaceCost](Validation/Canberra/timing-92.csv) measured 151,200 offline four-kart ticks, p95 12.500 µs, excluding rendering. Concurrent preview work, no performance gain inferred.
* Compared software driver and chase previews, inspected staging along four stations and sampled small and TV selection, wide garage and HD results. No physical display, controller, wheel feel or GPU performance validation. Signed arm64 app and extracted ZIP verified, three P1 benchmarks identical on both.
* Silent preview dist/Canberra 92.mp4. Sampled the 940-frame 24 fps driver render across the lap. All four workers returned 39.159805 s.

## 0.40.16 (93) · Canberra · 30 December 2026

[Corner analysis](Validation/Canberra/Comparison.md) and local viewer in dist/Canberra comparison.html. All 16 JavaScript cue handlers checked using Node test doubles. No browser playback test. Inspected frames from both recordings at the 15 bends and stripe. New software movie 793 frames at 24 fps, 3,963 simulated ticks. No redistribution of the original onboard. Two clean flying laps 33.025070 and 33.025055 s. Reproduced the 16-case factor CSV byte for byte. An early mixed-build traffic harness returned misleading contact counts with stale compiled callers. Discarded those results. Rebuilt traffic runs matched final release test objects byte for byte. 96/96 race entries finished, 50 per-kart impacts versus 90 in build 92. Three repeated Sport wall contacts near 241 m still need review.

Release XCTest 413 passed, zero failures, three skips for local UDP, Metal and second window. All 12 research tests and stale check passed. Compared geometry, frame, sequence and study CSVs. Updated only guide outputs in routes-After. StickReview and RigControl unchanged. [RaceCost](Validation/Canberra/timing-93.csv) 151,200 offline ticks, p95 15.375 µs under concurrent capture. No claim of GPU, controller or physical kart validation. Signed arm64 app and unpacked ZIP verified. All three P1 benchmarks matched prior releases.

## Canberra · build 94

[Photo estimates and software render pairs](Validation/Canberra/Scale.md). Release XCTest 416 executed, 3 skipped (UDP loopback, Metal, second window), 0 failures in 82.94 s. Three scale tests, twelve research tests. Registry and research checks passed. CircuitReview routes, sequences, Drift study, stick, rig and Canberra corner CSVs match previous exports byte for byte. Signed app and unzipped archive passed strict signature checks and P1 baselines. Viewer script syntax checked. Browser seeking, physical measurements, actual Metal and subjective gameplay untested.

## 30 December 2026 · 0.41.0 (95)

[Mobile and Mac release evidence](Validation/Mobile/README.md) includes builds, 417 XCTest passes, three skips, Mac home captures and route diagnostics. Mobile runtime and signing are outstanding.

## 30 December 2026 · 0.42.0 (96)

[Consumer acceptance evidence](Validation/Release/README.md). 419 passed, three skipped. Direct mobile linking only. Xcode exit 134 and unavailable Simulator remain open.

## 30 December 2026 · 0.42.1 (97)

420 XCTest passes, three environment skips, zero failures in 81.34 s. Consumer journey, package and protocol checks passed. Eight Mac menu captures were byte-identical to build 96. Inspected the additional Mac recovery preview. [Runoff experiment](Validation/Release/runoff.csv) separates pilot behaviour from recovery logic. Mobile scheme, actual devices, wheel and distribution gates remain open.

## 30 December 2026 · 0.43.1 (100)

[Consumer comparison, procedures and limitations](Validation/Consumer/README.md). Host Release XCTest ran 426 cases in 82.2 seconds, 423 passed and three skipped for UDP bind, Metal and window server. Zero failures. Twelve research tests and 85 directional model checks passed. All seven consumer route diagnostics, saved wheel and stick traces and synthetic impact levels reproduced their respective baselines. Local package and shipping journey checks passed including appearance on restart. No executed StoreKit or device session. Distribution remains on hold.

## 30 December 2026 · 0.44.1 (103)

Release XCTest 430 cases in 82.506 s, 427 passed, no failures. UDP, Metal and second-window tests skipped. Twelve circuit protocol tests passed. All three geometry exports, seven route diagnostics, 2160 rig rows, 80 stick rows and isolated audio levels matched. Three local packages and 14 session journeys passed. No device frame-rate, hardware, store or Windows runtime validation. [Build 103 review](Validation/Presentation/README.md).

## Indoor lighting preview

[Matched captures and validation limits](Validation/Lighting/README.md) cover fixture falloff, emissive brake lenses, glare and local red reflections. Live Metal motion and frame pacing remain open.

## [Indoor preview](Validation/IndoorPreview/README.md) · 30 December 2026

67 targeted tests passed, one Metal skip. All 18 session journeys passed. The raw faster Port Melbourne pilot still missed the finish.

## [Control preview](Validation/IndoorControl/README.md)

Sealed electric stick response and separate pause analysis. Mac preview signed locally and iOS SDK linked. Physical steering and live display tests remain open.

### Handling Preview

65 selected release tests and 12 research tests passed. Mac ad hoc signature verified. iOS device SDK cross-link succeeded without runtime testing. [Steering comparison, host runs and rendered UI](Validation/IndoorControl/Handling/README.md). Physical Xbox feedback pending.

## Event Preview · 30 December
[Raw outputs and images](Validation/ProductionEvent/README.md). Native release selection ran 93 XCTest cases, 92 passed and one skipped for lack of a second-window server. Earlier online navigation test assumed seven development rows. Updated to traverse eight rows and verified lobby entry. 12 research tests passed. 27 one-lap and four timed Mac race results had complete four-driver classifications, reversed second grids and, when selected, points-based final grids. 27 mobile host rounds reached classification. Quick Race unchanged in the recorded sample. Identity work is concept only. No new ScadBox finding.

## Emu Karts preview · 30 December 2026

See the comparison captures, race summaries, device limitations and reproduction commands for the indoor electric preview. [Preview evidence](Validation/Emu/README.md)

## Emu grid and reverse lamps · 30 December 2026

[Captures and reproduction steps](Validation/Emu/README.md#grid-and-reverse-lighting--30-december-2026). Release build and local signature verified. 74 targeted Swift tests passed including the gear transition, consumer pause navigation and rendered focus and pedal checks. Both the old highlight colour and pedal scan region had become stale. Protocol check and 12 research tests passed. ConsumerReview exercised trial and race sessions on all four offline choices. Offscreen 1000 × 700 and 3840 × 2160 reviews, with final small passes after label changes. iOS device and simulator SDK links passed. No live device, controller or GPU validation. Retest full lap tables, rotation smoothness and reverse transitions during play.

## Holden Hill, home motion and night underglow · local follow-up to 103

- Replaced the disputed prototype. [Evidence and limitations](CIRCUIT_ACCURACY.md) · [Model overlay](Validation/Circuits/holden-trace.svg) · [Visual checks](Validation/Emu/README.md). Registry totals 64 identified, 48 researched, 9 normal venues and 14 provisional layouts across the development library, zero verified. The consumer menu has four candidates plus Elizabeth South offline.
- The original guide hit six corners. Fairing the racing line, using peak axle curvature and reserving grip for turn-in cleared five. At T8 a wider arc and an estimated outer shoulder cleared the return. No change to driver steering, tyre physics or the nominal route to achieve a lap time. Width and grade still need physical references. Single-file traffic limits passing.
- Mac release test selection initially 76/77, stale catalogue count updated. Final focused rerun 45/45 including hosted focus through all five shots, interrupted interpolation, catalogue, shipping and clean laps. 12 protocol tests and fresh audit checks passed. ConsumerReview passed ten mode/site combinations. MenuReview --shipping --meeting small classified 15 rounds across five venues with a synthetic driver. Holden Hill player elapsed times 34.879, 29.805, 29.805 seconds for the one-lap heats and final. No observed change of position at the finish on those three grids.
- RaceCost --holden measured 151,200 simulation steps at 120 Hz across 21 post-warmup runs. Mean 14.006 µs, p95 15.792 µs, p99 16.500 µs. 58 impact events across player and rivals warrant more traffic testing. Excludes graphics and setup.
- Local ad hoc Mac bundle signature verified. Mac Metal compiled. iOS device SDK link passed with minimum 17.0. Offscreen CPU renders reviewed, including Hindmarsh and Holden Hill grids and raised rear camera at Holden Hill. No live GPU performance, physical device, controller or subjective handling sign-off.

## Indoor lighting and pause summary · 30 December 2026

[Comparison and reproduction](Validation/Emu/README.md). Matched Elizabeth South chase grid, unbraked, 1280 × 720 software render. Mean 8-bit grayscale rose from 50.1 to 66.2 in standard mode. Within the rectangle (515,425)–(765,590) around the kart, standard rose from 36.5 to 51.5 and night dropped from 76.9 to 57.0. These are image values, not photometric measurements or GPU performance. Checked the rail palettes at 0 and 9.5 seconds, mural placement, sampled preview rotations, and populated pause views at 1000 × 700 and 3840 × 2160.

Initial 75 focused passes. A broader run exposed stale uniform size expectations. Updated both layout checks with the shared 31-vector frame, added offsets and shader-side size check. Final release selection passed 76 with one skip (no Metal device), zero failures. Mac local signature verification and iOS 17 device SDK link passed. Hardware brightness, motion in live playback and frame pacing remain open.

## Indoor fleet and Driver Studio · 30 December 2026

Release Swift tests (ShippingTests, CatalogueReturnTests, NorthernVenueTests, ConsumerTests, CircuitAdmissionTests, RenderTests, Studio, Mastery, CanberraTests and WorldRaceTests filter) reported 59 tests, one skipped for unavailable Metal hardware and zero failures. macOS Metal compilation and ad hoc package signature verification passed. iPhoneOS arm64 link targeting 17 passed. No iOS runtime, gamepad, StoreKit transaction or sustained GPU test here.

StudioReview exercised 568×320, 1000×700 and 1194×834 offscreen views plus wrap, decal and glow changes. MenuReview --shipping --indoor small captured the partial tile. The earlier meeting run after the Holden width change classified three single-lap rounds on each of five courses. It precedes final cosmetic and hardware placement changes. CircuitReview compares the export and includes night views of the Canberra return. The connector guard concerns visible fixtures only. Confirm the precise reported camera angle on hardware.

Holden Hill is the only changed route width. See Validation/Circuits/HoldenHill.md. Sequence and centreline retained. Timing and ghost keys now separate the wider rails. Twelve research checks passed. No new ScadBox finding.

## 30 December · GP preview after 103

[Runs, recovery and stress failure](Validation/ProductionEvent/GP.md). Targeted release XCTest ran 73 cases, 72 passed and the Metal device draw was skipped. All 12 protocol tests passed. Three fresh geometry exports matched byte for byte and the refreshed register passed the research check. No route changes. Mac, iOS device and Simulator SDK links, local archives, signature checks where applicable, and release.py passed. ConsumerReview exercised Time Trial and Quick Race on each of five options. Mac validation used ad hoc signing. iPhone and iPad share an unsigned device build. Nothing was installed or submitted. Real display, thermal, controller, wheel, audio, purchase and lifecycle evidence remains necessary. No new ScadBox limitation observed.

## 30 December · Custom event and Port Melbourne branch review

[Custom review and telemetry](Validation/ProductionEvent/Custom.md). Targeted XCTest executed 101 cases with one Metal draw skip, zero failures. All 27 rule combinations covered. All twelve research tests and the generated report check passed. Compared fresh route, sequence and two-level study exports. Re-ran Hindmarsh and Port Melbourne diagnostics. Native and portable Swift vector comparisons passed on Mac. Both iOS SDK builds and the Mac release executable linked. Local archive checks passed on all three packages. ConsumerReview ran Time Trial and Quick Race on five options. Earlier failing synthetic GP runs now finish. The remaining contact rate warrants human review.

## 0.45.0 · Kingston Indoor Sprint

[Sources and scope](Validation/Circuits/Kingston.md). Provisional forward loop only. 45 Swift release tests in WorldRaceTests, ShippingTests, CircuitAdmissionTests, CatalogueReturnTests, ConsumerTests and RaceMeetingTests passed. 13 research tests passed. The rail regression failed on the earlier tight bulb and passed after smoothing. First six three-lap races gave 56 participant impact counts. Using 6.5 m plan width, close-hairpin traffic and the revised trace gave 26 on the same seeds. Six further seeds across three difficulties gave 85 counts in 18 races. All 96 kart entries completed 750 m. This is software pilot evidence only.

Inspected generated cockpit previews and shipping picker captures at 1000 × 700 and 3840 × 2160. Mobile simulator and unsigned device packages linked and passed archive integrity checks. No device or human driving validation. Request an indoor-only lap and measured clear width before refining scale.

## Oxley · May 2026 diagram · 31 December 2026

[Registration, source chronology and tests](Validation/Circuits/Oxley.md). Development admission only with explicitly custom clockwise direction. The standard consumer roster stays unchanged. Rejected an alternate shoulder and speed-planning trial after the clean lap regression failed. The restored model and new preview admission test passed the 46 selected tests in WorldRaceTests, ShippingTests, CircuitAdmissionTests, CatalogueReturnTests, ConsumerTests and RaceMeetingTests, plus 14 research checks. No physical Mac driving session or mobile validation of Oxley.

Repeat the Traffic runs with --impacts to classify the 297 participant reports in 24 three-lap races. 284 are kart reports and 13 wall reports. These are not unique collisions. The opening 10 m and the approach at 110–120 m need close-racing review. Do not treat 96 finishes as a clean traffic pass.

## 31 December 2026 · Build 105

[Event scoring and recovery](Validation/ProductionEvent/Scoring.md) covers three points profiles and 81 rule combinations. The first five consumer venues remain the acceptance set. Welshpool is a research lead only.

## 31 December 2026 · WA local preview

[PowerPlay trace and limitations](Validation/Circuits/PowerPlay.md). Three supplied diagrams added Bibra Lake, Joondalup and Malaga. Preview 6 → 9 real provisional venues. Research 11 → 14 with 16 → 19 layouts. Consumer 5 → 5. Elizabeth South remains separate.

Release selection passed 36 tests. Research passed 15 including sampled bridge footprints. Six Time Trial laps finished (two per course). All 12 Custom sessions progressed through classification. In traffic, 72 three-lap races across Club, Sport and Pro, eight seeds per difficulty and three venues yielded 288 finishes. This includes 216 entries on six holdout seeds. Contacts still occur. An example is the Bibra Lake Custom qualifier in which just one kart set a valid lap. No claim of clean pack racing or measured accuracy. The camera review includes day, night, bridge and cockpit captures. Local review files are in dist/Perth review and excluded from source control.

## 31 December 2026 · Victoria local preview

[PowerPlay diagrams](Validation/Circuits/PowerPlay.md) add three provisional electric courses. Mac preview 9 → 12 provisional venues plus Elizabeth South separately. Development 14 → 17 provisional venues and 19 → 22 layouts. Consumer remains at five. The new exports add only the three forward drives. Previous sequences, route measurements and Drift City study unchanged. Each trace has two crossings with over 2.5 m of model separation across sampled overlapping lanes. Opposing bends are separate timing zones.

Release selection passed 36 tests and research passed 15. Ran both accuracy commands. Existing Port Melbourne timing discrepancy remains. Used --victoria with MenuReview (--indoor, --paused, --meeting --custom), Traffic (--long with and without --holdout) and LightReview (standard, --night, --bridges). Six Time Trial laps and twelve custom event sessions completed. Three clean benchmark laps per course at targetScale 0.97. Club, Sport and Pro traffic finished 288 of 288 entries in 72 three-lap races with 68 recorded impacts. The short Braybrook qualifier classified just one driver with a valid lap. Review pack spacing and invalidation before promotion. Inspected selection, cockpit, chase, night, bridge, pause and result samples. Local screenshots and logs in dist/Victoria review. No physical controller or mobile validation.

## 31 December · PowerPlay deck and pit areas

[Six profiles](Validation/Circuits/deck-review.svg) and [source review](Validation/Circuits/PowerPlay.md). The Malaga vertical adjustment preserves plan turns and radii, shifts two apex stations by at most 2 cm and changes planned lap time. Other five sampled exports and the offline study were unchanged. Release subset 37 passed, research 16 passed. Both reference accuracy commands rerun. Inspected rotating selector frames and driver views approaching crossings on all six circuits. Two software Time Trial laps per course. All 144 traffic entries finished three laps with 54 recorded impacts. Three WA custom meetings completed four sessions each. No human test, physical pit lane or verified ramp measurements.

## Apple title, menu and trackside presentation

Mac hosted-window samples showed the title clearing into the menu without replaying the credit. Offscreen menu renders covered Home, Bayswater Time Trial, Settings and Assists. The background uses staged racing-line playback. Reduced-detail cockpit renders confirmed the Bayswater edge marking stays visible and both directions of turn chevrons chase from the number outward, then dim together (320 ms per beat). Local captures are in .build/arc/{livegrid,combo,baygrid,sequence}.png and chevrons.gif.

50 selected Swift tests passed. iOS and tvOS SDK cross-checks passed. Physical devices and live Metal animation still need review. CircuitReview matched the existing route geometry and sequences across 97 rows. Eight planned_s values differed from the stored baseline (Port Melbourne and PowerPlay). No timing baseline was replaced.

## HUD typography, circuit previews and progressive arrows

Shared Apple menu headings and instrument digits follow the italic menu lettering. The time trial panel pairs a cyan ghost with its target, moves the invalid flag next to the live time and uses the speedometer surface. Deck previews omit the apron and its legend, preserving race geometry. The earlier uniform arrow chase is superseded by per-turn cadence and phase, one lamp then both then dark.

Local offscreen samples in .build/arc include racingHUD.png (seeded best and simulated contact), racingBibra.png (Mac circuit menu), and signs.gif (two simultaneous Hindmarsh board samples from the software renderer). The Mac Metal shader compiled, the shared iOS and tvOS views type-checked and 29 release ShippingTests and CatalogueReturnTests passed. Confirm at racing speed on physical devices.

## Indoor light response and review bench

The previous HDR scene and tone curve preserved highlights, but optical extraction used a red-only threshold and ran only while a braking kart was nearby. The current pass uses material membership, an exposure-dependent soft knee and RGB scatter at quarter resolution outside the history buffer. The two RGBA16F targets add about 1.5 MiB at 1920×1080 internal resolution compared with the former single-channel pair. The Performance profile evaluates at most two local strips per pixel, other profiles at most four. Existing fixture grid, rail falloff and brake state remain separate. The proxies approximate illumination and specular response using facing, height, distance and surface roughness. They do not ray trace intervening barriers. The nearest-source budget can change at camera cuts or crowded turns.

Reference searches included [indoor circuit photography](https://aussiekarting.com.au/blog/best-go-kart-tracks-adelaide/) and [linear prismatic fittings](https://www.morelux.com/linear-highbay). These are visual references only. No survey, venue geometry, new art assets or calibrated luminance claims.

After a native release test build, use `bash Tools/Validation/run.sh LightReview .build/light-review --bench`. Optional numerical gain arguments are `--exposure`, `--emission`, `--glare`, `--spill` and `--reflections` from 0 to 4, default 1. They control the reviewed emitters and local proxies. The software bench uses an isolated test arrangement with printed and illuminated lettering, cyan digits, sequential chevrons, a timing stripe, glossy and matte barriers, two concrete finishes and a kart. No player control or new venue.

Fixed-clock Hindmarsh cockpit comparisons at 198 and 294 metres, night, 0.28 s, 880×480, are in .build/arc/comparison.png (old left, new right). Reduced the dashboard emission after the first comparison. At 1440×720, independently disabling glare, local diffuse spill and local specular in the bench changed 42,064 / 20,512 / 21,232 pixels respectively by more than three levels in at least one 8-bit RGB channel. These are functional differences, not quality scores. 55 release tests passed, one Metal device test skipped. Validate the Metal pipeline and cost with live telemetry, especially on mobile and TV. Review dynamic resolution, halo width, flicker, light leaking and shifts in proxy selection at speed before accepting for release.

## Mac playtest 1.0 (138) — wall contact and ghost visibility

The standard drive path steered the chassis toward the wall tangent during penetration correction. A 5° electric kart strike at 12 m/s on the indoor test straight changed heading to 4.144° with zero yaw rate in one 120 Hz tick. The same input now keeps 5° on that tick and generates −0.810 rad/s through bumper leverage. Speed after 300 ms rose from 11.023 to 11.362 m/s. Positional separation remains. Recovery was not added. Contact friction and normal impulse now account for their joint effect on rotation, including oblique kart pairs.

Run `bash Tools/Validation/run.sh WallReview .build/contacts` after release tests. Two runs produced byte-identical CSV and 1/6 speed SVG overlays. Four kart classes × 1/6/12/18 m/s × 5/15/30/45/90° produced 2,726 contact samples with no negative energy loss. Maximum overlap before correction was 148 mm, close to one 18 m/s step. Existing edge sweep remains, without exact substep impact timing. Material values are estimates. Only Hindmarsh uses the local tyre/plastic split. Other tracks retain a generic response. No circuit geometry changed.

Mac release test selection passed 134, skipped Metal and window-server checks, failed zero. Includes mirrored strikes at 30/60/144 Hz, rear and side shunts, barrier energy checks, unequal masses, kart traffic, indoor pace, pit and deck routes, Adelaide scrape, rumble and HUD. The sweep took 37 ms including file output on this host. No cross-platform performance claim. Software cockpit render inspected with ghost 3 m ahead at Hindmarsh. Mac playtest built and signature verified. Still check in-game feel, simultaneous pile-ups at segment joins, sustained scraping audio, wheel feedback and Metal visibility on hardware.

## Mac playtest 1.0 (140) — garage, Holden Hill and reverse HUD

Mac signature verified. 162 targeted release tests passed, 2 skipped (Metal device and window server). 18 research tests passed. Ran registry generation, research --check, CircuitReview, --p1-accuracy and --track-accuracy "Auscarts Port Melbourne". Compared 97 route rows. Accepted the Holden Hill width column and local face export only. Eight other planned lap times differ from the stored baseline and were left untouched. Sequences, apron and drift study compare equal. No new sites, alternate layouts or accuracy promotion.

The paired inspection captures used SwiftUI ImageRenderer and the software scene renderer. StudioReview <folder> --offscreen now includes 20 captures, with compact, tablet, front and rear and individual options. Reviewed helmet framing, plate orientation, wrap, grid approach and reverse. Reverse uses an overlay and both instrument sizes passed the dimension test. The start test includes Holden Hill rival alignment and one second of rollout. Test the full field into T1 physically before sign-off.

The Hindmarsh review used the local iJTRRbRw_NI clip at 310 s. Vented guards retained, with a tapered nose return and a longer joint into the battery lid. Protection fitment is independent of race number. Existing open-wheel geometry and physical envelopes retained. No new family replicas or licensed third-party art. Vinyl colours are sampled along body lofts. Finish adjusts the existing surface parameter. Confirm gloss and motion on Metal. No live purchase, controller, iOS, iPadOS, tvOS or Windows validation this cycle. Windows garage parity and TV remote interaction remain open.

## Mac playtest 1.0 (141) · kart, driver and Garage

Local arm64 playtest signed and checked with codesign --verify --strict. Version and build checked from the bundle and menu formatting code. The 208 selected release checks recorded 206 passes, no failures and two skips (Metal rendering and a second movable window). No desktop display or live hardware session was available. [Focused evidence and remaining gates](KART_DRIVER_GARAGE.md).

Hindmarsh seeded cockpit race completed at 32.305 s, with 354 frames including countdown and the finish cut. All 354 sampled station, speed, steering, braking, lateral and contact rows matched between the isolated rival review and the cockpit run byte for byte. The initial pre-change recording used a random field. It does not establish a like-for-like handling result. Garage review includes 23 discrete controller-command states, four kit round trips, a four-wheel sweep review and a 200-frame isolated rival sequence. See Tools/Validation/HeroReview.swift and StudioReview.swift.

Quick Race timed regression with eight drivers recorded lap 5 at 149.332 s with the flag down and lap 11 at 323.881 s with the flag shown. No premature finish reproduced. The ordinary lap-time message now identifies the completed lap. Position five in the timing fixture shows positions 3–7. The Holden Hill evidence and full-lap width comparison are in Validation/Circuits/HoldenHill.md. The playtest research gate and P1 and Port Melbourne comparison commands ran. No additional platform sign-off.

## Mac 1.0 (142) · cockpit, Garage and stranded rivals

Selected release suites ran 220 tests. 218 passed, no failures, Metal and the second window skipped on the headless host. See KART_DRIVER_GARAGE.md for the visual review.

Reproduction from the Hindmarsh traffic report. Seed four stationary rivals 2.45 m apart at the turn 7 or turn 8 apex. Give the front kart a heading offset of π, ±1.57 or ±2.5 radians. Advance the existing traffic controller and contact solver for 1440 ticks at 120 Hz. In the initial four-contact probe the turn 8 −2.5 case ended with distances +2, 0, −2, −5 m relative to the apex. The same probe after recovery recorded +60, +76, +54, +69 m. The regression test uses standard contact settings and checks all ten combinations with every kart beyond the apex by at least 8 m. A separate test protects a passing player, the gate count and ordinary stationary queues.

A local yellow advisory uses route distance, with 20–55 m of warning after 0.85 s of obstruction. The normal manoeuvre gets four seconds before marshal assistance. A clear section behind the queue can cost the rival places. There is no forward placement or automatic passed gate. If no safe section exists the rival waits and retries. HeroReview --queue produces a 12 s, 8 Hz, staged chase sequence with the actual caution view overlaid, showing the queue forming and clearing. It is not footage of the original incident. Physical playtesting of a populated Time Trial is still required.

## Mac 1.0 (143) · Garage controller and driver review

- Release selection in .build/arc/rc143/test.log ran 221 tests with zero failures. Two skipped for Metal and second-window support. StudioReview used synthetic inputs and offscreen SwiftUI rendering. Compare rc142/studio/step.mp4 and rc143/studio/step.mp4 for the old and new flows. Physical controller feel remains open.
- Inspected 16 livery views and rendered all four team kits through restart. The simulated rival review sampled 200 frames at 10 Hz. The 354 seeded lap telemetry records in rc143/trace/motion.csv matched finalHero/motion.csv byte for byte.
- Corrected the shared garment type declaration and a macOS-only wheel reference in the mobile prompt. Mobile/cross-check.sh iphoneos compiled the shader and linked the arm64 iOS 17 executable with SDK 27.3. Xcode Debug unsigned built with Scene.metal excluded on the command line and Swift macro sandbox disabled for the test. Xcode chose its unavailable Metal stub here, while the standalone check used the installed Metal toolchain. No project exclusions or signing changes. Verify the full target on device.

## Mac 1.0 (144) · Cockpit, rig and Garage

Evidence under .build/arc/rc144. The SwiftPM log stopped near the last suite. Running the same release XCTest bundle and selection directly completed 223 tests with zero failures and two skips (Metal device and second window). See recheck.log and focus.log.

- HeroReview --race and --sweep captured the baseline and wheel revision with the same inputs. lap-comparison.mp4 contains 354 frames at 10 Hz. sweep-comparison.mp4 contains 64 at 24 Hz. The lap comparison predates the final visor pass. Before, after and final --matrix runs had byte-identical telemetry and a 32.305386 s finish. --matrix built all four cockpit meshes at each sample and captured day/night stills at samples 45 and 145 for each unit setting. D-cut sample 45 showed 19 km/h and 12 mph.
- HeroReview --reach --onboard generated 96 frames in each view. --impact replayed simulated contact data at 60 Hz on an isolated rival. Peak pitch 0.05377 radians. --kits exercised eight profile round trips, restart and 32 final views. StudioReview --journey --binding and --offscreen exercised synthetic commands and the actual SwiftUI layout. Save intent used isolated in-memory state.
- Software captures cannot establish real-time responsiveness, shader appearance or physical gamepad behaviour. Keep these quality gates open.

### Focused Mac playtest · Version 1.0 (146)

- Apple Silicon binary, strict codesign verification passed. Release selection in `.build/arc/rc145/wheel.log` ran 225 tests with 223 passes and two skips (Metal and window server).
- StudioReview --journey --pad exercised Session.handlePad with synthetic button states, including a Talon wrap, Ice binding, steering preview and one in-memory save. All 15 final frames and command results matched the earlier run after correcting wheel Menu handling. Compare rc144 and rc145 binding/step.mp4 for the same 24-state Garage route. Compact capture inspected. No physical pad or wheel exercised.
- HeroReview --driver-close captured a seeded rival from 5.5 to 10.5 seconds. 300 software-rendered frames per take at 60 samples/s, fixed camera. Original and modified motion.csv matched across all 354 player samples. In rc145/checkmotion/joints.csv both elbow angles stayed within 118.99–127.96 degrees, maximum head displacement between samples 7.85 mm. These are measurements of this clip only.

### Cockpit and graphics review · rc147

- `.build/arc/rc147/soft.log` ran 227 selected release tests with 225 passes, two skips (no Metal device or window server) and zero failures. The existing 103,896-sample reach sweep reported 1.351 mm maximum step, elbow angles 106.12–147.81 degrees and wrist bend up to 14.57 degrees. The separate 120 Hz reversal stress test ran 4,800 poses across four rims and both arms. Peak adjacent elbow travel fell from 24.97 mm to 7.67 mm under the same inputs. Peak bone length or grip error below 0.001 mm.
- `HeroReview --hands` covers 5.5–8.5 seconds from the seeded lap. For parallel captures set HERO_HAND_SEGMENT to each integer 0 through 5 in a separate output directory, or omit for all 180 frames. Six final traces matched all 354 pre-change rows byte for byte. `cockpit.mp4` shows the matched 60 Hz comparison. Numerical continuity and rendered samples do not establish live frame pacing.
- `HeroReview --liveries` captured four designs from four angles each. `--kits` checked eight kit round trips and restarts, 32 views. `StudioReview --offscreen` captured all part screens. See `garage/shop-14.png` for the side-on helmet selector and `garage/shop-1.png` for the wrap selector. Fine lines in the small pattern samples are coarser than the clipped mesh artwork. Still inspect on a physical display.
- Local playtest Version 1.0 (147) passed strict codesign verification.
