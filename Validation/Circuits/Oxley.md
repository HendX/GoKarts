# Oxley · map review · 31 December 2026

The [operator](https://www.gameoverbrisbane.com.au/go-karts) links [Game-Over-Brisbane-Oxley-New-Track_Layout-May-2026.png](https://cdn.prod.website-files.com/64d18f855dbe51e56bee9900/6a4f1d26b1fb2e80853b58b4_Game-Over-Brisbane-Oxley-New-Track_Layout-May-2026.png) immediately before the adult kart section. The user identified the Brisbane site as the source. Filename corroborates a replacement layout. The supplied crop has no visible date or arrows. No byte comparison with the CDN original. The operator refers both to separate tracks and to adults and juniors sharing at different times. Only model the supplied main diagram once. Do not import junior or mini routes. Adult leaderboard 35.627 on June 10 is context only.

1. User diagram, 1215 × 1280, SHA256 5786eaaa78d055a9e63816fbc3d143846b731db4e3568b253ded8f2f97426656. Upper left origin, y down. Follow centre between facing checker strips from the left run through offset, broad upper left, top arc, upper right return, narrow opposite hairpin, right shoulder, lower right U, centre arch, lower left U and back to the same run. Single closed loop. No indicated branches, bridge or pit joins. Pixel geometry only. Neither lane dimensions nor grid, stripe, direction, grade or map bearing established.
2. User kart card, SHA256 2c9fa104399048eb2ad01334f40b5d23538a7dfe1844fff21ca4bca18bc3ede8. Black perimeter bar, yellow and white trim, tall seat and harness. Advertised 17 hp 48 V three-phase induction. No torque curve, gearing, governor, surveyed size or guaranteed fleet match. Keep generic electric rental physics and Emu branding.
3. [February 2025 helmet lap](https://www.youtube.com/watch?v=T6plb6gcCv8) predates the new plan. See gameover-oxley.helmet timeline. The filmed return to the glass after the 18–20 s right and left transition does not establish the five U-turns of this map. Separate eras. No carry-over of geometry, times, direction or control points. No inference of length from lap time.

References only. No imagery or third-party logos included. For testing, use a custom clockwise pass with the grid on the left straight. Uniform scale is a simulation assumption, based on a roughly 5–6 m indoor racing lane and the depicted ~90 px road. No real-world dimensional accuracy claimed. Require new-layout directional evidence for consumer admission.

## Kart

The card is a visual and nominal power reference only. The preview uses the existing Emu electric class. No manufacturer logos copied and no change to class records.

## Reproduction

Run the release tests, then `bash Tools/Validation/run.sh CircuitReview .build/ox/out`. Compare oxley.csv, oxley-scale.txt, sequences.csv and routes.csv (routes-After.csv in the register). Run `python3 Tools/Validation/oxley_plan.py <first-JPEG>` with Pillow available. Each cross-section steps along the normal until the grey ribbon gives way to the contrasting border. This is a diagnostic on the same illustration used to construct the path, not independent verification. At 815 samples the median grey width is 85 px. Median absolute offset is 1.5 px, maximum 10 px. Minor compression, gradients and the alternating border affect these thresholds. The largest deviations are near the right shoulder.

The game assumption of 285 m over about 4737 px gives 0.0602 m/px, with a constant simulated clear width of 5.3 m. Ten coaching zones include the shallow top arc. The custom start at (312,785) faces up the left run. Model coordinates map back as (312 − y/scale, 785 − x/scale). A timing line and grid are game placements only. No fabricated pit connections. Offline preview only.

Run `bash Tools/Validation/run.sh Traffic --oxley --long` with and without `--holdout`. [Race checks](oxley-races.csv) cover three difficulties, eight seeds, four participants each and three laps. All finished. Contact frequency still needs review. Keep consumer and network admission closed. Rebuild the local preview with `bash Tools/Validation/indoor_preview.sh` after the release test build, using the 0.45.0 Mac resources. The preview switch lives in the copied app only.
