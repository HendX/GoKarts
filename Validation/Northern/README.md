# Northern Adelaide review · build 81

[Five numbered plans and comparison views](../../dist/Northern%20Adelaide%20Review/index.html) · [Geographic evidence](../../CIRCUIT_ACCURACY.md) · [Layout references](../../AUSTRALIAN_CIRCUIT_REGISTRY.md)

## What can be driven

All five layouts have a separate timing identity, a garage recommendation, dry solo runs and a four-kart race journey. Both real Southern directions are selectable. Reverse at the rental venues is custom. The maps and inactive asphalt use the game's paths. No GPS or survey comparison supports the outlines.

|Layout|Kart|Lap 3 forward|Lap 3 reverse|Apex gates|
|---|---|---:|---:|---:|
|Holden Hill|Electric|20.579|20.709|10|
|Championship|2-stroke|58.734|58.807|15|
|Classic|2-stroke|41.831|42.779|9|
|Adult|Petrol|28.377|28.410|10|
|Junior|Electric|25.421|25.423|8|

[All 30 laps](solo.csv) passed cleanly, without impacts. [Access](access.csv) tests the path centres using a 0.68 m bumper radius and 0.9 m half length. All ten pathways cleared. The grid and access lanes are simulator placements. An unobstructed pit centreline does not rule out a problem on the shoulder.

## Sprint traffic and pit entry

Three laps with the review pilot against three simulated rivals. Club, Sport and Pro in both directions, dry and wet outdoors and dry indoors. The standard seeds are 1 and 78. The challenge uses 107, 113, 128, 139, 151 and 163. Four further seeds 19, 32, 57 and 100 were held out of development. [Breakdown](comparison.csv) includes the intermediate lookahead pass. The first comparison uses the five new circuits with the previous AI and rail behaviour, since these circuits were absent from build 80.

|Group|Drivers|Unfinished before → after|Driver impact counts before → after|Player counts before → after|
|---|---:|---:|---:|---:|
|Southern standard|192|0 → 0|153 → 122|65 → 61|
|Southern challenge|576|2 → 0|408 → 358|194 → 179|
|X Karts and Holden Hill, both groups|960|0 → 0|519 → 519|243 → 243|
|All five, independent|864|0 final|522 final|258 final|
|Monarto A–D standard|384|0 → 0|251 → 221|119 → 108|

[First races](first-races.csv) · [Final races](races.csv) · [First challenge](first-challenge.csv) · [Final challenge](challenge.csv) · [Independent starts](independent.csv) · [Standard impact log](contacts.csv) · [Two replay excerpts](incidents.csv)

* Classic dry Pro 78. At tick 2430 rival 1 was moving laterally at −7.5 m/s and approaching the outside wall. Rival 2 and rival 1 hit it within 0.04 s of each other. With stopping-distance preview, rival 1 stabilised near +1.5 m from centre and both cleared that section. Across the standard Southern runs, wall counts fell from 19 to 8 and impacts over 4 m/s fell from 15 to 6. The worst kart contact remained 8.12 m/s. Championship clockwise rose from 22 to 28 driver counts, all below 2 m/s in the final pass. Kart contacts may count both drivers. These are driver reports, not unique crashes.
* Classic clockwise dry Pro 139. Rival 1 stalled about 25 m before the line in both earlier builds. In the lookahead run it spent 311.8 s below 1 m/s. A divider built to a fixed shoulder allowance exposed its tip inside the available runoff. After clipping generated rails at the main wall, the same rival finished in 139.73 s with 0.38 s below 1 m/s. Seeds 113 and 163 also completed. A numerical regression test checks both walls and directions on both club routes.
* Pace tradeoff. Mean completed rival time in the standard group increased from 182.19 to 182.65 s at Southern and 168.51 to 170.13 s at Monarto. The pilot is a deterministic input generator. Real driver enjoyment, close racing and R3 behaviour remain untested.

## Reproduction

Run after release tests have enabled the testable modules. The review compiler uses the same release objects as the app. The optional gallery needs ImageMagick. Put the initial sketch captures in the before subdirectory to reproduce the grid pairs.

```sh
d=.build/northern-review
mkdir -p "$d"
bash Tools/Validation/run.sh AdelaideReview "$d/play" --north
bash Tools/Validation/run.sh AccessReview "$d/finalgates" --data
bash Tools/Validation/run.sh Traffic --north --long >"$d/final-north"
.build/check-Traffic --north --challenge >"$d/final-extra"
.build/check-Traffic --north --starts --long >"$d/holdout"
.build/check-Traffic --north --long --impacts >"$d/contacts.csv"
.build/check-Traffic --north --challenge --trace Classic-reverse,dry,pro,139 >"$d/split.csv"
.build/check-Traffic --monarto --long >"$d/monarto.csv"
python3 Tools/Validation/northern_review.py "$d"
bash Tools/Validation/run.sh RentalPlans --north >"$d/plans.json"
.build/check-RentalPlans --north --timing >"$d/simulation.csv"
bash Tools/Validation/run.sh RaceCost --north >"$d/race-cost.csv"
bash Tools/Validation/run.sh MenuReview "$d/gallery" --rentals --north small tv
python3 Tools/Validation/rental_gallery.py "$d" 'dist/Northern Adelaide Review' --north
```

[CPU timings](simulation.csv) cover 300 batches of 60 rolling solo ticks after warm-up. The p95 of mean tick time was 1.31–1.44 µs across these tracks. This excludes opponent planning, audio, GPU work and display latency.

[Four-kart CPU results](race-cost.csv) sample the opening 12 s of 18 races per venue after warm-up. Include driver decisions, vehicle integration and contacts. The [release ledger](../../VALIDATION_RESULTS.md) also records the effect of the position-only preview on full race batches.
