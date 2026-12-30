# Emu Karts indoor preview · 30 December 2026

This preview supersedes the earlier Event Preview scope. Bundle, preferences, score keys, product IDs and existing candidate route IDs stay stable. Emu Karts is the player-facing name. Name clearance and final store assets remain open. No distribution.

## What changed

- The consumer grid has one electric class on Hindmarsh, Port Melbourne, Elizabeth South, Holden Hill and Canberra. Port Melbourne uses the game's electric class. Labels describe the game offering. Holden Hill uses the numbered operator plan under a new route ID. Four candidate layouts remain eligible for clean-layout stamps. Elizabeth is the existing offline exception, excluded from resume and rewards. Old outdoor stamps still count towards previously earned colours. The controller steering profiles are unchanged.
- Time Trial, Quick Race and Race Event open directly into circuit choice. The selected tile is the confirmation action. Garage has one Kart type button. Choose kart contains Electric and the Mac tuning page. The separate home replay shortcut and navigation legend have gone. Mac LB/RB or LT/RT step through choices on home and circuits. On the race setup page LB/RB change length and LT/RT select rival skill. Mobile triggers step circuits and bumpers change laps. On-track bindings are unchanged.
- [Circuit comparison before](before.png) and [after](tracks-small.png), [race setup](event-setup-small.png) and [kart selection](kart-picker-small.png). Offscreen SwiftUI preview at 1000 × 700 and 3840 × 2160. No physical TV or controller sign-off.
- Eight original generated Emu Karts prints in Sources/Apex/Brand/Murals.png. Game art only. The game maps each to four mipmapped strips, reusing the existing material array. The extra 32 × 256² RGBA8 slices cost about 10.67 MiB per complete mip chain, plus CPU storage. Check peak memory on phones. Fixed wall cameras found four distinct panels each at Hindmarsh, Port Melbourne and Elizabeth South, three at Canberra. [Wall captures](Murals). Grid opponents keep their own colours and artwork across heats. Driver Studio controls player paint.
- [Standard floor before](reflection-before.png) and [after](reflection-after.png). In the four matched 1280 × 720 driver views with braking, the lower 295 rows darkened by at most 3–4 eight-bit luma levels. This is a comparison of the shared software shader. The high-window attenuation in the Metal mirror pass needs a GPU run. Brake emission and grip are unchanged.
- Night is optional and visual only. Check barrier continuity, red brake visibility, apex contrast, eyestrain and frame pacing in motion. The effect is artistic and does not represent actual facility lighting.

## Reproduce

Run release XCTest with ShippingTests, ConsumerTests, FleetTests, RigJourneyTests, DrivingEventTests, navigation and race suites. Then run the following from the project root.

```sh
bash Tools/Validation/run.sh MenuReview .build/menu --shipping --consumer small tv
.build/check-MenuReview .build/menu --shipping --meeting small
bash Tools/Validation/run.sh ConsumerReview
bash Tools/Validation/run.sh MobileReview 0.75 --stick --meeting
bash Tools/Validation/run.sh DecalReview .build/walls
bash Tools/Validation/run.sh LightReview .build/standard
.build/check-LightReview .build/neon --night
```

[Eight Mac session checks](sessions.txt), [12 Mac event rounds](meetings.txt) and [12 host mobile simulation rounds](host-laps.csv) completed during the iteration. The pilot had contacts, especially at Port Melbourne. Do not infer controller feel from these laps. The shots use the software renderer, without Metal-only reflections, temporal resolve or bloom. Validate physical Mac, iPhone and iPad behaviour before release.

## Barrier pass

[Standard](Standard/elizabeth-driver-on.png) · [first night pass](initial-night.png) · [illuminated barriers](Night/elizabeth-driver-on.png) · [Hindmarsh chase](Night/hindmarsh-chase-on.png) · [4K circuit screen](tracks-tv.png)

The existing rail faces carry side and relative profile height. Cyan and violet strips follow this profile, including Elizabeth's face covers, without moving collision geometry. The lighting setting resets on relaunch. Ground colour is an approximation from the road edges. It can persist across a rail opening at Port Melbourne. Bodywork bounce is a directional approximation. No geographic claim is made for any of these lights. Keep Standard as default.

The final lighting comparison produced 32 offscreen frames across four circuits, two camera positions, two brake states and two light presets. The matching pair for Elizabeth South includes the driving line. Use the same assist settings for a hardware comparison.

Final focused XCTest run covered 97 cases, with 96 passes, one window-server skip and zero failures. Twelve research protocol tests passed. The Mac app passed local signature verification and both iOS SDK links succeeded. No live Metal or device sign-off.

## Grid and reverse lighting · 30 December 2026

[Home](Grid/home-small.png) · [Circuit](Grid/tracks-small.png) · [Deck preview](Grid/levels-small.png) · [Setup](Grid/garage-small.png) · [Trial](Grid/trial-setup-small.png) · [Pause](Grid/trial-pause-small.png) · [Settings](Grid/trial-settings-small.png) · [Instruments](Grid/hud-small.png)

Mac consumer pages share the circuit livery. The wordmark goes back, as do Escape and pad Back. Trial ghost selection and assists live under Settings. Resume, Settings and Main Menu are the pause actions. Results retain retry. The deck illustration uses the current model's station heights with vertical exaggeration for legibility. Reduce Motion freezes rotation. Elevation, distance and direction evidence are unchanged. No new route admissions.

[Normal braking](Grid/hindmarsh-chase-on.png) · [Same grid reversing](Grid/reverse-hindmarsh-chase-on.png) · [Twin lamps](Grid/reverse-elizabeth-chase-on.png)

Drive publishes selected reverse gear to the pose. The renderer changes only the instance's lenses and tags the matching ground reflection, leaving red glare for ordinary braking. The night fill uses the moving mesh mask. Neither change affects propulsion. LightReview overrides gear and pedals independently of the dynamics test. MenuReview uses offscreen SwiftUI and software scene previews. These stills do not validate animation pacing, physical pad feel, live GPU output or device performance.

Reproduce after release tests with Tools/Validation/run.sh and the following arguments.

- MenuReview .build/emu-menu --shipping --consumer small tv
- MenuReview .build/emu-menu --shipping --paused small tv
- LightReview .build/emu-light --night --reverse
- LightReview .build/emu-light --night
- ConsumerReview

## Holden Hill and night lighting · local iteration after 103

[Selection](holden-small.png) · [Holden Hill grid](holden-chase-off.png) · [Hindmarsh grid](hindmarsh-chase-off.png). These are offscreen renders. The night-only floor spill follows each kart heading and rejects other decks by elevation. Check for bleed near tightly adjacent lanes and on ramps on device.

Mac home camera targets follow focus across [Time Trial](holden-trial.png), [Quick Race](holden-quick.png), [Race Event](holden-event.png), [Driver Studio](holden-driver.png) and [Settings](holden-settings.png). A new selection interrupts the current 0.85 second move. Reduce Motion uses static poses. Reproduce with LightReview --home and --night as separate runs after the output directory. Use MenuReview --shipping --indoor small for the selector.

## Lighting and time trial update

[Compare Elizabeth South lighting](Lighting/index.html) · [Pause summary](Lighting/pause.png) · [Hindmarsh mural](Lighting/mural.png). These captures supersede the previous grid views. The former wall monogram was mesh geometry. The new large Emu print uses its own artwork within the venue. Internal circuit IDs remain stable.

Night rails interpolate two independent colours over 19 seconds of session time. [Hindmarsh](Lighting/hindmarsh.png) uses teal and orange, [Port Melbourne](Lighting/melbourne.png) blue and pink, [Elizabeth South](Lighting/night.png) violet and cyan, [Holden Hill](Lighting/holden.png) amber and blue, [Canberra](Lighting/canberra.png) green and indigo. The player has warm gold underbody lighting. These are artistic treatments. The standard roof light has wider pools and more neutral indirect light. Specular strip strength is unchanged.

MenuReview --spin captures the four flat indoor diagrams at three angles. The live Mac selector keeps the text upright, with a static plan for Reduce Motion. MenuReview --shipping --paused small tv drives the trial before capturing the summary. It shows the last completed lap with validity and the saved PB and sector minima. It leaves recorded laps and ghosts intact. LightReview --night --phase samples the second half of the colour cycle. Pass the output directory before the flags.
