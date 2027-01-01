# Controller navigation review · 31 December 2026

Mac indoor playtest, 1000 × 700 and 3840 × 2160 logical points. The review drives a hosted SwiftUI dashboard through Session.handlePad with a synthetic gamepad. The focus graph traces each registered, enabled control from the initial focus with fresh row memory per edge. It cannot detect controls missing from registration, prove every state combination or assess physical input feel.

| Surface | Expected route and return | Evidence and remaining risk |
|---|---|---|
| Home | Up/down through three modes, Garage and Settings. B at a Garage part checks for unsaved edits before returning home. | 5 targets. Studio previously missing in local playtest. |
| Circuits | Left/right along the strip. A enters garage, B returns to selected circuit. | 16 targets in this configuration. Hosted catalogue tests also traverse the strip and exercise route return. |
| Time Trial | Start initially focused. Up to change setup. | 7 targets. Hosted garage tests cover explicit start. |
| Kart setup | A opens the kart choices. B backs out a level. | 8 targets. Verify locked classes with production entitlements. |
| Quick Race | Start or move up through lights, opponents, skill and duration choices. | 14 targets. Revisit a row after changing the number of rivals to check disabled limits. |
| Race Event | Start or choose a preset. Custom adds a rules panel. Left/right traverses choices and connects panels. | 18 preset targets, 30 custom. Check saved-event prompts with a real checkpoint. |
| Studio profile | Up from the top parts row to category tabs, then up to profile. Left/right between name and number. A edits, B undoes. In name edit, left/right moves the cursor, up/down changes a character and X deletes. | State tests. Try mixing pad and Mac text entry with a long name. |
| Garage parts | Left/right on the tabs or LB/RB while choosing parts switches Kart, Helmet, Suit, Gloves, Model and Wheel, remembering the last part. D-pad follows the two rows of four kart parts or the single row for each other category. A enters the item grid. X cycles inspection angles. Helmet views avoid the number hoop. In Gloves and Wheel it steps through steering poses, preserving the external angle. | Build 144 tests all 22 part grids and section navigation. Check analogue repeat and rapid category changes on hardware. |
| Model and team kits | Model inspects six choices without changing class. Suit → Team kits previews a coordinated look. B undoes it. Individual parts remain editable. | State, legacy save and render checks. No purchase is triggered by browsing. |
| Selection and Equip | Direction previews. B cancels a preview. Returning to the initial swatch preserves automatic colour inheritance. A keeps an available item and returns to that part. Down past the last parts row reaches Unlocks and Equip and exit. B with changes offers Equip and exit, Keep editing (default) or Discard changes. | Hosted Studio entry, category, preview, undo and exit. Save intent tested separately to avoid changing a real profile. |
| Unlocks and purchases | Y or A on a locked preview opens Unlocks on Back. Down to progress, Buy when available and Restore. B restores preview. | State tests cover no purchase on entry, busy guard, loss of Buy, Restore intent and owned state. StoreKit confirmation, cancellation, interruption and restoration still need sandbox testing. |
| Settings | A opens a section. B returns before leaving settings. | 4 destinations. Verify re-entry after pausing. |
| Controls | Move between rows vertically and choices horizontally. | 13 targets with gamepad. Wheel-specific options require connected hardware. |
| Audio | Same row model, retain last column when returning. | 27 targets. Check rapid scrolling on hardware. |
| Assists | Prefer current choice on first visit. | Auto lean uses one row with Off, 25%, 50%, 75% and 100%. |
| Display | Same row model and Back. | 22 targets. Check fullscreen changes while focused. |
| Pause and resume | Vertical actions, Settings returns to pause. | Hosted PauseMenuTests cover focus, settings, exit and held actions. |
| Finish, event transitions and rewards | A starts the next round or queues it during classification. B cancels the queue or selects Main Menu during an unfinished event. | Hosted Sprint, Cup, GP and Custom sessions at Hindmarsh. Physical pad, rewards and interrupted resume remain open. |
| Loading and system dialogs | No hidden menu activation or repeated confirmation on return. | Check with actual OS overlays, controller loss and reconnect. |

## Reproduce on Mac

After a release-mode Swift test build, run from the repository root.

```sh
export SDKROOT="$(xcrun --sdk macosx --show-sdk-path)"
bash Tools/Validation/run.sh ControllerReview .build/focus.html 1000 700
.build/check-ControllerReview .build/focus4k.html 3840 2160
bash Tools/Validation/run.sh StudioReview .build/studio-review
```

Open the HTML locally. Follow the linked IDs for each direction. Orange marks entry or destination, red marks unreachable controls. ControllerFlowTests separately checks row history, removed targets, held directions and Studio actions. No graph code ships with the game.

## Physical acceptance still open

Use Xbox D-pad and stick separately. Hold through a modal, release and reverse, graze a diagonal, then try the same path with keyboard and mouse. Check sound and motion during rapid input. Verify wheel select/back without switching driving profiles. Repeat with a paired controller on iPhone and iPad, then tvOS native focus and Siri Remote at television distance. Mobile and TV edits received a syntax check only. Windows remains untested.

## Build 130 · event journeys

Run after release XCTest has produced testable modules and before packaging the app. Run the graph command above once, then run the following in the same checkout.

```sh
for preset in Sprint Cup GP Custom
do
    .build/check-ControllerReview .build/focus.html 1000 700 "$preset" || exit 1
done
```

The event argument starts at Home with no persisted profile and uses simulated button presses through handlePad. It checks Event → circuit → garage → preset → Start → Menu → Settings → B → B, each grid, a real player finish, final classification, Main Menu and re-entry to Race Event. ReviewPilot feeds steering and pedals directly through advanceDrive with gamepad handling. It waits briefly at the back and releases the brake at walking pace so it cannot engage reverse while waiting for traffic. The roster stays the same across sessions. The field seed varies between events. The test neither presses buttons on hardware nor validates saved rewards, sleep or store flows.

A separate RaceMeetingTests case exercises the early A queue, holding A, cancellation, disconnect, timeout, points and next grid using injected finish state. The settings and wheel fixtures now mount a window during screen replacement to keep SwiftUI preference delivery active.

### Physical Xbox acceptance

1. With a wheel profile saved, start the Mac app and use A on Race Event. Check that the pad drives and the old profile survives relaunch.
2. Select Custom. Set rivals and confirm qualifying, a second heat with a reversed grid and a final. Verify legibility, button prompts and start focus at TV distance.
3. Pause in qualifying. Enter Settings, back out twice and confirm no hidden menu input, rumble or camera switch. Disconnect mid-drive, hold A during reconnect, release, then press A once to resume.
4. Finish ahead of traffic. Press A once, check the pending state and countdown, cancel with B and requeue. Confirm only one round advances. On a later result, B should highlight Main Menu without discarding the event.
5. Check the qualifying order, reverse grid, points and overall result. Return to Main Menu, verify Race Event focus and start again. Repeat with thumbstick instead of D-pad.

### Mac Bluetooth Xbox rumble after leaving Time Trial

Build 138. Player reported continuous rumble on returning to the menu, stopping when the process quit. Confirmed the running local Apex executable and an Xbox Wireless Controller over Bluetooth. Process sampling and unified logs unavailable. Exact driver/engine state unknown.

Mitigation under hardware review. Mute the engine and all players before cancelling queued output. Stop players even on successful cancellation. Allow 160 ms muted drain for engines with scheduled output, then record each engine's asynchronous completion or failure in Recent events. Retry a failed stop once. The report reflects Core Haptics callbacks, not measured motor output.

Release tests cover active/queued players, cancellation errors, moving Time Trial pause/resume/leave and race finish. On a physical Xbox pad repeat pause while driving across a kerb, rapid resume, then exit while moving. Check both grips at pause and home, and normal feedback on restart. If stuck, use Option-Command-C before quitting and retain the Rumble entries and their timestamps.

### Driver Studio category navigation

Six tabs remember their last visited part. A opens the item grid. Left and right stop at row edges. Down from the last option row reaches Undo or Keep on the nearer side. Left and right then choose an action. Up restores the same preview. A activates the focused action, including Unlocks for a locked option. B rolls back the preview. Tabs stay visible in previews. LB/RB cancels the unconfirmed preview and returns to the remembered part in the adjacent category. Wheel includes the rim and binding. In the option grid B undoes the preview and A keeps an available item. On Mac LT/RT cycle parts within the current category, dropping only the current unkept preview. The Menu button equips and exits from parts, category tabs or the main footer. It is ignored in previews, profile edits and dialogs. Wheel Menu retains Back. X changes view, Y opens unlocks. A number plate preview starts at the rear. The unsaved changes prompt only appears on leaving the parts screen. Check rapid stick repeats, mixed mouse and pad use and physical controller reconnect on hardware. Windows integration remains outstanding.
