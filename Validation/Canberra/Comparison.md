# Canberra flying lap · 30 December 2026

The adult result is 27.739 s. The standard simulated driver improved from 39.160 s to 33.025 s, leaving 5.286 s unexplained. No turn was moved. No target time enters the game.

[Open the local viewer](../../dist/Canberra%20comparison.html) · [Source clocks](Video.md) · [Build 92 telemetry](corners-92.csv) · [Build 93 telemetry](corners-93.csv) · [Controlled runs](factors.csv)

## Where time accumulates

Times in seconds from the first stripe. The last column compares only the approach from the preceding gate, so a slow opening does not make every subsequent corner look slow. Positive means the simulated driver took longer. Ranges include the earliest and latest visual cue at both ends. They do not include systematic camera offset, changes to the venue or errors in apex station. Avoid adding adjacent ranges since they share endpoints.

|Gate|Onboard clock|Before|After|After minus film, interval|
|---|---:|---:|---:|---:|
|T1|1.00–1.50|1.414|1.215|-0.28 to +0.21|
|T2|1.75–2.25|3.249|2.712|+0.25 to +1.25|
|T3|2.50–3.00|4.950|4.064|+0.10 to +1.10|
|T4|4.72–5.48|8.445|6.974|-0.07 to +1.19|
|T5|7.72–8.48|11.367|9.458|-1.28 to +0.24|
|T6|10.75–11.50|15.900|13.342|+0.10 to +1.61|
|T7|12.25–12.95|17.969|15.017|-0.53 to +0.93|
|T8|13.00–13.65|19.129|15.938|-0.48 to +0.87|
|T9|13.85–14.50|20.251|16.803|-0.64 to +0.67|
|T10|15.91–16.66|23.624|19.724|+0.11 to +1.51|
|T11|16.95–17.75|25.537|21.267|-0.30 to +1.25|
|T12|20.25–21.25|28.923|24.323|-1.24 to +0.56|
|T13|22.50–23.25|32.628|27.352|+0.03 to +1.78|
|T14|23.50–24.25|33.914|28.460|-0.64 to +0.86|
|T15|26.12–26.87|37.325|31.430|-0.40 to +1.10|
|stripe|27.739|39.160|33.025|-0.02 to +0.73|

T1 sits inside the film window. The next two bends still add 0.85–1.85 s together. T4 to T5 overlaps parity, even though the model is behind at both gates. T5 to T6 and T9 to T10 merit distance and exit-speed checks. T12 to T13 looks slow but its lower difference is only 0.03 s. Over the combined T11–13 stretch the uncertainty is larger. No evidence justifies a uniform scale change.

## What changed the simulation

Run the release tests, then run `bash Tools/Validation/canberra_factors.sh` on this revision. It builds temporary RacingCore variants and repeats a standing and three flying laps per variant. The production driver, throttle law, mass, motor, speed governor and tyre equations stay fixed. The isolated build reproduces both endpoint flying laps. Use `bash Tools/Validation/run.sh CanberraTiming --corners` for all 15 windows, sampled speeds and time with brake input over 1% at 120 Hz. Use `python3 Tools/Validation/canberra_comparison.py` to rebuild the local viewer. Keep the two source videos local.

| Controlled change, cumulative | Lap 2 | Reduction from preceding row |
|---|---:|---:|
| Build 92 | 39.160 | — |
| Replace extra 0.82 m recovery buffer with 0.615 m | 38.238 | 0.922 |
| Centre the peak-curvature window over one wheelbase | 37.720 | 0.518 |
| Use existing indoor concrete preset | 33.025 | 4.695 |

These are order-dependent interventions. Changing only the floor first gives 34.209 s. The guide changes alone account for 1.440 s on the old floor. The rest is sensitive to an unmeasured surface assumption. The [venue description](https://coachhire.com.au/canberra/go-kart-canberra) supports concrete. The 1.18 preset was calibrated against Hindmarsh runs, not a Canberra friction test. The former 0.83 came from a generic hall. Neither value measures the real venue. Treat the grip difference as a sensitivity finding. Do not move grip again to close the residual.

A 5 m ribbon leaves 1.56 m per side after clearance and buffer. The former guide then deducted another 0.82 m, permitting 0.74 m of lateral travel from centre. The revised guide permits 0.945 m. With no extra margin the concrete trial reached 31.185 s but pack tests showed frequent contact. Keep steering correction space. The curvature guard now spans about 1.20 m end to end at 0.599 m spacing for a 1.07 m wheelbase. Previously the guard covered 2.40 m before the separate braking calculation.

Traffic observations exposed a second problem. Around the T4 hairpin two overlapping karts could be separated by almost five metres of centreline station. Rival following now discounts the inside arc and checks offsets relative to the guide when distinguishing following from passing. The initial 0.41 m recovery trial reported 131 impacts in 24 races. Corrected traffic spacing reduced that to 95. Restoring more recovery space produced 50 versus 90 before development. Counts are per kart, so one collision can count twice. All 96 entries finished. See [six races](races-93.csv) and [18 additional races](extra-93.csv).

## Remaining tests

The simulated peak was 51.19 km/h against a 72 km/h ceiling. Increasing that ceiling would not fix this lap. The ideal guide is 31.677 s versus 33.025 s driven. Even perfect tracking of that plan leaves 3.938 s. In a separate local replay, disabling brake commands from the stripe to T1 while retaining speed-controlled throttle saved 0.15 s without a hit. Disabling brakes from T14 exit through T15 hit the outside wall near 308 m on all three passes. The real guide's no-brake advice therefore deserves a physical check of approach speed, wall positions and radius. Neither pedal override ships.

Seek a measured stripe span, a known straight dimension between the T5 exit and T6 wall, and timed adult speed or acceleration data. The onboard shows no calibrated speed trace. Distinguish traction, motor response, line choice and drawing distortion before more handling changes.
