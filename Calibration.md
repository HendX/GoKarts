# Driving model and calibration

Availability follows the [circuit audit](CIRCUIT_AUDIT.md). Prior estimates and archived measurements below cannot verify geographic accuracy.

## P1 Hindmarsh

P1 lists a 300 m circuit, 5.5 m width, 13 corners and an N35 senior electric fleet with a 45–50 km/h advertised top speed. The simulation uses a 50 km/h governor. Birel ART specifies a 1.070 m wheelbase, a 2.036 × 1.410 m envelope, 172 kg kart mass, rear hydraulic braking, energy recovery and an accelerator/brake interlock. The electric kart uses that wheelbase in steering and load transfer, the plan dimensions in barrier contact, and cuts drive torque when braking. Bumper rounding, driver mass and centre-of-gravity heights are estimates. [P1 venue specifications](https://p1entertainment.com.au/go-karting/) · [Birel ART N35 specifications](https://www.birelartrental.com/n-35-yr-e-kart/nggallery/thumbnails)

The initial grip calibration kept the circuit, racing line, motor, governor and benchmark driver fixed. Varying the dry surface grip scale from 0.90 to 1.18 brought the driven pace closer to the first onboard's 21-lap median. Circuit grip, tight-corner radii, motor programming and driving technique can all affect this comparison. The available recordings establish elapsed time. Other vehicle classes at P1 share this estimated surface and have no matching venue lap comparison. Identifying individual tyre coefficients would require synchronised speed, steering and acceleration measurements. [First onboard](https://www.youtube.com/watch?v=iJTRRbRw_NI) · [Second onboard results at 20:24](https://www.youtube.com/watch?v=uQUkzEt5B70&t=1224s)

| Comparison | Real observation | Simulation |
| --- | ---: | ---: |
| First session median vs benchmark driver | 27.396 s | 27.216 s clean flying lap |
| First session best vs planned lap | 26.300 s | 25.878 s |
| Second session best vs same benchmark driver | 25.777 s | 27.216 s |
| Adult all-time leaderboard | 20.226 s | Comparison only |

The benchmark advances the same vehicle dynamics and timing gates as a player. Its flying lap covers about 276.1 m and peaks at 48.2 km/h. The planned lap uses a 274.0 m path and a calculated speed profile. The T1 demonstration retains a short lift per the venue guide. The player can carry more speed on a clean entry. [P1 corner guide](https://p1entertainment.com.au/go-karting/)

### Electric power maps

The lower maps are simulator settings. The venue controller settings used in the onboards are unknown. On dry concrete with the same P1 benchmark driver, each map completed three clean laps. The governor sets a ceiling. Cornering and acceleration determine how closely a kart approaches it during a lap.

| Controller map | Motor output | P1 governor | Driven peak | Flying lap |
| --- | ---: | ---: | ---: | ---: |
| Training | 55% | 32.5 km/h | 31.1 km/h | 32.859 s |
| Club | 78% | 42.0 km/h | 40.4 km/h | 28.595 s |
| Full | 100% | 50.0 km/h | 48.2 km/h | 27.216 s |

### Hindmarsh junction review

1 January 2027 · [Projected model](Validation/Circuits/hindmarsh-review.svg) · [Path and rail vertices](Validation/Circuits/hindmarsh-pit.csv) · [161](Validation/ScreenTour/shots/mac-oldfork.jpg) / [162](Validation/ScreenTour/shots/mac-fork.jpg)

The user's 1280 × 786 perspective shows an outside continuation opposite the final tyre nose and a separate return closer to the timing stripe. Treat this as related to the earlier illustration. The [session](https://www.youtube.com/watch?v=iJTRRbRw_NI&t=621s) shows pit entry at 10:21–10:28 and a right turn from the release onto marked grid positions at 00:00–00:09. The chequers across the pit mouths are separate from lap timing. Neither reference fixes the exact gates or the charging loop dimensions. The reverse direction is a game configuration.

In the model, entry X moves from −32 to −38.17 m at the final bend, with the estimated 10 m lane spacing retained. The old barrier intercepted the straight continuation. A 3 m/s start at the fork now reaches the release without a strike, lap award or stuck limiter. Four joins meet retained faces in both directions. The exported coordinates use track metres and the frozen 950 × 612 illustration frame below. CircuitReview checks reverse geometry against forward. The main route, grid, records and ghosts stay unchanged. All 97 route geometries and turn sequences matched the baseline. Eight unrelated planned times differ, so the old summary remains for historical comparison.

[Turn 6](Validation/ScreenTour/shots/mac-six.jpg) changes right then [T7](Validation/ScreenTour/shots/mac-seven.jpg) left into the continuous T7–8 island. In build 162 the driven T6–8 split of 1.62 s fits both onboard brackets. The 3.19 s T8–9 split falls 0.06 s short of the second bracket. At illustration x=291 the projected T7 span is 46.72% below the drawn span, versus 7.22% at the next link. This is a discrepancy worth investigating. Neither the perspective nor the split establishes how many metres to move a barrier. Keep the racing ribbon provisional.

### P1 section measurements

The old T7–T8 centreline included a 5.00 m straight. Two passes show the left-hand tyre island continuing towards the roller-door straight. The revised fillets leave 0.16 m of tangent, with 8.50 m between their geometric apexes. The physical benchmark measures elapsed time between interpolated station crossings at 120 Hz. Video observations use half-second windows around passing the inside island ends. Racing line and head movement limit the correspondence between those landmarks and geometric apexes. [Lap 19 at 8:39](https://www.youtube.com/watch?v=iJTRRbRw_NI&t=519s) · [Second session at 5:11](https://www.youtube.com/watch?v=uQUkzEt5B70&t=311s)

| Passage | First onboard | Independent second onboard | Old driven | Revised driven |
| --- | ---: | ---: | ---: | ---: |
| T6 to T8 | 1.00–2.00 s | 0.80–1.80 s | 2.51 s | 1.61 s |
| T8 to T9 | 3.10–4.15 s | 3.25–4.25 s | 3.08 s | 3.19 s |

The illustration check projects both model edges and the centreline into the supplied perspective plan, scaled to 950 × 612 pixels. The registration is frozen against the pre-change model. Its straight-line controls are station pairs 36/51, 79/94, 168/185 and 274/292 m. Point controls are the stripe and bends around stations 64, 103, 199 and 258 m. Five separate cross-sections measure signed centre offset and span error relative to the drawn lane width. All five intersect. Centre RMS is 18.04% of drawn width and worst centre error is 31.03% on the approach from T5 to T6. Width RMS is 30.12%. These are image-space discrepancies with a stylised diagram. Absolute track-edge accuracy requires independently surveyed coordinates.

To repeat the comparison, run `"dist/Apex Kart Lab.app/Contents/MacOS/Apex" --p1-accuracy`. For a survey, append the file path. The same survey format works with `--track-accuracy "Rumble in Fort Wayne"` and the other kart circuits. Use the track name printed by the command. Append ` · ACW` for reverse Monarto. The general benchmark runs on the offline surface including any built-in camber. The faster two-stroke uses a longer look-ahead and a fixed 92% target across all layouts. Its lap time describes that benchmark driver.

**Survey coordinates.** Set the origin to the centre of the timing stripe, x along travel and y to the left, in metres. Record independently measured endpoints from left to right. Select the bounding apexes in travel order to identify the correct strand of circuit. For example, the following synthetic gate checks the P1 stripe and the wrap from T13 to T1.

```json
[{"name":"Stripe","fromTurn":13,"throughTurn":1,"left":[0,2.75],"right":[0,-2.75]}]
```

For each gate the report intersects the sampled centreline and both road edges. It reports signed midpoint displacement, span error, RMS and maximum centre displacement in metres. A missing or multiple crossing fails the check. To evaluate a revision, keep the same coordinate frame and gate files, reserve some measured gates and a separate onboard as checks, and compare both before and after. Record the survey uncertainty alongside the residuals.

## Auscarts Port Melbourne and Fort Wayne

The forward Melbourne layout is traced between the barriers on the supplied illustration. Six separate cross-sections check its projection back onto that illustration. The current centre RMS error is 8.9% of the pictured local road width. The width RMS error is 18.2%, with the largest mismatch on the T6–7 link. The 450 m length follows the operator’s specification. The timing beam location, perspective correction, representative road width, bank depth, grip and gearing are estimates. The return at T4 turns through about 187 degrees. A GT5 R replay can hold full throttle from 8 m before T11 entry through the exit on a clean flying lap. [Operator corner guide](https://www.auscarts.com.au/track/)

For the 6.5 hp GT5 R, the simulation estimates 130 kg ready to drive plus a 75 kg driver. Spielberg lists 135 kg for its 270 cc GT5 R. Honda lists a 9.7 kg difference between the 270 and 200 cc engines. The Melbourne estimate allows for fuel and differences in equipment. The installation and clutch engagement curve still need a local weigh-in and RPM trace. At full throttle the simulated kart reaches 30 km/h in 6.87 s on level ground and 7.36 s with the circuit pilot. [Spielberg kart specifications](https://www.redbullring.com/en/vehicle/kart/) · [Honda GX200](https://www.honda-engines-eu.com/files/files/technical-sheet-gx200.pdf#page=4) · [Honda GX270](https://www.honda-engines-eu.com/files/files/technical-sheet-gx270-v23.pdf#page=4)

The supplied monthly board ranges from 26.887 s in first to 27.774 s in twentieth. The venue separately lists an outright 26.387 s record. On this build the repeatable four-stroke pilot takes 42.86 s over 428.6 m. At the published 55 km/h maximum, the monthly fastest lap allows at most 410.8 m, even before any cornering losses. The timed path length and actual kart speed trace are the measurements needed to resolve that discrepancy. Run `--track-accuracy "Auscarts Port Melbourne"` to reproduce the geometric and timing checks. [Auscarts fleet specifications and record](https://www.auscarts.com.au/go-karts/)


Fort Wayne uses the one-seventh-mile oval reported for the 2026 event, measuring 229.9 m around the model centreline. The Expo Center floor is concrete, prepared with syrup and run in by vehicles. The simulation gives the prepared groove more grip than its margins. Both the groove contrast and width are estimates. Oval aspect ratio, end radii and wall spacing also await a survey. The four-stroke preset uses the 360 lb clone class including the driver, with estimated shaft output, gearing and tyre coefficients. The repeatable pilot runs about 16.2 s. A matching class/track timing trace is still needed. [2026 event length](https://waynedalenews.com/2026/12/indoor-racing-returns-to-fort-wayne-for-annual-rumble/) · [Track preparation](https://speedsport.com/sprints-midgets/making-a-coliseum-into-a-race-track/) · [Promoter’s kart class specifications](https://www.rumbleinfortwayne.com/_files/ugd/fc275d_fabff3d97b9a4fbf9fe4a85f847c3608.pdf)

### Kart power and tyre response

The generic four-stroke takes its torque and power limits from a GX270. The two-stroke takes its limits from the 125 Senior MAX evo at 9,000 and 11,500 rpm. Single-speed gearing, clutch behaviour, aero drag, intermediate torque curves and loaded masses are estimates. The electric envelope uses a controller torque schedule and estimated wheel-power limit. The solver applies front/rear slip, combined drive/brake/cornering forces, weight transfer, rear axle unloading, and per-axle temperature and wear. The track surface affects contact grip, braking and wear. Longitudinal and lateral gravity follow the track slope. The simulation uses a single-track chassis with left/right surface sampling. A measured compliant frame, individual tyre force curves and fleet telemetry would be needed to validate its absolute handling. [Honda GX270](https://www.honda-engines-eu.com/en/products/power-units/gx270) · [Rotax 125 Senior MAX evo](https://www.rotax-racing.com/products/125-senior-max-evo)

## The Bend and Monarto

The Bend lists three outdoor routes, a 390 cc Sodi RT8 and a maximum of 70 km/h. The RT8 model bounds shaft torque at 26.5 Nm and power at 8.7 kW using Honda's GX390 specifications. It assumes 150 kg kart mass, a 75 kg driver and 88% transmission efficiency. Wheel force includes estimated rolling resistance and aerodynamic drag. Effective gearing comes from the rated engine speed and venue maximum. Installed gearing, clutch tuning and the acceleration curve of the actual fleet remain unmeasured. [The Bend](https://www.thebend.com.au/karting) · [Honda GX390](https://w3.honda-engines-eu.com/en/engines/honda-engines/gx390) · [Comparable RT8 fleet mass](https://www.rc-events.fr/wp-content/uploads/2019/06/FICHE-PRODUIT-KARTING-4-TEMPS.pdf)

Route tests integrate the generated centreline distances. The Bend targets are 1,172 m, 440 m and 680 m. Monarto's A–D configurations are 1,020 m, 840 m, 780 m and 580 m in either direction. Monarto uses sampled terrain where available. A known-gradient test verifies that gravity changes sign on the reverse configuration. Fine surface undulations are below the terrain grid's resolution. [The Bend layouts](https://www.thebend.com.au/karting) · [Go Kart Club of SA layouts](https://www.gokartclubofsa.au/the-track) · [Terrain Tiles](https://registry.opendata.aws/terrain-tiles/)

## Weather, tyres and steering

The table gives estimated grip on the rubbered driving line and pavement temperature for the Day preset. Morning starts dry asphalt 5 °C cooler and Dusk starts it 3 °C cooler. These offsets diminish as the surface gets wetter. Showers use a repeatable rainfall pattern and keep wet-surface grip through each break in the rain. Rain reduces grip on painted kerbs, and clean wet asphalt away from the groove can offer more grip. The same water setting affects the player's forces, the planned lap, pedal guidance, road appearance and tyre spray sound. The garage offers slicks and wets as an experiment across outdoor venues. Actual rental fleets choose their own fitment. [KartClass on wet kart handling](https://kartclass.com/blogs/news/basic-wet-weather-techniques) · [Tal-Ko tyre guidance](https://www.tal-ko.com/getting-the-best-from-your-tyres/)

| Preset | Pavement | Slick grip scale | Rain tyre grip scale |
| --- | ---: | ---: | ---: |
| Clear | 30 °C | 1.00 | 0.92 |
| Damp | 21 °C | 0.82 | 0.89 |
| Rain / Showers | 16 °C | 0.53 | 0.76 |

Each axle carries its own bulk temperature and used-tread fraction. Sliding distance and contact force generate heat and wear. Airflow and water cool the tread. Hard rental slicks have a greater modelled wear life than sprint or rain tyres. Front and rear state feed back into the contact forces, so a rear lock can change the next corner's balance. Wear persists across sectors and laps. Restart restores the selected starting condition, including the Formula used-tyre setup. The thermal constants and wear rates are estimates. Temperature and wear percentages in Pause are simulator readings. The model omits individual wheel temperature channels, pressure growth, puddle depth and aquaplaning.

Wheel hardware gives a direct rack command. At low speed the inside front wheel turns farther than the outside wheel, consistent with ideal Ackermann geometry. At speed each axle develops slip and shares its available grip between braking, propulsion and cornering. Keyboard and gamepad steering soften abrupt commands. The geometry test checks both turning directions against wheelbase divided by the tangent of the steering angle. Actual linkage geometry varies with the chassis. [Chalmers vehicle dynamics compendium](https://publications.lib.chalmers.se/records/fulltext/f1ad64e00b09a46c516e11496319a7c0.pdf#page=140)

## Reproducing the checks

Run `./build.sh test` for the full suite. The controlled stop starts the RT8 on warm tyres at 57.6 km/h on level asphalt, applies full analogue brake and measures wheel travel until speed falls below 0.05 m/s. Typical simulated distances are 22 m on dry slicks, 27 m on damp slicks, 37 m on wet slicks and 27 m on wet tyres. The tests also check speed-squared stopping distance, rear brake lock, worn grip, heat under scrub, cooling at rest and consistency between 30 and 120 Hz frame delivery. These distances are simulator predictions. Validating absolute wet stopping distance or tyre life needs observations of a specified kart, tyre set, surface and load.

After building, run `"dist/Apex Kart Lab.app/Contents/MacOS/Apex" --p1-benchmark` for the standing and flying laps, peak speed, cornering sensitivity and onboard timing differences. The Formula tests separately cover the 100 m braking approach, energy accounting, setup changes and continuous laps. Formula performance remains a training approximation of the selected configuration. The gamepad menus and stereo effects have automated tests that run without a physical controller or audio output.

## UK multi-level kart circuits

These are blocked development studies. The published lengths constrain the distance along the road, including each climb and descent. The builder also gives average widths and lengths on the raised structure for the Gravity venues. TeamSport supplies the length and corner count for its circuits. The corner sequence, bend radii, ramp locations, crossfall, physical deck heights, surface grip and tunnel dimensions are estimates. The simulator’s corner labels describe its own landmarks. There are no surveyed track edges, laser scans or synchronised UK onboard traces in this calibration.

| Circuit | Published constraint | Vehicle in the simulator |
| --- | --- | --- |
| Gravity MAX Wandsworth | 181 m, 5 m wide, 82 m multi-level. Banked semi-oval, chicanes and spiral ramp | Electric rental |
| Gravity MAX Stratford Nitro | 191 m, 4.5 m average width, 102 m multi-level | Electric rental |
| Gravity MAX Stratford SpaceKart | 194 m, 5.5 m average width, 116 m multi-level | Electric rental |
| Gravity MAX Stratford Super Track | 385 m, joined from the two tracks | Electric rental |
| TeamSport Edmonton | 800 m, two levels, nine turns and a 200 cc Biz fleet | Four-stroke with a 196 cc GX200-class power curve |
| TeamSport Warrington | 1,000 m, three levels, 22 turns, flyover, tunnel and electric fleet | Electric rental |

Gravity’s estimated lap times are 17 s at Wandsworth and 18 s on each individual Stratford circuit. These are design estimates. TeamSport describes about 44 s at Edmonton. Kart mass, tyres, governor settings, individual trajectories and driver inputs are unverified. The simulated laps in the measurement report show the remaining pace discrepancy. [Wandsworth design](https://360karting.com/project/gravity-wandsworth/) · [Stratford design](https://360karting.com/project/gravity-max-westfield-stratford/) · [Combined circuit](https://www.westfield.com/en/united-kingdom/stratfordcity/gravity-max) · [TeamSport circuit specifications](https://www.team-sport.co.uk/go-kart-tracks) · [Edmonton reference pace](https://www.team-sport.co.uk/go-karting-london) · [Warrington tunnel and fleet](https://www.team-sport.co.uk/go-kart-tracks/warrington) · [GX200 engine reference](https://w3.honda-engines-eu.com/en/engines/honda-engines/gx200)

The joined Stratford layout opens the facing link hairpins and connects their tangents. It retains both modules’ remaining centreline, widths, banks and ramps. Surface samples are indexed by lap distance so two karts at the same map coordinates can occupy different decks. The driven kart and pedal guide both use the local gradient. Regression tests integrate each three-dimensional centreline, check vertical clearance across overlapping lanes, compare upper and lower contacts and drive the benchmark kart around all six circuits. The sampled dimensions and driven lap measurements can be reproduced with `--track-accuracy "Gravity MAX Stratford · Super Track"` or any other full track name. [Measurement report](dist/Kart-Track-Measurements.txt)

The release benchmark completes two clean flying laps after a standing lap on each UK configuration. Its final flying laps are 20.795 s at Wandsworth, 21.073 s on Nitro and 23.494 s on SpaceKart. Those exceed the builder’s estimates by 3.795 s, 3.073 s and 5.494 s respectively. Edmonton returns 56.147 s against the venue’s approximate 44 s reference. The combined Stratford and Warrington benchmarks return 40.291 s and 81.662 s. All six centreline lengths are within 0.05 m of their length targets by construction. Independent landmark positions and timed onboard splits would test the geometry and corner speeds separately. [Driven measurements](dist/Kart-Track-Measurements.txt)

## International kart circuits

These are blocked development studies. Lap length is a scale constraint. Corner positions, radii, local widths, scenery and the timing beam are estimates. The new circuits use level surfaces. Without independent survey points or GPS lap traces, the error at an individual apex is unknown.

| Layout | Dimensions used | Kart represented | Reference |
| --- | --- | --- | --- |
| Volt Thrill Track, Bowmanville | 352 m, 10 m wide, 16 turns | Electric rental, 35 km/h programme | [Volt Raceway](https://voltraceway.com/racetrack/) |
| Dubai Kartdrome Indoor | Approximately 620 m | Petrol rental | [Circuit description](https://stg.dubaiautodrome.ae/kartdrome), [Dubai Tourism](https://www.visitdubai.com/en/places-to-visit/kartdrome) |
| Karting Genk Fun Circuit | 550 m, 7.5 m wide | Four-stroke rental, 60 km/h governor for the adult 270 cc class | [Karting Genk](https://www.kartinggenk.be/en/karts-and-circuit) |
| Suzuka South Course | 1,264.58 m, 10 m wide, 11 turns. Main and second straights approximately 190 m and 157 m | Sprint kart | [Suzuka Circuit](https://www.suzukacircuit.jp/eng/course_s/), [South Course guide](https://www.suzukacircuit.jp/moto-challenge/pdf/guide.pdf) |
| Kartódromo do Algarve | 1,531 m, nominal width 8 m, 160 m main straight, 7 left and 10 right turns | Sprint kart | [Autódromo Internacional do Algarve](https://autodromodoalgarve.com/the-park/kartodromo/), [Rotax corner guide](https://kart-pro-racing.com/2017/Resultats/FinaleMondialePortimao/InfosCircuit.pdf) |
| KF1 Kranji, historic | 960 m, 18 turns | Adult rental, 50 km/h programme | [KF1 circuit](https://kf1karting.com/), [KF1 fleet](https://kf1karting.com/collections/arrive-drive-package) |
| South Garda Karting | 1,200 m, 9–10 m published width | Sprint kart | [Lonato operator](https://racing.southgardakarting.it/en/about-us), [circuit plan](https://www.trofeodelleindustrie.it/wp-content/uploads/2016/11/South-Garda-Karting-CIK-FIA-settori.pdf) |
| Le Mans Karting International | 1,384 m, 8.3 m wide, anticlockwise | Sprint kart | [Circuit homologation, Article 3 and annex](https://www.sarthe.gouv.fr/contenu/telechargement/26412/164071/file/recueil-20-10-2025-recueil-des-actes-administratifs-1.pdf#page=178) |
| ProKart Raceland, Wackersdorf | 1,190 m, clockwise | Sprint kart | [IAME race information](https://iame-motorsport.com/event_373.html) |
| Åsum Ring, Kristianstad | 1,234 m, 14 turns, 170 m start straight | Sprint kart | [Club description](https://kristianstadkarting.se/asum-ring/) |
| Bahrain International Karting Circuit | 1,414 m, 14 turns | Sprint kart | [Bahrain International Circuit](https://www.bahraingp.com/karting/) |
| Trackhouse Motorplex, Mooresville | 0.7 mi, 11 turns | Sprint kart | [Trackhouse](https://trackhousemotorplex.com/about/), [numbered course plan](https://trackhousemotorplex.com/wp-content/uploads/2023/08/2023_TRK_Motorplex_Map_V1.pdf) |
| K1 Speed Canary Wharf, London | 600 m, 15 turns | Electric indoor rental | [Operator brochure, p. 3](https://www.k1speed.com/wp-content/uploads/2026/08/k1-uk-cwf-group-sales-brochure-082426-v2.pdf#page=3) |
| Game Over Queenstown | 293 m, advertised maximum 40 km/h | Electric indoor rental | [Venue](https://www.gameoverqueenstown.co.nz/), [kart fleet](https://www.gameoverqueenstown.co.nz/indoor-go-karting) |
| Granja Viana, Cotia | 1,015 m, clockwise on Traçado 110 | Sprint kart | [Event regulations and course plan](https://kgv.raceadmin.com.br/storage/files/2026/05/regulamento-kgv-regulamento-particular-da-prova-4-etapa-2026.pdf#page=1) |
| Killarney Kart Circuit, Cape Town | 1,000 m club figure | Sprint kart | [Western Province Motor Club](https://wpmc.co.za/behind-the-scenes-karting/), [2026 event plan](https://kart.co.za/2026/srs/SARMC-National-Karting-Championship-Round-1-Killarney.pdf#page=1) |

The catalogue regression drives three laps of each new layout in both directions and measures sampled centreline length. Reversal also checks the timing beam, road width, handedness and elevation on the existing circuits. Pass a direction-qualified name to the measurement tool, for example `--track-accuracy "Suzuka · South Course · Reverse"`. A survey file can be supplied as a second argument.

## Racing-line comparison

Run `--line-check "P1 Hindmarsh" Electric` on the app executable. For an outdoor example, use `--line-check "Monarto · A Track" "2-stroke" Wet Wets`. The in-game comparison uses the active event. The command uses the default full power map and loads the cached terrain tile when available. Each candidate uses a fresh kart with the same tyre state, a 120 Hz controller, one standing lap to settle and two flying laps. The controller follows each candidate’s own speed envelope. The physical surface and its rubbered groove stay fixed across the runs. A flying lap must be contact-free, keep the kart centre on the road and pass all corner gates in order.

The narrower line uses 72% of the guide’s lateral offsets. The early and late lines shift those offsets by 40% of the road width, up to 4 m. The comparison ranks the mean times. It tests five whole-lap strategies and leaves combinations of individual corner lines and other driving styles unexplored. Grip distributions, kart performance and geometry introduce additional uncertainty at the real venue. For example, the club gives Åsum Ring about 6 m of relief. A measured longitudinal profile is still needed to reproduce its gradients. [Åsum Ring](https://kristianstadkarting.se/asum-ring/)

Across 70 default dry kart and direction combinations, the displayed guide won 60 comparisons, the narrower line won nine and the earlier apex won one. At Monarto A anticlockwise the earlier apex averaged 63.704 s, compared with 63.934 s on the displayed guide. The report includes each flying time and thirteen additional outdoor tests with different tyres and weather. [Full racing-line comparisons](dist/Kart-Line-Comparisons.txt)

## Four outdoor venue reconstructions

| Venue | Vertical range in this build | Basis for the model |
| --- | ---: | --- |
| Bahrain International Karting Circuit | 4.8 m | The designer reports over 4.7 m of elevation change. The crest before T5 leads downhill through T6. [Apex Circuit Design](https://www.apexcircuitdesign.com/experience/bahrain-international-kart-circuit) · [Rotax corner guide, pp. 12–13](https://www.rotax-racing.com/assets/uploads/RMCGF-2025/ROTAX-RMCGF25-Gasette-Web.pdf#page=12) |
| ProKart Raceland, Germany | 5.0 m | The model places a rise before T16. The overall range comes from a secondary track listing. [LeCont driver guide](https://www.lecont.com/wp-content/uploads/2025/05/ultimate-drivers-guide-to-wackersdorf-by-lecont.pdf#page=6) · [Vetkuro](https://vetkuro.com/tracks/prokart-raceland) |
| Le Mans Karting International, France | 1.4 m, estimated | The published circuit and facilities guide informs the direction, corner sequence, paddock, spectator mound and elevated viewing area. [FFSA circuit guide](https://www.ffsakarting.org/medias/fr/2019-07-07-championnat-de-france-le-mans-france/Dossier%20de%20pr%C3%A9sentation/FFSA_Karting_2019_Dossier_Presentation_Le_Mans.pdf#page=4) |
| Granja Viana, Brazil | 6.0 m, estimated | The simulator uses the clockwise 1,015 m Traçado 110 with a covered spectator deck. [Round four regulations](https://kgv.raceadmin.com.br/storage/files/2026/05/regulamento-kgv-regulamento-particular-da-prova-4-etapa-2026.pdf#page=1) · [Venue facilities](https://kgvracetracks.com/estrutura) |

Each reconstruction uses a continuous height field shared by the kart, road and runoff in either direction. Corner elevations between the reference landmarks are estimates. Surveyed track-edge positions and heights would allow independent metre-by-metre comparison. Older records for these four layouts stay under their previous layout keys.

## Wet lines, corner scrub and timing

The outdoor planner tests the dry route alongside four alternatives that bring the apex away from the rubbered groove or delay turn-in. The guide and player sample the same wet surface. Wet rubber can be slippery, while moving wide adds distance and changes the exit. At Granja Viana the simulated two-stroke averaged 55.603 s on the selected rain route and 55.863 s following the dry route on the same wet tyres and surface. Each mean covers two contact-free flying laps. [Wet kart technique](https://kartclass.com/blogs/news/basic-wet-weather-techniques) · [All comparison runs](dist/Kart-Line-Comparisons.txt)

At P1 T5, two runs start from the same rolling pose, target the same exit and hold 52% throttle. Adding 16% steering for 0.217 s produces more tyre squeak, costs 0.011 s to the 14 m gate and reduces exit speed by 0.31 km/h. These figures measure the simulated response. The available onboards do not provide tyre-slip telemetry.

For kart timing, a normal closing speed of 1.2 m/s invalidates the sector, as does accumulated wall contact of 0.22 s or 1.3 m per lap. These are game rules. Contact-free benchmark laps still require zero touches. Lap history, ghosts and sector records use the track layout, direction, vehicle, electric power map, weather, tyre and time-of-day setting.

## Kart acceleration and speed audit

Run the app executable with `--kart-performance` to reproduce the [kart performance report](dist/Kart-Performance.txt). It tests electric, rental four-stroke, 390 cc Sodi RT8 and senior two-stroke karts on all 35 forward layouts. The first three figures are calculated on a level straight from the installed drive curve and governor. The recommended fleet also runs a standing and a flying lap through the driving physics with a repeatable pilot. The report gives time from rest to 30 km/h, flying-lap peak speed and contact status. The audit uses dry slicks, full electric power, built-in elevations and no downloaded terrain tiles.

Genk publishes 60 km/h for the 270 cc RT8 on its Fun Circuit. Its simulated gearing uses 3,600 rpm at that speed. TeamSport publishes up to 45 mph for North London Edmonton. The simulated fleet there uses an estimated 200 cc-class drive curve. Its 9.73 s driven launch to 30 km/h is the slowest recommended fleet in this audit. An onboard speed trace would distinguish tall gearing from clutch, engine, mass and layout effects. [Genk fleets](https://www.kartinggenk.be/en/karts-and-circuit) · [TeamSport London circuits](https://www.team-sport.co.uk/go-karting-london)

Monarto uses the 12/79 gearing listed for both senior TaG Rotax weight classes. The chart gives a venue baseline, and the simulation applies it to all four layouts. Other layouts use an estimated track setup with up to six additional rear sprocket teeth on short circuits. [IWT Kartsport gearing chart](https://www.iwt.com.au/wp-content/uploads/2024/04/Gearing-chart.pdf#page=1) The planner, engine sound, rev counter and driven kart use the same ratio. The torque envelope uses the published Senior MAX values of 21 Nm at 9,000 rpm and 22 kW at 11,500 rpm. The clutch model estimates slip from road speed and throttle, with a 3,250 rpm standing full-throttle bite and progressive coupling. Both the dash and exhaust use this estimate. The full driving model reaches 40 km/h in 4.07 s from the Monarto A starting stripe on a dry track. The clutch curve, intermediate torque and launch time still need comparison with logged kart data. [Rotax Senior MAX Evo](https://www.rotax-racing.com/products/125-senior-max-evo)

The P1 pit observation area and wide screens are visible in the second onboard. The end-of-session results appear as an edited graphic. The simulated pit-side lap display and the finish-line installations at other recreational venues use the current player's timing data. Their exact locations and graphics are approximations. [Pit area at 0:19](https://www.youtube.com/watch?v=uQUkzEt5B70&t=19s) · [Results at 20:24](https://www.youtube.com/watch?v=uQUkzEt5B70&t=1224s)

### Outdoor pit geometry

Monarto’s pit route is hand-traced from the supplied overhead image. The timing stripe and the ends of the grid straight register it to the existing circuit. The lane runs beside the grid on the west, with the curved northern connection and the southern connection beside the café. The estimated 5.4 m pavement width uses the racing straight as a scale reference. Nine spot checks against the visible pavement midpoints have 0.43 m RMS lateral error and 0.65 m maximum error in the registered image. These figures measure the fit to the photograph. The survey uncertainty and absolute geographic alignment are unknown. Each circuit configuration retains its previously calibrated length, so the simulated pit distance varies slightly by layout. A driving test follows the service lane from the racing surface through both gates on layouts A–D in both directions. Its checks cover pit detection, exit and physical barrier contact.

Robinson Park Raceway at Nuriootpa uses the club’s published 502 m anticlockwise lap and 7 m track width, increasing to 8 m on the straight. The seven-corner plan, pit gates, barrier locations and geographic alignment are provisional. The lights and blue-and-white tyre barriers take their appearance from club photos. The terrain loader samples a 24 m grid from the regional elevation tile when available. Surveyed heights and cambers are unavailable. Other venues without mapped pits have a generated service lane. [Barossa Go Kart Club specifications](https://barossagokartclub.asn.au/general-information/) · [Club track photos](https://barossagokartclub.asn.au/)

Monarto uses a simulated 30 km/h limiter along the access road and 12 km/h for the 40 m beside the timing cabin. Older club rules specify 10 km/h for registered vehicles in the pit area. A posted kart speed for the full access road remains unverified. [Club rules](https://gokartclubofsa.weebly.com/membership.html)

## Power Kart Canberra · build 93

The [controlled replay](Validation/Canberra/Comparison.md) uses the indoor concrete profile already in the simulator. It inherits the P1 calibration uncertainty. No Canberra time-to-grip fit. Keep historical timings separate when comparing laps across these builds.
