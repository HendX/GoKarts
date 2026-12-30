# Consumer gates · 0.42.0 (96) · 30 December 2026

[Readiness](../../RELEASE_READINESS.md) · [Mac review images](menus.jpg) · [Session log](journeys.txt) · [Conservative](run55.csv) · [Faster](run75.csv)

## Route gate

Sources remain in the [evidence register](../Circuits/evidence.json), [assessments](../Circuits/assessments.json) and [audit](../../CIRCUIT_AUDIT.md). Consumer selection requires explicit approval in GameFeatures, normal research admission and regression tests against the [topology evidence](../Circuits/coverage.json). Required evidence includes ordered sequence, closure, connections, direction, plus branches and crossings where applicable. Only the normal direction was exercised. No custom reverse in the release candidate. No geographic changes or accuracy promotions. All seven have unknown aggregate measured accuracy. The coverage figures below measure evidence, not correctness.

|Route|Model chord sum m|Coverage|Confidence|Outstanding|
|---|---:|---:|---|---|
|P1 Hindmarsh|299.97|33.77%|Medium|Pit path, widths, traffic contacts|
|Monarto A clockwise|1019.95|42.08%|Low|Pit mouths, kerbs|
|Monarto B clockwise|839.97|37.08%|Low|840 vs 860 m sources, pit mouths|
|Monarto C clockwise|779.97|42.08%|Low|Pit mouths, kerbs|
|Monarto D clockwise|579.98|42.08%|Low|Pit mouths, kerbs|
|Nuriootpa anticlockwise|501.96|39.58%|Low|Pit merge and timing locations inferred, faster pilot miss|
|Canberra numbered indoor|319.91|44.3%|Low|Width, grip and scale estimated, pit joins unknown|

Chord sums come from the closed sampled model in the [geometry export](../Circuits/routes-After.csv). Nominal lengths are model inputs. They cannot independently establish accuracy. Confirm map, racing line, traffic, walls, grids, legal lap, shortcut rejection, pit access and frame pacing by driving every candidate before release. No real features inferred from session tests.

The national research inventory stays at 50 identified, 34 researched, seven blocked sites, eight sites with 13 provisional layouts, zero verified. The consumer subset is three SA venues with six layouts and one ACT venue with one layout. Auscarts, the three Bend routes, Port Elliot and Pooraka lack full topology evidence. Drift City remains an internal study. No new user evidence requested.

## How to reproduce

Run the release XCTest suite, then the following from the project root. The package check expects the three local archives named by build version in dist. Use the Mac app zip, Simulator zip and unsigned device diagnostic. The Xcode archive and distribution tests remain separate.

```sh
swift test -c release
python3 -B Tools/Validation/research.py --check
python3 -B Tools/Validation/registry.py
python3 -B -m unittest discover -s Tools/Validation -p test_research.py
python3 Tools/Validation/release.py
bash Tools/Validation/run.sh MobileReview 0.75
bash Tools/Validation/run.sh MenuReview .build/consumer --shipping --consumer small tv
```

The host used native SwiftPM with local caches and sandbox-compatible compiler options. 422 XCTest cases ran in 83.64 seconds. 419 passed. Loopback UDP, Metal drawing and second-window tests skipped. All 12 protocol tests passed. Mac strict signature and P1 benchmark comparisons passed after unpacking. The direct SDK builds linked for both arm64 mobile platforms. The package checker passed all three archives and repeated the conservative run.

Session checks exercised start, pause, resume, restart, leave and restored start for each mode and route through Mac session methods. Reviewed SwiftUI ImageRenderer captures at 1000×700 and 3840×2160 for home, tracks, garage and pause. Highlight and CTA were visible in both sizes. The preview harness shows its own development label and simulated controller hints. This does not exercise physical navigation, live rendering or real TV viewing.

MobileReview runs the shared mobile race logic on Mac with three rivals, a four-second trial check and a one-lap scripted player at 60 Hz. Both speed settings matched the corresponding seven rows of build 95 exactly. The 0.55 pilot finished seven, including three impacts at P1 and five at Canberra. The 0.75 pilot missed Nuriootpa. Static mesh subtotal spans 14–86 MiB. Neither collisions nor pilot times measure human performance.

## Mobile resource budget

Battery requests 30 fps at up to 1152 pixels wide. Standard requests 60 at 1600. Detail requests 60 at 1920 with balanced shadows and shading. At 4:3 and the caps, estimated primary Metal target storage is 31.1, 47.5 and 84.7 MiB respectively. Count two RGBA16F histories at output size, a scaled RGBA16F scene with 32-bit depth and two square depth shadows. Excludes drawable pool, alignment, geometry, reflections and other resources. These are allocation estimates. No mobile frame rates or energy measurements are available.

## Follow-up · 0.42.1 (97) · Nuriootpa runoff

[18 controlled runs](runoff.csv) · [Recovery screen](recovery.jpg). Reproduce with `bash Tools/Validation/run.sh RunoffReview .build/recovery.png`. Each pair shares the same first four seconds and then forks. One keeps the three opponents and one advances the player's drive alone. Both use the same feedback law, 120 Hz vehicle integration and 60 Hz driver sampling. The first exit measures kart centre beyond half the model width. End distance samples nearest centreline points at model spacing. Neither metric describes a surveyed barrier.

At 0.75 speed factor and 0.38 s lookahead, both branches exited near 83.49 m at 42 km/h. The target fell behind the driver for 137.78 s of the uncontrolled run. The pilot can still command gas while aiming behind itself. Both finished the test 1705.74 m from the nearest centreline sample. Changing lookahead to 0.25 s delayed the departure. This implicates the test driver and rules out a required collision after launch for that case. It cannot establish player handling, correct barrier placement or the cause of every missed lap.

Build 97 invalidates a PB sector when the kart clears the road and kerb by its projected extent plus 10 cm. The model bounding rectangle expanded by 25 m controls a separate one-time pause. The margin is a recovery policy only. Pit occupancy is exempt. Players can resume to drive back or restart. No added barrier, teleport, grip or steering adjustment. The raw pilot run intentionally bypasses UI pause. Replaying its exit state in the shipping Mac trial confirmed pause, resume without immediate re-pause and clean restart. Mobile presentation still needs a device.

All three local packages passed the archive checker again. Both pilot CSVs, the paired experiment and the 14 mode journeys matched build 96. Use `bash Tools/Validation/consumer.sh` on a standard Xcode host for a combined local rehearsal. Its constituent checks ran here with the compiler fallback and local cache paths. The wrapper itself was syntax checked.

The build 97 release XCTest run took 81.34 s with 420 passes, three skips as above and zero failures. Eight repeat menu images matched the inspected build 96 PNGs byte for byte. The additional recovery capture showed Resume and Restart visible at 1000×700.
