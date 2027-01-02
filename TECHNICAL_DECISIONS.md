# Engineering decisions

## 192 · Independent scene inputs and private authoring

Built-in comparison accepts only scene documents and a layout ID and direction. Rental wall, deck, gearing and enclosure features and Formula street or coast frames drive shared builders. Preserve the survey basis for garage placement. The rental pilot times out on both Formula sources, so Studio and the comparison runner share a reduced-speed preview pilot there. Gameplay and the seven-rival benchmark keep normal pacing. See [profiles and gates](Tracks/README.md).

The [SDK](Tracks/SDK.md) exposes only fictional fillets. Studio drag edits derive from the original layout and commit as one validated operation. Keep timing anchors and authored labels stable. Record poses from the shared simulation before rendering offline so capture speed cannot change the drive.

## 191 · Reuse forward ribbons and authoring semantics

- Keep the other layout's forward ribbon for scenery. Resolve exchanges and offsets by layout ID, with no recursive circuit construction. Cache terrain registration once per installed layout. Preserve the arithmetic ordering for height samples.
- In qualifying without physical returns, allow one guide lap bounded to 25–120 seconds after the player finish. Preserve the ordinary race and physical return deadlines. Compare the old deadline as an intermediate state.
- Both pit editing and runtime access use SplitAccess in travel order. Persist only the original control points. Regenerate the lane after a validated gesture.
- The offline SDK reuses Studio, RacingCore, Apex and Optics. Substitute a relocatable resources bundle for the SwiftPM checkout fallback. Restrict private .emutrack revision 1 to an inline fictional fillet document with exact producer version and recomputed manifest. Content hashes detect differences. They grant no trust or rights.

## 190 · Bind behaviour to document components

Keep legacy venue classification at extraction and reference boundaries. The standalone scene.v10 compiler consumes grounds or warehouse data, with optional local terrain, garage and drive gearing. The site defines closed pit access independently of race start policy. Skip the general height transform only for identity axes, unit scale and a centred non-complex grid. Keep incomplete Studio strokes transient. A complete loop enters history only through successful shared compilation.

## 189 · Keep site registration distinct from the driving route

Share one immutable installation per compiled circuit. Scene v9 maps the common drawing and service road through each layout’s own frame. Keep the pit path, route markings and closures per layout. An empty road list must not trigger a legacy surface query. Compare against the previous engine before extending material or board signatures.

Studio derives every drag from the initial metre coordinates and viewport. Commit once on release. Retain the initial selection in history and restore invalid gestures. Authoring, CLI previews and gameplay trials share the compiler. Schema 1 is a limited fictional draft profile. Freeze Track Format 1.0 only after all production gates pass.

## 188 · Keep pit geometry separate from session eligibility

Use two plan-space paths where karts transfer across a staging area. Resolve travel order before sampling the return and constructing its stop. A combined polyline invents a road between aprons. Only session rules grant pit starts. Share compiled branches and tyre chains with the [Studio inspector](Tracks/README.md). Legacy reference lookup is restricted to explicit comparisons. Production stays on existing models pending the remaining gates.

## 187 · Painted aprons and active circuits

A closed deck stores a shared PitApron and has no lane, pit start or reverse grid. Keep the renderer and Studio on the same footprint, and take the access decision from Lap. Barrier material queries use the physical building coordinates and travel-relative side once. Keep site-wide scenery separate from layout measurements. Studio compiles the same validated document for the plan, driver view, trial and test drive. Fit plans to rails and landmarks as well as the racing line. Never approximate sampled bends with editable fillets.

## 186 · Fixture coordinates and drive classes

Keep each layout’s hall extent and luminaire grid together. The venue owns its palette. Resolve the display and covered approach against current travel, including after reversal. Use one petrol drive definition for stock and imported four-stroke karts. Require a valid class specification in scene.v6. Keep the earlier reader intact. Compare live state changes before substituting stored emitters.

## 185 · Scene features over venue identity

Select behaviour from installed scenery, geometry and session data. Retain legacy adapter predicates for the control and earlier document versions. Reject catalogue identities for scene.v5. Keep display labels independent of behaviour. Compare material-specific vertex streams and placed print UVs against an earlier host. Audit generated emitters before applying document replacements. Use a continuous race control against resumed candidates.

## 184 · Shared placement and race rules

Store site-space placements once and use the active layout and direction for turn-relative signals, closures and pit eligibility. Validate district overlap with local terrain. Keep a single implementation of geometry generation, qualifying and AI, with immutable extracted parameters on the comparison circuit. Test deliberate edits separately from exact comparisons. Retain v3 reading and the production catalogue until the remaining event context and asset dependencies have independent evidence.

## 183 · Physical comparison from a fresh circuit

The v3 [infrastructure profile](Tracks/README.md) shares version 2 sampled roads and packs physical inputs by site, layout and direction. Compile them in RacingCore without copying a control circuit. Keep the venue category in the comparison adapter explicit until scenery and event dependencies are removed. Respect renderer-provided terrain extensions in the local coordinate frame. Block partial documents from production.

## 182 · Component migration before production routing

Version 2 of [TrackDocument](Tracks/README.md) adds sampled road and emitter inputs. The shared compiler rejects attempts to load these partial documents as playable venues. Only validation tools can combine their output with a legacy control. Keep production routes intact until the catalogue, runtime and server are independent of those controls.

## 181 · Authored tracks

Use versioned JSON and RacingCore TrackDocument for new track work. Reuse Circuit construction and Lap. Keep Studio a developer host with transient editing state. [Profile boundaries and migration gates](Tracks/README.md) apply before any catalogue or server switch.

## 180 · Project layout and race setup

Physical parent groups keep target-specific synchronized folders at their true relative paths. The native project owns membership, including Bundle.swift on Mac and TV artwork only on KartTV. Preserve Brand, Terrain and Paddock as opaque bundle directories. The [Apple guide](Mobile/README.md) covers regeneration and checks. Keep renderer resource filenames stable across SwiftPM, Xcode, standalone and portable staging.

RaceSetupField selects the visible group. MobileSetup binds the same options for touch and remote. SetupValueFace renders Apple adjustments and PadNavigation keeps horizontal input on the active row. Custom defaults to race settings with Edit switching to qualifying, second grid, points and final. This UI choice stays out of saved race rules. MapRelief divides the same 192 stations at sector boundaries and draws upper bands last.

## 179 · Whole-file portable inputs and Apple build validation

Supersedes the source assembly notes in 178. Tools/Windows/shared.sh lists complete game and runtime inputs. Host parity, the scripted adapter and benchmarks compile directly. SwiftPM and the VM stage the same inputs byte-for-byte, checking basename collisions and removing obsolete Swift files from generated directories. The baked runtime builds a single RacingCore module. Guard imports there with BAKED_SCENE and keep simd imports conditional for the scalar path. Apple views consume MenuActions, MeetingCheckpoint, RaceOrder, DriverAttention, EngineVoice, DiffuseReturn and HindmarshGuide alongside the baked runtime. PaintCatalogue belongs to the scene writer and reader.

Lighting.h supplies layout-only and full GLSL inputs through the preprocessor. Type, literal and intrinsic translation still needs target shader compilation tests. Native Metal and CPU use the full header by default.

Mobile/native-check.sh selects the installed Metal toolchain per invocation using its identifier and parent directory. The default launcher failed to discover it here and the default Metal module cache was unwritable. Preserve normal Xcode settings and keep the restricted-host macro option opt-in. No signed archive or simulator boot is implied by this check.

## 178 · Build ownership and portability

- Sources/RacingCore holds simulation and routes. Foundation and conditional simd are sufficient here. Use planarUnit for track and racing-line directions to keep long qualifying sessions reproducible. Keep the one-tick acceptance threshold.
- Sources/Apex owns shared Swift presentation and session coordination. SideTraffic computes threats, SideWarnings draws them, MobileControls handles device policy. SoloRun forwards digital input through the same step on both paths. BAKED_SCENE omits live camera, recording and scene hooks for the portable adapter. Tools/Windows/shared.py now includes SoloRun and SideTraffic whole. Ten declaration slices still depend on source text. Extract cohesive files as those features change.
- KartMobile.xcodeproj holds direct references and virtual groups for three apps and three simulation libraries. SwiftPM remains the Mac playtest route. Mobile/cross-check.sh reads the project instead of a second Swift inventory. Generated review links belong only in ignored output. Keep TV artwork generation explicit until integrated into clean builds.
- Models and Tools/BakeHireKart.py feed runtime assets under Sources/Apex. Keep Scene.metal, shared lighting inputs and Optics distinct from backend translation and baked Tools/Windows/Scene output. TrialAdapter/bench.sh now compiles current sources against the supplied scene folder. Re-bake when content changes.
- OnlineRelay provides experimental transport. Authoritative server simulation, Android packaging, Vulkan and console backends remain unverified. Keep experimental modes gated.

## 155 · one configured distance, one session override

RaceFormat.session selects the current round length for Mac, Apple mobile and the portable runtime. Keep the configured race distance intact for saves and subsequent rounds. Use RaceMeeting.make, Rules.choices and Report for the schedule, editable rules and classification. The portable overlay owns raster placement and navigation bindings. It must never infer qualifying order from race position or calculate points from displayed ranks.

## 154 · Race Event continuity

Keep one local v1 checkpoint and reconstruct grids and scores through RaceMeeting.resume. Apple applies offline admission. The portable presenter accepts only packaged, supported daytime Sprint layouts. Preserve the existing storage key. The SwiftPM [portable runner](Tools/Validation/portable-package.sh) compiles the same generated gameplay sources in isolation from SwiftUI, Metal and Win32 for SDK testing. No second simulation or renderer. Evaluate Vulkan first against fixed Apple and portable reference frames once a target runtime is available.

## 1 · Physics Lab

Use the game's actual Drive step in both interactive tools and batch experiments. Distinguish measurements from inferred values. The old paired tyre model cannot expose measured independent tyre forces or rolling slip. Label allocations and unavailable channels. Use SI units internally. Keep developer tools away from normal user settings, records, networking and wheel motor output. Preserve original captures and hashes.

The test apron is a separate 100 m wide straight with a 14 m radius path controller. Its narrow companion is 8 m wide. Both are flat. Inputs are stored after the pilot but before Drive filtering. Replaying a recording fixes inputs across model revisions. Rerunning the skidpad controller instead evaluates closed-loop tracking. Exact replay applies within a build. CPU duration is excluded. Baseline inferred lateral and longitudinal force shares sum to axle values. Empty slip-ratio CSV cells are intentional.

## 2 · Vehicle

[Handling Behavior of Racing Karts](https://saemobilus.sae.org/papers/handling-behavior-racing-karts-2002-01-2179) identifies the rear longitudinal force difference in yaw equilibrium. This motivates a common axle speed with separate contact velocities. [Transient tyre equations](https://www.maplesoft.com/support/help/view.aspx?path=TireComponentLibrary%2FPacejka2012Tire) motivate distance-dependent force relaxation. These are model references. Kart-specific stiffness, inertia and steering parameters need field calibration.

Fixed time is accumulated separately for each Drive. Only complete ticks consume the command sampled for a call. The 80 ms digital brake test now checks the exact nine-tick response and an additional 4 ms to verify the retained fraction. The old variable slices could apply 9.6 ticks of pressure. Telemetry and replay use 120 Hz commands. Identical results for changing commands still require the same tick assignment.

Four-contact design assumptions include a 1.14 m track, 45 mm scrub radius, caster of 0.17 rad for rentals and 0.23 rad for sprints, 140 mm lateral relaxation length and a compliant diagonal load mode. Load is conserved and clipped to the support polygon. Free front wheels assume negligible spin inertia. Steering camber includes caster, with static toe on the sprint. A backward Euler solve balances rear shaft angular momentum against brake, drive and two longitudinal patch forces. Longitudinal stiffness grows sublinearly with load. These coefficients are provisional. We have no tyre rig, frame stiffness, torsion or wheel speed measurements. Phase 14 removed the initial low-speed rolling constraint from forward motion. Reverse still uses the existing manoeuvring approximation. The model has no vertical sprung mass simulation. The brake limit, motor curves, planar friction assumptions and commercial speed governor still need vehicle data.

Keep four-contact records separate and retain the incumbent vehicle equations for ranked and multiplayer sessions. Existing opponents and drills depend on the calibrated controller. The optional preview driver changes aim time, steering range, curvature gain and target speed. It is a controller sensitivity test only.

## 3 · Controls

Use the learned axis rest and polarity as the acquisition boundary. WheelResponse maps the resulting travel into calibrated controls independently of the physics clock. The wheel range is the total configured USB travel, default 900° as a display assumption only. The kart lock slider uses the inverse of the gain curve after dead zone. This preserves earlier profiles exactly without multiplying two sensitivity settings. The game never commands physical end stops. Direct pedals are independent of direct steering because the simulation also drives a Formula opponent and a laboratory pilot with direct steering. Keep the electric drive interlock downstream of the two measured pedals.

On experimental contacts, the front contact moments use caster trail plus 26 mm nominal pneumatic trail that rolls off with lateral slip, and opposite scrub radii for longitudinal force. Use the existing rate limiter, device limit and disarm logic. These are relative torques. They are not calibrated in Nm.

## 4 · Handling

The direct pedal tests isolated persistent understeer on the experimental model even when the feedback controller was absent. Combining separate saturated demands allowed a large differential drag moment while the rear pair was already cornering. Resolve the two normalised demands together with a smooth fourth-power saturation curve. This preserves direction as the tyre approaches its ellipse. Slip relaxation is applied before the force calculation. Brake sliding reduces peak longitudinal grip. Doubling the diagonal response per metre of caster displacement and lowering longitudinal stiffness increased inside-rear release. Rear lateral scale is 1.18. These are simulation estimates selected with P1 and laboratory experiments. Adding a separate 10% lateral drop after saturation made both P1 pilots hit barriers, so that variant was rejected. The circuit comparison is a holdout check and includes failures.

## 5 · Outdoor

The supplied 2738 × 2112 Nuriootpa aerial guides the southern road, verge planting and combed aggregate. Port Elliot photos show open grass, scattered white tyre barriers and sparse equipment. Keep the dry Barossa treatment away from Port Elliot. The Monarto kerb rut and 25 m and 50 m boards are interpretive details. Use the same track and width queries as the road. No imported assets, collision or physics changes.

## 6 · P1

Compared the grid and pit finishes to the supplied P1 onboard stills. Tape sits on the rub rail at the existing contact plane. Pit panel colours follow distance along each rail, independent of sampling in the bends. The chargers share a prototype with a plinth, status display, emergency stop, vent slots and paired leads. The three stands stay inside the fenced island. Their placement and some details are inferred. Original procedural meshes, no third-party content added.

## 7 · Mesh library

Kept reusable hall prototypes and existing rigid transforms. A simple two-mesh distance split already exists. Parked fleet detail now switches at 35 m, with wheel profiles at 16 sides, a tubular three-spoke wheel, contoured seat and crossed service frame. Repeated connector hardware uses one batch and separates metal, polymer and recessed surfaces. No external assets or licensing dependencies. Avoided duplicating the moving player's full vehicle mesh for each kart.

## 8 · Camera

The existing projection uses vertical cotangent. Retain the original kart eye at 0.922 m with a 35 mm deliberate lean range, and use an explicit vertical angle for display matching. Scale the downward target component with the inverse change in focal length so straight-ahead stays at the same image height on a level road. A real cockpit setup can use twice the arctangent of half the physical screen height divided by eye distance. Filtered load and kerb travel already exist in Motion. Keep them in the paused view, remove electric engine vibration, leave existing velocity shutter, chase damping and replay motion in place.

## 9 · Acoustics

Use the same perimeter, annex, height and grandstand allowances as the venue mesh. At each control update, ray-intersect side walls to set first-return times and attenuation. Smooth nearby changes and keep the existing 20 ms crossfade on large jumps. Send wall returns into four damped delay lines mixed with an orthogonal Hadamard transform. Compute decay per delay at course construction using an estimated effective absorption area and volume. No impulse responses or measured absorption were supplied. The synthetic reverberation and direct rival Doppler operate on game audio only. Music and system volume are untouched.

## 10 · Driving policy

Pro drivers hit Dock 12 walls at 130–142 m even while following the nominal line with offsets of 11 cm or less. A single target speed at a short lookahead missed linked bends. Use three successive guide samples to estimate local curvature at seven stations. Apply a lateral reserve to leave braking grip, compensate for an offset line, and work back from each curve speed using available braking distance after 150 ms. The existing traffic constraints can further reduce that target. All motion still goes through Drive. A trial of the same policy on long outdoor bends produced extra pair impacts in both dry and wet Nuriootpa races, so the new planner is confined to indoor karts.

## 11 · Contact effects

Estimate tyre dissipation from longitudinal slip times longitudinal force and lateral slip speed times lateral force. Apply thresholds for visible emissions, with a utilisation gate to avoid smoking at ordinary rolling resistance. Thresholds are visual calibration, not tread temperature predictions. Keep the original axle estimator for the production karts. Use the velocity vector of a sliding kart for sub-frame placement and drift, and the rival's own elevation and grade. Limit to 420 live sprites per viewport. Remote packets do not report slip, so they keep only weather spray.

## 12 · Race signals

One count from SprintRace drives the HUD and world meshes on either local display. The physical lenses are mounted on the existing start truss. Where a deck would intersect it the gantry remains absent. The race builds from one to three reds before lights out. The pit release countdown is a separate handover sequence. Both are intentionally preserved.

## 13 · Dynamic geometry

Retain the per-view CPU staging array across frames. Metal still copies on submission, so no staging memory can be overwritten while an asynchronous GPU read is pending. Keep snapshot meshes independent. Append each moving kart directly into the same buffer, reset coordinate transforms between karts and apply track elevation to only the appended subrange. Cache common ring samples and skip the identity power in the swept profiles. Compare the full byte stream in a multi-kart regression, including packed float texture coordinates where equality on numeric values is insufficient.

## 14 · Review and sign-off

The local event accumulates fractional ticks in double precision. The countdown consumes complete ticks before any are credited as green. Each rival sees the same field snapshot before the contact solve. Scoring and cooldown use the integer green tick count. Formula and online event timing are unchanged. A deterministic scenario requires identical commands at tick boundaries. Physical input arrival, changing lean and network delivery can still differ between displays.

For rendering between ticks, interpolate to a one-tick prediction computed on a temporary copy under held inputs. The copy runs the same static surface, throttle and barrier logic. It cannot write to the clock, lap history, driver aids, haptics or telemetry. The shared race fraction controls both local windows. Another vehicle's impending contact is unknown until the next simulation tick. Formula, online poses, lessons and autonomous cooldown use their existing presentation. The scene test measures sampled motion. It cannot measure the display queue.

The four-contact solver integrates forward and lateral velocity increments in the travel frame. Chassis yaw changes through tyre moments and physical impulses during forward driving. The bumper response solves a 2 × 2 effective mass system at the rounded support point. Stick if the tangential reaction fits a Coulomb cone. Otherwise solve normal closure again on the sliding boundary. Restitution is zero and the provisional friction coefficient is 0.25. Tests check separation, dissipation, friction limits and zero-grip yaw. No measured bumper properties were supplied.

The paired lab reuses identical control samples for both models. A path controller can amplify small discrepancies over many seconds so report open-loop separation separately from closed-loop circle error. Standard tyres are inferred axle allocations. The lab estimates rear longitudinal power from the two contact forces and their centre velocities, using the same 0.57 m half track as the solver. This excludes drivetrain losses and does not estimate battery draw.

## 0.39.1 · Electric transfer and sprint guide

* Preserve the benchmark controls, both speed scales, contact rules and standard vehicle. Only the experimental electric uses the new tyre response. Static front and rear coefficients now share 1.10 times the reference acceleration, close to the previous weighted 1.1008. The actual normal loads now carry pitch transfer into lateral force. Both axle slopes use 34 per radian with the original 3% rear bias. Raising only the front slope destabilised fast changes of direction at Edmonton. The steering trail now uses the patch's own demand.
* Reduce caster displacement sensitivity from 84 to 36 per metre on the heavy rental. This is an effective tyre and frame compliance estimate. Observed unloading and rapid yaw reversal on power motivated the change. There is no imposed yaw or steering correction.
* Lowering longitudinal stiffness globally cost launch distance and increased stopping distance. A constant soft response in turns also allowed excess axle speed. The revised small-slip slope scales with the square root of relative rear load and decreases with lateral usage. As kappa grows its weight shifts towards equal directional slopes using kappa squared divided by one plus kappa squared. The longitudinal demand is an odd increasing function at each solve. The same friction ellipse, axle residual and committed forces share that demand. These coefficients are hypotheses. Steering torque is normalised, the free fronts assume pure rolling and the rears share one measured simulated tread speed.
* The 502 m Robinson Park road is unchanged. Its former guide pinched the minimum three-sample radius to 2.72 m around station 318 m. Starting the existing distance-aware curvature solver from the road centre widened the radius to 6.84 m within the conservative 7 m corridor. Apply this to the two-stroke guide only. The wet guide still evaluates the regular alternatives.
* Compare the generic sprint against the supplied TaG 125 Light race time of 23.244 s with the existing 165 kg, 22 kW model. The independent dry planar estimate uses raw three-station curvature, actual segment distances, the limiter, full braking and the engine curve. It iterates a closed speed envelope through the stripe. Ignoring combined grip, gradients and driver response makes this an optimistic diagnostic. Higher lateral limits and other sprockets in the report are sensitivity cases only.

## 0.39.1 · Sprint traffic

The faster two-stroke path exposed the near-only steering preview at the end of the main straight. A driver forced off the line needs a braking plan for the lane that is actually available. Sample its arc in metres out to a stopping distance, reserving reaction time. For a potential pass, project closing motion in world coordinates as well as comparing progress along the track. For overlapping bodies project relative lateral speeds on the two local normals. Retain the side reservation until bumpers clear. Use the standard kart curve's linear lateral demand to ease rear brake pressure as slip increases. The preview horizons, pressure margin and residual pedal pressure are driver heuristics. No corrections to pose, grip, race clock or driver skill ranges.

Applied to two-strokes only. Extending the crossing constraint to indoor electric karts introduced new Dock wall strikes. A larger allowance based solely on the other driver's lateral speed caused a Monarto timeout. Restricting brake modulation to active passes did not solve the general problem. Keep the independent player script unchanged for paired comparisons. It anticipates a kart directly ahead but can cut across a kart beside it as it rejoins the guide. Treat this as a stress test.

## 0.39.1 · Opponent sound

One closest source caused the audible side, pitch and throttle of one kart to blend into those of another when their distance order changed. Reserve a voice per existing driver number, including all eight online seat indices. Transfer fixed-size parameters to the audio thread. Mix only live and fading voices, retain pitch and direction during release, and keep separate exhaust memories. Compute radial Doppler, equal-power stereo gains and attenuation on the game thread. Fall back to pose speed and heading for remote rivals without local dynamics.

HallAcoustics caches wall and raised pavement triangles using the track width, height and bank of the rendered roadway. Test the segment between estimated ear and engine positions in 3D before submitting the direct sound. An obstruction reduces level and stereo separation and filters high frequencies. Wall boundaries and upper floors are included. Windows, open doors, track furniture, outdoor occlusion and individual reflection paths per source are omitted. The 500 Hz cutoff, attenuation and source heights are estimates. The shared room receives the filtered sum.

## 0.39.1 · Rental transfer

Port Melbourne has two independent faults. The forward standard electric car runs out of room at 263.3 m with 0.43 m lateral error, and the second pilot hits at 307.7 m. Both also fail in reverse. Fit the existing electric guide a second time within a 0.30 m smaller lateral envelope after measuring the exit error. Keep both driver profiles, speed fractions, track and collision bodies fixed. The geometric refit does change the guide speed curve. A 0.15 m margin was insufficient in both directions and 0.20 m still failed the reverse standard run. At 0.25–0.50 m all eight combinations completed cleanly in the trial.

On four-contact petrol rentals the first driver pushes wide at 222 m even with extra clearance. Isolated longitudinal stiffness, lateral stiffness, static grip distribution and diagonal rate. Changing just the rear longitudinal response to use the same footprint and combined-slip rule as electric cleared 36 of 36 groups in place of 27. Retain the petrol vehicle's distinct lateral response, engine and chassis. Scope this to the ordinary four-stroke. RT8 and sprint remain separate controls.

## 0.39.1 · Outdoor starting equipment

The indoor and outdoor housings share the three physical lens meshes. Select the powered faces from the same lamp count as the HUD and grid release. Keep supports static, include the active faces in the reflection draw list and omit those faces at release. No additional timer, collision body or change to start procedure.

The temporary board is a design choice for Monarto, The Bend and Robinson Park. Preserve the historic Port Elliot reconstruction. Position the support behind the safety boundary on a straight, checking other track segments and the pit path. The first Robinson Park render exposed the distinction between nominal runoff and the further traced tyre wall. Intersect a lateral ray with the mapped tyre chains there and place the base centre another 1.85 m back. Aim the panel towards the drivers. Omit it if no candidate fits. Dimensions and appearance are estimates.

## 0.39.1 · Sprint exit experiment

Contact-free time alone misses excursions on open circuits. Record full-run sideslip, first excursion, first impact, maximum excess distance and lap-level road and impact flags. Use the kart centre against the local half-width and peak absolute sideslip below 0.25 rad as repeatable screening criteria. These are diagnostic conventions. They do not establish tyre-edge legality or a physical grip limit.

The speed controller can call for more torque as a slide reduces speed. Hold the driver line, steering, brake, speed target and physics fixed. For the separate metered pilot only, estimate lateral demand from the larger of rear slip times stiffness and the desired arc acceleration divided by available lateral acceleration. Cap pedal travel at 1.5 times the square root of the remaining squared friction-circle budget. This tests the contribution of throttle timing. The factor leaves full travel to about 75% lateral demand and is not calibrated to a measured engine map. The switch defaults off and is used only in SprintAudit. Preserve the unmodified drivers in the benchmark and existing regression reports.

## 0.39.1 · Sprint load transfer and driven axle

The first failure on Monarto A preceded the kerb. With the same throttle and rack commands, the more heavily loaded left rear reached 73% longitudinal slip while the kart was still on clean asphalt. Two effects in the sprint branch encouraged this. The solver computed individual wheel loads and then divided lateral capacity by each instantaneous axle fraction to restore most of the static balance. It also reduced longitudinal stiffness per unit load as the outside rear loaded up. This favoured the light inside tyre on a solid axle.

In the experimental two-stroke only, use the actual normal load and the existing sublinear sensitivity once. Preserve the static rear lateral coefficient and engine curve. Use the compliant driven contact law already exercised by the rentals. In isolation changing pitch response improved 21 to 48 dry groups, but lost one nominal group and worsened Nuriootpa. The matched combination passed all 32 nominal groups and 59 overall. The higher target is retained. No gain to friction, yaw term, speed target change or hidden pedal mapping was added. The measured trade-offs are recorded in the validation ledger.

Use two separate tests for recovery. CornerExit replays the original steering, gas and brake at 120 Hz from rest. It also repeats with five different ceilings on gas after tick 1049. The unmodified replay reproduced all 1,324 samples of station, speed, beta and yaw exactly on the original model. With a different response, the later countersteer in this recording may itself cause a spin. SprintAudit instead lets each pilot react to the changed car. Keep both to distinguish the response to a particular driver input from the ability to finish a lap. The wet matrix uses recommended rain tyres. Real tyre curves and steering effort are still unknown.

## 0.39.2 · Contact compliance and low-speed operation

* In the wet Robinson Park preview run, the inside rear was already at zero before the excursion. The outside rear delivered nearly all the drive force. The old steering gain of 108 per metre translated a small steering change into a large shift of load just as the kart came on power. Capping the pilot's throttle masked the symptom. Both original pilots, the recorded commands, the grip limits and the separate metered comparison remain intact.
* Sprint practice uses tyre springs and frame twist in series. [Parametric Multi-Body Analysis of Kart Dynamics](https://citeseerx.ist.psu.edu/document?doi=957d500e48185124de19d87c0762af6094afd52c&repid=rep1&type=pdf) gives reference rates of 75 and 100 kN/m at the front and rear and 164 N m per degree for the chassis. These values describe another kart. We retain the game's mass, 1.14 m track, caster and estimated scrub radius. For equal track widths, half the difference in vertical hub travel per newton is C = 1/kf + 1/kr + track²/(2K), with K in N m per radian. The jack fraction is spindle displacement / (C × loaded weight). Applying roll at the CG along a uniform torsion member gives the rear moment fraction (1/kf + frame compliance × rear static fraction)/C. With rigid rails the roll split tends to the spring-rate ratio. At the unilateral limit a negative normal load becomes zero and the remaining displacement appears at the free hub.
* This is quasi-static. The original transient filter and kerb impulse remain approximations. The grip, yaw and engine curves are unchanged. Alternative distributions of front and rear grip reduced circle error but destabilised the wet exits. No surrogate driver intervention or automatic brake release was introduced. Do not promote on scripted laps alone.
* For experimental forward driving the tyre mesh, controller rumble and axle-weighted surface reporting use the solver's actual right-side shares. Sprint hub clearance uses solved displacement. Interpolate both with the same presentation time as the chassis. Planned laps, reverse and the default model keep the original fallback.
* At rest the electric 17% pedal requested about 0.99 m/s² against about 1.04 m/s² of overrun loss. Fade electric overrun smoothly below 2 m/s towards rolling resistance at 0.015 g. Both numbers are estimates. The motor envelope and pedal maps are untouched. Zero-speed testing then exposed camber thrust on stationary tread. Scale it with rolling speed over the existing slip regularisation interval on all experimental karts.

## 0.39.2 · Trackside geometry and placement

* The P1 onboard stills show the profile of the tyre wall behind the retaining belt. The baked single tyre floated above the slab and was stretched to fill both rows. Use two open profiles resting on the slab with separate shoulders, beads, webbing and buckles. Three deterministic variants share the existing instance buffers. A lower-detail open stack retains the silhouette at distance. Keep floor instances separate from roof and wall fixtures so the map can hide the building and keep the safety barriers.
* The covered karts moved 0.7 m further into storage and the column guards have their own spacing. Exclude five intersecting stack locations. All 562 remaining belt sites are visual. Collision geometry and track layout stay unchanged.
* The supplied aerial of Robinson Park shows clumps along the boundaries and an open road beyond the grid. Do not add the default circular forest on this mapped site. Preserve mapped trees and use deterministic stands with a 6.2 m centreline clearance for new trunks and 3 m spacing from mapped and neighbouring stems. The branches, undergrowth and stands beyond the aerial crop are estimates. No external assets were added.
* Turn markers share a slanted bitmap alphabet. Compensate for the half-cell shift before mirroring the layout so the arrow tails clear both digits. This affects shared sign geometry only.

## 0.39.2 · Separating brake response from steering

* The laboratory forks the full sprint state at 8, 10 and 12 seconds of the 14 m increasing-speed test. Each approach records a one-second recovery command tape with the existing filtered controller requesting 9 m/s. Reuse the same steering and throttle commands and cap only the brake request before pedal processing. The direct path bypasses filtering of both pedals. The rack and the approach retain the original settings. These trials isolate pedal processing and pressure under a common driver command sequence. They do not predict what a human would do next.
* A stopped axle is an exact zero in the implicit shaft solve. The slip-based skid signal can exceed 90% while the axle is still turning. Report the two separately. The two lab curves use the same axis and start at the common pre-braking instant. Orange is the uncapped filtered replay and mint is the selected branch. Selecting another sample reads stored states.
* Do not make the cap a driver aid. Both input paths can slide before lockup. The open question is how much lateral support should remain during combined slip at these vertical loads. The sweep establishes a reproducible range for future calibration. It supplies no physical tyre data.

## 0.39.3 · Steering torque and cockpit menus

* Keep the production solver, steering, braking, rumble and controller profiles intact. The new **R3 column** output profile is opt-in. It leaves the saved ceiling and pulse direction alone. Classic remains available for an immediate comparison. The profile, gain and ceiling persist locally. Direction remains keyed to the physical steering binding. Switching profiles parks feedback before a new drive.
* [ColumnFeedback](Sources/RacingCore/ColumnFeedback.swift) takes left-positive local patch forces in N. Mechanical trail comes from the existing caster and tyre radius. Pneumatic trail contracts with combined demand. Longitudinal forces act through opposite scrub arms and a vertical-load difference contributes a jacking moment. Apply virtual work through the mean rack ratio to obtain a signed rim moment. Friction opposes motion. No synthetic centre spring. The [Stanford vehicle dynamics discussion](https://ddl.stanford.edu/sites/g/files/sbiybj25996/files/media/file/2012_thesis_bobier_a_phase_portrait_approach_to_vehicle_stabilization_and_envelope_control_0.pdf#page=109) informs the trail model. Contact length, friction, jacking and surface response are engineering estimates. Production contact loads are inferred from the axle model. The four-contact solver is still experimental.
* Use the [MOZA R3 specification](https://support.mozaracing.com/en/support/solutions/articles/70000668605-support-for-moza-r3-wheel-base) for a nominal 3.9 N·m reference. The force fraction is a bounded command. It cannot tell us actual motor torque. Separate the raw moment, 6 ms rolling filter, travel compensation, gain, smooth compression and slew ceiling. The first pass felt untestable remotely and predicted weak long-travel response. The revised map compensates progressively above 270° up to 2.5×, with a softer asymptote than the original tanh mapping. Neither the calibration nor the oscillation detector has been approved on physical hardware. Stationary and reverse output stay inhibited. Sustained rapid reversals suppress output until quiet.
* The macOS driver uses IOKit and a descriptor-checked subset of [USB HID](https://usb.org/hid) PID constant force on the supported USB R3 only. The project's captured 346E:0005 descriptor is a regression fixture. No new device IDs or global gain commands. A main-thread update can have one outstanding write and one replaceable pending sample. Commands expire at 50 ms. Zero, suspension, error and unbind cancel queued commands. The existing finite 70 ms effect remains the device-side fallback. Host cadence counts successful effect updates, not individual reports, firmware ticks or measured motor movement. A slow in-progress OS call cannot be preempted.
* Foreground layout scales in points independently of the camera. Preserve the full scene on wider displays, bound the reading area, recompose settings, size the garage from available height and keep a single Home action order. Use the existing native scrolling document. The developer capture substitutes a still list for the AppKit document. Live navigation is tested separately through NSHostingView. Animate entry opacity only. Retaining outgoing focus trees during a transition broke rapid returns. Honour Reduce Motion.

## 0.39.3 · Contested lanes and recovery

* [Traffic planning](Sources/Apex/RivalTraffic.swift) uses the component of each kart's velocity across its own section of road. On a bend, two drivers following parallel paths can have substantially different world velocities. The driver forecast to be behind eases off only when separation is shrinking and the projected gap is small. The 0.58 s preview is an empirical driver response interval. Neither vehicle gets extra grip. Formula behaviour is unchanged.
* Pure pursuit can accelerate toward a target behind the kart after a spin. Require both a rearward aim point and a wrong-way heading for the on-road slowdown. A target alone can cross the driver's shoulder on a tight bend. A separate [recovery sequence](Sources/Apex/RivalRecovery.swift) handles slow, sustained contact with a rearward target. Stop, release, check for approaching traffic behind, back up a short distance and drive away through the usual pedal and steering path. Do not reposition the kart.
* Keep the independent grid driver fixed when evaluating the rivals. Per-kart counts include barriers and can count both participants in a collision. Check the player slot separately, retain unsuccessful trials as regression cases and avoid track-specific tuning.

The new incident check groups by venue, conditions, skill, seed and driver. Classify by the simulation stage where the counter incremented, before or after resolving kart contacts. Nearby kart IDs describe proximity only. They do not assign blame. Reconcile against the independent results table and keep the table of scripted-player impacts visible even if the whole field improves.

## 0.39.4 · Control latency and driving setup

* **R3 command ownership.** On build 70 an outstanding write held the producer busy until a callback ran on the main thread. A newer opposite command could wait there while the old direction started. [WheelFeedback](Sources/Apex/WheelFeedback.swift) now drains a single replaceable pending request on the serial USB queue. Take the lock only for state transitions. No lock covers a USB call. Before play, recheck generation, sign and the 50 ms request deadline. Renew same-sign requests to avoid starving output when report sequences take longer than a game update. Pause, zero and unplug invalidate queued work. A report already inside IOHID cannot be withdrawn. The short effect duration, explicit pulse, limits and direction confirmation remain in force.
* **Interpretation.** Count gaps of at least one effect duration separately for consecutive nonzero producer requests and successful host returns. Pause and intentional zero break those chains. Keep rolling timing quantiles, direct reversal count and worst elapsed time. A direct reversal here has two consecutive nonzero writes with opposite signs. The near-limit statistic uses each command's own ceiling at submission. It flags low headroom even with a soft limiter. These are observations of host activity, with no motor encoder or torque measurement. The producer still runs on game updates.
* **Acquisition.** An R3-only HID listener can supply menu input with no steering binding. Outside USB driving it never restores axes or binds an effect. Require one unambiguous R3 or use the mapped steering device. Source selection remains independent of which device operates the menu. The gamepad keeps its previous curve, rumble, trigger handling and vehicle controls. Only its live test screen reserves the stick for feedback. An unfinished axis learn ends on Back or dismissal.
* **Adjustment.** Use a single focus stop for each numeric setting. Explicit edit mode keeps navigation distinct from changing a value. Pointer, directional repeat and accessibility controls share the same binding. [The plot](Sources/Apex/RigSetup.swift) samples the production response. Lock teaching uses the inverse of that response and saves gain without changing the base firmware. A one-sided angle shown on the graph corresponds to half the total lock setting. A gamepad steer target precedes the vehicle's time response.

## 0.39.4 · Racecraft

* The scripted driver and contact counters are unchanged. [Traffic planning](Sources/Apex/RivalTraffic.swift) checks the instant a converging neighbour enters lateral clearance as well as the end of the forecast. Use each kart's local road frame. The additional reduction in requested speed is bounded by the available braking over 350 ms with a minimum 200 ms response horizon. This is a tactical approximation for overlapping karts. It does not change collision geometry.
* At a contested sprint corner, pure pursuit can ask for further yaw even as the rear axle loses lateral authority. [The driver](Sources/Apex/RivalDriver.swift) blends out of pursuit towards the direction of travel at the front axle while releasing pedals. The blend depends on rear slip demand, body slip and opposing yaw, fades at low speed and hands large spins to existing recovery. An extra corrective steering angle gave slightly less excursion in the isolated manoeuvre but more field contacts. Brake release alone produced a non-finisher. Keep the simpler zero front-slip target. Constants here describe simulated driver behaviour, not measured tyre coefficients. Only 2-stroke rivals use it. Vehicle forces, grip, timing, player commands and the four-contact experiment are untouched.

## 0.39.4 · Boundaries and pit hardware

* [PitBarrier](Sources/Apex/PitBarrier.swift) splits complete modules along both physical P1 rail polylines. A shared mitre joins the recessed faces while the foremost contact edge stays on the physics line. The connector mesh already used in the hall is instanced at the module joints. This keeps the new hardware out of the unique mesh budget.
* [ParkBoundary](Sources/Apex/ParkBoundary.swift) follows the supplied 2738 × 2112 aerial frame and existing service road. The fence, shrubs and continuation beyond the crop are artistic approximations. Placement is constrained by the road, gate, pits and track. The low branches reuse the foliage material. No imported assets, extra colliders, changed track layouts, new post-processing or ScadBox changes.

### Electric recovery after a deflection

A reserve-seed breakdown exposed a different failure in the electric class. The driver could cross the hall with substantial body slip after yaw had already changed sign. For this kart, blend out pedal demand and point towards front-wheel travel as absolute body slip rises from 0.065 to 0.215 radians. Fade out the manoeuvre near a stop or a full spin. These thresholds come from the simulator trace. They are unverified as real vehicle limits. The sprint driver's earlier rear-axle cue stays separate. Compare rival wall counts as well as the total and the player's share, since aggregate counts hid a regression in the first candidate.

## 0.39.5 · Speed during a return to the line

* The two 0.39.4 Pro 100 strikes came after a sustained lateral excursion. At 16.05 s on wet Robinson Park, kart 1 was 5.36 m left of centre and still applying 99% throttle. The guide was at 0.01 m. The absence of large body slip at that instant explains why yaw recovery alone missed it.
* For electric and two-stroke rivals travelling forward, [RivalTraffic](Sources/Apex/RivalTraffic.swift) calculates the circular arc from the velocity tangent to the chosen target using twice the perpendicular displacement divided by squared range. A speed bound follows from available lateral acceleration divided by curvature, under a square root. Surface and fitted tyre grip enter once each. The driver blends this bound in over 1.7 to 2.9 m of guide error and caps its additional requested reduction at 7% of current speed each decision. This is a target for pedal control. It never sets vehicle speed. A lower following speed or stop remains binding. Side-by-side commands, spin recovery, Formula and the player path are unchanged.
* The blend and pedal allowance are driving heuristics for this simulator. Compared a fixed re-entry radius near the edge, a gentler return point, coasting toward the arc speed and allowing deceleration toward it. The respective three-lap per-driver contact totals were 857, 816, 809 and 805. The last option retained the original longest slow period across the 252 races and reduced the total most. The coasting version had fewer original-grid contacts. Preserve this exception in the review. The prototypes used the same player commands. The unmodified harness reproduced all four build 71 CSVs byte for byte.
* [Review](Tools/Validation/traffic_check.py) flags peak recorded speeds above 8 m/s in extra, reserve and challenge contacts and checks the original approach windows at 20 Hz. These are regression limits based on the observed incidents and have no real-world safety interpretation.

## 0.39.6 · Rim reversal and input capture

* The serial worker protects against a stale direction on USB. A separate earlier error survived in the column model. A symmetric slew limit could request the previous direction after the filtered tyre moment had reversed. Cancel the remaining old sign at neutral. Keep the original rise limit for building the next side, oscillation guard, filtering, gain, polarity check, expiry and maximum. Record releases separately from oscillation suppression. The model is still opt-in. No Classic, steering, tyre or thumbstick change.
* An R3 hat or button can press and release between display ticks. Preserve digital transitions separately from the continuously sampled steering and pedals. Ignore identical reports. Retain at most eight transitions and drop stale history after 160 ms. Mapping, disconnect, loss of focus and inactive routing discard buffered presses. The time bound is an interaction design choice, unrelated to the much shorter USB force command deadline.

### 0.39.6 · Driving access and timing

* Host diagnostics separate two routes through a steering reversal. A direct write changes direction without an intervening stop. The column model may also request neutral while unloading. Capture the last acknowledged direction and time the next opposite nonzero write from that neutral request. Require recent activity and the next submission within 100 ms. Exclude idle time, pause, reattachment and same-side resumptions. This second interval includes the game tick. Neither interval measures motor torque.
* Keep one room state for keyboard, paste and directional entry. Use the relay’s 32-symbol alphabet. Group twelve positions in fours, rebuild keypad focus on the completion transition and require confirmation. A pasted invitation still needs an explicit trust decision. The saved server changes only on successful origin validation and explicit confirmation. The key stays in memory. Editing the draft address clears the draft key. The game still uses the existing connection protocol.
* Group actions in a predictable vertical sequence on the left. Use the companion area for the next decision, then show the driver grid and actual circuit once connected. A first attempt that put the race actions on the opposite side and preferred Start changed the existing controller route. The hosted test caught it. Restore invite-first focus and the original route through setup. Keep the native configuration editors. Static previews cannot capture those two AppKit views.
* The CPU profile showed most measured preparation time inside the vehicle mesh. Reuse tube directions and transform the two shared rim positions once per sector. Keep the actual final angular sample, original cap ordering and local projection for material 12. Scope array writes to a single inout operation in tube and swept-shell batches. Avoid reordering faces or reprojecting normals. This leaves deformation, steering and material attributes intact.
* Beyond the measured sites, build continuous overlapping slopes with field boundaries, tapered shelter belts and separate coastal colours. The surrounding country is art direction. Preserve the mapped tree anchors, access road, sightlines through the gate, physics and barriers. P1 and other indoor club receptions share a sign built from the local course, check-in counter and one instanced full-face helmet mesh for shelves and returns. The briefing lights are instructions on a board, separate from live track state. No new third-party assets.

### 0.39.6 · Space for recovery

The dry Pro 107 encounter exposed a gap in constant-velocity prediction. The leading kart yawed after a touch, initially travelled away from the other lane, then recovered across it. The following driver accelerated into a gap that was closing. The new test records both trajectories, their road-relative headings, closing velocities in the follower’s frame, pedals and impacts from ticks 900–1440.

For sprint karts approaching a sliding kart ahead, project the other velocity onto its own lateral axis. When scrub exceeds both 1.6 m/s and 20% of speed, carry forward lateral separation and drift in each kart’s road frame for 0.65 s. Limit the possible lateral correction to the smaller of scrub times that window and half the available lateral acceleration times the squared window. For crossing paths or lanes within reach, remove a 0.30 s reaction distance and ask for a 1.2 s following interval in the remaining road. Apply this through the existing speed planner, braking, combined-slip and steering constraints. The thresholds are game heuristics. No seed, circuit, driver number, contact immunity or additional grip enters the planner. Parallel passing and modest slip still use ordinary planning. Keep the independent scripted driver unchanged. Pro 107 is now a regression case and no longer independent evidence.

### 0.39.7 · Seated posture and steering

The former pose passed the sleeve clearance test while retaining a high elbow pole and a severe angle between palm and forearm. The Port Elliot side and front photographs, local moving references (Port Elliot vV9bskyIeJQ, 5–95 seconds, and P1 iJTRRbRw_NI, 125–135 seconds) and [Steve Tillett’s seat guidance](https://www.internationalkarting.com.au/files/TILLETT_DATA/TILLETT_Seat_Positioning_Text_by_Steve_Tillett.pdf#page=4) informed the supported back, bent relaxed arms and reaching shoulder. The images and footage were qualitative references. No source pixels, footage or recordings were distributed. The joint coordinates are rig decisions, without calibrated anthropometric measurements.

Keep the pelvis with the bucket. Couple the rib cage to load transfer, the RT8 seat adjustment and the pushing shoulder. The head counter-rotates independently. Preserve pad, pedal and physical steering mappings and the full ±99° visual range. Connect the new tilted boss to the footwell through a joint. Tie fingers to a fixed point in wheel coordinates. A preliminary solve to the grip guides the palm axis, then the elbow plane is projected around the shoulder-to-wrist ray and the fixed 277/262 mm links are solved again with a 77 mm grip offset. The soft end of shoulder travel takes up reach before a straight-arm singularity. Roll the sleeve toward the cuff. The released-pedal thigh envelope constrains elbow swivel so pumping the pedal does not push the forearm around. A trial with a hard collision correction jumped by about 104 mm in one increment and was discarded. Shared driver construction covers gameplay, opponents and ghosts. The formula rig keeps its independent solve.

This remains one stylised skeleton. Clavicle motion is approximated by the moving socket, the fingers are posed and wrist deflection is a vector proxy. Camera-to-eye response and suit thickness need physical scale review. The tests sample a padded volume, not every surface triangle.

### 0.39.7 · Venue evidence, contact and lap planning

Use the existing venue master paths for variants, with a separate registry linking public claims to specific game layouts. Derive both site context and active route from the same plan frame. Preserve direction only within the chosen site. Show the scale of the regional estimate in the picker and avoid decimal metre precision. Keep shared asset geometry and game sectors separate from official timing claims. [Data and limitations](CIRCUIT_ACCURACY.md).

The previous generic corner mask could not represent simultaneous opposite-side strips or a bare apex. Compile pixel endpoint pairs into two bits per road segment at load. Geometry and wheel queries use those same intervals. Blend contact across an assumed 110 by 80 mm patch. Material overlap and height are different quantities. Sample the cross section used for the visible bevel for rise and disturbance. Keep the response specific to this mapped venue.

The dry diagnostic pilot was already outside the intended path entering the new exit band. Changing only contact blending made the exit worse. A moving average over 13 curvature samples suppresses short peaks. Retain that average for steering and the selected racing line, then constrain planned speed through the final linked pair by the larger absolute curvature within one sample on either side. This covers both axles around the station. End-of-lap controls carry through two apexes. Applying it everywhere lost pace and increased traffic impacts. A single last-corner correction still missed the wet reverse exit. Keep grip, user steering, entry conditions and audit thresholds unchanged. Reverse remains a test at Robinson Park.

### 0.39.7 · Force freshness and evidence limits

An effect allocation may span multiple command deliveries. The previous freshness predicate allowed a newer same-sign load to be preceded by a weaker queued load. After preparing the effect, check the single pending slot before applying. If superseded, leave the latest value in that slot for the next drain iteration. Same-direction updates that arrive once writing has started can still renew, avoiding starvation. Generation, direction, timeout and shutdown checks remain in force. This fixes one measured software delay without inferring wheel torque from HID acknowledgement or adding artificial centring. No new ScadBox issue arose from these native dynamic mesh, telemetry and mapping changes.

## 0.39.8 · 29 December 2026

### Solve the seated chain before the sleeves

The Port Elliot side views, local Monarto and P1 driving footage and [Davide Forè on fitting a kart](https://tkart.it/en/magazine/champion-advice/fore-tricks-perfect-driving-position) informed the relationship between pedals, seat, resting shoulders and steering. These are visual references. No occupant dimensions were measured from perspective imagery.

In kart-local metres the revised rig uses a pelvis in the bucket, hip centres below the spine pivot, a bilateral reach estimate at the chest, and each shoulder on a 165 mm collarbone arc. Use the farther hand with a smooth transition through centre. Half spacing at the pedal pivots changes from 356 to 245 mm. A rigid boot and a two-link leg meet each lever throughout its throw. The wheel centre moves 13 mm aft and 21 mm up. Grip centres remain 324 mm apart. The driver reaches for the actual animated grip points with 277 and 262 mm arm links plus a 77 mm wrist-to-grip segment. Steering inputs, steering ratio and road tyre angles remain independent of this visual pose.

The knee alone was an insufficient obstacle. A first closer stance gave a discontinuous swivel as the clearance test switched branches. Project the elbow and the proximal forearm against separate supporting planes. Bound the solution with the raised, released leg so pressing a pedal cannot kick a sleeve. Transport the rim basis toward the forearm with a shortest-arc rotation, unwrap relative to the steering angle and spread a bounded portion into the cuff. The hand loft follows the wrist-to-grip segment while the fingers stay on the rim. Steering, fore-aft load, lean and short chassis impulses share the same driver between cameras. This remains a fitted procedural skeleton with one adult size. A clearance proxy cannot establish mesh clearance at every joint.

### A shared building with clearance constraints

The Monarto onboard shows the support frame and covered open landings on the grid. The master plan places the building between the straight fence and pit lane, where a generic 4.4 m post spread overlaps the pavement. The undercroft uses narrower pairs, footings, longitudinal members and cross braces. The projecting floor carries sills and recessed glazing, fascia, rails and an approach stair. Retain the original plan datum and place this one structure in every route. The stair and its dimensions are estimates. Keep placement in the native mesh builder so the same plan transform can drive projection and clearance checks. The existing ScadBox report has no new reproducible finding in this work.

Registration residuals are internal consistency tests. Changing the shared scale before obtaining reliable control would move kerbs, walls, pit mouths and the driven line. Keep the conflict in the data and keep event evidence separate from route identity. See [site assessment](CIRCUIT_ACCURACY.md).

### Forward sight and adjacent traffic

Use the contact solver's half sizes for a separate predictive HUD test. Intersect the intervals of overlap on all four oriented box axes over the next 450 ms with 160 mm clearance. Limit candidates by track distance, relative position and level. Deduplicate by side and prioritise urgent traffic. Shape and position convey warning state without relying on colour. This is a constant-velocity, constant-heading estimate. Displayed network and second-player entries without drive state use forward times speed. Conceal cues in rear, overhead, chase and trackside cameras. No changes to contact impulses or driving policy.

### R3 command validity and setup interpretation

The last HID play call could return after a reversal or expiration. Recheck the existing freshness predicate after return and request zero plus stop straight away on failure. A blocked synchronous call cannot be interrupted by this test. The finite 70 ms device effect remains the independent timeout. Hardware support for that timeout needs physical verification. No raised safety cap or change to saved force calibration.

The off state and the saved limit serve different purposes. The tuning page reports the former until armed. Use a bounded 101-bin histogram of absolute completed nonzero host writes relative to their active cap. Show median and 95th percentile after 20 writes. Retain samples across pauses and clear them after settings changes, profile changes and fresh confirmation. Clock gaps and reversal timing remain in diagnostics. The histogram is write-weighted and does not infer physical output.

## 0.39.9 · 29 December 2026

### Driver fit through the steering range

The forward rental seat left the upper arms projecting sideways even in a straight line. Changing the elbow pole or moving the thigh avoidance plane alone transferred that problem to lock. One trial moved an elbow 50.5 mm between adjacent samples. Discarded it. The supplied side photograph and the local Port Elliot trackside and onboard footage informed the relationship between sleeve, steering column and knee. These are visual references for an adult pose, without calibrated camera intrinsics or anthropometric measurements.

* Solve the torso once from both hands. The seat still locates the pelvis, with the boot constrained to the pedal and heel tray. With spare reach on both sides the driver settles into the backrest. Smoothly release that rotation as the farther grip draws away. Compute the unequal shoulder travel about the two clavicle roots afterwards. This keeps the near shoulder from crowding the hand as the far arm extends. Keep the previous load and kerb inputs.
* Keep the tilted 324 mm grip circle, both fixed grasp points, 277 and 262 mm links and 77 mm wrist to grip distance. Bound the swing of the palm along an arc towards the forearm, then solve back from the resulting wrist. Retain the authored elbow direction, leg constraints and cuff roll. The yoke moves with the clavicles with falloff to the collar and spine. The dorsal glove panel follows the hand.
* Project the same joint solutions into the six preview cameras. Scrubbing paired frames with the skeleton over the sleeves distinguishes a mesh problem from an impossible target. Geometry checks cover a single adult at different seat settings. The shoulder padding, hold on the rim and actual comfort still require judgement.

### From input sample to R3 output

A sample could already be old before the existing dispatch timer started. Use one host uptime domain from the beginning of USB polling through queueing to the final HID write. Reject a late or out-of-order poll before submission, clear stale torque state, and include acquisition in the worker freshness budget of 50 ms. Separate poll, simulation, queue and write durations so a slow frame can be distinguished from a slow write. HID may return a cached value. This measures neither the firmware sample age nor shaft torque. Preserve R3 torque ceilings, steering processing and Xbox response pending a physical trace.

### Race setup

Use the preview as the spec sheet. Keep kart choice, tuning, distance, opponents and surface choices in stable columns with room for the selection tick. Reframe the preview for the actual pane. Show the selected tyres with an advisory when the weather changes. Retain manual choices. The primary action links back to the selected kart. Confirming a kart returns to the start action for a separate confirmation. This preserves a fast start without launching when the player intended to inspect another kart.

### Monarto masks and wheel response

Separate strip authoring from the tyre footprint model. Previously having a non-empty surveyed mask implicitly selected Robinson Park's 110 mm finite footprint. While applying the new strips that also changed Monarto contact timing. Keep Robinson Park on its own response and leave the earlier wheel-centre ramp at Monarto. Keep station-based physical contact, painted faces and reversed routes on one edge mask. Recorded endpoints are local model distances from the lap datum. Details and footage references are in [circuit accuracy](CIRCUIT_ACCURACY.md).

### Following a braking kart

At Monarto D, a wet Pro follower was shedding too little speed as another driver slowed during turn-in. A constant-velocity pass check could see a clearing lane even while the leader was scrubbing speed. A blanket slowing prediction made other fields unstable. The selected two-stroke driver checks the speed derivative of traffic in the same pre-step snapshot. The player's speed derivative uses the same time constant as the existing drive signal. Clear the history on loss of the player. Do not read another driver's pedal command.

In road coordinates project closure for 0.90 s using relative speed and bounded lead deceleration. Apply the reserve only if the follower is catching, the leader is slowing faster than coasting and the estimated paths overlap. Compute the excess over the greater of the available bumper gap with margin and one kart length. Request a speed reduction of twice that excess divided by the horizon, equivalent to eliminating the excess with constant relative deceleration. This is an estimate used by the driver. Existing steering, brake limits, grip, dynamics and collision resolution still apply. Retain the prior passing and low-speed behaviour where that extra reserve is zero.

The interval and body-length criterion are working hypotheses. Alternative planners and counterexamples are in [the trials table](Validation/Fit/trials.csv). Only a human race or independent recorded human inputs can resolve whether the resulting opponent behaviour feels convincing.

## 0.40.0 · 29 December 2026

### Track three time bases separately

A local green interval is an integral number of 120 Hz ticks. The steering axis is sampled first by USB.read, once per input poll. On some display frames the session advances zero ticks and sends no steering update. Differencing physical angles with the next green interval made a smooth wheel appear to accelerate periodically. A constant 1.8 rad/s sweep could even cross the column's 2.4 rad/s reversal detection threshold. This alone does not establish a false cut or a cause for low forces at every refresh rate.

Both wheel models use the elapsed host time from the start of one consumed poll to the next for rim rate and output history. The first sample starts with a zero derivative. No-poll lab calls retain their supplied step. The simulated road step still advances the kerb phase. The 50 ms output lease still starts at the original read, with freshness checked before the model, at submission and in the writer. Reject duplicate, reversed, sub-millisecond or more than 75 ms separated polls, park the effect and clear the angle history. A deliberate transition through neutral retains that history. USB completion time remains a separate observation. No change to gains, force limits, direction confirmation, device selection, fixed-step dynamics or stick assistance.

### Results own a session history

The personal leaderboard omits invalid laps and only retains the fastest clean entries. It cannot reconstruct an event. Store compact lap and sector times, contact sectors and the corner deltas computed before a PB replacement in the active race trial. Reset them with the next trial. Do not persist them or extend relay messages. Left and right browse the driver's completed laps. Up and down retain independent action focus. The local two-player overview uses player one's lap history. The second window keeps its existing classification. A retirement outside a race has its own fallback.

Both standings panels read the same race ordering. Until a leader and a following finish are available, the gap is unknown. At equal laps subtract the two displayed millisecond clocks. With fewer laps, show the lap deficit. A DNF is distinct from a pending row. Local race setup reuses the garage, while online competitors return to the existing room.

### Match the envelope before detailing the body

A P1 kart previously combined exposed sprint components, two number boards and a high hoop. The first enclosed rail intersected the swept tyre volume. Widening the rail solved an internal clearance problem but exceeded the real perimeter. Share ElectricFootprint between the wall calculation and the visible perimeter. Model a narrower front tyre, reset the visual front hub height and follow the existing contact centres. Keep the original wheel rotation path, fixed ScadBox drive assembly and the driver's pose. Cache the rig-independent body, colour, plate and lamp state per course. Other electric venues retain the generic mesh. The sampled clearance test is a conservative cylinder check at discrete points, with no claim of a continuous collision proof. The new reference work establishes overall size only.

## 0.40.1 · Recovery, side assignments and venue selection

29 December 2026 · [Evidence](Validation/Fieldwork/README.md)

For electric indoor traffic, compare relative lateral motion and station separation at projected lane entry. A kart behind now can reach the crossing first. Require the neighbour to be moving into the lane. Distinguish the spacing target from actual body overlap, and budget time to shed one vehicle length under braking. An earlier blanket slowdown interfered with a late merge. Treating our own lateral travel as the other kart cutting across us stranded two drivers in a Dock Sport race. Leave clear passes alone.

Retain side commitments through small changes of order. A full physical side exchange invalidates an old reservation after a spin. On an unreserved line, allow the actual turned bumper width, steering response and distance required to arrest lateral drift. The wall and driver use one rounded N35 projection. Speed, steering and recovery still go through the original driver controls and contact solver.

When reverse is blocked before engagement, recheck a forward path once the queue has settled. Test relative motion along both the nose and the road tangent over 750 ms. A forward-facing kart with room can resume pursuit, which can still command a stop. Keep the rear clearance check and brake interlock. This path is tested in isolation because a change of line early in a race can prevent the original deadlock from forming.

The venue picker keeps the last browsed route and direction per venue for the session. Explicit route choices take precedence. Use semantic focus targets for transitions among venues, filters and layouts. Rectangular proximity alone requires traversing unrelated rows on long lists. The Australia list comes from playable content. Independent source research remains in the registry. This keeps candidate venues out of racing and preserves the distinction between event evidence and custom reverse play.

Keep the established player tyre model, Xbox mapping and R3 output unchanged. The race evidence concerns other drivers' decisions. Offline steering cadence cannot determine the driver's experience at a physical wheel.

### Follow-up on the indoor wall regression

An intermediate build improved the aggregate but raised hard P1 rival reports from three to nine. Test the actual decision path before changing the steering gain. At P1 Sport seed 208 the kart's target jumped from roughly −0.3 m to the −1.93 m limit as a reservation appeared. At 279.64 m it had crossed the safe lateral limit, even though it was already moving back inwards. The simulated pit gate ends near station 280.5 m. Sport 242 put the same demand on the opposite side at 44–48 m. The existing drift correction never ran because the reservation branch returns earlier. Including turn rate only in the free-line branch left both contacts intact.

Keep the reservation and check longitudinal bumper separation now and across the next 300 ms. If another kart will overlap, preserve its space. Otherwise, a kart drifting towards its assigned wall can aim short of it by the response distance plus the projected stopping distance. Apply the same drift estimate as free running. The solution is symmetric and has no venue, seed or corner exceptions. Keep probes for overtaking, both sign conventions, an opening gap, continuing overlap and a closing follower. See [the two replay traces](Validation/Fieldwork/walls.csv).

## 0.40.2 · Geometry, steering and playtest evidence

* A route can have a continuous lane or two separate access links. Keep the original path API for the connected case. All distance queries exclude the artificial segment between separate arrays. Triangles, borders, map lines and collision probes use the same branches. Model a stopped transfer at Robinson Park explicitly because paddock vehicle movement between the grids has no verified path. The 1.25 s hold and 25% brake threshold are game inputs. The brake takes priority over selecting reverse there. No timed-lap credit for crossing the projected beam on a service road. This representation does not establish event permission to drive through an in-grid.
* Keep the simulation and online elevation payload unchanged. Compare every overlapping sample before extending a bundled grid. Use existing world transforms and compensate for the mesh's final ground drape exactly once. Subdivide the outer mesh on shared rows and columns. The northern strip shares the inner edge every 48 m. Terrain samples at the edges of other tiles cannot be extrapolated into a reliable landscape. Use the old fallback if heights differ. Pitch and materials are estimates, with a level eave above the highest footprint corner. Use dominant-edge ridges clipped to triangulated outlines, and hip roofs on near-rectangular footprints. Modern OSM and the height field remain separate resources.
* A 99° kart handwheel limit and 0.46 rad equivalent central rack limit define the current model ratio. Rendering control demand ahead of the speed and tyre limits created a variable, sometimes tenfold, apparent ratio. Drive the handwheel, arm targets and torso from interpolated rack motion. Keep Formula independent. Ghost samples without a recorded rack retain an input-based approximation. Motion from lateral load, braking, pedals and vibration stays active.
* Preserve Low and all established settings. The optional Circuit curve uses the same dead band, release and rise law as Low, shifting part of the final cubic rise into mid travel. It is a hypothesis for precision near lock. Profile selection never changes tyre forces, wheel mapping or assistance thresholds. No adjustment to R3 strength or limits is justified by software replay alone.

The larger DEM alone could not show the northern relief through the existing clear-weather extinction. At 3.4 km the old exponential retained about 2% of distant contrast. Dry air now uses a provisional 0.00030 per metre, about 36% transmission at that distance. Interpolate back to the previous extinction by the damp preset. Indoor shading stays separate. This change is shared by the software and Metal lighting paths. It is an artistic visibility estimate, independent of the geographic reconstruction.

## 0.40.3 · Venue scale and connected spaces

Use existing WorldCircuit and DeckRoute paths. Add provisional plans as single racing layouts with clearly disclosed estimates. The geographic frame is unknown. Do not derive a compass direction, operating permission or pit topology from the length constraint. The indoor wet Kartmania bypass is a registry entry only. Dry-only session conditions apply equally to saved selections, previews and racing without erasing the global weather choice. Kartmania belongs under both environment filters and uses the outdoor engine. Drift City projects two heights at a shared XY using the station-aware deck model.

The Kartmania turn field uses distance from its arc centre, with a smooth angular transition at both tangents and a radial taper beyond the shoulders. Both directions reuse one height field. The first bend and 8% design slope are assumptions. RentalHall supplies the physical wall runs, open doorways and opponent acoustic screens. Crossfade the reflected sound through each threshold while maintaining outdoor asphalt tyre sound. Diffuse decay uses the enclosed room approximation. Neither lighting nor room response has been measured in the real hall.

Keep the original linked-corner braking scope. Extending it to every closely bounded rental path slowed the field and raised contact counts on the development and independent seeds. Evidence and a reproduction of the experiment are in [Adelaide validation](Validation/Adelaide/README.md). No changes to Xbox processing, force scaling, arm pose, or the accepted grid geometry.

## 0.40.4 · Paired layouts and sprint race reliability

* Keep venue identity separate from the raw circuit identity. A shared row restores the last route in the catalogue while the selected route supplies the recommendation, wire name, timed record and weather rules. Only Southern advertises both directions as real. The venue cap for the Junior proxy is an estimate. Keep unrestricted custom vehicle selection as elsewhere.
* The Classic fit determines scale. Compute tangent cuts with the same clamp used to generate the ribbon and add the length difference to two parallel leads of the extension. The unselected asphalt remains behind the active barrier. Never traverse the unused branch or count it as a timing path. The X Karts pair is two physically distinct tracks. Do not infer a shared switch or duplicate a full venue.
* A rising floor and the on-road height sampler at OZ use one height field. Its small gradient is a provisional training feature. The colour strip uses the renderer’s existing tinted emitter, since light material 15 has a fixed white response. Keep user controls and the tyre solver unchanged.
* The old generated rail cutoff was 0.85 m beyond the road edge even where the main barrier was 2.45 m away. The straight shoulder could end in the exposed nose of a divider. For generated paths retain the larger clearance. Explicitly traced approaches keep the previous boundaries. The mesh and collision code both consume the corrected rail set.
* Curvature preview had been confined to indoor courses during ordinary single-file running. A sprint driver could make a direction change on the early throttle of the next bend with too little combined grip. Evaluate linked curves over the estimated braking distance using the current tyre and surface grip and lane allowance. Bound the work to 40 intervals. This is a driver command change. No opponent moves without vehicle integration. Use the same periodic cubic for position-only lookups. End the scan when even stopping completely at the next sample cannot reduce the speed requested.

## 0.40.5 · Mallala ground and route

Use one WorldCircuit row with a clockwise default. The new venue is appended to the Australian group so existing rental choices keep their order. Use the existing RT8 driving model as a substitute. No change to vehicle parameters, controls or assistance.

The first eight-turn model followed a simplified parent guide too literally. A track history identified a missing left after the hairpin. Refit the last three bends as right-left-right. Solve the tangent plan with closure and lap length constraints, fixed bend angles and radii, adjusting the straight leads. Supply the resulting tangent intersections directly because near-reversals consume unequal shares of each tangent. The first 12 m radius hairpin would shrink with the usual 48% per-bend cap. Chord, spacing, forward/reverse pose, lap and traffic checks constrain the result. The 386 m material band wraps in physical coordinates, independent of direction. There is no invented grip step across the join.

Use one covered stand module for Mallala and Southern, retaining the original five-metre pitch and seat coordinates. Keep the closed motor circuit approaches behind the gameplay barrier. Review field and structural placement from the moving driver view. The published split cannot locate either junction or measure a corner.

## 0.40.6 · Pooraka source frame and traffic

Use the mapped cubic builder with an optional north vector in image coordinates. Transform north with the same Y reflection as the road. Preserve all existing frames when omitted. Treat the 393 m mapped lap only as a scale constraint. Keep the two visible apron mouths disconnected, swap and reverse both paths for custom reverse, and require a stopped transfer. Use the same barrier openings for road, collision, clip checks and the two tyre detail levels. Keep old best laps and ghost coordinates under their old keys. Mixed-version online groups should update together.

On a curved path offset by l, a centreline interval ds changes by approximately −l times the signed heading change. Pooraka rivals use the average lane offset of the two karts over short gaps, bound compression at 65% and never expand the safety gap. This affects passing and following decisions only. Fit the guide in actual path metres with extra lateral recovery room. The independent scripted player was unchanged. A separate longer braking preview slowed rivals and increased impact reports, so it was removed. Results do not establish a general policy for other courses.

## 0.40.7 · Evidence policy and survey sampling

Preserve stable model and timing IDs, restrict access at the product boundary. Keep the simulator catalogue as a test inventory. Compile a Swift index from the evidence register with a default blocked state. The session applies it to sites, saved events, practice and the garage. Lab launches cannot use prototypes in network races or replace Drive again. A guest checks both preview and actual grid. Old saves stay stored but ineligible. A banner marks prototypes through driving. Formula remains a separate opt-in.

Use signed model turn zones and direction-specific reachability for structural tests. Model checks and illustrated gates cannot score geographic accuracy. Retain event contradictions by configuration, explicit unknowns and separate component weights. The source-layer and scoring tests fail closed on missing scope, invented route promotions, unobserved video, shared calibration lineage and mismatched directions. Human review remains essential for source quality.

The survey code sampled a fixed width even on the 8 m grid. It now offsets each road sample by half its local width. When a gate goes through a shared vertex, determine the side of that vertex once using the signed cross product. This avoids counting two rounded segment parameters as independent hits. The physics mesh did not change.

## 0.40.8 · Treat contradictions separately from coverage

A traversal can provide strong evidence about a venue while disproving the route used in the game. Store an explicit unresolved topology conflict with its source, shared landmark and both paths. Refuse promotion until reviewed, even if every required source type becomes available. Generate the lab disclosure from the same register. Keep the explanatory detail with the map and put the menu warning inside the responsive header. Keep a scaled warning on live prototype runs.

For the [Elizabeth South video](Validation/Rentals/DriftCity.md), search each landmark independently over the entire interval. Raw view matches can be out of order. No forced time warp, speed estimate or geometry fit. Use one source lineage across all passes. The visible opening is a staging clue only. Do not infer operational direction, grid or a traversable branch. Retain the rejected simulation solely as an offline comparison.

## 30 December 2026 · Separate camera motion from the drivable surface

Use tracked corners and sparse bundle adjustment to produce a [relative trajectory](Validation/Rentals/DriftCity.md). The 100-unit frame keeps comparisons independent of published track length. Report the free gap beside the soft stripe tie. Start each pass and constraint variant from its own copy of the initial projection. A first trial reused the mutable lens vector across solves, which produced order-dependent drift. Discarded that run and recomputed all seven windows. Repeat the first three in separate solves and challenge the travel prior before interpreting the shape.

Do not snap endpoints, offset camera motion into barriers or lift the lab model to fill gaps. The step penalty affects inferred distances, the camera can rotate independently of the kart and the raw vertical coordinate drifts across nominally level floor. Only relative phase and silhouette are appropriate for this study. The legacy model conflict retains its veto. No rights to distribute the video are inferred.

## 0.40.9 · Filmed path and model identity

Keep admission separate from evidence. The user requested access to this filmed study. The source establishes sequence and relative travel but supplies no independent plan or surveyed edges. Preserve the conflict against the retired name and require the new identifier for saves, records and menus. Block online and reverse. The study uses the operator estimate for one scale prior and keeps its final residual. Smooth the existing travelled line without introducing a second inside offset. Treat a drill end on the timing stripe as the end of this lap, with bounded sample indices. Other circuits retain their guides.

## 0.40.10 · Kart-only admission

Remove the six retired entries at the shared inventory and reject direct selections outside that inventory before applying offline permissions. The lab flag permits only catalogue studies. Archive the six records under removed_from_catalogue to preserve historic source scopes independently of the rejected Drift City model. Never redirect old event or ghost keys. The developer lab keeps the other unverified kart venue studies separate. Standalone Formula drills and low-level test fixtures remain independent of the playable track inventory.

## 0.40.11 · Pooraka turn demand

Limit the change to four-stroke rental rivals at Pooraka, outside the parallel reservation and spin paths. Compare the velocity-to-target pursuit curvature with available lateral acceleration. Blend the speed cap as outward speed rises to 1.5 m/s. Limit added instantaneous speed error to 5% of speed and preserve stricter traffic caps. These are driver heuristics. No changes to tyre forces or player input. An unconditional cap reduced wall reports to 13 but increased kart reports to 452. Scaling the transition by surface grip increased kart reports to 465. Retain the outward-speed blend, subject to wet following review. Hold seeds 300–311 separate from selection.

The catalogue now counts sites carrying layout-specific observations separately from discovery, model and availability. Preserve event lineage. Avoid rewriting identical generated Swift content, which interrupted the initial concurrent release build.

## 0.40.12 · 30 December 2026

On the Pooraka four-stroke, raw lateral separation includes the guide moving across the road between two stations. For a predicted encounter before body overlap, require lane separation and a difference in signed departure from the respective guide positions. Retain established rights and physical overlaps. Limit rollout to the tested combination. No change to contact forces, guide geometry or steering profiles.

Configure the PID effect at zero magnitude with the pending polarity. This avoids an extra direction command on negative starts. Preserve freshness, generation cancellation and force limits. Time pickup from the first demand across superseded commands to the first successful nonzero host return. Count interruptions separately. USB completion does not establish shaft torque or firmware latency.

## 0.40.13 · National discovery

Keep the existing venue grouping, remembered layout and direction. Facets intersect after admission. Derive each option set with its own restriction removed, allowing a return to Any. Clear stale facets on direct event changes and online transitions. Rebuild the native scroll document on filter changes and route directional focus by role. Unknown fleet evidence is excluded from power searches. Venue use is independent of the selected garage kart. The four controls only appear under Australia. No national map from guessed coordinates.

Separate the old named-observation metric from research including component evidence. A site such as P1 has a trace even without a named event observation. State and category counts use unique registered sites. A study can be selectable while contributing zero to normal coverage.

## 0.40.14 · Canberra

Only the illustrated direction is admitted. Exclude generic pit generation and corner-triggered kerbs. Use 0.6 m target spacing for the tight turns and check each offset rail advances along the road. The original 0.8 m spacing lost 0.154 m to chord sampling. Plan a continuous guide across the linked reversals, then use absolute peak curvature within one wheelbase on either side to avoid signed cancellation. This changes the Canberra reference driver, not tyre forces or controller response. Allow a local evidence link only inside the Validation tree when the file exists.

## 0.40.15 · Filmed staging

Anchor the ACT platform in the right-hand frame of the final straight. Repeat a static fleet mesh with hall instances. Keep the queue behind the intact rail. Never interpret the visible platform as a navigable lane. Compare film clock brackets with interpolated reference-driver gates offline only.

## 0.40.16 · ACT driving study

Resolve surface on Circuit, since the indoor venue enum also represents other sites. Share it across tyre grip, brake capacity, wear, surface effects and guide. Use the existing concrete preset pending measured friction. Centred curvature guard and a traffic-tested recovery margin preserve the same 5 m road. Use the existing inside-arc and guide-relative spacing rules on the Canberra electric hairpins. No time targets, power changes or per-corner speed adjustments. See [controlled runs](Validation/Canberra/Comparison.md).

## Canberra · build 94

Use Storm dimensions conditionally and check image roll against repeated paint spacing. Keep the pit straight as a comparison outside calibration. The 0.40 m visual rail and its attachments share a height. Render a centred pair of 17 cells across the existing road. Keep collision geometry unchanged until widths are constrained at known stations.

## 30 December 2026 · 0.41.0 (95)

Use GameFeatures.shipping at live entry points. Keep developer modes for regression tests. Share the fixed-step simulation, renderer and data with a separate touch interface. Reject implausible station jumps and require a physical finish gate. No steering, grip or timing target adjustment.

## 30 December 2026 · 0.42.0 (96)

Release admission is a positive list tested against topology coverage. Development keeps disabled modes. Internal test allows research access with solo rules. Venue configuration reserves consumer defaults. Relative touch displacement precedes the existing steering response. Graphics fallback preserves the simulation clock.

## 0.42.1 (97) · Recovery

Separate timing eligibility from the emergency pause. Whole-kart runoff voids personal best eligibility. Crossing the expanded map envelope once prompts a decision. Continuing remains possible. Neither rule assumes a real barrier or changes the dynamics. [Controlled experiment](Validation/Release/README.md).

## 30 December 2026 · 0.43.1 (100)

Separate direct panned collision output from the room send. Keep one impact voice and a stronger-hit exception to the retrigger gate. Do not guess materials from venue names. Validate profile slots against clean consumer layout names and current verified ownership independently of physics. Migrate stamps before any route rename. The Coast product is cosmetic only. [Consumer validation](Validation/Consumer/README.md).

## 30 December 2026 · 0.44.1 (103)

Preserve raw venue names in saved events, progress and evidence. Use geographic titles at display boundaries. Filter camera choices at restore, start and input. Keep telemetry exports metric. New glove trim defaults to kart trim on old profiles. Store-specific IDs map to ContentGrant.coast. Core vector fallback is isolated from Apple builds. [Build 103 review](Validation/Presentation/README.md).

## [Indoor preview](Validation/IndoorPreview/README.md) · 30 December 2026

Separate explicit offline selection from release eligibility. Elizabeth South retains its filmed identity without reverse, online, mastery or Drive Again. Use the existing traced forward route at Port Melbourne.

## Control preview

Retain grip and power until measured. Restore part of the electric gamepad rack range on sealed surfaces and preserve peak slip protection. Keep paused driving actions separate from session analysis. [Measurements and scope](Validation/IndoorControl/README.md).

### Elizabeth indoor handling
Borrow Hindmarsh dry grip and electric governor for Elizabeth across input devices. Keep sealed material, wear and reflections independent. The extra sealed-floor stick gain falls to zero with this grip. Use the same effective dry grip in the pedal guide, planning and contact solver. Isolate records and ghosts under rental2 without deleting old data. Player labels are separate from stable evidence keys and eligibility.

### Event preview
Keep existing GameMode and save keys. RaceMeeting is a portable value with explicit round identity. Session and SoloRun share SprintRace classification, signed grid stations and driver IDs. Use real rival crossings with a bounded finish window. Persist no partial meeting or Quick Race shortcut for an event. [Rules and limitations](Validation/ProductionEvent/README.md).

## Emu Karts preview · 30 December 2026

Emu Karts changes the visible name while preserving IDs and saved keys. Shared material layers carry wall and kart prints. Night uses a hall flag and per-rail attributes. Weather, tyres and handling are unchanged. [Preview evidence](Validation/Emu/README.md)
