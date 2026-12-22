# ScadBox for the Port Elliot hire kart

The curved yellow bumper and tapered red steering-column cover are easiest to see in the garage. Out on track, the high black backboard inside the silver hoop gives the hire fleet its distinctive rear view. The four-stroke at Port Elliot uses the new body in the garage, on the grid and in the pits. Its proportions are estimates fitted to the simulator's existing axles. Steering, tyre motion and driving physics still come from Apex. [Side-by-side views](../../dist/Port-Elliot-Kart-Comparison.png)

## What ScadBox could improve

| Priority | What happened on this kart | Suggested change |
| --- | --- | --- |
| 1. Game mesh export | The coloured OBJ contained 2,289 positions and 4,642 triangles. It had five diffuse colours, one object, and no normal, UV or smoothing-group records. Apex generated crease-aware normals and assigned different finishes to steel, plastic and paint. | Add a game-asset export preset with authored normals, named materials with roughness and metallic values, explicit units and axes, and optional named module groups or attachment points. A GLB export, or equivalent data in USDZ, could carry these together. The acceptance test is a smooth tubular hoop, crisp moulding edges and a dull plastic bumper after import at the correct scale. |
| 2. Decals and a triangle budget | Adding the “PORT ELLIOT PITS” lettering took the exported shell from 3,452 to 4,642 triangles. That is 1,190 extra triangles for a sticker. The existing cost report identified the name strip, but its timing describes a ScadBox render. | Let a designer mark text or an image as a surface decal. Bake it to a UV-mapped panel on game export. Have the MCP export report include final triangle counts and bytes per named part, before and after decal baking, against a caller-supplied budget. |
| 3. Workspace-aware folder grants | The MCP regarded MacSCAD as the active project while the kart lived in Racing. Its first folder-access request stopped before opening the picker, so a second chat confirmation was needed before the normal macOS grant. | Let the calling client supply its workspace root when starting an MCP session. Include the requested path and detected project in the access response. For a model inside that root, open the normal scoped folder picker on the first request and reuse the grant for the export beside it. |

The body-connectivity report caught four disconnected pieces in the first draft, including the rear guard and the column-cover assembly. The module names and locations made it possible to add the missing supports and verify one connected body. The final design passed the manifold check and all 15 parameter-sweep cases. The close-up camera also let us check that the lettering read correctly from behind the kart. These were the most useful existing tools for this job.

## In-game cost

Both variants ran in the same release executable. Each used the same Port Elliot starting grid, weather, lighting and chase camera, with the player in slot eight, seven other drivers and the parked fleet in the scene. The new version includes the photo-matched dished rims and omits the duplicated chassis rails. Each column reports the median of six runs, interleaved in original–new–new–original order. Each run discarded three warm-up frames per measurement, then sampled 101 vehicle builds and 31 complete software-rendered frames.

| Eight-kart chase view | Original | ScadBox |
| --- | ---: | ---: |
| Moving triangles across the grid | 171,712 | 176,848 |
| Static landscape triangles, including parked karts | 844,110 | 855,546 |
| CPU vehicle mesh assembly, median | 3.09 ms | 3.16 ms |
| CPU vehicle mesh assembly, 95th percentile | 3.18 ms | 3.32 ms |
| Full software-rendered frame, median | 77.49 ms | 80.82 ms |
| Full software-rendered frame, 95th percentile | 85.49 ms | 88.94 ms |

The packed body occupies 84,830 bytes. Apex decodes it once and reuses the mesh for all the hire karts. The full-scene figures cover Apex’s software fallback at 880 × 495. The process reported no Metal device, so GPU frame time and live display FPS are unmeasured.

## Files and reproduction

The editable model and coloured OBJ/MTL export live together. To revise the body, open the SCAD in ScadBox and export the assembled design to the same OBJ path. Running `./build.sh` bakes the mesh and packages it in the app. The two commands below capture the matching garage and chase views and repeat one timing run each from the repository root. [SCAD model](HireKart.scad) · [Coloured OBJ](HireKart.obj) · [Material file](HireKart.mtl) · [Mesh baker](../../Tools/BakeHireKart.py)

```sh
"dist/Apex Kart Lab.app/Contents/MacOS/Apex" --port-elliot-kart-review .build/review/original --original-body
"dist/Apex Kart Lab.app/Contents/MacOS/Apex" --port-elliot-kart-review .build/review/scadbox
```
