# Player feedback register

Reported 29 December 2026 after the 0.40.1 checkpoint. The exact played binary, camera, kart, directions, assists and physical display were not specified. Reproduction below describes checks to perform. Priority reflects impact on a driver. A passing simulation is never a substitute for another drive.

|ID|Original player observation|Venue and input|Priority and reproduction|Hypothesis at intake|
|---|---|---|---|---|
|01|Overall, the game played similarly to previous versions but looked better.|General, unspecified|Preserve. Compare familiar sessions.|Recent visual work preserved the driving experience.|
|02|Outdoor circuit gameplay generally felt good.|Outdoor, unspecified|Preserve. Repeat a familiar lap.|No reported handling regression outside steering.|
|03|Steering using the Xbox controller was somewhat difficult on outdoor circuits.|Outdoor, Xbox|High. Small corrections on a straight, turn-in, then a quick reversal.|Stick response, speed, camera or vehicle response could contribute.|
|04|Pit entry and exit accuracy was a noticeable problem at some outdoor circuits, particularly Monarto and Nuriootpa.|Monarto and Nuriootpa, layouts and input unspecified|High. Approach from the circuit and rejoin in each direction used.|Connection location, direction, signs, collision and timing need separate checks.|
|05|Distant terrain elevation and surrounding geographic features do not always feel accurate.|General, unspecified|High. Compare skyline from eye height.|Extent, source resolution, registration or culling.|
|06|At Port Elliot, the scenery looking north appeared relatively convincing, but the landscape looking south towards the coast appeared less convincing.|Port Elliot, unspecified|High. Compare fixed compass bearings.|Coverage may differ by direction.|
|07|The hills and residential development south of the Port Elliot circuit did not appear sufficiently representative of the actual location.|Port Elliot, unspecified|High. Check the visible southern ridge behind the commercial yard.|Terrain extent and missing residential evidence.|
|08|Driver arm positioning has improved, but upper arm movement during steering may still be too pronounced or unnatural.|General, unspecified|Medium. Compare straight, transition and full lock.|Distinguish joint motion from sleeve silhouette and perspective.|

## Investigation ledger

All eight observations remain open for player confirmation. Preserve 01 and 02 as regression baselines. Compare against [automated evidence](Validation/Playtest/) and [the validation ledger](VALIDATION_RESULTS.md).

### Build 79 · 29 December 2026

|ID|Finding and intervention|Evidence available|Player follow-up needed|
|---|---|---|---|
|01–02|Kept the core physics, camera controls and default sensitivity. Do not infer handling quality from the improved image.|Three P1 benchmark modes match the prior release. Default stick and wheel command replays match the saved baseline.|Yes. Repeat the familiar indoor and outdoor combinations first.|
|03|Cause of difficulty unknown. Low has a steep end to its cubic curve. Added optional Circuit to redistribute that travel without delaying the first correction. It takes more lock halfway through the stroke.|[80 simulated steps and reversals](Validation/Playtest/stick.csv). On the fast two-stroke the last 5% adds 0.227° instead of 0.339°. No pad or driver test here.|Yes. A/B Low and Circuit in the same outdoor kart and camera. Distinguish straight corrections, holding a bend and flicking back.|
|04|Confirmed a tangent error and the old fabricated return loop. Shared the Monarto endpoints, separated the Robinson Park grid paths and excluded the gap from pavement. Which gates the clubs use on a given day remains open.|[Plan overlays and test notes](Validation/Playtest/README.md). Nine approach-to-merge runs without contact. The route change at Robinson Park is provisional.|Yes. Identify the direction, nearest corner and which opening is actually used. Check the stopped transfer and rejoin.|
|05|The prior race-area grids clamped at their edges and separate generated hills set the skyline. Monarto, Robinson Park and Port Elliot now use wider matching fields. Other venues retain their prior coverage.|[Ground cross-sections](Validation/Playtest/port-profile.csv) and paired views. Terrain grids are regional estimates.|Yes. Name the direction and nearby landmark if the skyline still disagrees.|
|06–07|Missing coverage, an invented group of houses and heavy clear-weather extinction all contributed. Rebuilt around the mapped streets and footprints. The modern development pattern is an imperfect proxy for a historical venue.|[Port Elliot review](dist/Playtest%20Review/index.html#port). The model screens the sea due south. Historic density, colour, building height and survey accuracy are open.|Yes. Compare north and south in the same weather. Identify a house line or hill crest that should be visible above the yard.|
|08|Confirmed the driver was following the unbounded stick demand relative to the limited front rack. The wheel, hands and torso now share the steering column. Kept the load response and bone lengths.|[Paired replay](dist/Playtest%20Review/Monarto.mp4). Elbow displacement from rest peaks at 13 mm versus 128 mm on the larger reversal. This does not establish comfort or full-lock realism.|Yes. Compare a fast bend to a slow hairpin, in cockpit and chase. Note glove contact, elbow movement and shoulder roll separately.|

### Player follow-up · 29 December 2026

After the build 79 handoff the player reported “1 3 4 all good. Didn’t try 2 yet.” Exact binary, direction and hardware settings unspecified. This refers to the four handoff checks, not the register IDs.

|Check|Register ID|Decision|
|---|---|---|
|1 · Monarto and Nuriootpa pit access|04|Player accepts the change. Retain it. Gate survey and operational verification remain separate.|
|2 · Port Elliot coastward view|05–07|Untested. Keep the south-facing comparison open.|
|3 · Outdoor Xbox steering|03|Player accepts the change. Keep existing sensitivity choices and defaults.|
|4 · Arm movement|08|Player accepts the change. Keep the rack-driven pose and replay checks.|

Requested new tracks at Pro Karts Pooraka, Kartmania on Port Wakefield Road and Drift City Elizabeth. This is a content request. No player has assessed the new layouts yet.

## 29 December 2026 · after the build 80 handoff

The player requested “ozecarts at Holden hill and southern go kart club Waterloo corner and xcarts in Evanston south”. This is a content request. No driving observation or input device was reported. The catalogue uses the operators’ names OZ EKARTS, Southern Go Kart Club and X Karts. First playable versions are in build 81. Verify the five layouts locally, beginning with the junction at Southern and the slope at Holden Hill. Keep the player’s earlier acceptance of 1, 3 and 4. Port Elliot south (2) remains untried. Automated AI wall contacts are tracked separately in validation.

## 29 December 2026 · additional venue request

“And mallala kartdrome” requested another venue after the northern group. This was a content request with no reported fault, severity, device or reproduction steps. Build 82 adds a first clockwise version. [Automated and visual checks](Validation/Mallala/README.md) support playability. No player feedback on Mallala yet. Verify the link and final left-right sequence before prioritising smaller scenery changes. Port Elliot south is still untried.

## 29 December 2026 · Pooraka source supplied after build 82

“Pooraka: but you should be able to get this from osm too?” The player supplied a west-up aerial and asked about OSM coverage. Source request for the outdoor circuit, no playtest fault, input or severity stated. The OSM index identifies a karting pitch. Raw geometry remains unchecked. The new [local trace and lap](Validation/Pooraka/README.md) supersede the earlier generic geometry. The direction, stripe and two workshop mouths still need independent confirmation. No player verdict on build 83.

## 29 December 2026 · build 83 to 84 · provenance

The player reported real venue names applied to plausible invented geometry, and specifically chose “Keep Drift City blocked for now”. High priority across configurations, independent of control device. Confirmed in the former catalogue and local tangent definitions. The seven-turn crossing study is blocked in normal play, saved events and rooms. Its research request is parked. No additional player action on Drift City. This is a content policy decision, not validation of the other estimates. Prior checks 1, 3 and 4 remain accepted, with Port Elliot south still open.

## 29 December 2026 · after build 84 · Drift City source supplied

The player provided the [YouTube link](https://www.youtube.com/watch?v=qA35SE1ghsw) and named the local 1080p MP4 in Downloads. This supplies reference evidence for the earlier authenticity concern. No new gameplay observation, device or change to the block was reported. The [team review](Validation/Rentals/DriftCity.md) found a route conflict. The original onboard request is fulfilled. No repeat file or driving test requested.

## 30 December 2026 · build 88 follow-up

No new player report. Retain the 29 December handoff decisions. Automated Pooraka contact results belong to validation only. Coastward Port Elliot and the physical R3 pause test remain open.

30 December 2026 · Build 89 engineering follow-up only. No new user verdict. Keep the accepted stick, pit and arm behaviour. Port Elliot south remains open. On R3 Column, compare gentle left and right bends before and after pausing into Settings and resuming. If the rim goes light, copy diagnostics including R3 after park and Active gaps, plus the direction and firmware version.

30 December 2026 · Build 90 engineering checks only. Try Australia using the controller or wheel at TV distance. Check whether the upper filter row is easy to find, whether the current choice is readable and whether changing state and returning from the garage preserves the intended layout. No new user verdict on prior driving or display reports.

30 December 2026 · The user supplied the complete Canberra map and guide. This establishes route evidence only. No new driving verdict. For a future ACT session check turn 4, the 7–9 transition and the run from 14 to the timing line.

30 December 2026 · Two Canberra references received. Adult timed lap and third-person staging views reviewed. No player verdict on build 92. Keep physical steering, TV navigation and Port Elliot checks open.

30 December 2026 · Player requested investigation of Canberra pace without time matching. [Build 93 report](Validation/Canberra/Comparison.md). No new subjective acceptance. Check T1 turn-in, T4 traffic, T12 wall clearance and whether T15 can be taken on a lift. No change to controller input curves.

## Canberra · build 94

Developer follow-up only. [Pixel estimates](Validation/Canberra/Scale.md) do not resolve the residual 5.286 s or establish how the kart feels. No new subjective sign-off.

## 30 December 2026 · 0.41.0 (95)

User requested a solo Mac and mobile release and could not supply further Canberra dimensions. Width uncertainty remains open. No new subjective driving or hardware sign-off.

## 30 December 2026 · 0.42.0 (96)

No new user testing. Outdoor steering, R3, upper arms, pits and geographic feedback remain open. Port Elliot is development-only pending route evidence. Touch, impact and faster pilot checks are engineering results.

## 30 December 2026 · 0.43.1 (100)

User reported unpleasant barrier impacts before build 100. Circuit, device and impact speed unknown. High priority. The former shared one-shot and mobile full-level trigger were reproducible implementation issues. Their perceptual contribution remains uncertain. Compare [both clips](Validation/Consumer/README.md), then repeat light, head-on and sustained wall contacts on P1 and Monarto. Open pending player feedback. No prior steering, wheel, posture, pit or landscape observation closed.

## 30 December 2026 · 0.44.1 (103)

User report after build 100, device unspecified. High priority awkward cameras, generic HUD and speed type, excess countdown instructions and public operator branding. Check launch, rolling start, camera cycling and restart. Analysis views were persisted, the dashboard overlapped the kart and the handover included text. Build 103 addresses these with two road cameras, condensed instruments, lamps and geographic titles. Requested mph and km/h available. Positive reference experiences are Hindmarsh and Canberra. More indoor circuits and Windows with Steam requested. Impact sound remains open. Camera comfort, listening and readability require player confirmation. [Build 103 review](Validation/Presentation/README.md).

## 30 December 2026 · Indoor lighting preview

Player liked the lighting direction and improved HUD. Ceiling reflections on the track could distract. Throttle and brake percentages unnecessary. Exact venue and device unspecified. Medium visibility priority. Reduced and broadened the overhead highlight on rough horizontal surfaces while retaining lamp glare. Kept icons and bars, with exact values available to accessibility tools. [Matched offline views](Validation/IndoorPreview/README.md) inspected. Confirm in motion. Player also requested more indoor options including Elizabeth South. Port Melbourne and the filmed Elizabeth South study now selectable offline. Both need user driving feedback.

## 30 December 2026 · Indoor Preview follow-up

- Elizabeth South electric, Xbox at speed. Player reports much greater understeer than Hindmarsh. High priority. Lower model grip and the speed-sensitive rack limit both reduce yaw. A stick-only adjustment is in Control Preview. [Telemetry](Validation/IndoorControl/README.md) supports a stronger response. Physical retest open, particularly at full lock.
- Paused time trial, Elizabeth South. Player screenshot shows a crowded action list, tyre data, corner losses and five lap records competing at once. Moved analysis to Session details and shortened the study heading while retaining the estimate notice. Check with a populated best-lap table and Xbox controls.

## Elizabeth follow-up · Handling Preview
After Control Preview the player still reported massive Xbox understeer at speed versus Hindmarsh. High priority, open for replay with the same electric power. Full stick exposed a grip ceiling. Compare turn-in under power and on a lift into the covered left. No real tyre measurements. The request to remove research qualifiers from player screens is implemented. [Tests and captures](Validation/IndoorControl/Handling/README.md).

## Production brief · 30 December 2026
Player reports enjoyable indoor racing, particularly Hindmarsh and Canberra, and improved lighting. Preserve both benchmarks. Menus remain unattractive, outdoor locations bland and some slow karts less fun. More Australian tracks, animal branding and realistic multi-session events requested. Specific slow kart, device and build unknown. High priority. [Event preview and comparison tests](Validation/ProductionEvent/README.md) address navigation, scoring and driver continuity. All subjective findings remain open. No physics change from the acceleration comparison.

## Emu Karts preview · 30 December 2026

Player liked the full-screen circuit identity and requested direct selection, less distracting floor glare, brighter night barriers and individual Emu Karts liveries. Implemented in the preview. Hardware, device and subjective follow-up remain open. [Preview evidence](Validation/Emu/README.md)

## Canberra inside barrier · 30 December 2026
User screenshot 180f4171 shows detached dark hardware on the inside return near the 06 and 07 signs. This is evidence of a game rendering defect only. TrackFitout uses rigid 0.41 m tangential extensions even at compressed rail joints. TrackEdges collides with the continuous faces, independent of these props. Keep the surveyed/estimated routes, wall faces and timing unchanged. Omit ill-fitting decorative hardware on compressed bends. Check the return at night from the driver seat.

Driver Studio · Review cross-platform full-screen controls, unlocks, wraps, decals, underglow, and partial next track tile on hardware. Check that cancel discards all changes, including after viewing locked colours. Verify keyboard dismissal on small phones. Confirm perceived passing space in Holden Hill traffic after widening. No subjective closure yet.

## 30 December 2026 · Version 1.0 brief

Preserve the recent lighting and indoor handling. Use Hindmarsh and Canberra as benchmarks for close racing. First priorities are attractive, consistent menus, a recognisable Australian animal identity, national indoor expansion and credible multi-session events with qualifying, staging, pit departures, reverse grids and points. The player still finds outdoor scenery bland and some slower karts unsatisfying. Compare exit response, sound and opponent pace before changing top speeds. The preference for Emu Karts is provisional. No approval for a rename or store launch.
