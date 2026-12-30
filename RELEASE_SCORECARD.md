# Release quality · 0.45.1 (105) · 31 December 2026

**Hold distribution.** This assessment grades readiness of the available experience. Unacceptable means a blocking failure or missing deliverable. Functional but unfinished means a working path with important gaps. Good means convincing evidence in the tested context. Release quality requires the device, reliability and presentation gates to pass. Excellent additionally requires outstanding player feedback. No area has earned either of the last two grades yet.

## Highest impact decisions

1. **Device play is unproven.** Run the three modes on Mac, iPhone, iPad and Apple TV. Require reliable return to menu, neutral input on interruption, no touch dependency on TV, and repeatable frame pacing on a twenty-minute run. SDK checks now include tvOS. Runtime sign-off is open.
2. **Event continuity.** Classification now writes the next round before leaving results on mobile and TV. Force-quit at the first results screen, restore the same field, points and grid, complete the final, and confirm no stale resume. Still check exiting while AI classification is pending. Mac simulated sessions alone cannot close this.
3. **First race friction.** Remove the empty kart choice and development diagnostics from the public path. Mac renders show setup one selection earlier. Mobile now identifies Electric inline. Verify discovery with touch, a pad and a remote, including return focus. Mac setup still looks like a form.
4. **Circuit eligibility.** Reach 20 distinct supported venues. Five consumer candidates remain eligible, all provisional. Research builds have 17 provisional venues, 22 layouts including five additional layouts. Twelve indoor venues are in the local Mac preview. The separate Elizabeth South onboard study counts toward neither total. No change this cycle. Seek a labelled Moore Park Sprint plan and a matching dated lap, then independent full laps showing the six PowerPlay ramps and pit connections. Keep uncertain pits closed.
5. **Commercial trust.** Prove purchase, interrupted purchase, offline entitlement and restoration in sandbox. Hold branding, pricing, rights, privacy, signing and platform metadata for approval. Do not expose untested sales options on TV.

## Evidence by experience

|Area|Assessment|Reason|
|---|---|---|
|First impression, brand identity|Good|The existing helmeted emu, stripes and cream type carry through the Mac menu and TV shelf. Name and icon remain proposals.|
|Main menu, track selection|Good|Three modes read clearly on the Mac renders. Recognisable course outlines and location names survive the TV layout study. Live focus, motion and distance legibility are open.|
|Garage, customisation, kart variety|Functional but unfinished|The sole public electric kart needs no chooser. The Mac setup panel still has small controls. TV offers preview, colours, number and livery but needs full controller use testing.|
|Time Trial|Good|Host sessions preserved the selected kart and route through retry and relaunch. TV shows splits and signed delta. Check a real PB and ghost after suspension and cache eviction.|
|Quick Race|Good|All eligible sites entered, paused, restarted and reopened in the host harness. Race traffic and starts still need a player.|
|Race Event|Functional but unfinished|The four-round host exercise produced qualifying times, changed grids and cumulative points. TV shows final winner and standings. No evidence of a complete physical pit and formation journey. Presets are game rules.|
|Indoor racing, driving enjoyment|Good|Player reports favour Hindmarsh and Canberra. Preserve handling and lighting. Training power still needs a comparative exit and braking playtest.|
|Outdoor racing, graphics|Functional but unfinished|Reported repetitive scenery remains unresolved. No live Metal comparison in this pass. Require matched shots before changing scenery.|
|Controller gameplay, touch controls|Functional but unfinished|Input paths compile and TV pauses on lost gamepad. No controller handoff, multitouch or Siri Remote playthrough.|
|Wheel gameplay, force feedback|Functional but unfinished|Existing Mac software path only. MOZA R3 force direction, clipping, centre and safe stop need hardware. No TV wheel requirement.|
|Camera quality, driver animation|Functional but unfinished|Cockpit references show a readable wheel. Full-lock elbows, upper arms and motion need a recorded steering sweep.|
|Audio, race atmosphere|Functional but unfinished|Isolated indoor contact playback has short, similar thuds. Judge plastic versus tyre at matched speed in traffic before changing the mix.|
|AI opponents|Good|Host event fields reached classification across the six runs. Close packs, blocked grids and pits remain unproven on device.|
|Monetisation, progression|Functional but unfinished|Local product fixture and offline-study exclusions exercised. No real receipt, cross-device sync or restoration test.|
|Accessibility|Functional but unfinished|Large TV actions and focus styling exist. Small secondary prompts in the Mac study warrant a distance check. Test VoiceOver and alternate controller labels.|
|Performance, stability|Functional but unfinished|Host regression suite passed. No sustained GPU, thermal, memory or lifecycle results on target devices.|
|Platform compatibility|Functional but unfinished|Apple SDK links passed. Windows only has a portable simulation comparison on Mac.|
|App Store and Steam preparation|Unacceptable|No signed submission candidate, validated store captures, Windows game executable or Steam depot.|

## Evidence and limits

Local review folder `dist/RC review` contains matched Mac menu renders, a qualifying result, automated logs, contact samples and two Mac-rendered TV compositions with fixture state. These images cannot establish tvOS rendering, focus or store screenshot eligibility. See [validation](VALIDATION_RESULTS.md) and [platform gates](PLATFORM_COMPATIBILITY.md). No simulation, real circuit geometry or ScadBox changes. No new reproducible ScadBox finding.
