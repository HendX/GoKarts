# Build 78 · Race traffic and circuit selection

29 December 2026 · Immediate comparison with the archived 0.40.0 app and its source checkpoint. The mixed working tree at intake matched all 659 files in that archive. Git HEAD 240f5fa predates the programme.

[Watch the P1 replay](../../dist/Traffic%20Review/P1%20Club%20comparison.mp4) · [Australian catalogue at 4K](../../dist/Catalogue%20Review/After/monarto-tv.png) · [Earlier selector](../../dist/Catalogue%20Review/Before/tracks-tv.png) · [Current selector](../../dist/Catalogue%20Review/After/tracks-tv.png)

The local dist folder holds the large captures. The checkpoint includes measurements and reproduction tools. Run from the project root after a release test build. The packaging script changes Swift testability, so build the tests again before using the probes.

```sh
export CLANG_MODULE_CACHE_PATH="$PWD/.build/cache"
swift test --build-system native --disable-sandbox --cache-path "$PWD/.build/cache" -c release
node --test OnlineRelay/worker.test.mjs
bash Tools/Validation/review.sh
out=$(mktemp -d .build/fieldwork.XXXXXXXX)
bash Tools/Validation/run.sh RaceCost
bash Tools/Validation/run.sh Traffic --holdout --long --trace P1,dry,club,3 --incident-reel "$out/clip" > "$out/club.csv"
.build/check-Traffic --indoor-stress --trace P1,dry,sport,208 > "$out/late.csv"
bash Tools/Validation/run.sh SteeringCadence > "$out/poll.csv"
bash Tools/Validation/run.sh MenuReview "$out/picker" --catalogue
.build/check-MenuReview "$out/results" --results small tv
bash Tools/Validation/run.sh CircuitReview "$out/routes"
python3 Tools/Validation/registry.py "$out/routes/routes.csv"
bash Tools/Validation/run.sh PoseReview "$out/driver"
bash Tools/Validation/run.sh Profile
```

For the old comparison, use a separate unpacked development-0400 checkpoint with the new Traffic.swift, RaceCost.swift and run.sh. Keep the production modules of each revision separate. Build 77 fails the new moving holdout. The original automated pilot is unchanged. Both pilots react to their own field, so identical seeds and clocks diverge after an interaction. The silent software-rendered comparison uses 108 frames per build, one per ten physics ticks from tick 120 through 1190. It cuts from driver to the same scheduled overhead path and then to chase. The first overhead test was above the indoor roof and was discarded.

## Evidence

* [Starts](starts.csv) includes P1 and Dock, dry electric, all three difficulties, one lap and one pilot with three opponents. Seeds 200–259 were used during iteration. Seeds 260–319 expanded the check and exposed further contact issues. Both sets informed the final revision. They are regression cases. A new blind evaluation needs different seeds and human input. Each kart logs its own impacts with the normal solver cooldown. A collision can appear in two rows. The 4 m/s grouping uses reported closing speed as a review threshold.
* [Distance](distance.csv) separates all existing three-lap cohorts and the newly run indoor moving holdout. Slow time is cumulative time below 1 m/s for an individual kart, including launch. The reporting script takes the maximum among all starters. [Jam trace](jam.csv) samples karts 1 and 2 every 100 ms at P1. Station and lane use metres, speeds use m/s, slip uses radians.
* [Operational checks](tests.txt), [broad regression](regression.txt) and [parity](parity.txt) distinguish historical suite references from build 77 comparisons. The broad log's first traffic comparisons use older reference builds. Use the starts and distance tables here for direct comparisons. The suite ran in parallel groups. The final contact check ran in that suite and again against the updated per-venue limits. All incident counts reconciled with driver totals.
* [Race timing](traffic-cost.csv) reports wall time on this Mac at 120 Hz. Each run warms up with seed 1 per difficulty, then measures the first 12 simulated seconds on six other seeds. [Scene cost](costs.csv) is a separate CPU preparation test. Neither measures display pacing. [Packaging](package.txt) records the four unavailable Metal attempts. [Video metadata](video.txt) records the exported comparison.
* [Late wall investigation](walls.csv) compares an intermediate build to final code at 30 Hz. P1 Sport 208 kart 3 crosses the pit exit and 242 kart 1 approaches the next corner after the grid. The early run only compensated drift outside the side reservation. For the final trace pass each selector to the stress tool as shown above. The wall counts belong to the model. These are not surveyed positions.
* [Additional starts](unseen.csv) uses the same two releases and an extra 360 races. After choosing the final lane policy, the test harness alone substituted `Array(320..<380)` for `Array(200..<320)` in a separate copy of Traffic.swift, then ran both `--indoor-stress` and `--indoor-stress --impacts`. The original pilot and the game binaries were unchanged between each build's two cohorts. Keep these separate from the per-venue limits in indoor_check.py.
* [P1 grid cases](p1-grid.csv) isolates the six three-lap races where the aggregate worsened. Reproduce with `--long --impacts` on each checkpoint. Each driver's count reconciled to the corresponding finish report. Check the Club and Sport races on seed 78 first. In Sport the same two rivals reported contacts at 17.44 and 30.12 s, followed by a wall strike at 68.51 s. The peak across all six races was 3.131 → 3.022 m/s, but reports over 2 m/s rose from one to four.
