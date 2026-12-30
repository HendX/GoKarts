# Drift City · Elizabeth South

## Playing the onboard study · 0.40.9

Select **Race → Circuits → Australia → Drift City · Onboard study**. The recorded order replaces the conflicting prototype under a separate save identity. It remains a partial reconstruction. The real racing surface, deck registration, licence for any redistribution of reference media and the operation of the bay remain unresolved. The game contains no source video.

[Study geometry](../Circuits/drift-study.csv) · [Driving guide](../../Sources/RacingCore/DriftStudy.swift) · [Retired routes](retired-drift-routes.csv) · [Retired corner sequence](retired-drift-sequences.csv)

The game joins the two stripe observations, smooths the relative plan and samples a closed road at about 0.4 m intervals. Scale uses 1.75 m per relative unit from the approximate operator length. Smoothing and adding grades leave a 171.91 m model. The 5.75 m constant ribbon, 3.2 m rise, grade, supporting structure and grid are simulation assumptions. Six coaching zones split the photographed path for practice. These do not establish an official turn count. The driving line already contains a cut toward the shutters. Fairing that line once keeps the petrol benchmark clear of the rail. No bay, pit or opposite direction has been added.

## Estimated route from the onboard video · 30 December 2026

[Interactive lap viewer](drift-viewer.html) · [Large map](drift-map.png) · [Relative coordinates](drift-path.csv) · [Seven motion estimates](drift-fit.json)

![The two levels, with approximate ramp zones](drift-map.svg)

Follow the arrows from the chequered stripe. The camera turns right at the shutter wall and climbs. The upper right bend feeds a long section beside the ribbed wall, then another right around the open inside rail. On the way down the camera turns left beneath the deck and comes back right. The view below the deck runs close to the upper bend in plan. The spacing of those lines is particularly uncertain.

**Partial reconstruction of camera travel.** The line follows one driver's motion, including any drift and head movement. It does not define the centre of the track. Neither edge, exact overlap, actual lane widths, grade, deck height, compass direction, timing equipment nor bay operation can be determined reliably here. The coloured line weights have no physical meaning. The map uses no geometry from the old prototype. The offline game adaptation is described below.

Open the HTML locally. Use Play or scrub without the video. Choose **Attach the local MP4** to pair the map with the original file, then select a landmark and switch laps to compare views. The browser checks byte length, dimensions and duration. The offline solver also checks SHA-256. The viewer embeds, stores and uploads no footage. Highlighted points are triangulated image corners near yellow or turquoise pixels. Other coloured objects and bad depth estimates survive the filter. They are not surveyed edges.

### What repeats and what drifts

All seven solves use different windows of the **same** recording. The three fit laps define the mean. The other four do not influence that shape. Each pass is normalised separately to 100 horizontal travel units, starting and ending at similar views on approach to the stripe. These are camera landmarks, not transponder times. Fit a single proper rotation and translation per trace across the whole lap. Compare at 101 equal arc stations including both endpoints. No reflections, per-bend warps, forced final segment or scaling to the advertised length.

|Source seconds at matched views|Use|Free gap|Tied gap|Tied median px|Plan RMS|Max offset|Station of max|
|---|---|---:|---:|---:|---:|---:|---:|
|18.80–39.35|fit|6.725|0.096|1.537|0.677|1.369|80|
|203.50–221.65|fit|7.235|0.104|1.509|0.769|1.054|6|
|380.80–398.05|fit|3.186|0.053|1.579|1.005|2.146|78|
|57.65–75.95|check|4.689|0.065|1.477|0.832|1.362|85|
|112.50–130.95|check|4.336|0.089|1.503|1.263|2.227|86|
|257.35–275.05|check|4.044|0.067|1.584|1.033|1.771|78|
|415.35–432.90|check|5.027|0.075|1.556|0.869|1.451|72|

Gap is the horizontal separation between the two matched views. The large free gaps indicate drift. The much smaller tied gaps depend on an explicit constraint and cannot verify closure. Pixel residuals are approximate local reprojection errors at 864 × 486. RMS and maximum compare each tied path with the three-lap mean in relative plan units. Differences include line choice, head motion, errors in relative speed and lens modelling. The largest discrepancies on check laps fall between stations 72 and 86, around the descent and covered return.

The six [image matches](drift-matches.csv) between the stripe views were excluded from pose constraints. Interpolating their timestamps on the seven recovered paths locates the shutter view at stations 7.6–9.7, climb 18.1–21.0, high wall 36.9–40.4, chevrons 55.1–58.7, covered approach 77.1–80.7 and bay approach 94.0–95.2. These ranges locate the camera when a template matched. They do not locate the objects themselves.

**Sensitivity matters more than lap spread.** After initialisation the objective penalises very different frame-to-frame travel distances with weight 400. Repeating the three fit solves with weight 40 changed the paths by 4.33, 3.35 and 2.70 RMS units against their own defaults. At weight 1600 the changes were 0.23, 0.47 and 0.45. The largest displacement was 7.17 units near the lower transition on the second fit. This is sensitivity to one assumption, neither a confidence interval nor a distance in metres. A survey dimension alone would set scale without resolving local distortion. Independently placed features at both ends of the deck are particularly valuable.

### Reproduction

Track high-contrast image corners at 60 Hz on a three-level pyramid with forward and backward optical flow. Mask the lower centre to limit kart features. Use tracks spanning at least three 9-frame keyframes for the sparse fit. Initialise ray projection and camera motion on the first window using robust epipolar residuals. A seven-parameter effective lens permits radial and directional stretch. It is not a physical lens calibration. Refine intrinsics, rotations, translations and feature points by robust bundle adjustment for each window, starting from the same lens every time. Penalise abrupt changes of camera motion. Solve once freely and again with a soft pose constraint between repeated stripe views.

Estimate a common horizontal frame allowing two levels. The rise and descent intervals are approximate visual judgements from the wall, rail, glazing and beam views around 16–27% and 70–80% of each filmed interval. Use approximate stations 16–26 and 70–80 for the diagram. Raw relative z drifts even across the floor and must not become an elevation profile. Keep the sample station attached to each candidate point as the observation station, not height. Coordinates and residuals retain extra digits for reproducibility only.

The movie is needed only to repeat the motion solves. Tested using Python 3.12 with NumPy, SciPy, FFmpeg and a C++17 compiler. Use a fresh working directory and compare before accepting any change. The last two checks use the archived results without the video.

```sh
work=$(mktemp -d)
tools=Tools/Validation/DriftCity
export VECLIB_MAXIMUM_THREADS=1
python3 -B "$tools/reconstruct.py" "$MOVIE" "$work"
python3 -B "$tools/sensitivity.py" "$MOVIE" "$work"
python3 -B "$tools/export.py" "$work" "$work"
python3 -B "$tools/render.py" "$work"
rsvg-convert "$work/drift-map.svg" -w 1920 -o "$work/drift-map.png"
diff -u Validation/Rentals/drift-path.csv "$work/drift-path.csv"
python3 -B Tools/Validation/test_research.py
node "$tools/test_viewer.cjs"
```

For private comparison only, run the following command with the original local file. The marker follows the first pass. The coloured path is the three-pass mean. Small offsets between the two are expected. Keep this silent derivative out of the game, public distribution and research archive.

```sh
python3 -B Tools/Validation/DriftCity/preview.py "$MOVIE" ".build/Drift City comparison.mp4"
```

## Model comparison

**Recorded loop, rejected simulation.** The first turn from the chequered stripe goes right towards the climb. The offline model goes left and then right before its ramp. The filmed kart runs left under the deck and bends back right towards the stripe. The model runs straight under a narrow bridge. This rules out using that geometry for the recorded configuration. Neither flipping the map nor reversing it fixes these relationships.

![Travel order and three sets of video times](drift-order.svg)

## Source and scope

Reviewed 29 December 2026. The player supplied [qA35SE1ghsw](https://www.youtube.com/watch?v=qA35SE1ghsw) and the corresponding local MP4. The [source register](../Circuits/evidence.json) identifies the exact encode by filename and SHA-256. Inspection used the local 1920 × 1080 video at 60 fps, starting at zero. The upload carries a Full Send Racing watermark. The recording date and official configuration name remain unknown. No video frames are distributed.

The player identification, file title, views of the kart bay and multi-level hall are consistent with the [operator description](https://driftcity.com.au/karting/). The [operator FAQ](https://driftcity.com.au/go-karting-faqs/) gives approximate length and width. Both pages share one operator and neither supplies a registered plan. Searches for an installer drawing, a plan under the Flip Out name and public planning material for 180 Philip Highway yielded no usable floor plan. Repeated publicity adds no independent route evidence. No basis for claiming a particular direction is used today, a reverse route, or a fixed corner count.

Read left and right from the lane edges and fixed landmarks, allowing for head turns and sliding. Partly visible lettering on the yellow kart panel around 00:31.3 and 00:33.0 reads in the usual orientation after rotation. That supports the handedness more than an added watermark can. No independent world bearing or physical camera calibration.

## Observations versus the old model

|Filmed position|Observation|What breaks in the simulation|
|---|---|---|
|[00:18–00:22](https://youtu.be/qA35SE1ghsw?t=18)|Stripe, paired shutters, a right around the dividing nose, then immediately up the wall side.|[Model T1](drift-landmarks.csv) is left at 25.83 model metres. It adds a right before its climb. The simulated reverse also starts left.|
|[00:22–00:29](https://youtu.be/qA35SE1ghsw?t=22)|Dark wall on left. Climb towards glazing, turn right near the crest, then follow a ribbed wall with an open right rail.|Model T3 and T4 turn left on the climb.|
|[00:29–00:35](https://youtu.be/qA35SE1ghsw?t=29)|Right arc around rail and tall column at illuminated chevrons. Pass ring lights and turn towards the windows. Descend towards the lime fascia.|Cannot locate the model's single crossing on the upper route. Do not split the wrap into official turns or assume the deck height of 3.2 m.|
|[00:35–00:39](https://youtu.be/qA35SE1ghsw?t=35)|Left beneath multiple beams, with padded turquoise posts inside and windows outside. Turn right to return to the stripe.|Model T7 is a right before a straight underpass. A single point crossing fails to account for the covered left.|
|[00:17–00:19](https://youtu.be/qA35SE1ghsw?t=17), [03:40](https://youtu.be/qA35SE1ghsw?t=220), [06:37](https://youtu.be/qA35SE1ghsw?t=397)|Opening on the left by a row of karts at the orange viewing area. Yellow and turquoise barriers separate the karts from the stripe.|No observed traversal of that opening. Entry, exit, gate operation, sensor and starting grid are unverified. Do not transfer the generated service path.|

The [old model video](../../dist/Drift%20City%20Review/Drift%20City%20model.mp4) is an explicitly fictional simulation with its own clock. Compare the filmed first right with model 00:02.75 and the covered left with model 00:18.04. These are structural comparisons. No frame-to-frame spatial registration or lap-time comparison.

## Repeated observations

* Reviewed frame sequences across 00:18.8–00:39.4, 03:23.5–03:41.7 and 06:20.8–06:38.1, plus individual frames from each return. The roller doors, rail, fascia, column and window changes recur in order. The clip begins partway through a circuit. Its last partial traversal cuts to an end card at 08:03.45.
* Checked for large discontinuities with adjacent 60 Hz frames downsampled to 64 × 36 grayscale. Mean absolute pixel change peaked at 9.9, 11.9 and 11.4 on an 8-bit scale in these windows, compared with 72.8 on the cut to the end card. No obvious internal jump in the three windows. This cannot exclude a matched edit.
* [All repeat views](drift-matches.csv) are in source seconds. The [offline matcher](../../Tools/Validation/drift_video.py) takes every sixth frame of this specific encode. For the upper 840 rows reduced to 48 × 21 luma samples, it averages absolute differences at the centre and ±0.3 s with weights 2:1:1. The first traversal supplies templates. The stripe threshold of 33 luma steps was selected on this clip to exclude similar high-deck views. Keep the best match within 2.5 s. There is no assumed lap count.
* Found 26 stripe approaches from 18.8 to 467.7 s. For each adjacent pair the six other templates independently search the full interval. All 25 intervals, including the template pass, had the same ordering. Inspected all seven sets of landmark thumbnails and the final stripe. The opening template locates the approach to the gap. Exact visibility differs by pass. A low residual indicates a similar view only. The first row matches itself by construction. None of these are independent survey controls, official lap times or automatic turn classifications.

To repeat with the original encode and FFmpeg, set MOVIE to the local file path. Inspect any discrepancy before updating the register. The normal build and checks require no video.

```sh
python3 -B Tools/Validation/drift_video.py "$MOVIE" > .build/drift-matches.csv
diff -u Validation/Rentals/drift-matches.csv .build/drift-matches.csv
```

## Reopening criteria

Keep authentication blocked. Preserve the study label. The covered arc, deck boundary and positions of the ramp ends need a common frame. A dated plan with both levels, or elevated views tying the shutters, shared columns and ramp ends together with one measured span, would constrain it. A separate bay traversal would resolve access. The free solves demonstrate drift. Check the effective lens, scale and level relationship against new evidence. Withhold independent control points before fitting a replacement. Never convert elapsed time into distance or stretch to the operator's approximate 175 m.
