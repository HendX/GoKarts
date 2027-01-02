# Player experience priorities

## 190 · Next migration gates

1. Finish 14 sampled sites and 17 layouts. Start with Southern, X Karts, Mallala and the remaining indoor group. Resolve elevation and deck transitions separately from street and formula scenery. Preserve [cutover gates](Tracks/README.md#production-cutover-checklist) and test the installed catalogue before removal.
2. Profile the general terrain transform and residual construction deltas at Monarto D, The Bend and Nuriootpa. Investigate eight paired stalls, 23 no-time cases and the qualifying deadline on Algarve and Le Mans. Keep exact controls. Verify GPU lighting, sound, licensed assets, cold restart and target costs.
3. Extend blank drafting to insert and reconnect arbitrary segments, edit pit connections and place fixtures. Check real keyboard handoff and save panel. Extend the fictional kit once equivalent terrain, deck and warehouse authoring works through the shared compiler.

## Follow-up · 180

- P0 release. Confirm the latest uploaded build separately for iOS and tvOS before signing, archiving and validating. Unsigned compilation passed. Check cold launch and bundled TV artwork on devices.
- P1 usability. In Custom, compare Edit on a small phone, remote and Mac mouse. Confirm previous chevron, pad handoff, scroll to Lights, and return to Start. Replace historical mobile setup cells only after inspection.
- P1 parity. Check the shaded crossing in native Windows and TV output and review the missing portable Lights setting. Keep filters and kart tuning off the consumer path.

## Follow-up · 179

| Priority / severity | Impact | Next check | Cost |
|---|---|---|---|
| P0 high | Native unsigned CLI builds pass, release builds still unproven | Check ordinary Xcode archive and simulator launch on unrestricted host, then device input and graphics | Medium |
| P1 high | Windows pack no longer extracts Swift fragments, native compiler and GPU still untested | Run freshly staged Check.cmd and Play.cmd on Windows, compare controller and shader output | Medium |
| P1 high | Delayed SwiftUI focus registration during page swaps | Stress rapid Back and directional input on hardware under graphics load | Medium |
| P2 medium | GLSL spelling and literal translation remains sensitive to edits | Add shader compile and render checks on actual target drivers | Medium |

Retain 178 hardware, large-file and media follow-ups.

## Follow-up · 178

| Priority / severity | Impact | Next check | Cost |
|---|---|---|---|
| P0 high | Xcode Metal resolution blocks native validation | Rebuild on configured Xcode host, check generated TV artwork, archive and sign | Medium |
| P1 high | Portable source extraction can silently omit changes | Replace remaining text ranges when editing their owners, compare newly baked scenes on Windows | Medium |
| P1 high | Pending heat actions and pack visibility | Continue 177 checks on hardware including arrow fades and queued starts | Medium |
| P2 medium | Large Session and DriverCollection mix responsibilities | Separate state from views on next feature change, preserve tour references | Medium |
| P2 medium | Review media dominates checkout | Inventory consumers before any archival move, keep reproducible reference pairs | Medium |

## Follow-up · 177

Check the revised glow on a physical display with the lime kit in the supplied bend. Stress two simultaneous overtakes and a stop-start queue on actual controls. Align pending heat results and cancellation of queued starts across adapters. Keep the 568 × 320 comparison and test long localised names.

## Follow-up · 176

Stress repeated merges at full grid size on the remaining mapped directions. Capture moving pack crossings near the HUD spacing threshold on handheld hardware. Align provisional grid actions across the three results shells. Recheck intermittent Settings focus restoration under simultaneous build load.

## Follow-up · 175

1. Check cold-launch A, reconnect and pit exit at full lock with a physical controller. Compare against the synthetic inactive-window reproduction and the three-axis moving traffic fixture.
2. Check stopped traffic beyond the junction, queued returners and the last AI crossing after the settlement cap. Pooraka lacks space on the existing departure for eight simultaneous bays. Keep generated routes disabled pending evidence.
3. Review live proximity markers with touch controls, dense packs and stacked tracks. Check rear targeting on other input adapters and calibrated night brightness on hardware.

## Follow-up · 174

1. Drive both Hindmarsh exits with a physical pad. All 16 scripted slot exits cleared without contact. The automated pilot using thumbstick shaping stalled on the circuit after steering handoff in both directions. Separate pilot tuning from manual control issues before changing handling.
2. Check blocked releases and traffic at the merge. Current dispatch is time based. Validate each additional venue against the circuit protocol before enabling pit procedures.
3. Check shoulder direction on real controllers and held Confirm on TV. Compare portable penalty presentation and startup against the Apple tour.

## Focused session register · 173

|Severity / class|Screen, reproduction and cause|Resolution and next check|
|---|---|---|
|High · procedure|[Qualifying hold](Validation/ScreenTour/shots/port-releasehold.jpg), eight karts. The race engine still spawns on the grid and uses a common 1.5 s interval.|Add evidence-backed pit slots, safe merge and speed checks, eligible lap cutoff, in-lap routing, return deadline, missed-return penalties and grid impact. Validate stalled AI, no-time entries, 10 and 15 minutes and race formation before moving GP off two laps.|
|High · navigation|[Custom](Validation/ScreenTour/shots/small-rules.jpg), 1000×700. Six choices truncated in one row.|Split on Mac. Verify physical pad focus between rows, remote cues, live qualifying rank and departure prompts on mobile.|
|Medium · presentation|[Pause](Validation/ScreenTour/shots/small-pause.jpg), two completed laps. Ancillary panels displaced timing. Portable runtime strips TimeTrial.|Shared Apple summary, no empty instructions. Complete portable records, history, sectors and common masthead. Check tiny scroll and TV size with real input. An independent SoloRun pilot failed to complete a lap in the projection harness. Investigate the run-in separately. Populated layouts replay the Mac trace.|
|Medium · camera|Hindmarsh sweep through the roof from elevated views in CornerReview.|Direct elevated and steady view. Playtest shoulder clearance, repeated taps, wheel and keyboard, and other adapters. Check head response, gaze saturation, rival checks, impacts and light spill at speed.|

## UI consistency register · 172

|Severity / class|Screen, configuration and evidence|Cause → expected behaviour|Status and follow-up|
|---|---|---|---|
|High · handoff|[Length](Validation/ScreenTour/shots/phone-handoff.jpg) at 568×320, 844×390 and tablet|Touch changed values without moving the pad target → remember the tapped row without scrolling|Host callbacks and MenuFocus tests passed. Physical drag and reconnect remain open.|
|High · navigation|[TV](Validation/ScreenTour/shots/tele-focuspause.jpg) 1080p|Competing setup flags and no pause highlight → explicit setup destinations and restored intermission selection|SDK links and visual projections only. Test remote, Settings return, controller loss and resume.|
|Medium · equipment|[Portable helmet](Validation/ScreenTour/shots/port-visor.jpg), 960×540|Single paint palette excluded lens, wheel marker and plate → per-region options and front-facing inspection|Baked and checked on host. Underglow is renderer state, no mesh effect. Native kit independence still pending.|
|High · responsive layout|[Compact Garage](Validation/ScreenTour/shots/phone-tinyfirst.jpg), 568×320 and 844×390|Nine-row sizing squeezed controls below 44 pt → scroll below a stable masthead|MenuScroll reviewed on Mac host. Test drag, controller takeover and text entry on device.|
|High · navigation|[Done](Validation/ScreenTour/shots/phone-tinydone.jpg), Garage and Settings|Clamped list ends required retracing → MenuFocus wraps ordinary lists only|Apple Garage and portable editor tested. Check remote and live Settings return from pause.|
|Medium · visual inconsistency|[Old paint](Validation/ScreenTour/shots/port-pre171kart.jpg), portable 960×540|Flat region list hid available styles → group by GarageParts|Adapter passed four categories, three styles, eight colours and Done. Separate apparel meshes remain open.|
|High · shared setup|[Event](Validation/ScreenTour/shots/port-pre170event.jpg) portable 960×540 and tablet 1194×834|Local default and appended preset → Cup on fresh profiles, Event before Race|Preset.initial and RaceSetupField.rows tested. Check existing saves on native Windows.|
|Medium · visual inconsistency|[Double final](Validation/ScreenTour/shots/port-customrules.jpg) portable 960×540|Separate schedule omitted the final multiplier on its row → share RaceMeeting.schedule|Host reviewed. Check text at TV distance.|
|High · navigation|[Rules return](Validation/ScreenTour/shots/port-rulesreturn.jpg) and compact phone|Changing setup rows invalidates positional return → restore Event rules by identity|Portable passed Done. Exercise mobile scroll, controller handoff and native TV Back next.|
|High · preview defect|[Infield before](Validation/ScreenTour/shots/port-pre169layout.jpg), portable 960×540|Scene and kart pose used the saved route → follow the highlighted route without saving|Fixed in Weekend and Playable. Profile synchronous upload and rapid scrolling on Windows.|
|High · navigation defect|[Quick Race](Validation/ScreenTour/shots/port-editcancel.jpg), portable and mobile|Portable omitted Circuit. Long lists required retracing steps → return to Circuit after edits and Start on fresh selection|SetupFocus and adapter journeys passed. Verify physical controller wrap and handoff.|
|Medium · shared component|[Duration](Validation/ScreenTour/shots/phone-timed.jpg) 844×390 and [TV](Validation/ScreenTour/shots/tele-timed.jpg) 1080p|Phone duplicated increment action, TV launch scrolled away → explicit steps and pinned action|Reviewed RaceLengthLabel and projected actions. Verify dynamic TV measurement, scroll and focus on hardware.|
|High · navigation defect|[Portable layout](Validation/ScreenTour/shots/port-oldbounds.jpg) 960×540 → confirm → setup → Back|Returning retained layout focus. Restore card while retaining route and filters|VenueMenu.restore passed adapter journey. Check native gamepad.|
|Medium · visual inconsistency|[Portable Infield](Validation/ScreenTour/shots/port-layout.jpg) 960×540|Cycle label hid alternatives. Show all routes and separate selection from focus|Shared layoutOptions reviewed. Preview follows settled focus in 169.|
|Medium · responsive layout|[Compact](Validation/ScreenTour/shots/phone-oldbounds.jpg) 568×320|Setup spacing squeezed Select against the rail and tour omitted shell bounds|Shared MenuViewport measured 300 pt vs 276. Check physical safe areas.|
|High · shared component defect|[TV browser](Validation/ScreenTour/shots/tele-beforetracks.jpg) 1080p|Disabled parent dimmed all cards → keep remote labels at full contrast|Fixed in VenueScreen. Verify native remote focus.|
|High · navigation defect|[Return](Validation/ScreenTour/shots/phone-returned.jpg) phone, tablet, TV. Choose NSW, Infield, setup, Back|Recreated picker dropped filters → restore compatible choices and card focus|VenueMenu.restore tested on host. Check handoff and return via TV Circuit.|
|Medium · visual inconsistency|[Phone](Validation/ScreenTour/shots/phone-beforetracks.jpg) 844×390 and TV|Plain mode label and ambiguous layout focus → share MenuMasthead and VenueLayoutLabel|Reviewed host projections. Portable still cycles layouts.|
|Medium · responsive layout|BrowserReview uhd-layout at 3840×2160 logical|Capped type and card scale beside growing map → check angular readability|MenuForeground passed five paired HD/UHD states. Verify TV couch distance and setup focus.|
|High · visual inconsistency|[Title](Validation/ScreenTour/shots/phone-beforetitle.jpg), touch 844×390 and other Apple profiles|Fixed Start wording excluded touch and mouse → neutral Continue and matching spoken prompt|Shared FinishTitle fixed in host views. Check live input switching.|
|High · responsive layout|[Loading TV](Validation/ScreenTour/shots/tele-beforeloading.jpg), 1080p and phone|Fixed 330×210 map and plain controls → scale content and keep Cancel stationary|SessionStageLayout passed repeat checks. Verify device safe areas and progress motion.|
|High · navigation defect|[Interruption](Validation/ScreenTour/shots/tele-beforefailure.jpg), TV remote and touch controller|Separate recovery button omitted TV Back → one Main Menu action via Back or activation|Shared action wired. Native remote, held-button and disconnection tests open.|
|Medium · visual inconsistency|[Pending results](Validation/ScreenTour/shots/phone-classifying.jpg), phone, tablet and TV|Isolated spinner hid venue context → retain track, round and map until classification|Host projections reviewed. Check actual wait and transition on hardware.|
|High · usability|[Garage](Validation/ScreenTour/shots/port-kart.jpg), portable 960×540|Adapter exposes fewer equipment selections → align categories and locked previews with GarageField|Open. Verify ownership and cancel behaviour with non-default outfit.|
|Medium · intentional adaptation|[HUD](Validation/ScreenTour/shots/phone-racehud.jpg), touch|Pedals occupy the bottom corners → lift map only for active touch|Retain. Check handoff to controller.|
|High · navigation|[Setup](Validation/ScreenTour/shots/tele-timed.jpg), TV 1080p and compact phone|Native scroll and explicit mobile selection use different focus owners → keep Start reachable after editing the last option|Open on hardware. Check timed length limits and Back.|

## 165 · menus

1. Test TV focus from Start through length limits, layout and custom rules. Verify small-phone scrolling and sticky Start with large text and controller handoff.
2. Align circuit change and kart tuning access across setup screens. Review title prompts with touch, keyboard and controller, then portable lighting controls.

## 164 · fleet follow-up

Check helmet clearance during shoulder checks and braking on hardware. Compare the profile against an unoccupied side photograph if one becomes available. The current references establish shape only.

## 163 · fleet follow-up

Check the guarded kart on hardware with numbers 1, 9, 10 and 99 and with high-contrast custom boards. Measure eight-kart frame pacing and inspect clearance in motion. Keep the 162 junction and chicane checks open.

## 162 · Hindmarsh

Verify the final fork with a wheel and controller at race speed. Preserve the separate grid release. Resolve the T7 span discrepancy with the [requested views](CIRCUIT_RESEARCH_REQUESTS.md) before altering the chicane. Continue the open screen checks below.

## 161 · screen tour follow-up

1. Test touch scrolling, compact eight-driver results, TV remote focus and controller lap changes on native devices. Check invalid sectors, clean best and action focus after a provisional result settles.
2. Measure Windows mesh upload stalls during rapid edits. Verify process relaunch, then extend independent shell, visor and finish selection and ownership beyond starter paints. [Screen comparisons](Validation/ScreenTour/README.md).
3. Reproduce the host SoloRun pilot stall separately. Test retry and checkpoint recovery on Windows after a final.

## 158 · next acceptance checks

1. Inspect overtakes with two adjacent rivals on a real lap. Check the timing of the glance after corner exit, helmet clearance, shoulder response and the remaining portable torso gap.
2. Exercise controller-to-pointer name editing, camera turn direction and palette navigation on physical devices. Compare with the compact reference.
3. Retain the event persistence, performance and release gates below.

## 157 · previous checks

1. Verify Customise label versus arrow targets, long driver names, locked palettes and back focus with physical pad, touch and remote. Confirm the equipment survives relaunch.
2. Compare the steering reversal with a live lap, especially in traffic and under opposite lock. Inspect other drivers at racing speed. Portable baked rigs need independent chest and helmet timing.
3. Retain the device, event persistence and release checks below.

## 156 · previous checks

1. Check custom colours, race number, mixed outfits, back, controller reconnect and unsaved draft handling on a live Mac, compact phone and TV. Confirm the smaller timer stays legible at speed and full lock.
2. Bring portable part selection closer to the Apple fine editor and verify equip across restart. Keep the simple landing list. Retain the event and performance checks below.

## 155 · pending device checks

1. Exercise event checkpoints after genuine process termination and account changes on signed Apple and native Windows builds. Include a custom event on a non-default layout, interrupted writes and switching to another venue before resuming.
2. Compare qualifying starts and results across native hosts. Validate controller focus, clean versus invalid laps, pit departure where supported, restart and remaining standings differences at handheld and television sizes.
3. Test sustained race pacing with eight karts on physical hardware. Run the shared headless executable with Android ARM64 and Linux toolchains when available.

## 154 · previous priorities

1. Interrupt after heat one and cold-start on physical Apple devices and native Windows. Check storage failures, profile isolation and resume with another layout selected. Test completion and stale saves.
2. Align portable qualifying, event configuration and restart with the shared RaceMeeting definitions. Preserve the timed and lap Sprint regressions.
3. Cross-build the portable runner for Android ARM64 and native Linux when available. Compare host vectors and grid restores before adding GPU adapters. Track device and store gates in the platform matrix.


Updated 30 December 2026 after build 97. [Current issues](KNOWN_ISSUES.md) supersede the historical rows below. [Evidence](VALIDATION_RESULTS.md) · [site backlog](AUSTRALIAN_CIRCUIT_REGISTRY.md)

## Historical build 95 checks

1. Run a team-signed Xcode build on iPhone and iPad. Check Metal compatibility, touch, audio and memory at Port Elliot. Complete Mac distribution and privacy review.
2. Reproduce the faster scripted misses at Nuriootpa, Auscarts and Bend Sprint with human driving. Confirm legal line crossings and recovery. Preserve Xbox feel.
3. Complete the [hardware matrix](Validation/Mobile/README.md) including TV and wheel. Previous research, posture and geography requests stay open.

## Current priorities after 0.40.17

Check T9–10 clear width, then measure along T5–6 and through T1–3 before editing boundaries. The pit straight differs by about 0.46 m between methods. Keep T12 Sport traffic and hardware tests open.

## Earlier priorities after 0.40.16

The ACT residual is 5.286 s. Check T1–3 dimensions and T5–6 acceleration. Repeated T12 exit hits around 241 m remain in Sport. Keep hardware validation open.

## Earlier priorities after 0.40.15

Resolve scale before changing pace. Compare opening bends and T5–10 to independently measured dimensions. Pit access remains blocked. Prioritise Hume and Dromeside plans, physical TV navigation and R3 output continuity.

## Earlier priorities after 0.40.14

Next seek a complete plan outside SA, VIC and ACT. Canberra needs a physical width reference, turn 1 pack review, pit and fleet research. Maintain R3, Port Elliot and physical display checks. The Canberra drawing request is closed.

## Earlier priorities after 0.40.13

1. Obtain an actual boundary or plan and matching traversal for a state outside SA. Hume has width and direction controls. Dromeside and Albany have specific dated meetings. Power Kart lacks the operator diagram. Legacy forward estimates at Melbourne, The Bend, Port Elliot and Pooraka still need direction evidence.
2. Test filter discovery and reset from a physical wheel and gamepad. Review the empty space with single-site results on TV. Before adding new sites, expand the reviewed metadata, keep unknown attributes out of positive matches and test online restrictions.
3. Retain R3 first-write collection, Port Elliot south, and the reverse recovery trace. No additional gain, steering or driver retuning without new evidence.

## Earlier priorities after 0.40.12

1. **Authenticity and recovery.** Keep the [release gate](CIRCUIT_RESEARCH_PROTOCOL.md). A new map or two complementary views may unblock Holden Hill, Kartmania, X Karts, Bolivar or Mallala. Resolve full ordering, grid, branch and level controls before promotion. The [Drift City lap](Validation/Rentals/DriftCity.md) rejects the retired prototype. [Seven passes](Validation/Rentals/drift-map.svg) now constrain relative shape. Keep the replacement in the offline study category until an independent plan ties both levels to the same supports. First check the covered left, ramp ends and a measured span. Check driver clearance against independent boundaries before promoting the estimated ribbon. No repeat lap needed.
2. **Immediate driving value.** Check [wet reverse Club 41](Validation/Pooraka/following/README.md) at 126.9 s and human passing pace. Forward wet reports fell but the peak reverse wall speed rose. Retest wheel force after pause and output timing on an R3. Preserve the accepted thumbstick behaviour, pit access and arm motion.
3. **Remaining accuracy risk on playable estimates.** Establish P1 T7 and Melbourne T6–7 cross-sections, Monarto B era, Robinson Park return, Bend branch registration, Port Elliot south and Pooraka direction. Do not resolve contradictory lengths by stretching a route.
4. **Hardware.** Actual 4K TV, HDMI hot-switch, windowed second player and Metal frame-time checks remain open. Check the new header and live HUD warning at simulator distance. Validate all normal room clients use a compatible catalogue.

## Earlier work after 0.40.6

1. **Route confidence.** Verify Pooraka's actual direction, workshop approach and timing stripe. A local visual fit now exists. The OpenStreetMap pitch remains only a lead. Preserve the licensed-lap checks for Drift City, Mallala and Southern.
2. **Race reliability.** Pro 78 touches the wall repeatedly near 261 m at Pooraka. Review the [incident log](Validation/Pooraka/contacts.csv) and compare wet T8–9 against the other 15 seeds. Keep the prior higher-severity Mallala and Classic findings open. A longer braking preview increased contacts across the Pooraka field.
3. **Hardware.** Test the new tyre assets in Metal at 4K and verify grid visibility from the actual rig. Keep R3 after pause, HDMI, physical Xbox and the southward Port Elliot comparison open.

## Earlier work after 0.40.5

1. **Local recognition.** Mallala's shared length and direction have sources. The two junctions, esses, width, pit lane and facilities still need a dated plan or onboard comparison. For Drift City, compare a verified tunnel-to-tunnel lap with the [simulator crossing sequence](CIRCUIT_ACCURACY.md#drift-city-video-check--29-december-2026). Keep Southern, OZ and X Karts on the same evidence queue.
2. **Race confidence.** Wet Sport 1 at the link hairpin recorded an 8.44 m/s contact. Wet reverse Club 100 recorded 10.68 s cumulative slow time on car 3. Inspect the closing speeds and the recovery trace alongside Classic T3. [Raw evidence](Validation/Mallala/README.md).
3. **Hardware and player checks.** Compare turn recognition and 4K readability on the rig. Preserve the established pad profile. Port Elliot south and the R3 after pause still need physical checks.

## Earlier work after 0.40.4

|Rank|Player impact|Next check|
|---|---|---|
|1|Five new practice routes match nominal distances but lack real-world traces. Familiar drivers may find a different route at the first turn.|Start with a dated lap on each side of the Southern junction. Confirm OZ’s incline and X Karts’ orientation, pit access and junior governor. Keep build 80’s three venues on the same evidence queue.|
|2|Classic dry Club 78 still has a high closing speed near T3. Championship clockwise rose from 22 to 28 driver impact reports on the standard seeds. Rivals complete the sprint races slightly more slowly.|Compare side-by-side decisions with the measured cross-track speeds. Keep the 648 new races, Monarto comparison and previously accepted rental starts as regressions.|
|3|The indoor and outdoor scenes are legible in software captures but the outdoor horizon remains sparse. Distant ground and sightlines are estimates.|Register real landmarks before increasing prop counts. Check the coloured rail in motion and large-screen focus at 4K on a physical Mac.|
|4|Port Elliot south, R3 after pause, physical Xbox and HDMI remain open. Earlier steering, arm and gate changes received positive feedback.|Preserve the current controls. Compare a player lap in both environments and collect the R3 command and acknowledgement log.|

## Earlier priorities after 0.40.3

|Rank|Player impact|Next check|
|---|---|---|
|1|The new venues are usable for practice but a local driver may recognise a wrong sequence immediately.|Register a real lap or licensed plan for each. Confirm forward direction, timing and pit gates separately. Kartmania's conversion and Drift City's actual deck path need operator evidence.|
|2|Contacts in close rental traffic, especially Pooraka custom reverse, and one Kartmania speed loss at the second bend.|Inspect Pro seed 1 around 63–66 seconds. Compare speed demand, following distance and lateral exit clearance. Repeat the 48 races and 96 independent races. Preserve completions and pace.|
|3|Port Elliot south remains untried. The physical R3 and TV experience remain unmeasured here.|Compare the yard roofline against the hills and coast. Log a separate wheel run before and after pause at a previously safe limit. Check cockpit sightlines and HDMI playback.|
|4|Earlier issues with Monarto and Nuriootpa access, Xbox steering and upper arm motion received positive feedback.|Preserve the change. Reopen for a specific reproduction, a contradictory survey or regression. Keep The Bend access discontinuities and P1 queue contacts on the list.|

## Priorities after 0.40.2

|Rank|Current driver impact|Next discriminating test|
|---|---|---|
|1|Grid access errors affect where a driver can physically leave the course. The old loop is gone but the replacement gate assignment is uncertain.|Confirm right-hand spur and out-grid at Robinson Park, gate changes on Monarto in both directions and approach at The Bend. Test two players sharing the bay.|
|2|Xbox precision and R3 connection remain open. The rendered steering mismatch made the old drive difficult to judge.|Same kart and camera, Low then Circuit, followed by a separate R3 run. Compare the last part of travel, corrections, clipping and output gaps after resume.|
|3|Port Elliot's historical development, tree lines and true horizon are unknown. The new geometry may be costly at 4K.|Match Brickyard Road views, obtain regional ground data and measure GPU and memory before adding close streetscape details.|
|4|Upper arm displacement was excessive at racing speed. Glove contact and seated comfort still need moving human reference.|Review the same bend in driver and chase, then maximum slow lock. Check the live input and loaded rack together.|
|5|Physical big-screen navigation, HDMI, local second monitor and room play require devices. Indoor queue recovery can still produce impacts.|Recheck the documented indoor seeds, actual 4K presentation and the live room flow. Avoid broad retuning from synthetic evidence alone.|

## Earlier priorities after 0.40.1

|Rank|Remaining player impact|Evidence needed next|
|---|---|---|
|1|Hardware steering connection and controller enjoyment remain unverified. The host timing trace is consistent. The driver can still perceive forces differently at different physical rotations.|Record real R3 release, reversal, braking and warm restart at one low limit. Compare against an Xbox run at P1 and Monarto.|
|2|In the six-race P1 grid set, driver reports rose 27 → 31 while player reports fell 11 → 8. Dock still has 13 player reports above 4 m/s on the 360 development starts there.|Review the [repeated Sport 78 contacts](Validation/Fieldwork/p1-grid.csv) between rivals 1 and 2 at 17.44 and 30.12 s. Keep the corrected Sport 208 pit exit and 242 straight cases, plus both venues’ field limits. Check close passes with human inputs.|
|3|TV display and wheel navigation still require a cockpit check. List traversal improved in hosted tests. The wheel may obscure the lower legend and HUD.|Check left to filters, right to the selected route, return from garage, results and rematch on physical 4K with overscan and macOS scaling recorded.|
|4|P1 T7–9 disagreement, missing opposite-direction Monarto edge data and unknown heights affect braking references. Emerald has documented directions with unverified shared geometry.|Prioritise a scaled plan, timing beam and separate pit gates. No additional routes from length alone.|
|5|Rigid glove outline and sleeve seams remain visible at steering lock. The seated model still has a single body size.|Compare a close side and over-shoulder reference before changing grip articulation. Preserve measured continuity and pedal reach.|
|6|Indoor barriers and outdoor tree silhouettes repeat. Sparse ground detail may dominate in the driver-eye camera.|Compare live Metal motion, shadow stability, wet reflections and GPU timings. Mesh preparation grew slightly in some scenes, including unchanged outdoor views.|
|7|Audio output switching, live room play and detached local windows need real device evidence.|Check HDMI, multi-user rematch, UDP and the second display outside the sandbox.|

## Earlier priorities after 0.40.0

|Rank|Remaining player impact|Evidence needed next|
|---|---|---|
|1|Physical R3 connection and Xbox feel remain unverified. The host clock defect is reproducible. It does not explain every light-steering report, especially at steady 60 Hz.|Compare both profiles at one conservative limit with the same firmware and rotation. Collect host rates, gaps, release and reversal times and subjective return torque. Repeat a controller run.|
|2|Race traffic still makes contact, including an elevated P1 player contact count in the prior cohort. The new results view makes invalid sectors visible.|Replay high closing speeds and the braking response of both karts. Check changes on reserve seeds and actual player runs before changing AI policy.|
|3|The finish journey now works in hosted tests. Viewing distance, HDR, TV scaling and wheel obstruction of prompts have no physical sign-off.|Test a three-lap event, a timed event and a full room on the TV with the wheel and pad. Include return to setup, restart, a dropout, overscan and larger text.|
|4|P1 T7 island and T8–9 residuals, Monarto opposite kerbs and unverified heights affect driving references.|Obtain permissioned geometry and dated timing points. Identify Oakleigh National and Long on one sourced plan. Preserve the individual event observations.|
|5|Fists appear rigid at lock, shoulders have pronounced seams and one driver size limits the posture study. The new P1 guards fit, but wheel sections and seating are estimates.|Compare real full-lock grip, head clearance and steering reach in the native camera before another rig pass.|
|6|Indoor repetition, sparse outdoor foregrounds and unresolved temporal behaviour remain obvious risks. Dynamic mesh generation dominates the sampled CPU work.|Measure Metal frame pacing, overdraw and GPU memory. Check the helmet, side-wall transitions, repeated tyres, wet highlights and Monarto approaches before adding more props.|
|7|Output switching, opponent mix, lobby reliability and the separate second window still lack real-world coverage.|Run two Macs, a real speaker route change, player-two window resizing and an eight-driver lobby with rematches.|

## Earlier priorities after 0.39.9

|Rank|Player impact and evidence|Next check or intervention|
|---|---|---|
|1|R3 feel remains an open user report. Host age and drop counters are in place. A successful HID return cannot measure torque.|Record direction, low-speed resistance, sustained arc, quick transfer, kerb and resume on the secured R3. Compare update rate, p95 stage times and compression before changing the force law. Compare the same course with Xbox.|
|2|Forward RT8 better follows the seat constraints. One adult and rigid finger curls still limit close-up credibility.|Capture a second driver at both seat stops, check a high grip at full lock against the real steering tube, then address glove contact and the bulky shoulder seam. Verify in the actual Metal view.|
|3|TV race setup and pad navigation improved in the hosted journeys. The wheel can physically obscure the lower display.|Try wheel-only from launch through R3 calibration, garage, timed race, resume, results and repeat. Test 4K native and scaled TV, overscan, raised HUD, rapid resize, larger text and reconnect.|
|4|Three-lap races still have contacts and one cohort increased by one driver impact. Scripted replays do not assess competitive enjoyment.|Run independent player traces in traffic and investigate the remaining high closing speeds. Use the new field trace before changing passing or steering policy. Preserve Xbox response and existing indoor behaviour.|
|5|The Monarto mask improves visible breaks. Right edges, common pit joins and absolute elevation remain uncertain.|Collect a reverse pass and independently georeferenced controls. Prioritise the D exit and common hook. Review conflicting Bolivar lengths before adding configurations. Keep the [registry](AUSTRALIAN_CIRCUIT_REGISTRY.md) current.|
|6|In software views the P1 tyre runs and outdoor pits still lack local variation. Dynamic mesh preparation dominates measured CPU work.|Profile live camera and shadow passes, visible tyre geometry, wet effects and moving drivers before altering quality. Use venue photographs for service access and pit landmarks.|
|7|Acoustic buffers matched. Hardware route changes, true multiplayer traffic and split-window transitions remain unobserved.|Listen to the tyre and engine mix outdoors and at P1 through HDMI with a live route change. Repeat a two-device rematch and independent second window when available.|

## Earlier priorities after 0.39.8

|Rank|Impact and evidence|Next decisive check|
|---|---|---|
|1|R3 confidence and connection. Host-side commands can expire in USB calls. The final return is now checked and the tuning screen reports active output. Actual lag, centring and rim torque remain unknown.|Capture low-limit Classic and column runs, initial direction, reversal, pause, neutral, kerb and reconnect. Compare firmware settings, physical range, USB report age, interruption counts, near-limit share and driver feedback.|
|2|Driver fit. Chest reach and collarbone continuity improved. Neutral forward RT8 spread is 140 mm and the peak wrist bend rose 0.46°. A single body size limits the assessment.|Match another seated driver at the same lens, grip and seat position. Check sleeve and torso overlap, wrist contour, fingers, knees and pedals under braking. Check loaded and kerb films in live Metal.|
|3|Race awareness. First right-side warnings precede both seed 19 contacts. The second impacts are nearly head-on in player coordinates. Dock recovery and human avoidance remain open.|Drive the wet start on pad and wheel, capture human trajectories. Assess rapid cue switching, adjacent separated lanes, deck crossings, network jitter and forward contact without adding an intrusive alarm.|
|4|Shared site accuracy. Monarto pit-path spread is 14.81 m. The B event sheet conflicts with club data. The Bend varies by 3.15 m. Several circuits lack reliable boundaries or vertical profiles.|Resolve independent station ties, aerial licensing, individual kerb endpoints and timing beams. Start with Monarto, Robinson Park, Auscarts and Port Elliot. Todd Road, Canberra and Eastern Creek need independent junction evidence before expansion.|
|5|TV readability and access. The new gauge is legible in captures, but meaning and seating distance need physical checks. Ultrawide secondary labels remain small.|Verify 4K fullscreen and scaled output including focus, physical D-pad, HUD height, VoiceOver, sound routing and an entire online rematch on two Macs.|
|6|Rendering, materials and performance. The new site adds 5,516 static triangles. Matched CPU samples show similar cost, with no GPU timing.|Inspect frame pacing, reflections and fine rail stability on device. Review distant vegetation, repeated indoor barriers, AI field, tyre spray, acoustics, powertrain loading and wet kerb sounds in motion.|
|7|Tyre forces and handling. Standard and optional models passed the same controlled tests. Production control behaviour remains the reference.|Compare against measured kart data and repeated human laps, including threshold braking and rapid transitions. Retain the existing Xbox tape and separate wheel profile.|

## Historical priorities after 0.39.7

|Rank|Player impact and remaining evidence|Next decisive check|
|---|---|---|
|1|Driver comfort is much improved in matched views. The furthest simulated shoulder still travels 84 mm. Fingers, sleeve twist, torso and helmet need dynamic review.|Compare neutral, sustained left/right, kerb and abrupt braking at both stops. Use shoulder landmarks and glove contact on a second real driver. Check live Metal depth, low-hand clearance and eye height before further adjustment.|
|2|R3 renewal now discards a stale first command. Actual steering feel, oscillation, firmware damping, cadence and latency are unknown.|At the previously tested low limit on a secured base, verify direction, pause and resume, left-right transitions and startup. Capture command rates, age, clipping and steering angle. Stop on unexpected force. Avoid changing Xbox defaults.|
|3|Race quality. Net four extra player contacts in the starts set, in the 100–300 m region at Robinson Park. No additional player walls there. The prior Dock slide remains.|Compare incident telemetry by driver pair, longitudinal overlap, lane choice and turn phase at fixed seeds. Check new seeds before accepting changes. Preserve nominal grip, brake and recovery tests.|
|4|4K cockpit usability, wheel and Xbox journeys. New route context helps comparison but secondary text is relatively small on ultrawide. Menu tests do not establish comfort.|Use real TV scaling and seated distance, focus, VoiceOver, HUD occlusion, layout changes, pause and rematch. Drive P1 and Monarto with analogue triggers and assess haptics. Test the relay on two Macs.|
|5|Geographic and surface evidence. Some aerial points are nearly 2 m from the fitted endpoint. Port Elliot still lacks a measured lap, and the Auscarts bridge is unresolved.|Start with the [strip fit](Validation/Circuits/fit.csv), high-resolution ground control and dates. Confirm Monarto and Bend variants. Investigate Eastern Creek and Canberra before adding routes.|
|6|Visual and acoustic credibility. Driver geometry costs a little CPU time. Commercial interiors have repeated barriers. Distant tree forms, subdued pit activity, spray and wet reflections need runtime review.|Measure Apple GPU and presentation pacing with opponents at 4K. Evaluate helmet scale, shadows, two-storey occlusion, dry versus wet response and signage at speed. Listen to indoor and outdoor pass-bys and HDMI switching.|
|7|Handling data and stability. Simulated force traces can miss real corner loads. Multi-window, UDP and long-session resource use are not exercised here.|Collect matched speed, steering, axle and brake traces, plus display-rate and long-session logs. Keep production controller handling and optional contact model independent.|

## Historical priorities after 0.39.6

| Rank | Evidence and player impact | Next decisive check |
|---|---|---|
| 1 | **R3 feel and steering precision.** Simulated reversals no longer request force on the old side of the filtered signal. The base can still have delay, attenuation or damping. Current gameplay produces forces at update cadence. | Compare the same secured, low-limit Classic and column runs. Record actual lock range, firmware profile, timing through neutral, direct changes, output near limit and any oscillation. Check pause, restart, hot-plug and cold launch before revising defaults. |
| 2 | **Preserve Xbox enjoyment.** All 2,160 command samples and handling traces match. Analogue feel and trigger rumble remain hardware questions. | Drive P1 and Monarto with the regular Xbox profile. Compare braking into a turn, a fast left-right, recovery, low-speed hairpin and race restart against build 72. Keep input-specific changes out of shared physics. |
| 3 | **TV and navigation.** Race rooms now have grouped code entry, visible roles and setup. The physical TV, native editors, readability from the seat and HUD above the wheel still need verification. | Exercise the complete two-Mac invite, code, finish and rematch flows on a real relay. Resize during entry and review focus, display scaling, high contrast, keyboard and VoiceOver, including the relay address. |
| 4 | **Close racing.** The Nuriootpa slide no longer causes the severe follow-up. There are two extra driver contacts in the starts set, one extra player contact in the field set and the dry Sport 107 Dock player wall strike remains at 7.20 m/s. | Review Dock at 64.38 m and P1 recoveries with new holdout seeds. Separate avoidance from independent player limitations. Keep both known slide tests and retain finish and burden checks. |
| 5 | **Frame delivery and visuals.** CPU mesh p95 improved. P1 and Nuriootpa gained 0.33 and 3.78 MB of static mesh data. Backdrop trees still show some stiff forks and empty seating is visible. | Measure Metal frame time and presentation intervals on the rig. Check 4K shadows, wet glare, driver hand clearance, vegetation at speed and pit signage. Profile visibility and GPU memory before adding density. |
| 6 | **Vehicle and tyre evidence.** Four-contact, chassis and trail assumptions remain provisional. Complete simulations cannot establish real brake bias, grip or caster feel. | Compare measured lap and wheel traces, load and recovery under combined braking. Keep the contact experiment opt-in. |
| 7 | **Audio, network and stability.** Pass-by and venue audio buffers are repeatable. HDMI routing, loopback UDP and dual-window behaviour remain unverified. | Listen to tyre and motor transients indoors and outdoors, switch HDMI devices under load and run a long split-screen session. Check routed audio, window ownership and reconnection with real devices. |

### Historical priorities after 0.39.5

| Rank | Player impact and evidence | Next check |
|---|---|---|
| 1 | Steering connection. The stale reversal is reproducible and fixed on a simulated USB link. Real response, effort, saved settings and hot-plug remain unverified. | Compare Classic and R3 column on one secured base at equal low limits. Collect host gaps, queue and write timing, direct reversals, headroom and driver observations before changing torque scaling. |
| 2 | Controller play and cockpit setup. A frozen command tape cannot measure enjoyment. Wheel-first setup previously required a mapped steering device. | On physical Xbox and R3 run cold start, controls, race, pause, camera, rematch, relaunch. Compare low-speed corrections and a high-speed reversal at Monarto, trigger overlap at P1 and pedal travel at rest. Verify D-pad repeat and accessibility with VoiceOver. |
| 3 | TV navigation, HUD and frame pacing. The matched setup pages solve the narrow control sheet. Physical display switching and scale are still unknown. | Switch windowed to 4K fullscreen mid-menu. Check focus, contrast, overscan, track catalogue, online room entry, raised HUD, split timing and map readability at seating distance. Capture input-to-frame latency and Metal GPU timings at two resolutions. |
| 4 | Contested racing. Both severe Pro 100 wall strikes are resolved in simulation. The original grids gained nine contacts, including five for the scripted driver. On fresh grids P1 rivals recorded 24 wall hits and one dry Nuriootpa encounter with the player reached 7.32 m/s. | Review the first lap of dry Pro 107 at 91.23 m. Inspect P1 recovery and ordinary starts in motion. Retain both sets of earlier grids and compare with new starts, contact speed, finish time, player burden and real driver judgement. |
| 5 | Vehicle behaviour. The production 120 Hz tape, combined brake scenarios and sprint checks passed. Existing tyre/load assumptions are still approximations. | Keep four contacts experimental. Compare slip recovery, axle unloading and trail braking against independent driver evidence. Retain the controller baseline. |
| 6 | Venue, kart, camera and effects. Low road edges and joined pit modules improved in the matched views. The far hills, open paddock and empty spectator areas still stand out. | Review Metal shadow stability, road glare and wet spray, mesh visibility and materials from cockpit and trackside at speed. Check driver posture, hand clearance and camera comfort on both devices. Profile vehicle mesh construction before adding detail. |
| 7 | Audio, multiplayer and stability. Offline pass-by and room responses reproduce. Real TV audio routing, two physical windows, UDP and internet races were unavailable. | Run a long indoor/outdoor session including HDMI route changes, pause, room reconnect, finish and rematch. Listen to revs, tyre scrubbing, spatial balance, room decay and mix at racing volume. |

### Earlier priorities · 0.39.3

1. Compare **Classic** and **R3 column** on a secured base at matching low limits. Record reversal, slip lightening, oscillation, USB timing and pause/resume. Use the [instructions](README.md#moza-r3-force-feedback--experimental). Keep the new profile optional until verified.
2. Confirm the new menus on the cockpit TV with the physical pad and wheel. Inspect the [gallery](dist/Rig%20Review/index.html) alongside a live fullscreen run. Verify the scrolling catalogue, HUD, rematch, room entry and input hints at seating distance. Measure frame time on Metal.
3. Compare real Xbox play on Monarto and P1, including braking while turning and a quick reversal. All 2,160 control samples match the previous build. Subjective playability and hardware latency need their own checks.
4. Continue investigating the scripted driver’s linked Dock wall strikes. Separate kart contact, barrier contact and recovery. Preserve the original test driver and start seeds. Record the effects of changes on all four tracks.
5. Keep combined-slip validation, outdoor and indoor Metal comparisons, HDMI audio and live network play open. Check dual-window operation on a Mac with a window server. See [results](VALIDATION_RESULTS.md).

## Evidence at intake

| Rank | Experience and evidence | Acceptance test |
|---|---|---|
| 1 | R3 reported light, vague and difficult to set up. Default feedback mixes centring, axle force and fixed road texture. A busy USB queue drops newer commands. | Preserve tested polarity, limits and cancellation. Inspect aligning moments, reversal, lightening at slip, queue age, successful report frequency and timing. Verify on the actual wheel before sign-off. |
| 2 | The TV home screen uses 440 logical points of a 3840-wide layout. Settings and setup waste most of the display. | Inspect all main pages at small, HD, ultrawide and 4K sizes, including 2× logical scaling. Validate focus and quick return to racing. Check actual cockpit viewing distance. |
| 3 | Xbox playability is a strength. Gameplay changes risk losing it. | Freeze a deterministic thumbstick and trigger sequence, verify primary driving and rumble regressions, check pad and wheel menu journeys. Real pad play remains a separate gate. |
| 4 | Experimental sprint runs wide and slides under hard braking. | Preserve production driving. Validate the brake sweep, driver matrices and controlled tests against measured tyre and steering data before promotion. |
| 5 | GPU frame pacing, two-player window, HDMI, wheel and UDP tests have platform gaps. | Re-run on a Mac with those devices, report measured GPU and HID results separately from offline renders. |
| 6 | Residual workshop occupancy, distant terrain, wet transitions, audio and traffic interactions. | Review matched captures, race contacts, opponent pass-bys and the complete launch to rematch flow. Keep evidence for the first 14 phases. |

## 30 December 2026 · 0.43.1 (100)

P0 launch and sustain signed builds, legal Nuriootpa recovery and distribution rights. P0 for sales only, test every transaction path or withhold the offer. P1 confirm studio focus, physical impact mix, Xbox corrections and wheel safety. Existing pit, posture and Port Elliot evidence gaps remain.

## 30 December 2026 · 0.44.1 (103)

P0 signed Apple builds and legal finishes, store and rights checks. P1 sustained input and camera comfort, impact listening, Holden Hill and Villawood evidence. P2 native Windows core probe on x64. [Build 103 review](Validation/Presentation/README.md).

## [Indoor preview](Validation/IndoorPreview/README.md) · 30 December 2026

Check Port Melbourne contact frequency, Elizabeth South ramp readability and ceiling shimmer with hardware. Keep commercial release pending. No new ScadBox limitation identified.

## Control preview follow-up

Recheck Elizabeth understeer against Hindmarsh with Xbox at matched speed and at full lock. Verify Session details with five clean laps. [Reproduction](Validation/IndoorControl/README.md).

Elizabeth Xbox handling remains a playtest priority. Compare sustained turning and exit stability with Hindmarsh at Full after the rental preset change. Investigate the remaining faster scripted lap contact separately from player feedback.

### Production gates
1. Resolve long timed race classification and event restoration. Qualifying and pit staging require live opponents and route-specific evidence.
2. Investigate Port Melbourne contacts with player and AI traces. Compare low-speed exits of weight-matched rentals. Preserve Hindmarsh and Canberra.
3. Test the event picker, results and interruption handling on small phones and iPad. Verify Mac wheel and controller focus at cockpit distance.
4. Obtain plans for Bayswater and dated laps for Braybrook and Villawood. Retain outdoor terrain, lighting, audio and driver quality work.

## Emu Karts preview · 30 December 2026

Compare Night legibility against Standard in motion, especially Elizabeth and the Port Melbourne pit opening. Check mobile texture memory, temporal stability and Xbox navigation. [Preview evidence](Validation/Emu/README.md)
