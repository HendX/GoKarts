# Mallala Kartdrome · build 82

[Numbered layout](Mallala.svg) · [Operating evidence](../../CIRCUIT_ACCURACY.md#mallala-kartdrome--build-82) · [Screens, comparison and cockpit lap](../../dist/Mallala%20Review/index.html)

## What was tested

The [production centreline](../Circuits/routes-After.csv) closes within the regular 0.800 m sampling interval. The polygonal length is 789.972 m clockwise and 789.974 m reversed. Both come from a 790 m constraint. This measures numerical sampling error only. The orange 386 m section on the map has estimated endpoints. Blue indicates the start and direction. The tan line shows the simulated service lane. The [access sweep](access.csv) measured 58.82 m, one interval and zero body hits in either direction. These are model distances. Real gates, return and timing remain unverified.

Six [solo benchmark laps](solo.csv) were clean. The two clockwise flying runs each took 51.333 s to the nearest millisecond. Peak speed was 67.47 km/h. The second lap supplies the cockpit film with actual steering and chassis motion at one frame per five physics steps. The RT8 is a class substitute and neither its pace nor the guide line establishes real kart performance.

## Traffic and reliability

Four karts, three laps, Club, Sport and Pro, dry and wet, in each direction. One scripted player runs with three simulated opponents. Reports count individual karts. The same contact can generate two reports.

|Seeds|Races|Finishers|Races without impact reports|Reports|
|---|---:|---:|---:|---:|
|[1 and 78](traffic.csv)|24|96/96|8|66|
|[107, 113, 128, 139, 151, 163](challenge.csv)|72|288/288|21|166|
|[19, 32, 57, 100](starts.csv)|48|192/192|12|137|

All finished, but 103 fields had at least one impact report. The [standard trace](hits.csv) contains 54 kart and 12 wall reports. Review wet Sport 1 at 37.67 s near station 380 m and wet Pro 78 at 52.67 s approaching the shared hairpin. In wet reverse Club 100, car 3 spent a cumulative 10.68 s under 1 m/s including the launch and finished without a recorded impact. Investigate traffic decisions before changing handling or grip.

[Short CPU sample](cost.csv) covers 300 batches of 60 rolling simulation steps, with median 1.69 µs per step and p95 batch average 2.08 µs. Excludes rendering, display pacing, hardware and audio.

## Reproduction

Run the helper programs immediately after the release tests, before packaging replaces the testable modules. Use a new output folder for each capture. For an optional before image, put the earlier matching grid frame under the before folder.

```sh
d=$(mktemp -d .build/mallala.XXXXXX)
swift test -c release --disable-sandbox
bash Tools/Validation/run.sh AdelaideReview "$d/play" --mallala --flying-lap
bash Tools/Validation/run.sh MenuReview "$d/gallery" --rentals --mallala small tv wide hd retina qhd
bash Tools/Validation/run.sh RentalPlans --mallala > "$d/plans.json"
.build/check-RentalPlans --mallala --timing
bash Tools/Validation/run.sh Traffic --mallala --long > "$d/traffic.csv"
.build/check-Traffic --mallala --challenge > "$d/challenge.csv"
.build/check-Traffic --mallala --starts --long > "$d/starts.csv"
.build/check-Traffic --mallala --long --impacts > "$d/hits.csv"
bash Tools/Validation/run.sh CircuitReview "$d/routes"
bash Tools/Validation/run.sh AccessReview "$d/gates" --data
python3 Tools/Validation/registry.py "$d/routes/routes.csv"
mkdir -p "$d/review"
ffmpeg -framerate 24 -i "$d/play/Mallala-lap/%05d.jpg" -pix_fmt yuv420p -an -c:v libx264 -preset fast -crf 18 -movflags +faststart "$d/review/Mallala.mp4"
python3 Tools/Validation/rental_gallery.py "$d" "$d/review" --mallala
```

The driver film and screenshots use the game's software preview. The video cadence is chosen offline. No realtime GPU or physical driving claim follows from these checks.
