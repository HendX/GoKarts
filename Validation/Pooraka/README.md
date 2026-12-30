# Pro Karts Pooraka · build 83

[Visual review](../../dist/Pooraka%20Review/index.html) · [Cockpit lap](../../dist/Pooraka%20Review/Pooraka.mp4) · [Reference picks](landmarks.csv) · [Plan](plan.svg)

## What the evidence supports

On 29 December 2026 the player supplied an overhead screenshot, 589 × 1280, approximately west up. The image date, orthorectification, scale and reuse rights are unknown. No screenshot, tiles or third-party artwork are included. Obtain cleared provenance before public redistribution. Use a licensed trace or logged lap for independent verification.

The [OSM feature index](https://mapcarta.com/W176792037) identifies [way 176792037](https://www.openstreetmap.org/way/176792037) as leisure=pitch, sport=karting. The lookup point is approximately −34.81395, 138.63250 (WGS84). This is a search hint. The raw way, map extract and Overpass responses were unavailable in this environment. The repository's map.osm covers Port Elliot. A separate mapped line could exist. The index alone does not reveal whether the pitch describes land, pavement or another shape. No raw OSM nodes entered the route. [OSM attribution and licence](https://www.openstreetmap.org/copyright) apply if incorporating data in future.

The game scales the visible loop to the existing [393 m mapped lap reference](https://www.purplesector.dev/tracks/pro-karts-pooraka). Projecting all 492 road samples back through the site transform gives a mean nearest-segment discrepancy of 1.37 px, RMS 1.94 px and maximum 6.22 px against 41 manual picks. This is a same-image check. The derived scale of about 0.146 m/px cannot independently verify the distance. The previous practice plan had no image registration, so a numeric before-error would be misleading. The review compares the two models at equal lap distances, with consistent view modes, nominal width and lighting. A given station now depicts different scenery.

|Component|Evidence and uncertainty|
|---|---|
|Loop|Linked U turns, bowed perimeter, diagonal cutback, parking hairpin and workshop approach from visible surfacing. Nominal width 6 m. No surveyed edges, local widths, banking, kerbs or vertical data.|
|Direction and timing|Grid paint and workshop stripe suggest a run towards the workshop along the parking edge. Direction, exact beam and grid slots are provisional. Reverse is a game option. The 12 coaching zones include shallow bends.|
|Service|Two visible apron openings. Separation behind the label and building is unknown. No invented through-road. Hold brake at a stop for 1.25 s to transfer. Geometry and 3.7 m width are simulation estimates.|
|Grounds|Workshop frontage, solar array, yard, fencing, pale tyre row and tree clusters use the same local frame. Heights, individual stacks, lighting equipment and distant industrial lots are interpretations. Gaps remain in the infield stockpiles and beyond the fence.|

## Driving checks

* [Six reference laps](solo.csv) with 12 gates per lap and no impacts, including reverse. Flying laps 41.068 and 40.945 s versus 34.751 and 34.657 s on the superseded layout. Layout changes invalidate a pace comparison. Old personal records remain stored separately.
* [Access audit](access.csv) shows no swept hits in either direction, both joins within 1° and two pit intervals. GridAccessTests drove from the road into the return, interrupted and completed the hold, then drove back out. The validation includes no credit for a pit lap. GridSignalTests checks the start lamps from all four racing boxes. The player journey reached results, restarted and returned to selection. The session pilot had 2 clean laps of 3, 137.915 s.
* The [first image fit](first-fit.csv) produced 1,130 driver impact reports in 144 races. After fitting a smoother guide with recovery room and accounting for inside-lane compression in traffic, the matching subset in [final races](races.csv) produced 325. The additional 48 races produced 157. All 768 driver entries finished. The independent review pilot and physics were identical across variants. Counts include both participants in many contacts.
* [Incident details](contacts.csv) include 54 wall reports, with repeated T9 exit touches on dry Pro seed 78. A trial extending braking preview to this rental reduced wall reports to 30 but increased total reports from 482 to 637 across 192 races and slowed opponents in all four groups. Removed that change. Investigate the measured lateral speed on exit before trying any further braking change.
* [Simulation timing](cost.csv) covers 300 batches of 60 rolling steps. Median 1.326 µs and p95 1.638 µs per step on this host, excluding rendering, scene preparation, traffic, hardware and input sampling. No GPU rate inferred.
* [Lap trace](flying.csv) accompanies a silent 986-frame, 1280 × 720, 24 fps software render. Inspected sampled frames, plan, pit views, chase, cockpit and hosted 1000 × 700 and 3840 × 2160 menu states. Physical TV distance, Metal performance and hardware response remain open.

## Reproduction

Run after a release-mode test build. Use a local .osm XML export or run the explicit fetch on a networked development Mac. Review any candidate by eye. Partial or joined ways require further work.

```sh
python3 -B Tools/Validation/test_pooraka_osm.py
python3 Tools/Validation/pooraka_osm.py --fetch
bash Tools/Validation/run.sh AccessReview .build/pooraka/access
python3 Tools/Validation/pooraka_plan.py .build/pooraka/access .build/pooraka/plan.svg
bash Tools/Validation/run.sh AdelaideReview .build/pooraka/replay --pooraka --flying-lap
bash Tools/Validation/run.sh MenuReview .build/pooraka/screens --rentals small tv
bash Tools/Validation/run.sh Traffic --adelaide-rentals --long
```

Repeat Traffic with --starts, --challenge and --reserve. Add --impacts for the contact records. Filter the first column to Pooraka and Pooraka-reverse. The first three sets use 1, 78, 19, 32, 57, 100, 107, 113, 128, 139, 151 and 163. The fourth uses 7, 41, 65 and 92. All use two directions, dry and wet, three difficulties, three laps and four karts.
