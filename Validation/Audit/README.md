# Build 77 review protocol

Run from the project root on a Mac with the Swift and Metal toolchains. Use separate directories for the two source checkpoints. Run the review executables before packaging so @testable symbols remain available.

```sh
set -eu
swift test -c release
node --test OnlineRelay/worker.test.mjs
out=$(mktemp -d .build/audit.XXXXXXXX)
bash Tools/Validation/run.sh SteeringCadence --simulation >"$out/simulation.csv"
.build/check-SteeringCadence >"$out/poll.csv"
bash Tools/Validation/run.sh FleetReview "$out/new" >"$out/new.csv"
bash Tools/Validation/run.sh PoseReview "$out/pose"
bash Tools/Validation/run.sh MenuReview "$out/results" --results
bash Tools/Validation/run.sh CircuitReview "$out/routes"
cmp "$out/routes/routes.csv" Validation/Circuits/routes-After.csv
python3 Tools/Validation/registry.py "$out/routes/routes.csv"
.build/release/Apex --p1-accuracy >"$out/p1.txt"
bash Tools/Validation/run.sh Profile >"$out/cost.csv"
bash Tools/Validation/review.sh
./build.sh
```

* **Wheel.** [Old clock](simulation.csv) and [read clock](poll.csv) use the same green clock, 1.8 rad/s motion, 900° sensor span, 40% command ceiling and friction-only output. After 100 ms of warm-up, report min, max and RMS velocity error, plus the range of the friction contribution in estimated N m. The uneven schedule repeats 1.22, 0.97, 0.78 and 1.03 nominal frames. The simulated read starts are exact. Real sensor reporting, scheduling and mechanical load are unknown.
* **Fit.** [Clearances](clearance.csv) use the same body and sampling rule as FleetTests. Test barycentric points in tenths, both sides reflected onto the right hub, a cylinder of radius equal to the drawn tyre and half-width increased by 3%. The reported value is the smaller sampled separation over the panels, using the larger axial or radial clearance at each point. Front step is rack angle divided by 0.46/12. Rear step selects grounded or maximum lift. The sample does not exclude all possible triangle intersections. No interior mechanism, seat, limb or tyre deformation is certified by this check.
* **Film.** [Frame log](start.csv) is identical before and after. FleetReview samples one of four 60 Hz updates, first cockpit then chase. The [silent comparison](../../dist/P1%20Fleet%20Comparison.mp4) uses software game frames. For an earlier checkout, bring over the FleetReview and ReviewPilot harnesses and add FleetReview to the validation launcher without changing the production code. Save its frames as old with adjacent old.csv. Run `bash Tools/Validation/fleet_comparison.sh "$out/old" "$out/new" "$out/start.mp4"` with ImageMagick and ffmpeg installed.
* **Menus and gallery.** [Journey](journey.txt) runs a fixed P1 field from lights to classification. Its online case is synthetic. The last step mounts the real garage with NSHostingView to exercise preferred focus. The baseline capture used the same driver, standings and menu sizes before adding the new state checks. Generate [paired screens](../../dist/Results%20Review/index.html) with `python3 Tools/Validation/paired_review.py results BEFORE AFTER OUTPUT`. Use fleet with the PoseReview folders for [kart views](../../dist/Fleet%20Review/index.html).
* **Regression.** [Checks](tests.txt) include XCTest and three mock relay cases. [Scenario output](regression.txt) uses the same checks as review.sh with independent traffic groups run concurrently. Within that output, traffic comparisons refer to the established historical reference, not the immediately preceding release. [These 27 files](comparison.txt) were compared byte-for-byte between builds 76 and 77. [CPU trials](costs.csv) alternate the two release review binaries three times after the captures. Frame times end at CPU visibility and mesh generation. They exclude GPU, display, audio and physical HID latency.
* **Packaging.** [Package results](package.txt) cover the arm64 bundle and extracted ZIP with ad hoc signing and paired P1 benchmark checks. The ZIP has no Developer ID or notarisation. [P1 diagnostics](p1.txt) report illustrated spans as a percentage of each drawn cross-section. No circuit survey or new map permission is implied.
