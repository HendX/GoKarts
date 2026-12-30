# Presentation and indoor research · 0.44.1 (103)

30 December 2026. [Baseline](before.jpg) · [Revised start](after.jpg) · [Driving in mph](moving.jpg) · [Menus](menus.jpg) · [Checks](checks.txt)

## Review

Use bash Tools/Validation/run.sh GridReview .build/grid after release tests. Append --moving for a separate mph preference suite and 246 simulation steps at 60 Hz with 65% throttle. The camera pair for each route uses the same simulation state. The rival grid can vary between runs. The order is Hindmarsh Race, Canberra Time Trial and Monarto A Race. These are CPU scene and SwiftUI captures at 1280×720. No live Metal footage. MenuReview --shipping --consumer small tv uses 1000×700 and 3840×2160 with a silent audio stand-in to exercise the settings layout.

The centre dash obscured the player's kart and the old time trial counted down with text. Revised frames keep the plate and lane visible. Both starts now accumulate three red lamps, extinguish on release and clear by the moving frame. Time Trial can still await the stripe. The simulation release clock and driving inputs were retained. The physical gantry and overlay can both appear at Hindmarsh. Judge visibility during real movement. Driver and Chase are the consumer cycle. Research views remain in development. Steady view omits additional acceleration, engine and surface camera translation while preserving the seat anchor. No general wall-occlusion fix or continuous animation review.

Settings default to km/h, with conversion at presentation. Developer benchmark exports, retained Formula lessons and data interchange keep their original units. Circuit IDs, PB keys, licensed ownership and clean stamps remain separate from public labels. Additional glove trim is optional in saved profiles and follows body colour until customised. The old four-slot Coast description is superseded by five slots. No purchase test executed. Impact gain defaults to normal. Soft halves incoming amplitude and Off suppresses contact strikes. Compare one scrape followed by a stronger contact at the same volume. No new material claim.

## Research

Coverage increased from 59 to 63 sites, 43 to 47 researched, 65 to 70 registered configurations. Four sites with topology support for normal play, seven blocked sites with numbered requests, zero verified. The release pool remains four free venues and seven routes including two indoor sites and two indoor routes. New records represent research. No course promoted. [Sources](../Circuits/evidence.json) and [national table](../../AUSTRALIAN_CIRCUIT_REGISTRY.md).

- SA [Holden Hill plan](https://ozekarts.com.au/track/) now inspected. See [diagram study](../Circuits/holden-trace.svg). From the left stripe toward T1 the numbered sequence is RRLLRRRLRR. The old generated study disagrees at eight of ten turns. Its reverse differs at four. A four-turn cyclic shift of the reverse matches signs only. The published 188 m cannot verify the beam or bends. Manually sampling the diagram yields about 2670 display pixels of chords. A roughly 20 px band would scale to about 1.4 m, so treating the line as surveyed edges is unsafe. No physical width adopted. Run python3 Tools/Validation/holden_plan.py. The existing lab ribbon is flagged as disputed.
- NSW [Villawood](https://extremegokartingsydney.com.au/tracks/) inspected both diagrams. Extreme 2.0 has a transverse overpass with two lanes underneath. Sprint 2.0 bypasses the central loop. Keep the 500 m reference on Extreme only. Resolve pillar positions and ramp lengths with dated laps before modelling.
- VIC [Braybrook Standard](https://kartingmadness.com.au/braybrook/go-karting-track/) has a visible folded return but no clear timing arrow. A separate page named Bayswater is not sufficient to transfer geometry. WA [Belmont](https://hivoltageentertainment.com.au/go-karts/) reports over 350 m and 7 m wide. QLD [Garbutt](https://www.pitstopkarting.com.au/) reports 200 m by 6 m. Both need route-bearing evidence.
- Rechecked leads for [Kingston](https://hyperdrive.racing/), [Canberra](https://powerkarts.com.au/track) and [Darwin](https://darwinkarthire.com.au/). No defensible new indoor configuration established. No footage inspected. No new rights assumed.

## Next gates

Test camera changes through restart, a full race, replay and foreground restoration. Verify controller, wheel, touch, larger text, safe areas and settings with real audio active. Confirm mobile preferences after process termination. Check glove trim on purchased and restored profiles. Retest the known Nuriootpa recovery problem, contact fatigue and speed readability from the cockpit. Signed hardware testing, StoreKit, sandboxing and content clearance remain required.
