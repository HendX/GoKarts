# Canberra pixel study · 30 December 2026

[Local source clocks and file hashes](Video.md) · [Manual picks and recalculation](../../Tools/Validation/canberra_scale.py)

The [operator profile](https://au.linkedin.com/company/power-kart-raceway) identifies OTL in indexed text. The 34.15 s steering wheel reads STORM. The [Storm EFD sheet, p3](https://kart1.com/wp-content/uploads/2020/06/2020-OTL-STORM-EFD-KART-Technical-Data-Sheet.pdf#page=3) lists 141 cm across, 206 cm long and 109 cm tall. Model generation, bumpers and fleet continuity across the clips remain unconfirmed. No assumed driver stature. These are conditional estimates only.

Garran 117.20 and 118.20 imply about 5.2 m clear at the stripe. 171.10–176.16 suggests 5.9 m alongside the pits, with front bumper and depth bias. The right rail is about 0.4 m high. Onboard 9.30 and 36.98 show two rows with nine dark centres along the far row. Seventeen full cells including intervening whites is a rendering estimate. End trim and longitudinal paint depth unknown. Do not extrapolate a constant road width from this.

## How to reproduce

Run `python3 -B Tools/Validation/canberra_scale.py` from the project root with both original recordings there. [Inspect the picks](../../dist/Canberra%20measurements.html) locally or use the arrays in the script. The times are file seconds. Use ffmpeg with input seeking, crop then scale to the indicated review width with proportional even height. Coordinates are from the top left. The local page references the recordings without copying them. Browser seeking can differ by a frame. The [CSV](widths.csv) reports the separate onboard estimates. [Render pairs](rail-review.jpg) show build 93 left and 94 right, T1 driver above T15 chase.

## Spectator scale

Garran 2560 × 1440. Rear views use a 1040 × 204 crop at (900,720). Front views use 2560 × 600 at (0,760), reduced to 1280 × 300. Ratios within a row use the same scale. Estimate clear distance as horizontal floor span divided by bumper span, multiplied by candidate kart width. The height check substitutes 1.09 m times span over visible hoop-to-floor height. Hoop, bumper and floor sit at different depths and the kart can yaw. These are two comparisons on the same image. A single fleet identification error affects both.

|File s|Kart|Clear px|Bumper px|Hoop px|Width via bumper m|Via height m|
|---:|---:|---:|---:|---:|---:|---:|
|116.85|16|623|180|135|4.88|5.03|
|117.20|23|623|177|131|4.96|5.18|
|118.20|18|617|162|124|5.37|5.42|
|171.10|23|679|152|122|6.30|6.07|
|171.55|23|863|202|162|6.02|5.81|
|175.90|76|622|154|119|5.69|5.70|
|176.16|76|705|177|140|5.62|5.49|

The first view has occluded rail ends. Exclude it from the fit. At the stripe, use the endpoints of the painted band extended to the barrier feet. The other two passes imply 3.52 and 3.81 kart widths. Their mean gives 5.17 m. At the pit straight take a horizontal slice at the bumper bottom, where a few pixels of vertical offset move the rail intercepts noticeably. The median is 5.86 m. This measures the **racing surface beside the fleet**, not the queue, merge or pit entry. The four right-hand rail heights of 44, 57, 40 and 51 px imply 0.41, 0.40, 0.37 and 0.41 m respectively. The previous 0.61 m mesh exceeds every estimate. The 0.40 m replacement and matching fittings are visual approximations. The real panel depth remains unknown.

At 171.35 s, native crop (860,820), kart 23 spans 352 px. A 72 px helmet, 121 px jacket across the shoulders and 286 px hoop to floor imply apparent sizes 0.29, 0.48 and 1.15 m. Helmet padding, torso rotation and front-to-seat depth limit this check. No one in either recording has a known height. The simulator electric collision envelope is 1.410 × 2.036 m. The published Storm envelope differs by 24 mm longitudinally, conditional on variant. No collision change.

## Onboard scale and repeatability

Use the 1920 × 1080 onboard at 860 × 484 for the rail shoes and native crops for paint. At 9.30 and 36.98 the outer dark centres differ horizontally by 1020 and 895 px respectively across 16 intervals. Foreshortening makes a global pixel-to-metre conversion unreliable. Two rows of approximately 17 cells across 5.17 m suggest about 0.30 m per cell if full-width. Both painted edges and square-cell aspect remain estimates.

Intersect the two floor-edge lines to get forward. Derive the floor normal perpendicular to forward from approximate image roll, then intersect each ray with a unit-height floor and subtract its lateral coordinates. This assumes a planar floor, locally parallel rails and centred optics. Solve roll in the two paint views by requiring mean interior spacing residual to vanish against a uniform progression between the outer dark centres. This does not require the stripe to be perpendicular. Maximum in-fit deviations 0.07 and 0.15 cells. Widths of 5.17 and 5.37 camera heights imply an effective camera height near 0.98 m using the spectator stripe. Treat this as calibration only. The other 18 frames use independent rail picks and approximate roll from uprights. Adjacent frames share source and scale errors.

|Section|File seconds|Median m|Sensitivity m|
|---|---|---:|---:|
|Stripe approach|9.24, 36.75, 36.85|5.4|4.9–6.1|
|T5–6|18.90, 19.18|5.3|4.6–6.3|
|T9–10|24.32, 24.55, 24.75|5.8|5.0–6.6|
|T11–12|27.85, 28.10, 28.35|5.3|4.9–6.1|
|T12–13|30.85, 31.15, 31.36|5.1|4.4–5.8|
|T14–15|33.85, 34.00, 34.15, 34.55|5.4|4.7–6.2|

The ranges show the 5th and 95th percentiles of 2,000 sensitivity trials, seed 94. Use uniform perturbations, focal 360–550 review px around nominal 450, radial factor 1 + k times squared radius in half-width units with k from 0–0.2 around nominal 0.08. Sample either rear anchor and either paint frame, vary scale ±5%, clear and bumper spans ±16 and ±6 px, rail picks ±2 px, effective roll slope ±0.04 and fitted slope ±0.015. These are analyst-selected scenarios. They cannot bound systematic bias from helmet movement, stabilisation, rail curvature, apparent changes of depth, paint spacing, variant or changes of era. They carry no statistical confidence level.

The same red run on the left at 33.85 and 34.00 projects to 4.87 and 4.37 m along the rail. This is a short local feature, not a ruler for the entire straight. A 0.5 m repeat discrepancy and the 0.46 m cross-view pit discrepancy preclude precise edge tracing. T9–10 is the best candidate for a wider section. T12–13 estimates vary from 4.60 to 5.22 m as the kart turns. Avoid extending individual widths into unseen apexes. T1–3, T4 and T6–9 lack dependable paired straight edges in this study. No whole-lap distance, pit geometry or radius inferred from time. Keep the provisional 5 m road and historical 320 m constraint pending independent scale. A measured stripe span rescales every conditional estimate by measured span / 5.1665. A second known dimension along the T5–6 wall would test longitudinal distortion.
