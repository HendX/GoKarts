# Build 76 review data

See [the findings and limitations](../../VALIDATION_RESULTS.md) and [the circuit evidence](../../CIRCUIT_ACCURACY.md). Keep each release test build in its own working copy. Run developer tools after the release test build and before running build.sh, which replaces the instrumented modules. Use a new output folder for every run.

```sh
set -eu
swift test -c release
out=$(mktemp -d .build/monarto.XXXXXXXX)
bash Tools/Validation/run.sh Traffic --monarto >"$out/traffic.csv"
.build/check-Traffic --monarto --impacts >"$out/incidents.csv"
.build/check-Traffic --monarto --holdout --outdoor >"$out/extra.csv"
.build/check-Traffic --monarto --holdout --outdoor --impacts >"$out/contacts.csv"
python3 Tools/Validation/monarto_check.py "$out/traffic.csv" "$out/incidents.csv"
python3 Tools/Validation/monarto_check.py "$out/extra.csv" "$out/contacts.csv" --holdout
.build/check-Traffic --monarto --trace monartoD-cw,wet,pro,78 >"$out/follow.csv"
.build/check-Traffic --challenge --trace Monarto,dry,pro,151 >"$out/slide.csv"
bash Tools/Validation/run.sh MonartoReview "$out/strips"
bash Tools/Validation/run.sh MenuReview "$out/screens"
```

Use the corresponding mode and first four columns from a traffic result for `--trace`. Each row samples one driver before the next 120 Hz tick. Positive lane displacement and lateral velocity point to the local left. Driver 0 is the scripted test driver in long races. The short runs contain three AI drivers. One collision can increment two drivers' counters. The last field of an incident file lists nearby drivers, without assigning blame.

* Before and After pose CSV files cover the camera samples. The deeper constraint sweep lives in DriverRigTests. Corner and kerb files describe the matched driver clips.
* `regression.csv` isolates the footprint experiment around two events. The row labelled 76 holds the original AI policy fixed to compare the accepted strip contact code. Compare `wet-follow.csv` and `trials.csv` separately for the following experiments. Blank incident columns indicate that only finish summaries were recorded.
* In the trial tables, **75** is the original mask and planner. **strips** changes only edge placement. **fixed** projects all approaches over 0.90 s. **adaptive** varies the horizon with relative speed. **closing** intervenes according to time needed to match speed. **projected** reserves distance when projected closure consumes at least a kart length. The shipped result is recorded in `races.csv`.
* The before and after fields use the same direction, weather, class and seed sets. The old route mask was replayed with the same driver code and test harness. Checked all 288 original primary result rows against the pre-change capture. The additional six seeds per direction were run separately. Reproduce the viewers with `Tools/Validation/paired_review.py` from two sets of corresponding captures.
* `costs.csv` records all trials, including the first represented in the two profile files. It measures CPU work through visibility testing. A vertex count or a sample checksum is not a GPU timing.
