# Adelaide rental review · build 80

[Numbered plans and simulator frames](../../dist/Adelaide%20Review/index.html) · [Reference limits](../../CIRCUIT_ACCURACY.md) · [Player feedback](../../PLAYTEST_FEEDBACK.md)

**Historical simulator runs only.** The [build 85 onboard comparison](../Rentals/DriftCity.md) contradicts the Drift City model below. Do not use its times or map as real circuit data.

## Solo driving and access

The initial plans used end-to-end paths before detailed scenery. [First fit](first-fit.csv) and [current](runs.csv) are automated guide runs on the recommended rental, three laps in each direction. The impact column is the total for the three-lap run, repeated on each row. Forward Drift City initially recorded nine impacts, including contact around 62 m and again after the high section. Extending the space between the bends on either side of the bridge let the same controller turn, settle and descend. No steering, braking or grip changes. Pooraka's timing origin moved farther along the straight to accommodate the grid. Kartmania gained banked terrain.

|Game layout|Vehicle|Forward lap 3|Custom reverse lap 3|Apex gates each lap|
|---|---|---:|---:|---:|
|Pro Karts Pooraka|Petrol rental|34.751 s|34.657 s|12|
|Kartmania|Petrol rental|46.494 s|45.832 s|14|
|Drift City|Electric|19.026 s|19.021 s|7|

All 18 laps stayed between the road edges, cleared the expected apex gates and recorded zero impacts. These times reflect a simulated guide. They do not verify real lap records, route shape or difficulty. All six new paths gave a single limited interval and zero swept kart hits along the [generated service corridors](access.csv). Actual pit operations are unknown. Each custom reverse is a game option only.

## Full fields

[Races](races.csv) cover seeds 1 and 78 at Club, Sport and Pro, forward and custom reverse. [Reserve](reserve.csv) covers 7, 41, 65 and 92. Both include dry laps at all three and wet Pooraka. Each three-lap race has one scripted player and three simulated rivals. All 576 drivers finished across 144 races. The first 48 races reproduced byte for byte on the final release test build.

[Contact reports](contacts.csv) count affected drivers, so two reports can describe one incident. The first 48 races recorded 109 reports, 41 from the scripted player, 11 from wall contact across all drivers. Pooraka contributed 67 reports across dry and wet, 45 in custom reverse. Kartmania Pro seed 1 includes a 4.52 m/s wall impact near 132 m. The 96 reserve races recorded 265 reports, 115 from the player. Contact-free racing is still open.

A rejected experiment replaced the indoor condition on the first linked-bend preview in RivalTraffic.swift with a less-than-one-metre runoff test. Reports increased from 109 to 131 and 265 to 272. Scripted player reports rose from 41 to 57 and 115 to 116. Mean AI finish time also increased on both affected venues. Retained the original planner. Further diagnosis should separate a following kart from a pass at the narrowing exit.

## Application and presentation

The actual Session flow at Sport seed 78 ran three laps at 60 Hz, reached results, restarted and returned to the menu. Pooraka finished in 125.740 s with no clean race lap, Kartmania in 155.874 s with two clean laps and Drift City in 62.928 s with two. These player inputs and nearby rivals differ from the solo benchmark. Review the Pooraka invalidations before tuning.

The game software rasteriser supplied the driver, chase and plan captures. The route picker originally hid Drift City's hall and the Kartmania camera was beside a roof member. The final approach views show the actual openings. The initial picker review used 1000×700, HD, QHD, ultrawide, UHD and 1920×1080 at 2×. Rechecked the final picker, garage and flag sequence at 1000×700 and 3840×2160. Map labels in the gallery use the simulated apex stations, separate from the operator's numbering. The hosted controller test moves to all new rows, opens the last venue, backs up one and opens the mixed garage. Physical displays, hardware input, live Metal and room sound remain unverified.

[Step times](simulation.csv) use the release arm64 core. After 30 warmup batches, start at 300 uniformly spaced stations and advance 60 fixed 1/120 s steps per batch with precomputed guide commands. Divide each elapsed batch time by 60. The median costs were 2.22, 1.42 and 1.35 µs per step for Pooraka, Kartmania and Drift City respectively. These are single-kart simulation costs, excluding initialization, presentation, AI, audio and GPU time. No frame-rate inference.

## Reproduce

Run after a release Swift test build with testable modules and before packaging. The gallery requires ImageMagick. Use a fresh directory for comparisons.

```sh
d=.build/adelaide-check
mkdir -p "$d"
bash Tools/Validation/run.sh AdelaideReview "$d/play"
bash Tools/Validation/run.sh MenuReview "$d/gallery" --rentals small tv
bash Tools/Validation/run.sh RentalPlans > "$d/plans.json"
.build/check-RentalPlans --timing > "$d/simulation.csv"
python3 Tools/Validation/rental_gallery.py "$d" "$d/review"
bash Tools/Validation/run.sh CircuitReview "$d/routes"
bash Tools/Validation/run.sh AccessReview "$d/gates" --data
bash Tools/Validation/run.sh Traffic --adelaide-rentals --long > "$d/races.csv"
.build/check-Traffic --adelaide-rentals --long --impacts > "$d/contacts.csv"
.build/check-Traffic --adelaide-rentals --long --reserve > "$d/reserve.csv"
```
