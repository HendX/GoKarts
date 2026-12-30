# Playtest evidence · 0.40.2 (79)

[Comparison viewer](../../dist/Playtest%20Review/index.html) · [Monarto](monartoA.svg) · [Robinson Park](park.svg) · [Driver replay](../../dist/Playtest%20Review/Monarto.mp4) · [Original feedback](../../PLAYTEST_FEEDBACK.md)

The comparison uses the in-game software rasteriser and production meshes, with matched camera transforms and weather. Driver replay uses 120 Hz simulation and 20 captured frames/s. Earlier and later builds share the vehicle trajectory. The footage compares builds 78 and 79 from left to right. Use quarter speed for the 1.65 s reversal. The review does not measure display latency, Metal frame time or device feel.

## From racing surface to grid

[Before](access-078.csv) · [After](access-079.csv) · [Unchanged timed routes](routes.csv)

Each heading error measures the absolute angle of a lane endpoint against the racing section at its projected station. Test the peak change between consecutive sampled lane segments separately. A static swept test uses a 0.68 m radius and 0.90 m half length. The centreline test includes all 73 configurations with a path. It excludes the gap between two independent branches. Six configurations have no path. The in-game grid test steers a driven kart from 16 m upstream back to 16 m downstream. It exercises all four Monarto configurations in both directions, then both links at Robinson Park. It checks contact, wrong-way state, timing invalidation, collisions and loss of brake hold. Service speed targets and timing rules are game choices.

|Measure|78|79|
|---|---:|---:|
|Largest Monarto endpoint error|35.19°|2.05°|
|Largest Monarto change between path steps|19.14°|3.57°|
|Robinson Park entry error|21.99°|1.06°|
|Robinson Park departure error|0.82°|0.15°|
|Robinson Park modelled road length excluding crew movement|112.33 m|74.44 m|

Monarto drawing coordinates use (280,513) + 0.25 × (image y − 1108, 548 − image x) from the 2330 × 2674 image. The nine cross-sections are separate picks from the same reference as the trace, with a 0.65 m RMS test bound. Robinson Park uses a 2738 × 2112 drawing. Two wall openings are indicated by approximate picks. Never draw a segment across the transfer. No reference photography is redistributed. These are consistency checks. See the [site assessment](../../CIRCUIT_ACCURACY.md) for confidence.

## Port Elliot

[Cross-sections from the game mesh](port-profile.csv) start 37 m east and 30 m north of the shed datum, eye 0.96 m above local grade. Paths follow the four geographic axes. Heights are relative to the shed. The mesh column removes the common 0.16 m anti-overlap offset. The previous field column is the clamped driving grid alone, excluding the former decorative hills. The reference column samples the same underlying fields used for the rebuild. It cannot measure real-world error.

North reached its maximum angle at the boundary on the first pass. Extending the mesh finds a 3.16° sightline 3,426 m from the camera. South peaks at 0.316° around 582 m, ahead of the shoreline. No sea was painted into the driving view. Western peak absolute mesh-to-field residual on the sampled profile beyond 900 m fell from 3.89 to 1.24 m after replacing the 96 m outer pitch with 48 m. The same comparison south is within 0.30 m. The mesh uses shared boundaries, without camera-dependent swaps. Only the selected transects have been measured.

The archived east and Mitre 10 photographs and local vV9bskyIeJQ frames from 46–82 s show open ground, distinct roofs, grouped trees and a legible horizon. The first rebuild removed too many trees. The corrected woodland mask and second dry-weather pass make the roofline more legible. The wide eye view still gives it less prominence than the photographs. Focal length and camera station differ. Northern street coverage stops much earlier than terrain coverage. No measured residential heights, comparable survey or exact historical skyline were available.

## Steering and driver

[Low vs Circuit](stick.csv) · [Earlier driver](steering-078.csv) · [Coupled column](steering-079.csv)

Low remains the default. Circuit is optional. At 22 m/s on the two-stroke, changing stick 95 → 100% adds 0.227° road steer with Circuit versus 0.339° with Low. At 80% the same change of profile increases lock from 1.45° to 1.68°. The opposite-demand crossing at this position takes one extra 120 Hz tick. Both full reversals reach centre at 100 ms. These are simulated intervals from settled inputs. The test also covers P1 electric and 2 m/s manoeuvring. It does not tell us which behaviour the player prefers.

The 193-row driver comparison includes braking, reversal and lateral load. Position columns are displacement from the initial kart-local pose in millimetres. The first 72 moving ticks reduce peak elbow displacement from 17.06 to 2.02 mm. The larger reversal reduces it from 127.92 to 13.23 mm. The full-lock reference pose sweep remains numerically identical. Real wheel travel, actual shoulder kinematics and repetitive driving comfort require human review.

## Reproduction

Run from the repository root. Use the release test build first to supply testable modules. The offline tools require macOS. AccessReview records all paths and renders the fixed views. The comparison script requires archived captures from both builds. The 78 baseline harness reads only the single path available then. For the earlier driver comparison it records the commanded handwheel angle. The CSVs preserve those results.

```sh
swift test -c release --disable-sandbox
bash Tools/Validation/run.sh AccessReview .build/access
bash Tools/Validation/run.sh DistrictReview .build/access
bash Tools/Validation/run.sh SteeringReview .build/arms
bash Tools/Validation/run.sh StickReview > .build/access/stick.csv
bash Tools/Validation/run.sh CircuitReview .build/circuits
python3 Tools/Validation/registry.py .build/circuits/routes.csv
bash Tools/Validation/run.sh MenuReview .build/pad --stick
bash Tools/Validation/run.sh MenuReview .build/finish --results small tv
python3 Tools/Validation/access_overlay.py .build/access-before .build/access .build/access
python3 Tools/Validation/playtest_gallery.py .build/access-before .build/access .build/access 'dist/Playtest Review'
```

For the regional bake, pass the wider local export and the same S36E138.hgt to `python3 -B Tools/BakeDistrict.py <wide.osm> <S36E138.hgt> Sources/Apex/Terrain`. The inputs used were the local CockleTrainSim reference copies under Maps/OpenStreetMap and Terrain. The root map.osm is the smaller foreground source. Keep the [OSM notice](../../Tools/Port-Elliot-Site-Notice.txt) with the derived data.
