# Screen tour · 1.0 (181) with 158–177 comparisons

## 181 · Developer host

[Track Studio plan, inspection and drive](../../Tracks/README.md) are separate Mac host captures using scripted state and the game preview renderer. Consumer menu references remain at 180.

## 180 · Circuit and setup review

[Race settings](shots/small-custom.jpg) → [Event rules](shots/small-rules.jpg) replaces the crowded Custom option grid. Edit changes four rows in place. Use Up/Down to select and Left/Right to adjust. The order preview and Start stay put. Compare [flat](shots/small-tracks.jpg) and [elevated](shots/small-elevation.jpg) sectors. The consumer browser has no filter stops. The historical capture keys filterfocus and filtered now check the upper layout boundary and return to the card.

| Screen | Mac host | Phone, tablet and TV | Windows adapter on Mac |
|---|---|---|---|
| Browser | HD and window | Touch and remote host projections | Keyboard script |
| Custom and quick setup | Controller prompts and hosted navigation | SDK compilation only, earlier shots retained | Scripted controls |
| Kart tuning | Retired | Absent | Absent |

Run BrowserReview twice, MenuReview --setup-tour --shipping small hd, then the browser and setup comparisons below. The 180 review checked 12 Mac setup, 19 portable setup, 24 Apple browser and five portable browser views plus 51 repeat and HD/UHD comparisons. All mobile setup images through 172 are historical. Verify native focus, hit areas and safe insets on devices. No new device captures.

## Moving pack and provisional grids · 177

[Viewer](index.html) includes the 176 and 177 night chase views. Compare day as well. The Ice strip should remain visible near the bumper. The Pack traffic sequence samples a fourth rival crossing behind a closer one in a fixed cockpit. Run `bash Tools/Validation/run.sh PitReview .build/pits --pack --sessions` after release tests. Use `--pack --sweep --cockpit-only` separately for 61 frames (move0 through move240 by fours). The 120 Hz numerical sweep measures visibility at every step.

The grid shortcuts compare Mac, TrialAdapter and Apple layout projections. The fixture uses three returns and a no-time final row. The compact before image is from the first pass at 177. The other before grids are from 176. StageReview --input and a second run cover 69 repeated views including compact and UHD. Use compare_tour.py --stages (28), --pits (24) and --portable-setup (19) with their corresponding capture directories.

## Pack traffic and qualifying · 176

The [viewer](index.html) opens on six rivals in five directions. Compare the [previous view](shots/small-pre176pack.jpg) and [current warnings](shots/small-radarpack.jpg). Nose to tail should retain one marker. The Mac and portable qualifying captures show three rivals back while the mobile and TV host fixtures stage four. These capture methods differ. The results shells still diverge.

Run `bash Tools/Validation/run.sh PitReview .build/pits --pack --sessions` after release tests. Use `python3 Tools/Validation/compare_tour.py .build/pits --pits` for 19 views including the Mac provisional grid. Use StageReview twice for 67 repeat checks and 27 gallery checks. Portable setup adds pending frame 265. Build 175 flag, in lap and approach frames are archived because the new release gap changed traffic and the crossing relative to expiry (lap 9 to 10, best still 30.455).

## Pit lanes and cockpit · 175

Open [the viewer](index.html) to compare straight back with the nearby rival. Inspect a [right rear](shots/small-radarquarter.jpg) marker and [Ice after dark](shots/small-radarnight.jpg). Fixed poses isolate the views. Build 174 captures use the same positions. [Mac pause](shots/small-pause.jpg) and phone, tablet and TV host projections show S3 inside the reduced plate cut. Portable qualifying frames 263, 620 and 621 changed after the steering handoff affected traffic and lap timing. Compare the archived flag, in lap and approach before accepting further changes.

After release tests run `bash Tools/Validation/run.sh PitReview .build/pits --sessions`, then `python3 Tools/Validation/compare_tour.py .build/pits --pits`. The 16 views use Mac software rendering. The hold and clear views stage a rival on opposite sides of the exit. Separate 120 Hz tests move a rival through the merge at 12 m/s. The return view uses a scripted approach. Outdoor venues are development scenarios outside the offline indoor build.

StageReview --input now starts inactive, activates and calls the production pad handler with synthetic A presses. Compare held A through the pass against release and press at the title.

## Pit procedure and title gate · 174

Open the [return](shots/small-pitreturned.jpg) and [miss](shots/small-missed.jpg) comparison. Both are 1000 × 700 EventTable components on Mac with eight drivers and raw scripted controls. The player set 30.455 twice. Only the next grid changed. These captures isolate the table from the results shell.

The portable consumer journey follows Hindmarsh Custom qualifying for five minutes. Check [hold](shots/port-releasehold.jpg), release, final lap, in lap and approach in frames 622, 623, 263, 620 and 621 respectively with --portable-setup. The former grid hold and flag remain under Earlier sessions. This is the Mac adapter.

Use StageReview with --input after the output path. The small window and phone projection show 1.35 and 2.68 seconds. Compare with the settled title. The production Mac callback rejected twelve early actions and accepted a fresh confirmation afterwards. Run CornerReview with --shoulders after its output path for opposite turn camera sweeps. These are software renders of sampled poses.

## Timing and qualifying · 173

[Previous pause](shots/small-pre173pause.jpg) → [lap summary](shots/small-pause.jpg). Mac consumer MenuReview --paused drives two Elizabeth South laps. Phone, tablet and TV are Mac-hosted projections with the same recorded drive states and no native controller. Empty state uses Hindmarsh. Portable frame 605 is one Hindmarsh lap. Compare timing hierarchy, not identical values. Archived pause images retain earlier fixture differences.

[Custom rules](shots/small-rules.jpg) now split durations across two lines. The portable adapter cycles a single value. Frames 252, 606 and 263 show [five minutes](shots/port-qualclock.jpg), [held on grid](shots/port-pre174releasehold.jpg) and [expiry](shots/port-pre174qualflag.jpg) on scripted input. These are additional --portable-setup checks. The eight-kart double final remains enabled. Existing mobile rule images do not verify selecting timed qualifying.

Run `bash Tools/Validation/run.sh CornerReview .build/turns` after release tests. Compare the same high-load window and XYZ camera bases. Each driven sequence contains 48 software frames at 24 fps. Keep real controller and GPU checks separate.

Open [the offline viewer](index.html) in a browser. Pick a profile and use the arrows to step through its captures. Clear **Same screen** to compare any two pages. **Contact sheet** shows one profile at a time. Review shortcuts jump directly to 141 pairs.

The [manifest](screens.js) indexes 509 images at 198 stops. Unchanged routes retain earlier captures. The four build 162 circuit stops show [pit entry before](shots/mac-oldfork.jpg) and [after](shots/mac-fork.jpg) plus the approaches to [T6](shots/mac-six.jpg) and [T7](shots/mac-seven.jpg). Fixed 960 × 540 Mac software previews, no hardware or cross-device comparison. Generate the fixed-position PDF with `swift Tools/Validation/ScreenTour.swift /tmp/Emu-Karts-Tour.pdf`. The exporter checks for duplicate references, missing and unused JPEGs, failed decodes and page count. Keep the viewer with its relative paths intact.

## Visual consistency matrix and acceptance rules

Open **Screen coverage matrix** in the [viewer](index.html). It reads the same rows as the PDF. Each link identifies a Mac implementation preview, mobile or TV projection, or portable adapter frame. Missing evidence stays blank (—). All entries lack device sign-off. A host image verifies only the depicted state. [Platform matrix](../../PLATFORM_COMPATIBILITY.md) tracks execution separately. Commercial transactions and post-release lobbies have no live acceptance here.

### Reference conventions by screen family

|Family and reference|Composition and interaction contract|
|---|---|
|Credits, title and [home](shots/mac-home.jpg)|Wordmark leads. One Continue action on title. Home restores the last mode. Use GridAction for primary actions and the current input for hints. Never require a specific controller brand to proceed.|
|[Browser](shots/tablet-tracks.jpg), layouts, kart and [setup](shots/tele-timed.jpg)|MenuMasthead, layout or value row, venue identity, preview and launch. Focus changes the preview. Confirm commits. Keep launch reachable when options scroll. Back restores the previous group.|
|[Loading](shots/tele-loading.jpg), [recovery](shots/phone-longerror.jpg), [classification](shots/tablet-classifying.jpg)|Use SessionStageView. Reserve map space before arrival. Omit the map on narrow layouts. Pin the single exit below content with the footer clear. Waiting for classification offers no exit.|
|[Garage](shots/mac-garage.jpg), equipment, team colours, unlocks and [discard](shots/phone-discard.jpg)|Persistent preview and category order from GarageField. Preview must preserve inventory. Equip commits an owned choice. Locked content keeps its ownership indicator. Discard starts on Keep editing. Store prices and restoration still require live tests.|
|[Settings](shots/tablet-settings.jpg), bindings and [pause](shots/mac-racepause.jpg)|Category before adjustment. Preserve selected values independently of focus. Scroll focused controls into view. Back returns to the originating action. Never put restart ahead of Settings.|
|HUD, [classification](shots/phone-classified.jpg), lap review, qualifying, heats and standings|Reserve pedal space only for touch. Keep timing in tabular numerals. Mark provisional order separately from points and next grid. Keep RaceLapReader and EventMenuAction authoritative. Restore selected lap when returning focus.|
|Experimental lobbies|Keep gated. Apply the same masthead and explicit action order when brought into scope. No release reference.|

Use racingCream on paddockGreen and the existing RacePlate silhouette. Use raceHeading for emphasis, raceTiming for numeric fields, GridAction for verbs and RaceOptionLabel for adjustable choices. Keep orange for accents and selection bars. Disabled actions must not activate. Keep focus transitions short through RaceMotion and respect reduced motion. Use existing confirmation, browse and back cues only once per action. Check sound, gesture handling and transitions in motion separately.

### Staged visual regression

After release tests, run these from the repository root into fresh output directories. Keep approved references read-only until differences have been inspected.

```sh
bash Tools/Validation/run.sh StageReview .build/stages-a
.build/check-StageReview .build/stages-b
python3 Tools/Validation/compare_tour.py .build/stages-a --repeat .build/stages-b
python3 Tools/Validation/compare_tour.py .build/stages-a --stages
node Tools/Validation/check_tour.js
```

StageReview uses the shipping SwiftUI components, fixed title time, Hindmarsh, stationary map, deterministic activity indicator and no input. It samples 568×320, 844×390 at 2×, 932×430, 1194×834, 1280×800, 1000×700, two 1920×1080 profiles, 3840×2160 and 3440×1440. Only title, empty and populated loading, short and longer error, and pending Heat 2 have this sweep. The 4K and handheld samples exercise layout only. The staged background omits the live race for pending results.

With Pillow, compare_tour.py also accepts a full candidate directory without flags. It compares each matching profile at a common size and flags aspect drift over 0.3%, mean channel-weighted difference over 3/255 or local tile difference over 32/255. These are review triggers, not perceptual scores. Repeat mode checks that a map appears where expected without moving left-side controls. The Node check uses a DOM stub for viewer navigation. Neither test certifies native focus, font fallback, animation or physical input.

## Hindmarsh fleet · 162 and 163

The ten fleet stops pair the [front](shots/mac-fleetnewfront.jpg), [overhead](shots/mac-fleetnewtop.jpg), [rear](shots/mac-fleetnewrear.jpg), [cockpit](shots/mac-fleetnewdriver.jpg) and [custom kit](shots/mac-fleetnewequipped.jpg) with the same five poses from 162. The final pair uses the equipped Reef kit. The other four isolate venue trim. The two supplied product photos guide silhouette and colour separation only. The photographed accessories are not confirmed on every kart. Emu branding and player identification remain. Run `bash Tools/Validation/run.sh FleetReview .build/fleet-reference --reference` after release tests. All views use the software renderer.

## Hindmarsh seat · 163 and 164

Compare the [old profile](shots/mac-seatoldside.jpg) and [new profile](shots/mac-seatnewside.jpg), front and rear under fixed software lighting. Check the gap beneath the headrest, shoulder support, straps and helmet clearance. The profile is now the sixth FleetReview camera. The front and rear comparisons reuse the 163 captures.

## Findings in priority order

|Journey|Evidence and classification|Next acceptance check|
|---|---|---|
|Pause|[Before](shots/port-prior.jpg) and [after](shots/port-racepause.jpg). Portable had Restart directly after Resume. This was a destructive difference for a player expecting Settings. Fixed by consuming GameFlow's EventMenuAction.pauseRows. [Back now restores focus](shots/port-pause.jpg).|All 15 portable scripted journeys preserved the run across Settings. Repeat on Windows with XInput and keyboard.|
|Settings|[Mac before](shots/mac-oldsettings.jpg) → [after](shots/mac-settings.jpg), [Controls](shots/mac-controls.jpg), [tablet](shots/tablet-settings.jpg) and [portable](shots/port-settings.jpg). Apple reuses the Garage masthead. Portable consumes shared category order and stick response, omitting unsupported Assists.|Check device bindings, calibration and remote options with live hardware. Repeat Back to Settings and resume without losing focus.|
|Quick Race|[Phone before](shots/phone-wasclassified.jpg) → [after](shots/phone-classified.jpg). [First lap](shots/phone-lap.jpg) and [TV](shots/tele-lap.jpg) show invalid sectors one and three and the clean best from lap three. Portable uses a separate timed run.|Verify remote focus, touch scrolling, shoulder buttons and thumbstick navigation on devices. Desktop corner notes remain separate.|
|Race Event|[TV](shots/tele-heat.jpg) and [portable standings](shots/port-points.jpg) share Start, Retry and Main Menu. Portable still separates the full standings from race order. [Final](shots/port-standings.jpg) offers Retry and Main Menu.|Verify compact scrolling and TV focus. Host phone projections can clip bottom rows. Check retry after termination separately.|
|Garage|[Portable before](shots/port-wasgarage.jpg) → [after](shots/port-garage.jpg). [Customise](shots/port-kart.jpg) offers eight starter paint channels plus visor, number board and binding palettes and the [glove camera](shots/port-gloves.jpg). [Apple](shots/mac-discard.jpg) and [portable](shots/port-discard.jpg) default to Keep editing.|Portable lacks the independent equipment selectors, earned and premium library, and live store. Verify GPU buffer updates and persistence on native Windows.|
|Race setup and browser|[TV before](shots/tele-pre165race.jpg) → [after](shots/tele-race.jpg). Race and Length have separate rows. [Phone](shots/phone-timed.jpg), [tablet](shots/tablet-timed.jpg), [TV](shots/tele-timed.jpg), [Mac](shots/mac-timed.jpg) and [portable](shots/port-timed.jpg) show the same five-minute finish rule. Mac retains its kart preview.|Test setup focus after changing layout, TV length limits, scrolling through custom rules and touch clearance on devices. Portable still lacks lighting controls.|
|HUD and launch|[Touch](shots/phone-racehud.jpg) moves the minimap up to clear pedals. [TV](shots/tele-racehud.jpg) leaves it low. This has a functional reason. The [title](shots/phone-title.jpg) now uses Continue across Apple layouts.|Keep the touch clearance. Check live input handoff and VoiceOver. Compare legibility over the same live circuit.|
|Alternate layouts|[Mac](shots/mac-layout.jpg), [TV](shots/tele-layout.jpg) and [portable](shots/port-layout.jpg) now show Moore Park Infield. Mac has card focus. All three routes are visible in the portable adapter.|Match physical input, mode and focus before comparing controller journeys.|

## Input handoff and wardrobe · 172

[Three laps](shots/phone-race.jpg) → [five on phone](shots/phone-handoff.jpg), [568 × 320](shots/phone-tinyhandoff.jpg) and [tablet](shots/tablet-handoff.jpg). Reset Hindmarsh Quick Race to three laps **per viewport**. Invoke the touch increment, then controller Right. Expect four then five laps with Length focused. Host projections exercised the tile callback and pad handler, without device events. Repeat after dragging and disconnecting on hardware.

TV previews inject the requested highlight into host layouts. [Qualify](shots/tele-focusfirstrule.jpg) → Done → [Event rules](shots/tele-focusrulesreturn.jpg). Pause → Settings → Back → [Settings](shots/tele-focuspause.jpg). Check Siri Remote and gamepad separately, including a disconnect on Start. These images do not verify native focus movement.

[Earlier helmet](shots/port-pre172helmetpaint.jpg) → [front view](shots/port-helmetpaint.jpg). Compare [visor](shots/port-visor.jpg), [binding](shots/port-binding.jpg) and [plate](shots/port-plate.jpg) against their phone-column Mac StudioReview counterparts. Apple shows Reef, portable shows an edited mixed kit. Compare controls and sight lines independently of outfit. Run StudioReview --overview and regenerate the wardrobe before TrialAdapter. The portable Garage comparison now requires frames 848, 849 and 850. Old packages retain their original options.

## Compact Garage · 171

[Earlier list](shots/phone-pre171garage.jpg) → [scrollable rows](shots/phone-garage.jpg). At 568 × 320 compare [top](shots/phone-tinyfirst.jpg), [wrap to Discard](shots/phone-tinylast.jpg), [Graphics](shots/phone-tinygraphics.jpg), [Done](shots/phone-tinydone.jpg) and [return](shots/phone-tinyreturned.jpg). These phone-column studies use the shared Garage in separate offscreen Mac hosting windows with controller prompts and preselected states. Native scrolling settles before capture. ImageRenderer alone omitted the scroll contents. Check live swipes, pad handoff and scrolling between those states on devices.

[Portable before](shots/port-pre171kart.jpg) → [Kart](shots/port-kart.jpg) → [Wrap](shots/port-wrap.jpg). Use Category to change pages, move vertically to a part, then change it horizontally. Up from Category reaches Done. [Return](shots/port-editorreturned.jpg) keeps the mixed preview on Customise. The keyboard-prompt adapter uses scripted actions. Compare category order independently of the preview kit. The portable graphics and suit options cycle baked combinations, with gloves tied to the suit style.

```sh
bash Tools/Validation/run.sh StudioReview .build/studio-tour --overview
python3 Tools/Validation/compare_tour.py .build/studio-tour --compact-garage
python3 Tools/Validation/compare_tour.py CAPTURE_DIRECTORY --portable-garage
```

## Event setup · 170

Compare [Mac](shots/mac-event.jpg), [window](shots/small-event.jpg), [phone](shots/phone-event.jpg), [tablet](shots/tablet-event.jpg), [TV](shots/tele-event.jpg) and [portable](shots/port-event.jpg) at Hindmarsh, Cup, Club, four karts and three laps. Event precedes Race. The light schedule row marks the first session, independent of input focus. Compare Custom with two qualifying laps and a normal final on the rules stop. Mac edits inline. Narrower lists and TV use a separate rules page. Phone starts at the launch end of the scroll window. Check upward travel to Circuit on hardware.

Use **Custom · same grid** and **Final · same rules** for controlled portable comparisons. [Before](shots/port-pre170rules.jpg) → [after](shots/port-customrules.jpg) retains eight drivers and a double final. [Done](shots/port-rules.jpg) → [return](shots/port-rulesreturn.jpg) uses the four-driver fixture. Frames 615–617 cover fresh setup, rules and return. Frames 250–251 cover edited setup and scoring. Run both setup comparisons below.

Consumer Mac offscreen controller prompts, phone/tablet touch and TV host projections with preloaded maps, portable keyboard prompts and scripted actions through TrialAdapter on Mac. TV host lays out options without native scrolling. No device focus or live map timing inferred.

## Setup and preview · 169

Compare the five-minute Hindmarsh Quick Race across all six profiles. [Phone before](shots/phone-pre169timed.jpg) → [after](shots/phone-timed.jpg), [TV](shots/tele-timed.jpg) and [portable](shots/port-timed.jpg). Check both duration controls and the finish rule. The previous event pages used different presets. Use the 170 pairs for matched conditions.

[Old Infield](shots/port-pre169layout.jpg) → [settled preview](shots/port-layout.jpg). From Quick Race setup choose Circuit, highlight [Port Melbourne](shots/port-editpreview.jpg), then [cancel](shots/port-editcancel.jpg). The saved course stays Hindmarsh and focus returns to Circuit. Fresh confirmation lands on Start. The map responds immediately. A 160 ms dwell avoids loading each intervening scene when moving quickly.

From a release test build run these comparisons. The last two take the directory of raw frames from TrialAdapter with EGL capture enabled.

```sh
bash Tools/Validation/run.sh MenuReview .build/setup-tour --setup-tour --shipping small hd
python3 Tools/Validation/compare_tour.py .build/setup-tour --mac-setup
python3 Tools/Validation/compare_tour.py CAPTURE_DIRECTORY --portable-browser
python3 Tools/Validation/compare_tour.py CAPTURE_DIRECTORY --portable-setup
```

Mac Dashboard uses pad hints and directly selected states. Mobile and TV use static host projections with preloaded maps, simulated touch or remote layout and fixed scroll positions. The TV projection uses content height in place of native measurement. Test actual focus, scrolling, safe areas and controller transitions on hardware. Portable uses scripted actions and the Mac EGL adapter, with the real scene binding checked before capture.

## Browser display and focus · 168

[Compact before](shots/phone-oldbounds.jpg) and [after](shots/phone-newbounds.jpg) use 568×320. The previous tour missed the height reserved by the mobile setup shell. The prior view was recaptured with the old height calculation, using the same host component and zero safe insets. BrowserReview and the game now share MenuViewport. The browser uses 300 points instead of 276 here. Tablet captures now reflect the 710-point limit.

[UHD before](shots/tele-oldbounds.jpg) and [after](shots/tele-newbounds.jpg) use 3840×2160 logical points. MenuForeground keeps the same proportions as HD when both dimensions double. The new HD/UHD comparison caught all five previous discrepancies. For Infield the mean absolute luminance difference on the resized review images fell from 17.81 to 0.47 on a 0–255 scale. No hardware or viewing-distance assessment is implied.

[Previous selector](shots/port-oldbounds.jpg) → [layout focus](shots/port-layout.jpg) → [top edge](shots/port-filterfocus.jpg) → [Infield card](shots/port-filtered.jpg) → [card after setup](shots/port-returned.jpg). Compare TrialAdapter frames from the same development scene with `python3 Tools/Validation/compare_tour.py CAPTURE_DIRECTORY --portable-browser`. The script uses keyboard actions in Quick Race on Mac. The earlier committed-scene mismatch is preserved in the 169 comparison.

## Circuit browser · 167

[TV before](shots/tele-beforetracks.jpg) → [after](shots/tele-tracks.jpg). Look for the full contrast card and the mode beside the wordmark. Compare [layout focus](shots/phone-layout.jpg), [top edge](shots/phone-filterfocus.jpg), [Infield card](shots/phone-filtered.jpg) and [return](shots/phone-returned.jpg). Cream tracks focus. The check and orange rule retain the chosen layout. Touch retains Back and Select.

After a release test build, run the following from the repository root.

```sh
bash Tools/Validation/run.sh BrowserReview .build/browser-a
.build/check-BrowserReview .build/browser-b
python3 Tools/Validation/compare_tour.py .build/browser-a --browser --repeat .build/browser-b
python3 Tools/Validation/compare_tour.py .build/browser-a --browser
```

Review used consumer Time Trial, preloaded stationary maps, Dashboard with pad hints for desktop and VenueScreen on the Mac host for mobile and remote. The action sequence drives VenueMenu directly. No remote, native scrolling, device safe area or live loading is exercised. The portable Mac adapter uses scripted Quick Race, frames 90 and 608. Review the shared venue and route independently of camera rotation, action labels and mode.

41 fixed pairs across ten viewports passed repeat comparison. The 19 Apple gallery references cover two desktop and three mobile/TV profiles. The 3840×2160 stress case is logical size, not proof of 4K viewing comfort. Review small controls against the large map on hardware.


## Setup comparisons · 165

Previous setup preserves all six earlier Quick Race captures. The older mobile previews left the asynchronous map empty. New mobile projections preload Hindmarsh and freeze its rotation, so the map appearing is a capture change. Compact Cup shows the end of the list with Lights visible. The host substitutes a fixed viewport for scrolling. Apple TV uses expanded rows here. No gesture or remote behaviour can be inferred. The portable adapter now goes through the venue browser before capturing Time Trial (601), Quick Race (602), timed (39) and return (46). Other shots retain earlier evidence unless refreshed.

## Evidence boundaries

All captures were generated on a Mac. The tour is a review of available screen implementations. It does not certify a native platform or every possible state.

* Mac HD and window use 1920 × 1080 and 1000 × 700 consumer Dashboard previews via MenuReview, ReviewPilot and additional direct page states. A legacy development configuration produces different breadcrumb menus and was excluded. Choose kart, electric tuning and ghost choice are direct page fixtures with unverified shipping reachability. Mixed and cockpit Garage previews use 1280 × 720. Unlocks is the isolated rewards content flattened without the native scroll container, with an empty stamp set and no store product.
* iPhone 844 × 390, iPad 1194 × 834 and Apple TV 1920 × 1080 use host projections of KartMobile and TVConsole SwiftUI source. The temporary host substituted static session data and no-op input, expanded scroll stacks, supplied the selected map and omitted Metal showrooms. Touch and TV variants retain different control rows. Native focus, UIKit, font metrics, safe areas, clipping, scrolling, transitions, system progress indicators and overlays cannot be inferred. The loading error is a fixture. Grey isolates HUD elements. Credit, title and DriverStudio use the shared Apple implementation sized on Mac, including Mac asset and input branches. Repeated HD and TV sizes do not prove parity.
* The Apple results use the three-lap Mac Hindmarsh finish and the custom qualifying, two heats and final from the Mac event pilot. Mobile and TV layouts are fed those classifications using a host session with the mobile table components. Quick Race lap review uses the Mac session’s TimeTrial records in the same reader with the selected index staged. Scrolling is flattened. These are presentation tests only. A separate host SoloRun attempt at Hindmarsh failed to complete lap one with ReviewPilot. Investigate start pose and pilot steering in isolation before treating this as a gameplay defect.
* Portable frames come from Tools/Windows under TrialAdapter with software EGL on Mac, 960 × 540. 161 refresh with earlier comparisons. Portable edits start with a mixed kit. Apple starts from Reef. Compare region labels and camera orientation, not palette identity. The scripted controller route verifies kit recovery, original grids on retries and the selected layout on return to setup. The Windows label indicates the target adapter. Quick Race before and after show the same frame 22. Frame 603 after Settings is now collected by Journeys. Scripted sessions and selected venues differ from Apple. Do not compare lap times or renderer speed. The portable build uses the shared simulation subset and has its own overlay and navigation adapter.
* CoreSimulator refused the connection. No Apple simulator, physical device, native Windows, Steam or console acceptance took place. Android phone, tablet, handheld, Android TV, Google TV, Steam Deck via Proton, native SteamOS, Switch 2 handheld and docked, Xbox Series X and S, PS5 and PS5 Pro all lack runtime screenshots here. Missing evidence includes live storefronts and receipts, system dialogues, keyboard entry, device handoff, disconnect, suspension, non-release modes and every unfilled cell.
* The gallery's navigation and paths were checked with a Node DOM stub. A headless browser could not launch successfully here. The PDF was generated, reopened and sampled independently. No ScadBox limitation or track geometry change arose.
