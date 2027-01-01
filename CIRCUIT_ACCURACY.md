# Circuit accuracy and provenance

30 December 2026 · [Venue evidence and length residuals](AUSTRALIAN_CIRCUIT_REGISTRY.md) · [Route audit](Validation/Circuits/routes-After.csv) · [Previous measurements](Validation/Circuits/routes-Before.csv)

Build 96 · [Consumer route gates](Validation/Release/README.md) restrict the provisional set to seven normal directions. No change to geographic evidence. Use the generated registry for current model totals.

### Historical catalogue baseline

The circuit catalogue covers karting venues only. The audit iterates every EventTrack entry and tests the additional reverse path where supported. The 84 paths cover 43 entries including lab studies and custom directions. Twenty base models at thirteen Australian kart sites link to the national register. Twelve are provisional estimates, one is a separate offline study and seven require the lab. A reverse check only establishes a game option unless separate evidence supports its use at the venue.

## Release review · 0.40.12 (89)

The [Pink Plate](https://www.kartingvic.net.au/wp-content/uploads/2026/01/2026-PinkPlate-Albury-Wodonga-SuppRegs-2026.pdf#page=1) and [Golden Power round 7](https://www.kartingvic.net.au/wp-content/uploads/2026/10/2026-GoldenPowerSeries-RND7-AlburyWodongaKartClub.pdf#page=1) agree on clockwise 1,007 m at Wodonga. Same publisher, no independent route comparison. No new model, geometry or coverage credit for any playable route. P1 five illustration gates still show centre RMS 18.04 and span RMS 30.12 percent of local width. These are same-source diagnostics. Melbourne still has a 449.95 m centreline against nominal 450 m and a simulated lap 15.971 s slower than monthly first. Resolve timing route and fleet before changing geometry.

## Release review · 0.40.11 (88)

The [2024 Monarto regulations, pp 1–3](https://kartingsa.mymedia.delivery/wp-content/uploads/FSC-Rnd-4-GKCSA-2024-Supplementary-Regulations.pdf#page=1) identify 840 m B anticlockwise and describe out-grid activities. The clockwise 2025 conflict below remains unresolved. Neither event gives fixed pit-mouth coordinates. Rechecked both documents and the club listing on 30 December. No score or geometry change.

Mildura remains unbuilt. The [state profile](https://www.kartingvic.net.au/mildura/) and [2026 North West Titles p1](https://www.kartingvic.net.au/wp-content/uploads/2026/05/Mildura-NorthWestTitles-SuppRegs-2026.pdf#page=1) agree on 801 m ACW. The profile lists a 36-place grid and the event specifies density 32. Keep the scopes separate. The profile’s plan link failed, including a corrected host attempt. Corner order, width, grade, pit access and surroundings remain unverified.

[Permanent rules](CIRCUIT_RESEARCH_PROTOCOL.md) · [Complete audit](CIRCUIT_AUDIT.md) · [Scoped sources and video clocks](Validation/Circuits/evidence.json) · [Measurements, confidence and missing features](Validation/Circuits/assessments.json). Earlier release descriptions below refer to their own builds. Zero independently verified routes. The 12 Australian base estimates have trace records. Some original images are no longer available for reinspection. A legacy derivative suffices for an explicitly disclosed estimate only. Confirm reuse rights before redistribution.

### Indoor review

![Source-plane discrepancies](Validation/Circuits/illustration-residuals.svg)

* P1. The [operator](https://p1entertainment.com.au/go-karting/) describes 300 m and 13 turns. Local iJTRRbRw_NI shows a stripe, left sweep, tight right, alternating islands, wall-side return and final left. Reviewed approximately 05:15–05:44 at one frame per second. The group order is useful. Do not infer thirteen surveyed apexes or a 29-second measured lap. Projection against five drawn gates gives centre RMS 18.04% and span RMS 30.12% of local illustrated width. Largest span difference is −46.72% at T7. Perspective, the illustrator and the model are all possible contributors. Seek a measured section before widening the ribbon.
* Auscarts. The [operator turn guide](https://www.auscarts.com.au/track/) describes tightening at 3, an over-centre fourth and a left then right pair at 7–8. The model has those relationships. Six illustrated gates give centre RMS 8.92% and span RMS 18.24%, with +41.16% span at T6–7. The guide and drawing are related sources. The pit bridge and grade are unresolved.
* [Holden Hill](https://ozekarts.com.au/track/) confirms surface, gradients and turn count. The image itself was inaccessible. The [YouTube lead](https://www.youtube.com/watch?v=8IPI_pdpZWo) exposed no inspectable footage. [Kartmania](https://www.kartmania.com.au/) describes a mixed venue. The plan did not load. [Drift City](https://driftcity.com.au/karting/) confirms a multi-level venue but supplies no inspected loop. The subsequent [onboard review](Validation/Rentals/DriftCity.md) rules out its fictional model. Both [adult](https://xkarts.com.au/adults-track/) and [junior](https://xkarts.com.au/junior-track/) X Karts figures are operator dimensions. None of these specifications locates a corner. All remain blocked. UK deck links, ramp shapes and levels have no complete, reproducible traversal on file. The Fort Wayne oval and international training layouts also require fresh route control.
* All 43 kart models are in the audit. Six removed circuits retain historical source records only. Reverse order and handedness were checked against all 41 reverse model paths. Only Monarto's reverse kart variants are released as club-listed directions. Other reversed estimates are custom drives. Robinson Park and the Drift City study have no reverse drive.

### Geographic and operational limitations

* [Monarto](https://www.gokartclubofsa.au/the-track) lists all four paths both ways. The [August 2025 regulations, p1](https://kartingsa.mymedia.delivery/wp-content/uploads/GKCSA-SA-Stars-Series-Rd-3-and-4-2025.pdf#page=1) differ from the club by 20 m on B. Model minus event is −20 m, about −2.33%. The 840 m model stays unchanged. Shared access features diverge under independent scale fits. Clockwise gF0MQYsCilw at about 01:52 shows a building on the left and protected track edge. Existing 0.39.9 kerb observations concern visible bands only. Keep pit operations, opposite edge, heights and inactive links distinct.
* [Barossa](https://barossagokartclub.asn.au/general-information/) confirms 502 m, 7–8 m and ACW only. The archived Harvest Sprint entry says 503 m. [Southern](https://www.sgkc.au/) lists both layouts in both directions and a 982 m long track. Archived 2023 regulations show 960 m. The latter two event PDFs could not be reopened this pass. The machine audit retains both discrepancies without length credit. No change of era or distinct branch inferred.
* The Bend shares a hand trace. The 1 m GP reference difference, per-layout scaling and generated Challenge access remain open. Mallala's shared length and reported link do not locate either join. Pooraka is a local image fit. An OSM pitch label is insufficient to identify centreline nodes. Port Elliot vV9bskyIeJQ at 00:32 and 01:12–01:20 shows a building, fence and trees across cut views. It cannot establish a continuous lap, the historic skyline or current residential heights. Distinguish historical geometry from the modern OSM layer. The regional grids do not substantiate camber, crests at kart scale, roof heights or Port Elliot ocean visibility.

## Evidence scale

* **Published** means an operator or authority supplies that attribute. It can be rounded or event-specific. A length used to scale a plan cannot also validate its shape.
* **Reconstructed** means independently identifiable features can be tied to a common source plane. **Image estimate** marks manually picked points without surveyed ground control.
* **Approximate** describes a design assumption. **Unknown** means no supporting measurement. This includes surveyed centrelines, independent radii and boundary errors, banking, crossfall, local bumps, paint thickness and precise timing loops unless explicitly supported below. Reference lengths and model dimensions are kept separate.

## Robinson Park

[Barossa Go Kart Club](https://barossagokartclub.asn.au/general-information/) gives 502 m, anticlockwise only, capacity 24, three magnetic strips and 7 m pavement widening to 8 m on the straight. The model follows those dimensions. The existing seven named bends, timing stripe, opening in the west tyre wall, out-grid and return remain image estimates. The return outside the visible image and the positions of game sector gates need independent verification. Do not infer that capacity equals the number of simulated entrants.

![Comparison of the former rule and mapped edges](Validation/Circuits/robinson.svg)

The supplied 2738 × 2112 overhead view uses pixels right and down. The original acquisition date, rights for republication, camera model and global CRS are unknown. The image is excluded from the game and report. The line from (678,1518) to (2120,1484) sets the axis. Project (1128,1505) onto it to obtain the start. The existing KartSiteFrame maps the traced curve into metres forward and left from that origin, scaled to the published lap. This is a local similarity fit, without surveyed georeferencing or perspective correction.

[Image picks](Validation/Circuits/observations.csv) → [edge residuals](Validation/Circuits/fit.csv) → [sampled road](Validation/Circuits/robinson-After.csv). The 19 visibly segmented bands include outboard exits. White edge lines alone do not qualify. Both endpoints are projected to the local road and assigned to the same side. Short, contiguous segment masks drive the ribbon, per-wheel surface and chassis input. Reverse lookup swaps sides and the interval orientation. The greatest distance of a mark from its fitted mesh endpoint is 1.861 m, including tracing and roughly 0.8 m sampling. These distances measure compatibility with the drawing only. The previous left/right coverage of 295.76/46.36 m becomes 133.49/145.48 m. Confirm tree-obscured ends first. The 570 mm strip width, 36 mm crest, bevel, segmentation cadence and tyre footprint are model assumptions. Contact uses lateral profile samples and longitudinal overlap. This is an input to the existing compliance and surface models, without a vertical unsprung-mass simulation.

## Mallala Kartdrome · build 82

Checked 29 December 2026. [Operator](https://www.mallala.com/karting) · [Model plan](Validation/Mallala/Mallala.svg) · [Runs and gaps](Validation/Mallala/README.md). This is the kart venue at the motor park. The full motor circuit is outside this release.

|Component|Evidence and model treatment|
|---|---|
|Lap and pavement|The [September 2022 report, p16](https://d3pbdxdl8c65wb.cloudfront.net/n/547/2022/Sep/20/Sep%2021%2C%202022.pdf#page=16) describes 404 m of shared road and 386 m of new pavement. A [Walkerville Auto Club visit, April 2024 p19](https://www.wacc.asn.au/media/website_posts/373/WACCAPR24.pdf#page=19) independently puts the lap at 790 m and identifies the reused esses. The [March preview](https://speedcafe.com/miniature-mallala-kart-track-set-to-open/) reported 880 m before opening. No evidence establishes a second 880 m route.|
|Direction and class|[KartSport SA, November 2025 §11.1](https://kartsportsa.com.au/wp-content/uploads/2025/10/Mallala-November-25.pdf#page=2) specifies clockwise for this event. Current hire direction still needs confirmation. Reverse is custom. The 2022 report describes a 390 cc RT10. The 70 km/h RT8 is a game class substitute.|
|Shape|[KartSportNews](https://www.kartsportnews.com/2022/03/07/mini-mallala-kart-track-to-open/) describes the scaled opening six and connection to the back straight. [The Race Torque](https://www.theracetorque.com/2022/01/mallalas-missing-metres/) describes the parent hairpin followed by a left-right finish. The [parent circuit guide](https://www.purplesector.dev/guides/mallala-motor-sport-park-corners) helps with opening turn direction but omits that final left. Nine game corners are a working model. Exact sequence, turning radii, real line, tie-ins and straight lengths need a trace.|
|Location and relief|Local metres with +X along the grid and +Y to the driver's left. No WGS84 tie, horizontal residual, terrain survey or vertical datum. The infield surface runs from station 42 to 428 in model coordinates. The 8 m width is an estimate. Level ground is a placeholder. No kerb positions are verified, so no automatic ripples.|
|Access and facilities|The [parent venue guide p5](https://circuitexcelsa.com.au/wp-content/uploads/Documents/circuit_excel_beginners_info_pack.pdf#page=5) identifies the control tower, staging and hire sheds. The service lane, gates, timing, grid, pit buildings, spectator seating, light masts, field edges and vegetation are illustrative. Closed strips beyond the barriers are scenery. There is no driveable connection to the full motor circuit.|
|Rights and update|References were used for facts and topology only. No imagery, GPS traces or third-party meshes were imported. Seek a permitted contemporary lap or plan showing the two junctions, beam, pit entry and exit, and actual pavement edges. Revisit signs, widths and shared-road boundary placement together.|

## Northern Adelaide · build 81

Checked 29 December 2026. [Route samples](Validation/Circuits/routes-After.csv) and [review views](dist/Northern%20Adelaide%20Review/index.html) use local horizontal metres. The origin is the game timing line and +X points along the forward straight. No registered orientation, vertical datum, edge control, timed sectors, pit survey, licensed aerial or imagery extraction supports these five provisional paths. The mounds, pits, holding lanes, spectator facilities, materials, terrain, vegetation and relative siting are illustrative. Matching a chosen length verifies the fitter only. No reference photography or third-party meshes are redistributed.

### OZ EKARTS · Holden Hill

[The operator’s numbered map](https://ozekarts.com.au/track/) supersedes the conflicting lab route. The provisional course starts up the left side from the timing stripe and follows RRLLRRRLRR clockwise. Its 187.963 m sampled length follows a uniform fit to 188 m. The [overlay](Validation/Circuits/holden-trace.svg) compares 62 picks to sampled centreline segments in the same 1280 × 720 frame. RMS 0.90 px, peak 3.10 px. This checks transcription only. There is no independent metric accuracy result.

[Onboard review](Validation/Circuits/HoldenHill.md) supersedes the uniform 2.85 m surface and T8 shoulder. The provisional model now spans 3.78–4.10 m. Single-file grid spacing remains 2.55 m. Parallel legs around T8 are approximately 49 px apart (3.43 m at nominal scale). The previous 5.5 m width cannot fit. The operator lists coated concrete and an adult cap of 35 km/h. Grip is estimated. Grade is reported but unlocated, so the previous generated rise is omitted. Pit markers near T7/T9 give no junction shapes. No pit path, reverse variant or separate junior layout. Hall, lighting and grid are game art. Current beam location, T8 rail span and actual bumper width remain unknown.

### Southern Go Kart Club · Bolivar Raceway, Waterloo Corner

[The club](https://www.sgkc.au/) lists both configurations and both directions on Robinson Road. [Purple Sector](https://www.purplesector.dev/tracks/bolivar-raceway) associates 982 m with Championship and 760 m with Classic. [The 2024 club meeting](https://kartingsa.mymedia.delivery/wp-content/uploads/SGKC-Club-Championship-Rd-2-2024-Supp-Regs.pdf#page=1) records a 760 m anticlockwise course. The [registry](AUSTRALIAN_CIRCUIT_REGISTRY.md) retains other meeting lengths. No new location or assumed extra configuration was created for those observations.

The [2016 driver guide](https://www.kartsportnews.com/c16/news_160708-1.html) informs the first left and right, third bend onto the back straight, chicane, braking sequence and two-part finish. It predates the extension. The game has nine Classic turns and inserts six design turns into a branch adding 222 m. Both share the grid, pit lane, first five bends and last four. The connector position, 8 m width, racing line, pit direction and placement, inside kerbs and T3/T5 exit lengths are estimates. There is no evidence for exact kerb profiles or a competition-grade elevation model. Compare against two contemporary laps sharing the same geographic controls before refining either.

### X Karts · Evanston South

The operator specifies [350 m and ten turns for adults](https://xkarts.com.au/adults-track/) and [220 m and eight turns for juniors](https://xkarts.com.au/junior-track/), each 6 m wide. Capacity references apply to the real grids. The [adult petrol](https://xkarts.com.au/adult-karts/) and [junior electric](https://xkarts.com.au/junior-karts/) fleets use game class proxies. The Junior 30 km/h cap is an estimate. The [venue visit](https://playandgo.com.au/xtreme-karts-leisure-evanston-south-review/) confirms two separate tracks. The earth banks are based on a [secondary listing](https://racesimulator.com.au/xkarts-extreme-go-karts-and-leisure-gawler-62.html) and need visual confirmation. Two independent loops face the same illustrative paddock. Their separation, road orientation and forward direction need an overhead reference. Both have a custom reverse option.

## Pro Karts Pooraka · build 83

This supersedes the build 80 schematic below. [Evidence and plan](Validation/Pooraka/README.md) · [West-up comparison and lap](dist/Pooraka%20Review/index.html). Local 589 × 1280 image coordinates, scaled to the 393 m third-party lap. No geographic registration, vertical datum, road-edge survey or operator direction verification. The 6 m ribbon, low tyre barrier offsets, stripe, two access spurs and yard dimensions are estimates. The estimated workshop transfer is a game rule.

The [OSM index](https://mapcarta.com/W176792037) identifies a karting pitch. No raw nodes could be retrieved on 29 December 2026. Inspect any [local export](https://www.openstreetmap.org/export#map=18/-34.81395/138.63250) for separate road, pit, edge or site ways before adoption. The existing map.osm belongs to Port Elliot. The national register retains a null geographic anchor for Pooraka.

## Adelaide rentals · build 80

Checked 29 December 2026. All three are playable **provisional practice plans**. A plan here is an original design fitted to limited published constraints. The corner order, route bearing and real direction are unknown. No map trace, borrowed image, survey, elevation datum or georeferenced property boundary underlies these additions. Distances are local metres, with the game grid at the origin and +X along the forward timing straight. The origin does not identify the real timing loop. The service lanes, track limits, kerb omissions, grid markings, portals and all surrounding buildings are estimates. Real operation and alternative connections require evidence.

|Venue|Reference constraints|Design choices and remaining evidence|
|---|---|---|
|Pro Karts Pooraka|[Operator address](https://prokartsracecentre.com.au/contact/), [Purple Sector mapped distance](https://www.purplesector.dev/tracks/pro-karts-pooraka), [venue listing](https://www.aussiekarting.com.au/tracks/pro-karts-pooraka/). Outdoor at 30 Research Road. 393 m is a third-party mapped lap.|12 model turns and a 6 m ribbon. The workshop, trees, industrial strip and service tents are contextual. Flat pending a registered route and a usable ground profile. Seek GPS and the current entry and exit points first.|
|Kartmania, Gepps Cross|[Operator](https://www.kartmania.com.au/) and [interactive map page](https://www.kartmania.com.au/track-map.html). 600 m, 14 turns, a fast straight, a banked bend, indoor and outdoor sections. The 3D plan could not be inspected here.|6.5 m ribbon. An 8% design crossfall on the opening bend is an estimate. The portal pair and split between indoor and outdoor require a plan. The game offers the mixed layout dry only. The operator's rain conversion is in the registry with unknown dimensions and no game route.|
|Drift City, Elizabeth South|[FAQ](https://driftcity.com.au/go-karting-faqs/) and [karting description](https://driftcity.com.au/karting/). Indoor electric at 5B, 180 Philip Highway. Approximately 175 m, roughly 5.5–6 m wide, eight karts, multiple levels, a tunnel and overpass.|Retired model only. Seven model turns, a 3.2 m deck and two smooth ramps. Plan length 174.57 m, with 175 m along the three-dimensional ribbon. Rejected by video review. No plan fit. Standard electric rental physics. Drift-specific equipment remains unknown.|

[Driving runs, access and traffic checks](Validation/Adelaide/README.md) · [Game views](dist/Adelaide%20Review/index.html). These checks cannot establish geographic accuracy. Replace provisional geometry only with permission to use the source. Version saved laps before changing a released racing line or timing origin.

### Drift City · recorded loop and rejected prototype · 30 December 2026

[Relative reconstruction](Validation/Rentals/drift-map.svg) · [Local lap comparison](Validation/Rentals/drift-viewer.html) · [Per-pass results](Validation/Rentals/drift-fit.json)

The [offline study](Validation/Circuits/drift-study.csv) uses a smoothed copy of the camera trace as a driving guide. Its 171.91 m model length is 3.09 m below the operator’s approximate 175 m used for scale. This is a construction residual. Independent accuracy remains unknown. Across four other laps the RMS plan offsets are 0.83–1.26 units for 100 units of horizontal camera travel. Reducing the relative step penalty by a factor of ten changed one fit by 4.33 RMS. Treat the descent and the covered left as especially uncertain. One existing site, one replacement offline study, no confirmed branch.

[Comparison and methodology](Validation/Rentals/DriftCity.md) · [Visual sequence](Validation/Rentals/drift-order.svg) · [Repeat views](Validation/Rentals/drift-matches.csv) · [Rejected model](dist/Drift%20City%20Review/Drift%20City%20model.png)

The local copy of [qA35SE1ghsw](https://www.youtube.com/watch?v=qA35SE1ghsw) supersedes the earlier link-only result. Right past the shutters into the climb, upper right bends, descent, covered left and right back to the stripe. The retired model starts left, climbs through left bends and goes straight under the bridge. Both old directions are retired. Only the filmed order is playable in the replacement. The only identifiable access feature is an opening beside parked karts, with no demonstrated use.

For the stacked circuit, 37.41% is weighted **evidence coverage**, including qualitative observations. Independently measured weight is zero. Accuracy is unknown. Video shows level order and a high straight, without metric alignment, a track survey, independent lens calibration, deck height or definitive crossing stations. Keep the retired model’s 101.82 m and 164.23 m crossing stations, 3.2 m rise and precise ramp stations out of the real-world record.

## Other sites

|Site|Supported interpretation|Unresolved accuracy|
|---|---|---|
|Monarto A–D|The [meeting regulations](https://kartingsa.mymedia.delivery/wp-content/uploads/2023-GKCSA-Interclub-1-Supplementary-Regulations.pdf#page=2) provide length references. KartLayout reuses master curves and registers the pit aerial separately.|Check each direction against meeting rules. The sim uses 7.2 m width, generic kerbs and inferred sector lines. Overlay branch seams against current boundaries.|
|The Bend GP, Sprint and Challenge|[Operator](https://www.thebend.com.au/karting) and [configuration descriptions](https://playandgo.com.au/family-tandem-karts-tailem-bend/) support multiple lengths. The 1,172 m game GP differs by 1 m from an [older brochure](https://cdn-stg.rydges.com/wp-content/uploads/sites/53/2019/12/16054238/The-Bend-Motorsport-Park-Hire-Brochure.pdf#page=21).|Retain original scale pending a current dimensioned plan. Verify which short course uses which junction, grids, pit merges, assumed 8 m width and direction.|
|Port Elliot Pits|Historical reconstruction. User references place the Mitre 10 to the south, hills to the east and parked karts by the building. The shed and roads use local [OSM evidence](Tools/Port-Elliot-Site-Notice.txt).|430 m is an estimate. Resolve era and dimensional control before changing curvature or the 5 m width. Verify which blue and white sections were painted alone.|
|P1 Hindmarsh|[Operator](https://p1entertainment.com.au/go-karting/) supports 300 m, 5.5 m nominal width and 13 corners. [Pit and chicane comparison](Calibration.md#hindmarsh-junction-review) pairs the supplied perspective with the onboard. Entry continues at the last bend. Release turns right onto the grid.|Verify widths, barrier offsets, queue length, control and charging areas. Commercial fittings and level floor are approximations.|
|Auscarts|[Operator](https://www.auscarts.com.au/track/) supports the 450 m indoor venue.|Verify current bridge and vertical path. The sampled height range is only 0.23 m. Do not infer actual clearance from the preview.|

The local clockwise Monarto onboard (gF0MQYsCilw, original recording date unknown) shows D, C, B and A in order. Reviewed a 20-frame overview. The left-hand pit boundary and raised control building on the straight give repeatable placement checks. No video assets are included. The 2023 meeting specifies clockwise running and density 36. Separate that meeting from any other event permissions. In the game A joins both long loops, B shortens the west branch, C takes the diagonal after the far hairpin and D uses the inner hairpin and short diagonal. The machine register records the curve order and grid reference in each master drawing. These identifiers describe the game, without certifying the real junction geometry.

Each Monarto and Bend route shares site roads in its master plan. The existing builder fits length independently for each configuration. That can move common features in metres. The picker now includes inactive branches in the selected route frame. The driver sees route sectors and the start arrow. Moving between layouts keeps the selected direction. Confirm a common survey before locking road edges across layouts. For new sites collect a dated plan, permitted uses, tangent junctions, edge correspondence, pit entry/exit, direction, grid, timing loops and vehicle restrictions. Register once in a local metric frame. Reuse directed segments, validate closed traversal, construct a continuous corridor, then verify lane limits, collisions, AI, flags, lap validation, camera and map against independent evidence. Two names or a stated count of configurations are insufficient.

## Vertical evidence and rights

The anchor coordinates in the register are decimal degrees in WGS84. Monarto, The Bend and Robinson Park use the [bundled Terrarium tiles and attribution](Sources/Apex/Terrain/Attribution.txt) in Web Mercator tile indexing at zoom 12. Australian terrain © Commonwealth of Australia (Geoscience Australia) 2017, distributed by Mapzen. Source pixel spacing is about 31 m. Local height and grade extrema in the CSV measure interpolated model output. They are not observed gradients. A terrain-grid shift of even one pixel can change apparent slopes. No new vertical controls or surveyed kerb heights were available. Seek licensed ground-classified points with documented vertical datum, survey date and control at both edges before resolving crossfall.

Port Elliot uses the midpoint of the north wall of way 1432164936 and a local east/north projection, with separate one-arcsecond HGT samples baked at 24 m. Roads and footprints © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) under ODbL 1.0. See the [site notice](Tools/Port-Elliot-Site-Notice.txt) and bundled source extract. The old racing surface is absent from those data. Operator documents and photos are reference material only. Retain their links, verify licence before distributing source assets and record acquisition dates separately from review dates.

## Repeatable review

After a release test build, run the following from the repository root. Preserve the previous evidence before promoting new measurements.

```sh
bash Tools/Validation/run.sh CircuitReview .build/site-check
python3 Tools/Validation/registry.py .build/site-check/routes.csv
# After inspection copy observations.csv, routes.csv and robinson.csv
# to Validation/Circuits as observations.csv, routes-After.csv and robinson-After.csv.
python3 Tools/Validation/strip_plan.py
```

Inspect the images at nine metres before each apex, the closing step, heading change and per-edge residuals. The generator checks continuity and finite planned laps. It cannot prove survey accuracy or certify accessibility of each pit. All other courses currently have internal measurements only in this review. Resolve high residuals and duplicated junctions before increasing scenery density.

## 0.39.8 · Shared-site fit and event evidence

29 December 2026. The [club](https://www.gokartclubofsa.au/the-track) lists A, B, C and D in both directions. The B distance is 840 m there and in the [2024 anticlockwise round](https://kartingsa.mymedia.delivery/wp-content/uploads/FSC-Rnd-4-GKCSA-2024-Supplementary-Regulations.pdf#page=1). [2025 rounds 3 and 4](https://kartingsa.mymedia.delivery/wp-content/uploads/GKCSA-SA-Stars-Series-Rd-3-and-4-2025.pdf#page=1) specify clockwise B at 860 m and C at 780 m. Keep B at 840 m until a dated route plan or measurement resolves the discrepancy. No evidence yet justifies a fifth Monarto layout.

The drawing is local, with pixels increasing right and down. There is no independent earth-coordinate registration of its track edges. The existing projection fits a separate metres-per-drawing-unit scale about each route's projected timing line. [Site comparison](Validation/Reach/site-fit.csv) normalises these scales to A and Grand Prix respectively. Differences at 100 m measure scale alone, excluding rotation and anchor offsets. Pit lengths cover the whole traced service polyline. They are not measured speed-zone lengths.

|Venue|Model fit spread on the same pit trace|Implication|
|---|---|---|
|Monarto|244.074 to 258.881 m|B places a nominal 100 m feature 2.817 m farther than A. D places it 3.063 m closer. Both directions of each route agree.|
|The Bend|176.860 to 180.009 m|Sprint and Challenge differ by 1.764 m per 100 m relative to the GP scale. CircuitReview also tests the general reverse command. That check alone cannot establish reverse event permission.|

[Timing structure comparison](dist/Site%20Review/index.html). The local Monarto clockwise video at 115.36 to 116.0 s gives sight lines, end porches, a raised cabin, window bands, dark lower structure, light cladding and the adjacent painted tyre wall. No footage is redistributed. Keep the stair location, beam sizes and colour matching classified as approximate. Former rear post centres projected 0.556 to 0.814 m inside the pit edge. The revised low-vertex tests found at least 0.577 m to pit pavement and 0.565 m to the conservative fence envelope in model space. Neither test certifies a surveyed setback.

The [event ledger](AUSTRALIAN_CIRCUIT_REGISTRY.md#configuration-evidence) preserves source scope. New research sites are Todd Road, Lithgow and Warwick. Club and meeting records disagree at Todd Road and Warwick. An unassigned observation keeps its layout empty until route identity can be reconciled. Canberra and Eastern Creek now have dated race-direction evidence. Sources provide facts and qualitative checks only. No new plan artwork, imagery or elevation data was imported. No new racing layouts were enabled.

Run `bash Tools/Validation/run.sh SiteReview folder` after a release test build. Retain the layout CSV alongside the matched render set. Run `python3 Tools/Validation/site_fit.py` on the archived pair or pass a folder with site-before.csv and site-after.csv. The check deliberately flags changed projected geometry for review. Use `python3 Tools/Validation/site_review.py` to assemble the captures. Continue with common road-edge and pit-entry control points before retuning the fit.

## 0.39.9 · Monarto edge review · 29 December 2026

The [club overview](https://www.gokartclubofsa.au/the-track) and [event records](AUSTRALIAN_CIRCUIT_REGISTRY.md#configuration-evidence) support multiple layouts and directions. The distance assigned to a game route remains a model target. Keep other event lengths separate until a dated plan or surveyed control points reconcile them. No horizontal or vertical transformation changed in this pass.

**How to reproduce the observation.** Inspect the supplied [clockwise layout preview](https://www.youtube.com/watch?v=gF0MQYsCilw) at quarter speed. The local copy was reviewed in consecutive stills. Times below are approximate seconds from the beginning of that copy. Use the direction of travel, tyre islands and visible breaks in the blue and white paint. No frames from the source are included. Screen observations have no map datum.

|Route|Left edge evidence|Confidence|
|---|---|---|
|D|Hook 16–18 s, outside band past the inner hairpin 22–23 s, diagonal exit 25–26 s|Band and break visible. End stations estimated.|
|C|Hook near 48 s, diagonal 62–64 s, exit near 66 s|Visible separation between strips.|
|B|Hook near 87 s, north link near 93 s, paddock elbow 104–105 s|Visible near side. Far apexes often occluded.|
|A|Hook 126–128 s, cross circuit 141–143 s, paddock elbow 154–155 s|Visible colour and side, uncertain extremities.|

**Representation.** In MappedKerbs.swift, place intervals in the clockwise bend frame before direction reversal. Allow runs across the end of a bend and through no other gaps. Cache edge occupancy and phase per cell, then reverse cell order and swap sides for anticlockwise routes. The nominal six samples per colour and approximately 0.8 m station step are modelling choices. The masked right apexes retain nominal spans. The existing kerb section, height, material response, 7.2 m road width, terrain grid and grade are estimates. No new survey, banking or centimetre accuracy is implied.

|Clockwise model|Left painted length before → after (m)|Right before → after (m)|
|---|---|---|
|A|128 → 96.8|288 → 287.2|
|B|94.4 → 77.6|303.2 → 302.4|
|C|130.4 → 85.6|188.8 → 189.6|
|D|76 → 72|210.4 → 210.4|

Differences near one station on the right follow from snapping continuous endpoints to cell boundaries. These are sums over model intervals. Check [original model](Validation/Fit/routes-75.csv), [current model](Validation/Circuits/routes-After.csv), [individual bands](Validation/Fit/strips-After.csv) and [24 paired views](dist/Strips%20Review/index.html). In a release test build run `bash Tools/Validation/run.sh MonartoReview out`. For AI fields append `--monarto` to the Traffic tool and optionally `--trace monartoD-cw,wet,pro,78`.

**Next work.** Acquire a right-facing or reverse pass at Monarto and register physical start, pit and corner controls before inferring metre positions across layouts. Check D's run following the hairpin against an independent plan. At Bolivar reconcile the [club](https://www.sgkc.au/) and dated meeting distances before deriving either named configuration. Glenburnie and Chris Wark Raceway have event evidence only. All three stay in the registry with unknowns intact.

## 0.40.0 · P1 footprint and national evidence · 29 December 2026

[P1 Hindmarsh](https://p1entertainment.com.au/go-karting/) publishes an adult N35 overall length of 2.036 m, width of 1.410 m and top speed of 45–50 km/h. The [operator guide](https://p1entertainment.com.au/first-time-go-karting-adelaide/) separately identifies junior and senior karts. The N32 is a distinct vehicle. Lower power in the game does not model that chassis.

The wall-contact calculation already used those adult dimensions. The P1 player and field now use a shared rounded perimeter with the same dimensions. The 240 mm rounding, steering envelope, tyre profiles, arch forms, deck, lamp, guard joints and restraint placement are model estimates. The supplied iJTRRbRw_NI at 05:00–05:31 gives visual references for the front guards, pit-side wall, grid and kart 8 from behind. No third-party frame or logo was included in the game or comparison. Vehicle dimensions are in local chassis metres. No geospatial transformation, new elevation or coordinate assumption was required.

The [P1 check](Validation/Audit/p1.txt) reports a 300 m centreline and a 274.02 m guide. The track model retains a constant 5.5 m span. The operator illustration gives large residuals over five cross-sections, with RMS centre and span errors of 18.04% and 30.12% of the illustrated spans. The largest span difference occurs at the T7 island. On the second onboard the T6–8 run is inside its interval and the T8–9 run is 0.06 s below the lower bound. Driver, speed setting and line also affect that comparison. Do not infer a metric width correction from a stylised drawing or retime the kart to match one video. Obtain independent barrier-face coordinates through T5–9, a scale and a timing-line control. The [79 route checks](Validation/Circuits/routes-After.csv) remain byte-identical.

### New and conflicting source records

* **Clayton South, VIC.** [Oakleigh social regulations](https://www.kartingvic.net.au/wp-content/uploads/2025/02/Oakleigh-Kart-Club-Social-Karting-Activity-Supplementary-Regulations-2025.pdf#page=2) name clockwise National and Long options of 1,012 and 1,056 m. [April](https://www.kartingvic.net.au/wp-content/uploads/2025/03/Oakleigh-April-club-day-Supp-Regs-2025.pdf#page=1) names National. [February](https://www.kartingvic.net.au/wp-content/uploads/2025/02/Oakleigh-February-club-day-Supp-Regs-2025.pdf#page=1) supports the longer distance. The [club page](https://ogkrc.com.au/track-info/) also lists 834 m without connecting it to either layout.
* **Esperance, WA.** [State series](https://www.kartingwa.com.au/wp-content/uploads/2025/03/WA-Karting-Series-Rd-4-Esperance.pdf#page=1) and [club meeting](https://www.kartingwa.com.au/wp-content/uploads/2025/01/EKK-Aug-Clubday.pdf#page=1) both support a 655 m clockwise race. No routes or gates traced.
* **Cameron Park, NSW.** The [club](https://www.nkrc.com.au/about-us/) describes 1,058 m, six crests, 8.5 m relief and 160 and 96 m straights. [2026 supplementary regulations](https://kansw.mymedia.delivery/wp-content/uploads/2026/01/2026-NKRC-Sup-Regs.pdf#page=1) give 1,056 m anticlockwise. Retain the conflict and leave the single reference length unknown. A height range cannot locate gradients.
* **Davenport and Todd Road.** [Bunbury April 2025](https://www.kartingwa.com.au/wp-content/uploads/2024/12/BCKC-Apr-Clubday.pdf#page=1) gives 751 m at the address of [Chris Wark's 745 m long track](https://www.kartingwa.com.au/eventdocs/32013/BCKC-Western-Cup-Round-3-Supp-Regs.pdf#page=3). [City of Melbourne Titles](https://www.kartingvic.net.au/wp-content/uploads/2025/07/CityOfMelbourneTitles-39th-GKCV-2025-SuppRegs.pdf#page=1) corroborates a 931 m anticlockwise meeting without resolving the club page's 966 m. Neither discrepancy establishes an additional layout.

[The registry](Validation/Circuits/australia.json) records the date and links, including the sources checked through indexed extracts. Listed status is evidence of a listing or meeting only. No permissions for aerial, CAD or other source reproduction follow from these references.

## 0.40.1 · Direction evidence and in-game discovery

29 December 2026 · [Registry and source links](AUSTRALIAN_CIRCUIT_REGISTRY.md) · 33 research sites. The new Australia filter covers six sites and eleven playable layouts. A custom reverse drive is distinct from a meeting direction. The new selector uses the existing layout identifiers, including the Monarto variants. All 79 route checks produced the same [model measurements](Validation/Circuits/routes-After.csv) as before. Matching those values establishes continuity of the game geometry only.

* Emerald, QLD. The [March](https://kartingqld.mymedia.delivery/wp-content/uploads/Emerald-Sup-regs-March-2026.pdf#page=1) and [May 2026](https://kartingqld.mymedia.delivery/wp-content/uploads/Emerald-Sup-Regs-May-2026.pdf#page=1) regulations schedule anticlockwise and clockwise running respectively at Lot 2 Capricorn Highway. Both specify 1,006 m and 40 places. The 2025 records also support both directions. Prioritise a common physical survey and separate validation of out-grid access, crossings, start marks, pit merges and kerb orientation. Equal stated lengths cannot establish the same corner sequence in reverse.
* Cooloola Coast, QLD. The [2025](https://www.kartingqld.com.au/wp-content/uploads/2025-Wide-Bay-Burnett-Cup-_-CCKC-Round-3-Supp-Regs.pdf#page=1) and [2026](https://kartingqld.mymedia.delivery/wp-content/uploads/CCKC-Round-2-2026-Supp-Regs.pdf#page=1) events support 890 m clockwise and density 36 at 10 Runge Road, Glanmire.
* Suncity Raceway, Townsville, QLD. [March](https://www.kartingqld.com.au/wp-content/uploads/Townsville-March-2025_-Club-round-2.pdf#page=1) and [April 2025](https://www.kartingqld.com.au/wp-content/uploads/Harrold-Transports-NQ-Sprint-titles-2025-April.pdf#page=1) regulations for 233 Shaw Road, Bohle specify 1,015 m clockwise and density 40. Check for changes since those events.

These are event specifications. Actual running, current permissions, licensed imagery, surveyed positions, vertical profiles, boundary and kerb accuracy remain unverified. No new coordinates or imagery imported. No new playable route inferred.

## Access and geographic review · 29 December 2026 · 0.40.2

See [paired local plans and methods](Validation/Playtest/README.md) and the [current route export](Validation/Playtest/routes.csv). All 79 directional configurations retain their timed road, width, height, kerb, racing line and planned time metrics. The pit sample count includes both arrays. The old route export remains a historical baseline. The [registry](AUSTRALIAN_CIRCUIT_REGISTRY.md) covers 33 venues and 11 modelled layouts. This review adds operational evidence to existing venues. No new real configuration was inferred from a map.

|Site|Horizontal and operational evidence|Vertical and environmental evidence|Still unknown|
|---|---|---|---|
|Monarto A–D|[A clockwise meeting](https://kartingsa.mymedia.delivery/wp-content/uploads/GKCSA-Bartel-Classic-2025.pdf#page=1) identifies separate grid areas and technical shed. [2024 anticlockwise](https://kartingsa.mymedia.delivery/wp-content/uploads/2024-SA-Kart-Championship-Supplementary-Regulations.pdf#page=3) identifies trolley access. The sampled shared road follows the pit aerial. Tangents meet the same race control points both ways. The in-game continuous lane is an approximation.|Bundled Terrarium z12 3631/2475, same anchor and geographic transform as driving elevations, wider relief to ±1,680 m. Paddock, timing cabin and tree placement remain estimates.|Use of individual gates, holding areas, pavement widths, gradients, timing equipment, direction-specific barriers. No claim the through route is sanctioned during an event. Scale still varies by layout.|
|Robinson Park|[Harvest Sprint rules](https://kartingsa.mymedia.delivery/wp-content/uploads/Barossa-Go-Kart-Club-rnd5-Harvest-Sprint-2026.pdf#page=1) place parc fermé in the in-grid and notices at the rear of the out-grid. [Club](https://barossagokartclub.asn.au/) identifies the out-grid at the sweeper. Kept [502 m](https://barossagokartclub.asn.au/general-information/) despite 503 m in that meeting. Only ACW. Two image-derived openings and an estimated return road. The game places a stop behind the western opening.|Terrarium z12 3629/2466. ±720 m usable square before the northern tile edge. No local measurement of the staging aprons. Tree and pole picks remain approximations.|Direction of the western spur, end of in-grid, actual path via parc fermé and gate control. The crew transfer is an explicit game convention. A trace or grid marshal confirmation is higher priority than further spline fitting.|
|Port Elliot|The racing circuit, pit approach and blue/white sections remain historical estimates. Existing road registration and shed anchor unchanged. [OSM licence and inputs](Tools/Port-Elliot-Site-Notice.txt). Contemporary built environment, including 1,175 extra outlines. No height or roof tags in that subset.|See [profile](Validation/Playtest/port-profile.csv). South, east and west extend to 2,304 m. A northern strip reaches 4,080 m. Same HGT source, no validated datum, ground classification or building removal. Water, fields and buildings mask the deterministic planting within mapped woodland and scrub. House form, height, canopy and setbacks beyond mapped outlines remain estimated.|The north-facing view still has sparse mapped development. No period georeferenced aerial or dated terrain survey. [South Australian regional flood mapping](https://dit.sa.gov.au/__data/assets/pdf_file/0005/968747/Fact_Sheet_-_Flood_Hazard_Mapping_and_Assessment_Project.pdf#page=3) identifies a higher resolution elevation lead. Acquire actual permitted tiles and confirm dates, AHD, projection and ground classification before any road or camber work.|
|The Bend|GP and Sprint partly traced. Measured joins reach 26.8° and 33.5° respectively. The Sprint access trim is based on distance to the racing course. Challenge still has generated access.|The registered tile has limited coverage south of the site. Existing district approximation retained.|Obtain the location of the opening at the main straight, operating direction and split by hire layout before replacing the trim. The visible paved throat alone cannot prove the routing.|

The 56 generated directional cases, two P1 indoor cases and six without service roads remain separate from the eleven with local traces and four partial Bend cases. A swept clearance result cannot establish existence or legality of an access road. No AI pit strategy, crew animation, event gate schedule or new return road has been inferred for other venues. For georegistration, use the supplied Monarto image transform and Robinson Park pixel frame documented in the [review](Validation/Playtest/README.md). Those plans are image-relative. Do not interpret them as survey coordinates.

## National review · 0.40.13 (90)

[Coverage by site](Validation/Circuits/coverage.json) flags direction evidence separately through the topology threshold. Only P1, Monarto and Robinson Park meet that threshold for at least one layout. It does not establish the accuracy of the geometry or all operating directions. The same executable gates and route exports match build 89. No measured accuracy, evidence coverage or maturity increase on playable courses.

The [Karting Victoria profile](https://www.kartingvic.net.au/easternlions/) gives 1,064 m and 8 m at Hume. The [Bundaberg event](https://www.kartingqld.com.au/wp-content/uploads/BKC-Club-Champs-Round-3-2024.pdf#page=1) identifies 767 m clockwise and [Albany](https://www.kartingwa.com.au/wp-content/uploads/2024/12/ACKC-Jan-Clubday.pdf#page=1) 935 m clockwise. No boundaries inspected. The March Bunbury document adds a second 751 m reference at the same site as the 745 m Long Track. Do not count a new configuration. The Kingston lower bound is recorded as such. Top End Dirt Karts is distinct from the sealed association facility at Hidden Valley. No imagery copied. No new terrain, pit, access or direction geometry inferred.

## Power Kart Raceway · 0.40.14

[Trace, source dates and eight residuals](Validation/Canberra/README.md). Provisional ACT loop, 31.14% evidence coverage, low confidence floor, no independent tested weight, measured accuracy unknown. The 319.9124 m sampled chord sum against nominal 320 m is a discretisation result. All prior direction records are unchanged.

Canberra timing follow-up · [Supplied leaderboard](Validation/Canberra/README.md#leaderboard-snapshot) gives a 27.730 s comparison point, with no layout or session filter visible. Keep independent geometry accuracy unknown. Compare a timed onboard lap before assigning residuals to the track or kart.

## Canberra · 30 December 2026 · build 92

[Two local clips and time brackets](Validation/Canberra/Video.md). Staging, barriers and structures raise evidence coverage from 31.14% to 39.04%. Low overall confidence, no independent spatial measurements. Entry, exit, absolute width and exact hall dimensions remain unresolved. No status or count promotion. The timed result belongs to the adult race shown. The leaderboard period remains unknown.

## Canberra · build 93

[The corner comparison](Validation/Canberra/Comparison.md) establishes video timing windows only. The centreline, both edge exports, affine frame, sequence and physical dimensions are unchanged. Guide length 310.281 to 307.189 m and planned time 37.930 to 31.677 s changed in the export. No new surveyed control or promotion. 39.04% evidence coverage, unknown spatial accuracy. The indoor concrete classification is supported by the Coach Hire description. Actual treatment and friction unknown.

## Canberra · build 94

ACT width evidence coverage is now 44.3% across all applicable components, previously 39.04%. This credits a scoped observation at specific stations. Independent tested weight remains 0%, accuracy unknown. [Conditional pixel study](Validation/Canberra/Scale.md). No change in status, centreline or boundary export.

## 30 December 2026 · 0.41.0 (95)

The Nuriootpa false finishes were projection and timing failures. No circuit dimensions, evidence scores, layouts or reconstruction statuses changed.

## 30 December 2026 · 0.43.1 (100)

Nine indoor discovery records added. No geometry, rating, verification or playable changes. [Thomastown](https://ozekartsvic.com.au/locations/thomastown) 330 m and [Hyper Sydney](https://hyperkarting.com.au/) 410 m are published lengths only. No model comparison possible. See the [register](AUSTRALIAN_CIRCUIT_REGISTRY.md) for state and category counts.

## 30 December 2026 · 0.44.1 (103)

[Holden Hill trace](Validation/Circuits/holden-trace.svg) and [Build 103 review](Validation/Presentation/README.md). Disputed prototype stays lab only. No accuracy promotion or physical geometry change.

## Port Melbourne travel order · 30 December 2026

Re-read the [operator guide](https://www.auscarts.com.au/track/). With the illustration's front straight fixed, the guide describes an over-centre fourth and left-right seventh and eighth. The [reproducible trace check](Tools/Validation/port_order.py) sums signed heading changes between digitised knots with image Y inverted. Forward matches both features. Reverse has a smaller fourth and two right turns at seven and eight. The guide supplies the directional cues. The sign test only identifies which trace traversal matches. Both sources have common lineage. Current plan image links failed, and no independent traversal was inspected. Provisional forward only, coverage 25% to 29.39%, measured accuracy unknown. No geometry changed. Elizabeth South remains a separate offline study with unchanged 37.41% coverage.

Elizabeth South retains its partial status and offline-only restriction. The rental preset changes planned simulation time from 17.660536 to 15.342855 seconds. No change to sampled geometry, turn sequence, camera trace, dimensions or confidence. Selectable counts include the offline entry. National reconstruction totals exclude it.

Bayswater Standard is discovery only. The published lower bound exceeds 600 m. No centreline, measured scale, direction or topology score. Do not substitute Braybrook. Event grid permutations reuse existing box positions and add no venue geometry or evidence.

### 30 December 2026 · Port Melbourne service road
The [operator](https://www.auscarts.com.au/track/) describes a pit bridge. The generic CircuitPitLane fallback instead chose a flat offset using free space and proximity to the start. This is model behaviour without supporting route evidence. MobileReview at 0.90 entered it repeatedly at the stripe. Exclude that route entirely, including both mouths, while the real bridge connections are unknown. The accepted export changes only the two Port Melbourne pit sample counts from 45 to zero. Sequence and elevated study exports match. No change to main-loop scale, gates, width, elevation or direction. Layout 3 separates records, ghosts and mobile event saves. The new 4-stroke diagnostic still has a large time discrepancy. No confidence upgrade.

### Holden Hill start approach follow-up

The [staggered grid evidence](Validation/Circuits/HoldenHill.md) supersedes earlier single-file simulation boxes. The export widens only the approach and start area, up to an estimated 4.50 m. No change in route, direction, gradients, speed limit or confidence. The alternating short brackets and kart positions use the same coordinates. Pitch, count and the absolute calibration remain provisional.

Holden Hill full lap follow-up supersedes the start-only revision. See [width review and export](Validation/Circuits/HoldenHill.md). Retain provisional status.
