# Canberra video review · 30 December 2026

Local files supplied by the player. Times are seconds from file start. No redistribution of recordings, artwork or music. Date of the second clip and continuity between eras unknown. No obvious mirroring in legible text.

## Onboard

GArVBENdIOk · YTSave.to_YouTube_Media_GArVBENdIOk_Power-Kart-Raceway-27-739_001_1080p.mp4
SHA256 86a532f46ec5d5059d19f356fbf7955c436e77981184c97fe6fa0ebad8addae9

9.5 stripe, left around the green island, 11.5–13.5 kink into the right hairpin with black nose at 14.5. Green return at 17.5, white wall straight at 18.5, mural at 20.5, alternating islands 21.5–23.5, paired right turns at white columns 25.5–26.5. Far wall 29.5–31.5, left sweep 32.5, fleet to driver's right 33.5–34.5, left into the grid 35.5–36.5. Same stripe at about 37.2. No obvious mid-lap cut or crossover. Consistent with the guide's order. Individual apex positions and elapsed sectors estimated. At 44 the Adult 14 Lap Race result dated 12/09/2022 shows best 27.739 and average 27.820. This supports the timer, without establishing present gearing, absolute length or corner radii.

## Garran

GMxOAsQKDW4 · YTSave.to_YouTube_Media_GMxOAsQKDW4_PowerKart-Canberra-Out-of-the-Lab-and-onto-the-Racetrack-Garran-Lab_001_1440p.mp4
SHA256 7f3e8f705b36a7f540db5a04bb0d59516743921d8d65fa98ef72dac9669c15c2

50–75 black bumpers, tall seat hoops, numbered green noses. 96–108 queue facing camera under green gallery edge, elevated metal walkway parallel to red rail, blue kart parked across near end. 110–126 traffic approaches alongside staging, rounds left past spectators. White posts with dark bases, red, white and occasional black rail runs, dark roof steel. 150 far timing board, grey concrete and green apron outside spectator screens. 167–189 flag and shutter view up straight. 200 staging from the other end. Edited coverage. No complete access traversal. Both views support staging outside the T14–15 straight. Neither gives surveyed joins, bay count or widths. Preserve closed race boundary. Treat fleet, colours, platform, posts, materials and gallery as visual estimates only.

## Flying lap comparison

Run `bash Tools/Validation/run.sh CanberraTiming --film` after the release tests to reproduce [the comparison](film.csv). Inspect GArVBENdIOk at 4 frames per second starting at file seconds 13.8, 16.8, 25 and 35.2. Use the in-frame clock near the black hairpin nose, green return island, first column of the paired rights and final left island. These are deliberately broad visual brackets around the passing cues. The model uses the second lap and interpolated station crossings. Subtract the latest and earliest visible readings from the model time. For each interval subtract the preceding upper and lower gap respectively. The camera and apex gates are not registered. True crossing times can lie outside these brackets.

| Gate | Onboard clock, s | Model, s | Additional time since preceding gate, s |
|---|---:|---:|---:|
| T4 | 4.72–5.48 | 8.45 | +2.97 to +3.73 |
| T5 | 7.72–8.48 | 11.37 | −0.84 to +0.68 |
| T10 | 15.91–16.66 | 23.62 | +3.32 to +4.83 |
| T15 | 26.12–26.87 | 37.32 | +2.74 to +4.24 |
| Stripe | 27.739 | 39.160 | +0.22 to +0.97 |

The T4–5 interval overlaps zero difference. A uniform time correction would erase useful information. Check usable lane width in the opening bends and the distances between T5, the wall and the T10 column before changing the driver. No assumption that the illustrated lap and the 2022 floor have identical distances. No sector timing or physical speed claimed for the real venue.

## Build 92

[Previous build on left and current on right](rails.jpg) · [Staging approach](staging.jpg). Software preview at matching poses. The high map view hides the building. Driver and chase views include the raised walk and staged fleet. The player retains the generic electric shell. The uniform panel changes, number of parked karts, post spacing and exact materials are estimates. No replica logos. No measured spatial accuracy from matching colours.

## Fifteen cues · build 93

The [corner report](Comparison.md) expands the five-gate check. File time approximately 9.44 s plus timer. Sampled at half-second intervals with closer checks beside rail tips. T1 green island, T2 white post, T3 dark right rail, T4 black hairpin tip, T5 return by white wall, T6 mural, T7 left tip, T8 right offset, T9 left post, T10 and T11 paired right columns, T12 left by mural, T13 shutter-side sweep, T14 right by fleet and T15 final left. T7–9 and T13–14 transitions are especially difficult to separate on video. The source lap clock is unchanged. Each bracket is in the corner CSV. The earlier film.csv remains the build 92 baseline.
