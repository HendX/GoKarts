# Focused production review

Keep other development on hold. Resume at the first open gate. The checks below use the game meshes and a fixed camera, with separate gates for real-time hardware and software rasterisation.

## A · Kart and onboard

- Match Hindmarsh at station 4 m with the same paint, clock and driver. Compare driver eye, body camera, chase, front, side, rear and wheel close-up. Keep the same camera and steering range. Look for detached parts, wheel or display clipping, occlusion of road, overstated bloom and unreadable units.
- Inspect a full lap in the four rim shapes, metric and imperial, day and night. Check moving highlights, edges, tyre rotation and contact. Compare frame times on physical hardware with the prior build.
- References include the local P1 onboard iJTRRbRw_NI near 5:10 (arched covers, vented side panels and open spoke construction), the supplied Holden Hill onboard (gauge enclosure and separate status lamps), [Sodi steering wheel](https://www.sodikart.com/en-gb/karts/features/ergonomy/f1-steering-wheel-52.html) and [Tony Kart 401T](https://www.usedkartshop.com/products/2025-tony-kart-401t-15-days-old). Visual references only. Artwork and geometry are original. The instrument pack is a game design, with no claim of exact fleet equipment.

## B · Driver and garments

- Inspect neutral, left and right lock, changes of direction and pedal reach. Maintain solved limb lengths, hand contact, seat and leg clearance across all supported seat positions. Look for collapsing elbows, detached thumbs, holes in fingers, moving cuff seams and rigid folds. Run DriverRigTests and RenderTests.
- Compare light and dark gloves at cockpit distance and in external shots. The selected glove and suit colours must stay independent on the cuff and forearm.

## C · Driver motion

- Inspect sequences of small corrections, full lock, corner approach and exit, side-by-side and passing, braking, throttle, kerbs and collisions. Use actual simulation inputs. Glances must be bounded, brief and smoothly released. Verify quiet solo running, no forced steering and no player camera effect. Confirm race results and telemetry against the baseline.
- Review motion at game speed on a display. A frame sequence alone cannot clear latency, aliasing or stutter.

## D · Garage

- Reach every part and reverse navigation. Exercise LB/RB, D-pad, A/B, rotate, touch drag, direct selection, locked previews, purchases and recovery. Preserve the selected class while inspecting other models. Make current, preview and equipped states unambiguous. Check compact landscape, desktop and TV dimensions. Record selection through application and return.
- Use actual game geometry. Check framing and shade under rotation and transitions. Measure frame pacing while selecting repeatedly.

## E · Cosmetics

- Compare multiple wraps from cockpit, nose and tail. Exclude tyres, chassis, hardware and safety gear. Plate numbers must stay readable. Check different helmet silhouettes, visors and trim combinations, bundled looks and refund validation. Round-trip existing and new saved profiles.

## F · Integrated inspection

- Record a complete race with the equipped look, compare against the same inputs and camera before edits. Confirm restart, re-entry, frame pacing, controls and persistence. Keep platform readiness distinct from Mac software captures. Keep any untested conditions open.
- Tools/Validation/HeroReview.swift writes fixed views, a 10 Hz race sequence and a telemetry CSV with --race. Tools/Validation/StudioReview.swift covers garage sections, models and the timing tower. Outputs belong in the ignored build directory.

## Review notes

The first driver-eye pass showed a bright floating-looking flat dash, hidden steering boss, single-material wheel and square spoke ends. The supplied P1 footage has ventilated guards and more defined spoke construction. The new display wraps an octagonal shell around the boss, with a separate sealing lip, inset coated lens and fasteners. Two trial braces looked detached and were removed. The existing column support now has mounting plates. The cockpit mesh uses a filtered grip grain driven by wheel coordinates. The external wheel carries the back of the enclosure. The tyre changes leave the period wheel and Formula wheel alone.

The pre-change baseline in .build/arc/beforeHero contains a one-lap simulation at 60 updates per second, rendered every six updates. It completed in 32.322 s with four recorded contacts. The original full-screen front studio capture was outside the stage because the review harness used a moving kart station. Use the pre-change StudioReview front, and station zero in HeroReview going forward. Driver-eye and race comparisons retain their original station and inputs.

## Mac 1.0 (141) · review and remaining gates

A and B. Reviewed station 4, the 64-frame steering sweep, plus centre and both locks for Sport, Round, D-cut and Yoke. Thumb placement follows the grip profile. The darker cuff separates glove from sleeve. The wrist crosses the instrument at large lock and the digits rotate with the wheel. This remains a readability limit in very tight corners. The wheel view is clearer at neutral and through small corrections. The four shapes still share substantial hardware. Test leg clearance in motion at both seat limits, and verify the new grip material under Metal. Software rasterisation cannot validate that shader.

C. Rival yaw now follows both the traffic planner and the upcoming line, with a short lateral check on a new nearby overlap. High brake demand, tight turns, low speed and contact suppress the check. Angular speed is limited to 2.7 rad/s. The torso shares a small fraction of the turn, and impacts trigger a decaying pitch and roll response. The hand targets and player camera have no gaze input. At frames 68–72 of the isolated first rival, yaw changes from +0.12 through −0.25 to −0.13 radians as steering remains negative. The change is easiest to read on the centre stripe. The 10 Hz capture cannot establish high frequency smoothness. No AI mistake penalty was added.

D. Six groups, 19 parts. Reviewed 568 × 320, 1000 × 700 and 1194 × 834 offscreen surfaces. Five helmet parts now fit one row so Graphics cannot skip over a full-width Shell row. The check badge denotes the equipped option. Border and eye distinguish the current preview. StudioReview --journey records 23 discrete interaction states including cancellation, selection, rotation and save intent. This is a command sequence, not gamepad hardware or a real-time screen recording. Check tvOS focus and purchases separately.

E. Four editable kits under Suit → Team kits pair helmet, visor, glove, suit, body, wrap and finish. They retain name, number, decals, plate, underglow and steering wheel. Reviewed the nose, tail, helmet and driver camera for Reef, Ember, Wattle and Midnight. Each passed the normal validation rules at zero unlocks and survived JSON round-trip and Quick Race restart. Wearable variants share the same neck and visor mount. The silhouette differences are subtle from a distance. Inspect full-lock neck/seat clearance, wrap seams on the other rental models, fine decal edges and night reflections on the actual device.

F. Reproduce with the release test objects via Tools/Validation/run.sh and HeroReview with --kits, --sweep, --rims, --attention or --race in separate output directories. StudioReview --journey renders the menu actions and --offscreen renders the individual pages. The race sequence samples a 60 Hz pilot every six updates. The first baseline randomised the field and diverged at contact, so only the initial fixed views are directly comparable. Later captures restart with seed 141. The rival sequence reconstructs an isolated front view using race telemetry. The cockpit sequence uses the simulated race scene without UI or audio. Contact frames 96 and 238 involve traffic. A dedicated visual kerb and isolated wall-strike sequence remains open.

The four rim captures recorded 120 warm CPU samples per shape with a reused staging mesh. Median 0.70–0.72 ms, p95 0.77–0.92 ms, 125574–127734 vertices for the driver-view vehicle. These are mesh generation costs on this host during parallel review work. GPU cost, full frame time, thermal performance, controller latency, store restoration and physical platform behaviour remain unverified. Resume at the first outstanding A gate. No new ScadBox problem was established.

## Mac 1.0 (142) · fixed instruments and personal equipment

A. The display now sits on a stationary spindle ahead of the rotating web. Round has three arms, D-cut has a wide lower fork, Yoke has two pairs of lateral webs and Sport retains split spokes. DriverRigTests compares the emitted digit vertices across four wheels and five steering inputs with identical speed and time. Reviewed three poses per wheel. At full lock the high forearm can still obscure part of the display. Do not move the hands off the rim to resolve that. Prefer the existing HUD as a backup. A warm software mesh run returned 0.68–0.74 ms median by shape. Live Metal shading, device frame time, night glare, imperial units and sustained driving remain open.

B and C. HeroReview --reach sweeps both RT8 seat stops with opposite pedal and steering inputs. The 96-frame side sequence shows the shoulder reach and hands following the wheel. The sidepod obscures part of the legs so this does not prove clearance at all pedal positions. --contacts records separate one-second sequences at 30 Hz. Hindmarsh registered one wall impact. Monarto A registered kerb contact up to 0.753 and no wall impact. These are simulated inputs and game camera renders. No live haptic result is implied.

D and E. The 21 Garage parts now include Suit → Design and Gloves → Style. Four sleeve and torso layouts follow the solved garment surfaces. Four glove styles change the gauntlet, hand and finger panels. Existing saves default to Club and Race. Team kits include the new channels. Helmet intake and extraction lips follow shell contours. Glove and wheel inspection uses the driver camera. X or Steer cycles right, centre, left, centre without touching the race controls or external orbit. Dragging provides temporary steering. Compare the 25 state snapshots from StudioReview --journey --gear with HeroReview --kits. Inspect in motion with a physical pad, including interrupted rotation, drag release and returning to the same part. The rotating web can pass close to the stationary casing. Check visual clearance on hardware.

F. HeroReview --trace uses seed 141 and the full one-lap pilot. Its 354 sampled records were byte identical to the previous seeded cockpit run. No new ScadBox finding. Remaining priority is live hardware and driver-eye inspection at both locks. Keep commercial and platform validation separate.

## Build 143 · Art and controller review

- Compare the crowded 142 Garage with StudioReview --journey. The parts overview and item grid now occupy separate screens. Check the draft values below part labels, locked preview return, category memory, item edge stops and the three-way exit prompt. On smaller screens the labels alone fit the grid.
- HeroReview --liveries renders Talon, Prism, Flash and Crest with Falcon, Halo, Comet and Rally. Review the matching centre seams and panel cuts from both ends. The two swept helmets clip ink against the existing shell triangles. The helmet camera turns short of the number hoop. Repeat on hardware with custom colours and all four shells.
- Rival shoulders follow corner direction independently of glances. Braking compresses the neck with damped release. Verify timing and readability in traffic at game speed. The animation has no input to the physics or driver-eye camera.

## Build 144 · Focused inspection, gates still open

- A. The old seam used a radial offset that missed the surface at the flat base and the grip shoulders. Derive stitches from the actual grip facets. Wheel → Binding controls the centre marker, piping, thread, dash registration strips and yoke collars. Narrower neutral stripe, alloy Round web and recessed end plugs. Review the two synchronised clips in .build/arc/rc144, old left and revised right. Full lock still puts the crossing forearm in front of the stationary dash at both RT8 seat stops. Avoid relocating hands to clear the screen. Assess the duration during live driving.
- B. Hand targets now follow the rim section at palm height. The 103,896 sample sweep spans four rims, both sides, three seat settings, three braking and three lateral loads. Largest adjacent step 3.31 mm or less, elbow 106.1–147.8°, wrist bend 14.57° max. Review reach and seat clips together. Leg clearance inside the bodywork still needs live inspection.
- C. A measured wall strike now feeds a two-rate neck response. The isolated replay rises over frames 26–28 and settles without a camera change. Check side impacts in motion on hardware.
- D. Category tabs remain available when browsing. LB/RB restores the prior draft before changing group. Returning to the starting colour no longer overwrites implicit defaults. Inspect the 24-state binding route, including a team kit, a camera rotation, steering, an independent trim edit and Equip.
- E. Squall, Iron, Surge and Mallee coordinate helmet, vinyl, tailoring, glove panels and binding. Eight editable kits in total. Inspect the new raised visor, curved cheek edges, gasket and tear-off pins on all four shell shapes. Check visor highlights and fine seams in Metal before sign-off.
- F. One-lap pilot, display units and steering sweeps recorded. Full-screen frame pacing and physical controller inspection are outstanding. No ScadBox operation or new reproducible limitation in this pass. Keep the wider programme on hold.

### Garage controls and rival posture · Mac review 145–146

- C · In the earlier fixed-camera pass the head looked towards a corner while the body mostly followed the wheel. Rivals now brace into sustained lateral load with a delayed neck response. Measured deceleration controls the braking nod. Same seat pivot, steering targets, race inputs and camera. Compare the two 5 s shots in `.build/arc/rc145/comparison.mp4`, original left. Watch the change of load around frame 90 and the release under braking. Inspect over-the-shoulder views and shoulder clearance in live traffic next.
- D · Both footer actions are reachable directly from the last row of previews. Up preserves the current item. The highlighted preview has a light keyline around the orange edge and the header names the part and value. The controller shortcuts appear alongside the actions. Check the 15-state pad recording and matched 24-state team kit and binding journeys. Playtest trigger changes while holding the stick and confirm the distinction between keeping a draft and equipping it.
- Evidence remains offscreen. The physical controller, live Metal lighting, frame pacing and full-lap visual gates remain open. No new ScadBox finding. Broader development stays on hold.

### Cockpit movement, paint and helmet review

- A/B/C · Compare the same three seconds of Hindmarsh traffic from the driver's seat. Check the outside forearm as load builds and both wrists as the driver releases the brake. The first reversal stress test showed a 25 mm elbow step when deceleration was removed in one tick. A delayed pitch response brought the peak just under 15 mm. The remaining peak occurred where the solver met the knee limit. Ease the resting arm away from this limit and apply the load response outside it. Continue to check the low hand against the dash at full lock. Driver loads are presentation state only. No additional camera shake.
- D/E · Inspect Kart → Wrap and Helmet → Graphics. Talon fans over the wheel guards, Prism breaks into two-tone facets, Flash changes direction at the guard and Crest opens out from the centre. For Falcon, Halo, Comet and Rally inspect the pin lines around the pivot, back and chin. The helmet picker opens on a side angle and samples the selected colours. The swatches are pattern guides, not full helmet projections. Existing design identifiers and saved selections are preserved.
- Review files in `.build/arc/rc147`. Compare `nose.png` and `shell.png` vertically, original on top. The cockpit comparison uses the original on the left. Verify fine trim shimmer, glove clearance and real-time response in Metal before sign-off. No ScadBox operation or new feedback in this pass.
