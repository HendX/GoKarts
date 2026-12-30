# Indoor venue review

Apex Kart Lab 0.38.1 (66) · Compared with the local 0.37.0 (64) renderer

[Open the driver-view comparison](dist/Indoor/index.html) and drag the divider. Start with P1’s first left, then the pit lane, the back straight and Warrington’s upper deck. The 21 pairs cover 12 venues. The before and after manifests match byte for byte. Both show the same electric kart at the same point, with the same camera, projection, lighting settings and surface state. The pit view is stationary.

## What changed the view most

| Priority | Observation from the original driver views | Implementation |
| --- | --- | --- |
| 1 | A single grey wall filled the view down several straights. P1’s pit windows showed no interior. | Open up the wall between structural bays. Recess a two-level pit building with an observation rail, control booth, briefing area, desk, helmet shelves and service shop. |
| 2 | Roof steel, lamps and the walls often looked unrelated. | Tie the roof sections together with chords, bracing and purlins. Run ducts, hangers, cable ladders and sprinkler branches alongside the structure. Fit high windows, ventilation and door systems into selected bays. |
| 3 | Continuous bands on the rails made distances hard to read. The upper decks faced bare cladding. | Add module boundaries, connections, fasteners, handle recesses, impact padding, mesh, gantries, number boards and graphics at the appropriate deck height. |
| 4 | Long stretches of floor had little evidence of use. | Carry slab joints through the track and adjoining spaces. Add sparse repairs, hairline cracking, debris and scuffs at the rails. Weight the rubber bands and paired brake streaks using the existing lap line and braking inputs. |
| 5 | Repeated shell details made unrelated venues hard to identify. | Give venues separate palettes, room placement, local graphics, landmark bays and elevated treatments. Check the full lap direction and pit paths for conflicts. |

The building work is visual. Existing timing gates, racing line, track width, pit routes, controllers, collision surfaces and vehicle dynamics remain in RacingCore. The game does not simulate walking through the rooms, operating workshop equipment or interacting with the spectators’ furniture. The existing live timing display and P1 running signals remain separate from the decorative room displays and start-light housings.

The updated views also show the cockpit correction in 0.38.1. The driver sits deeper in the seat and holds the elbows above the knees. The steering hub moved 35 mm forward and 38 mm up. The camera and pedal pivots are unchanged.

## Photographic review

The supplied [Hindmarsh onboard](https://www.youtube.com/watch?v=iJTRRbRw_NI&t=507s) and second local P1 session provided the main visual checks. On the grid, the low red and charcoal modules, upright spare tyres, fire reel and converging lines on the far wall give the approach its scale. The reference has less contrast in the tyre marks and more variation in individual objects than the game. At the return bend, the bundled covers now have fabric folds and restraints. At pit release the raised island retains the black and yellow edging and blue strip.

The [P1 venue](https://p1entertainment.com.au/go-karting/) and [Warrington venue](https://www.team-sport.co.uk/go-kart-tracks/warrington) provided additional operating context. The design treats spectator access and pit activity as distinct from the driving area. The rooms, signs, support spacing, graphics and service routes are artistic reconstructions. Exact building surveys and matching real photos for every bend were unavailable.

The first review showed wet-looking lamp reflections on dry concrete, an intrusive marshal stand at P1’s first turn and repeated sector numbers unrelated to timing. The final pass softened the concrete response, kept that apex clear and used venue graphics in place of invented sectors. The Fort Wayne stand moved back after a clearance test found a conflict with the pit lane. A final Wandsworth image caught the base slab piercing the low edge of a banked corner. Each deck floor now sits below its lowest sampled edge.

## Geometry and verification

Structural geometry is batched by construction order. The renderer shares repeated assets between placements, uses separate camera, mirror and shadow frusta, and rejects occluded instances behind the solid parts of P1’s pit wall. This last test is specific to the annex. There is no general GPU occlusion-query pass. Detailed prototypes have distance limits, with simplified distant models for major silhouettes. Performance, Balanced and Ultra scale these limits. Existing texture arrays, the baked lift and extinguisher meshes, and shared kart and fabric modelling utilities are reused.

[Geometry counts](dist/Indoor/After/geometry.csv) include the building and its fixtures. They exclude the original track mesh, vehicles, extra shadow and reflection passes and compositing. The figures use the Balanced camera frustum and distance limits. They count triangles before rasterisation, so they cannot be converted into frame times.

| Driver view | Full-detail triangles with repeated objects expanded | Triangles submitted to the camera | Visible placements |
| --- | ---: | ---: | ---: |
| P1 · first left | 262,550 | 37,550 | 91 of 783 |
| P1 · pit lane | 262,550 | 36,075 | 64 of 783 |
| Edmonton · 90 m | 1,161,458 | 89,743 | 148 of 3,799 |
| Warrington · upper deck | 905,257 | 203,671 | 328 of 2,994 |

The paired images were captured from the game with its offline rasteriser and shared material code at 1440 × 810. The Metal library compiled offline. This host reported no usable Metal device, so live temporal resolve, mirror sampling, GPU instancing, frame time and 4K performance still need verification on a Mac with Metal access.

The tests exercise repeatability, instance orientation, placement visibility, complementary detail ranges, map-camera roof removal, banked-floor clearance, and sampled track and pit corridors in both directions across all 14 indoor layouts. They sample geometry and placement origins. They do not certify every possible view or replace driving the layouts on hardware.

### Reproducing the captures

From the project root, the first command rebuilds the application. The following commands save a separate set of software renders or run the Metal timing and capture path on a supported Mac. The Metal run accepts an optional `--4k` flag.

```sh
./build.sh
"dist/Apex Kart Lab.app/Contents/MacOS/Apex" --indoor-review dist/IndoorCheck
"dist/Apex Kart Lab.app/Contents/MacOS/Apex" --indoor-review dist/IndoorMetal --gpu
```

The HTML template is in `Tools/IndoorReview.html`. Keep the `Before` and `After` folders alongside it. The original images are archived in the review ZIP.
