# Apex Kart Lab

[Build 103 review](Validation/Presentation/README.md) · [Windows investigation](WINDOWS_ROADMAP.md). Open **Settings** from the menu or pause screen.

- **Controls** groups input settings by device. Select Gamepad for steering response and rumble on Mac, or USB axes for compatible wheel tuning. Touch and gamepad steering have separate responses on iPhone and iPad.
- **Audio** balances your kart, opponents and race cues. Mac also has menu cues and a master output level. Reset mix restores the default balance and normal contact sounds.
- **Assists** includes the racing line. Mac also offers lean, electric power and applicable ghost choices.
- **Display** groups graphics, camera, cockpit movement and speed units. Mac adds HUD placement, size, minimap and driver field of view.

[Driver studio, clean laps, listening comparisons and local purchase tests](Validation/Consumer/README.md). Open Driver studio on Home. Directional up/down selects the colour slot, left/right previews colours, bumpers adjust the number, X rotates, A equips available choices and B cancels. Use the pointer for typing and store actions.

Native Swift and Metal karting for Apple silicon Macs (macOS 14+) and an initial [iPhone and iPad build](Mobile/README.md) (17+). Open **dist/Apex Kart Lab.app** on Mac. [Consumer release status](RELEASE_READINESS.md) · [Seven candidate layouts](Validation/Release/README.md). The shipping configuration in 0.44.1 offers Time Trial and Race. Two-player, network play and Practice are disabled. Older training, Formula and multiplayer instructions below document retained developer functionality. [Release checks](Validation/Release/README.md).

The catalogue below describes development history. The build 103 release list takes precedence.

## Power Kart Raceway · 0.40.14

Choose Australia → State → ACT for the provisional [Canberra indoor course](Validation/Canberra/README.md). The fifteen-bend route follows the supplied numbered diagram. Electric rental is recommended. Width, scale, interior and fleet settings are estimates.

## National browser

Choose **Australia** on the Circuits screen. From a venue move left to the current tab, then up for state, use, setting and power. Move across to choose a filter and confirm to cycle compatible options. Down twice returns to the venue. Right opens local layouts where available. Select Australia again to clear all four. A dash indicates no matching fleet information. Only states with selectable content are offered. [Screen review](Validation/National/browser.jpg).

## Circuit evidence

**Australia** offers 13 estimated layouts across eight kart venues, plus a separate offline driving study at Drift City. The picker labels each estimate and its main limitation. The circuit catalogue contains only karting venues. No venue has a verified reconstruction. See the [layout audit](CIRCUIT_AUDIT.md), [national register](AUSTRALIAN_CIRCUIT_REGISTRY.md) and [research policy](CIRCUIT_RESEARCH_PROTOCOL.md).

The offline developer flag `--circuit-lab` exposes blocked studies for inspection only. Venue names there identify research targets. Do not use those routes as real venue references. Blocked models are excluded from rooms and Drive again. Older saved selections stay on disk. Historic footage and screenshots from earlier builds may show a wider catalogue.


| Mode | On track |
| --- | --- |
| Time Trial | Set clean laps. Escape opens the ten fastest saved laps for this track, direction and vehicle. |
| Race | Start behind three rivals in a timed or lap race. After the flag, press left or right to review laps. Up and down select Race again, Race setup or Exit. |

Choose **Drive again** on the home screen to repeat the last solo race or time trial with the same kart, layout, direction and conditions. Use **Indoor** or **Outdoor** above the circuit list to narrow the selection. Scroll the circuit list with the trackpad or mouse wheel, or move through it with the D-pad or arrow keys. Highlighting a venue changes the full-window circuit view and sector map. The badges identify the environment and default kart fleet. Choose **Forward** or **Reverse** on supported circuits, or **Clockwise** or **Anticlockwise** at Monarto. Robinson Park runs anticlockwise. Each direction keeps separate lap records.

In the single-player race garage, **AI skill** sets the pace range for the field. Each new race draws individual driver masses, pace and passing aggression. Restart keeps the same field. Rivals steer and brake from their painted grid boxes using the same kart, tyres, surface and power programme as the player.

In the race garage, choose **Laps** or **Timed** and adjust the distance from 1 to 99 laps or minutes. In timed events each driver finishes on their next crossing after time expires. Classification uses distance completed, with crossing time deciding ties. A finished kart hands over to autopilot and the results stay on screen while the field circulates. In two-player races, the other driver keeps control until their own finish.

**Controls.** A / D steer, S brakes and W accelerates. Escape or Space pauses the event. The pause menu has Resume, Settings, Restart and Exit to main menu. On an Xbox controller, pair it in macOS Bluetooth settings, then choose **Settings → Controls and wheel → Gamepad**. Steer with the left stick, brake with LT and accelerate with RT. In Formula, X downshifts and Y upshifts. Hold LB or RB for a progressive left or right lean in a kart. Tap View / Select to cycle camera angles, hold B to look behind, and press Menu to pause or resume. **Settings → Driving rumble** offers Off, Normal and Strong. Pavement gives a light rolling vibration and loose ground gives a heavier, uneven one in each affected grip. On gamepads with independent grips, a kerb plays on the side that crosses it. [Apple’s pairing guide](https://support.apple.com/en-au/111101)

In **Driver** and **Body cam**, a white chevron shows a kart alongside. Two orange chevrons warn that the kart is very close or the paths are converging. Higher means further forward. The warning covers nearby side traffic. It can disappear when a kart moves directly across your nose.

<details><summary>Archived multiplayer guide · disabled in 0.41.0</summary>

**Online race (2–8 drivers).** The host sets their relay’s HTTPS address under **Online race → Room server**, chooses **Create room**, then **Copy invite**. Guests with Apex 0.36.2 or later open the invite and choose **Join room**. If their chat shows the link as plain text, they can copy it and choose **Online race → Paste race invite**. The link carries the relay address and room code. Guests can also use **Join with room code** with a 12-character code and the host’s relay address. This option works with compatible builds from 0.35.0. Use the D-pad and Confirm to enter characters, type the code, or paste it with ⌘V. After the twelfth character, confirm to continue. If the relay is missing, the game asks for it and keeps the code when you go back. Check the host’s address before joining. Changing the relay address clears the draft host key.

In the lobby the host chooses **Choose track and kart → Use this setup**, then **Start race**. After the finish, **Return to lobby** keeps the room and connected drivers for the next race. Drivers can join between races.

**How the connection works.** Each Mac opens one encrypted WebSocket to the configured room server. The code identifies the room and contains no network addresses. The relay assigns kart numbers and forwards game data. Every Mac runs its own steering and braking locally and sends a 36-byte position update up to 20 times a second. The host coordinates the start, settles kart contacts and publishes the classification. The race menu shows the round-trip time to another driver through the relay. A guest who drops out is scored DNF unless they already finished. Leaving as host closes the room.

**Room server setup.** An operator deploys the bundled Worker from the project directory with `npx wrangler deploy --config OnlineRelay/wrangler.jsonc` and shares its HTTPS origin with the drivers. To restrict room creation, set a 16–128 character letters/digits/underscore/hyphen key with `npx wrangler secret put HOST_KEY --config OnlineRelay/wrangler.jsonc`. Only hosts enter that key. The server handles discovery and all race traffic. Other drivers receive seat numbers and racing data. Cloudflare and the service operator can see connecting IP addresses. [Cloudflare WebSocket rooms](https://developers.cloudflare.com/durable-objects/best-practices/websockets/) · [Cloudflare client IP headers](https://developers.cloudflare.com/fundamentals/reference/http-headers/#cf-connecting-ip)

**Robinson Park, Nuriootpa.** The circuit follows the supplied aerial, with the timing beam on the 8 m main straight, 7 m track width elsewhere and a 502 m anticlockwise lap. To return to the grid, take the right-hand spur as the final sweeper turns left, stop at the return board and hold the brake with the throttle released for 1.25 seconds. The crew stages you on the separate out-grid beside the final bend. Drive forward to rejoin the main straight. Grid use invalidates the timed lap. Both access paths, the transfer and intermediate timing strips are estimates. The elevation uses the bundled regional DEM. Select **Club lap records** in the circuit picker for the supplied qualifying and race references across 24 classes. [Barossa Go Kart Club circuit information](https://barossagokartclub.asn.au/general-information/)

**Two-player setup.** Pair both Xbox controllers with macOS, choose **Two-player race**, and select a circuit and vehicle. Start becomes available when the garage detects both pads. Player 2 opens in a separate resizable window on the other display when available. Either player can pause with Menu. Closing the second window pauses the race. Resume from the main window to reopen it. Both players use the same race clock and each has independent steering, pedals, camera and look-back.

</details>

**Reverse and contact.** Stop, release the brake, then press and hold it again to back up. Apply throttle to slow the reversing vehicle and pull away forwards. This low-speed recovery control is available in petrol karts too. A sustained drive against the circuit direction brings up a wrong-way warning. Every race entrant has a solid body. Formula damage defaults to **Simulation**. Glancing contact scrubs speed, stronger crashes reduce power and cornering grip, and a severe impact retires the car. Choose **Settings → Formula damage → Arcade** to keep racing after a crash.

Time Trial is highlighted on launch. Browse tracks, layouts and vehicles with the D-pad, stick, arrow keys or pointer to see their previews. A or Return opens the garage on a single-layout circuit. At a multi-layout venue you can adjust the route before continuing. The garage highlights Start for a quick launch. Choosing a different kart previews it and returns focus to Start when confirmed. Press B or Esc to go back and keep your selection. Control–Command–F toggles full screen.

**Kart sessions.** In Time Trial the CPU drives the final corner while three red lights go out one per second. You take control at the start of the main straight when the last light goes out. Your first timed lap starts as you cross it. The garage’s **Kart setup** screen saves a setup for each kart. Driver mass, ballast and rear brake pressure affect all four kart classes. Petrol karts carry the selected fuel load. The two-stroke has an adjustable rear sprocket, and electric rentals have motor power settings.

**Track conditions.** In an outdoor garage, choose Clear, Damp, Rain or Showers and set the time to Morning, Day or Dusk. Damp gives you a moist surface without falling rain. Rain is steady. Showers build and ease over a track that stays wet. The garage suggests tyres and lets you override them. Water affects grip, braking distances and pedal guidance. The time of day changes the lighting and starting pavement temperature. Pause shows each axle’s temperature and wear. Time Trial keeps records separately by weather, time of day and tyre choice. [Calibration and test procedures](Calibration.md)

**Compare racing lines.** During a kart event, open **Pause → Assists → Compare racing lines**. The pilot drives the displayed guide, the centreline, a narrower guide and two apex shifts. Each run starts with fresh tyres and uses the event’s kart, power setting, surface, direction, elevation and weather. The highlighted time is the quickest average of two eligible flying laps. A quicker alternative is a reason to try a different line through the course. Measured driver traces and sector times would be needed to validate the result at the real venue.

**Sound.** The stereo mix follows motor RPM and load, lateral tyre scrub, braking skid, kerbs, wind, wet asphalt, grass and barrier contact. Normal braking in the electric kart lets the motor note fall with road speed. A sliding rear axle adds a lower rubber scuff. Nearby rivals move across the stereo field. Indoor circuits have short reflections. Gear changes, race lights, sectors, laps and menu selections have distinct cues. Mix changes are saved under Settings → Audio.

**Gamepad steering** is available in Settings before a session or from the pause menu. Low is the default. Very low gives finer control around the centre of the stick. Try **Circuit** if the last part of the stick travel is hard to hold on fast bends. It keeps Low’s initial sensitivity and timing, adds some steering midway and spreads the last few degrees of lock over more travel. All presets reach the same maximum steering at each speed. The kart’s wheel and driver follow the resulting rack angle. The Driver camera follows the chassis with a level horizon and a small sideways shift for deliberate kart lean. In Circuit and Overhead views, instruments sit above and below the road view.

**HUD.** During a race the top centre shows the laps to complete or the remaining race time and current lap. When time runs out, finish the lap you are driving. The bottom-centre dash shows speed between a red brake meter on the left and a green accelerator meter on the right. Petrol karts have a segmented rev strip and digital crank RPM. Formula adds the current gear. On the lower-right map, the chequered stripe is the start/finish. The ribbon runs blue through sector one, lime through sector two and white through sector three. A single crossbar marks each split. Chase keeps the horizon level, holds a steady field of view and smooths changes in travel direction.

**Timing.** The circuit preview and HUD show three equal-distance sectors. Purple marks an outright best, green a personal session improvement and yellow a slower time. Time Trial compares against your saved records for this configuration. In Race, the other drivers contribute to the outright benchmarks as they cross the timing gates. In Time Trial, a hard strike, vehicle collision or sustained wall scrape crosses out the affected sector and flags the lap. In a race, contact still counts for clean-record eligibility, while the race clock and lap counter carry on. A brief glancing touch in a kart can keep its time. Other clean sectors can still set records, even if you leave before finishing the lap. The finish splits stay visible for four seconds. The next lap fills in one sector at a time. Clean race and time-trial laps share a local top ten for each layout, vehicle and condition. Player two has independent records. The driving mini-map shows the driver and every race opponent. Circuit view shows the field directly on the full track.

**Corner splits.** After each corner, the top-right timer briefly shows the time gained or lost from entry to exit against your clean personal best. The pause screen and race results rank up to three losses and mark the costliest turn on the map. The review uses the last completed clean comparison, or the current lap if it is your first comparison.

**Assists.** Open Pause → Settings → Assists to switch the racing line and automatic kart lean. Auto-lean makes a brief outward shift on eligible corner entries and releases around the apex. Body cam shows the driver’s shoulders and helmet. At P1 it looks past the rental kart’s rear number plate. Manual lean overrides the assist. Electric rentals have three simulated controller maps. Training gives 55% motor output and 65% of the venue speed limit. Club gives 78% and 84%. Full uses the venue's normal output and limit. Apply a different power map with the labelled restart button. The field, guidance, ghosts and lap records then use that map. Existing electric records belong to Full. The map settings are simulator presets and can also be chosen under Settings → Assists before a session.

The full-lap catalogue is karting only. Standalone Formula corner lessons remain separate.

**Live pedal cues.** Pale green means coast. Increasing throttle deepens the green. Light braking is blush pink and heavy braking is red. The road colour starts blending a few metres before a pedal change. The throttle and brake gauges show your applied inputs. Press L to toggle the guide.

**Keyboard kart steering** — Short **A / D** presses turn the kart more quickly at speed. Held keys reach a speed-dependent steering angle, limited near the front tyres’ peak force to avoid scrubbing through a turn. The driver still controls throttle and direction. The P1 electric kart’s governor reduces motor force as it reaches 50 km/h so the front tyres regain their normal load on the straight. A kart on a thumbstick has a centre dead zone, progressive response and speed-dependent steering travel. Wheel inputs map directly to rack angle.

**Keyboard braking** — Tap **S** or **↓** to brush the brakes. Hold for full pressure in a straight line. As you steer, pressure eases to leave grip for turning. Straightening with the key held builds pressure again. Release to coast. The [brake percentage](dist/Keyboard-Braking.png) shows the simulated pedal input before ABS and tyre grip limits. Wheel pedals and gamepad triggers keep their analogue range.

[Start screen](dist/Dashboard.png) · [On track](dist/Driving.png) · [Result](dist/Result.png)

- **Time Trial** and **Race** start on the grid at the selected circuit.
- **Practice** opens the same track and vehicle selectors. Pause to open **Practice tools** for a single kart corner.
- **Settings** opens Controls, Audio, Assists and Display. Coaching cues are suggestions. **L** hides them. Watching a demo, practising lean alone or using automatic steering in a pedals-only kart drill requires a separate choice.

A corner attempt ends with one tip. **Space** retries the same corner. Open **Details** for the comparison.

## Formula

[Watch a sample run](dist/Formula-Lab.gif) · [Cockpit](dist/Formula-Cockpit.png) · [Detailed review](dist/Formula-Review.png)

Start with Foundry. Hold **W** on approach, brake with **S** near the marker, ease off the brake as you turn right with **D**, then build power as you straighten. Try short steering corrections on a keyboard. To slow the simulation, choose **Options → Driving preferences → Half speed**.

The white boards and matching marks at the edge count down to the orange cone where your chosen line starts to curve. **Test marker in** counts down to the marker you chose for a braking-point experiment. The coloured pedal cue uses your current speed. **Right in** or **Left in** gives the remaining distance to turn-in. The turn prompt appears just before you reach it so you can start steering as you release the brake.

Try three clean attempts, then move your braking point 5 m later. Compare your time at corner exit with your time 250 m further on. A quicker entry can cost time on the following straight.

**Options → Practice tools → Feedback** changes the coaching focus. Braking point, trail braking, traction, energy and overall pace all use the same driver inputs. With Braking point selected, the brake target moves in 5 m steps. **Training plan** tracks consistency. Older instructor-assisted results are excluded from the new records.

**Options → Car & battery** controls the starting conditions. Automatic shifts, automatic aero and ABS start enabled. With manual shifts, press **Q / E** to shift down or up. With manual aero, hold **F** on eligible straights. Hold **B** for boost.

### Compare two setups

Go to **Formula → Options → Car & battery**. The [setup editor](dist/Setup.png) has two slots. **Run & battery** is shared. The other tabs belong to the selected slot. Select B, use **Copy A to B**, then drag a slider or use the minus and plus buttons. A white tick marks the other car’s value. **Reset group** restores just that category. **Apply** saves both slots locally and selects the one you’re editing. Closing the editor discards pending changes.

Try Foundry with A at 55% front brake bias and B at 57%. Leave the other settings alone. Choose **Test A & B** for [two simulated runs](dist/Setup-Test.png). The reference driver adapts its braking to each setup. Check actual brake onset, minimum speed and finish time. Then drive each setup yourself, using the same braking marker for three clean attempts. The footer reports your own bests for the current setup, practice conditions and input category.

In **Details → Tyres**, [scrub the graphs](dist/Grip.png) by distance. Front and Rear show combined longitudinal and lateral tyre usage. At 100% the axle has reached its grip limit. Load shows the share of vertical load at the front. Slip is the absolute angle between the car and its direction of travel. Compare the two axles as you release the brake and pick up the throttle.

The control list draws on [Traxion’s F1 25 setup walkthrough](https://traxion.gg/f1-25-setup-guide/), [Driver Dojo’s slider guide](https://driverdojo.app/f1-25-setup-guide.html) and a [2026 example](https://driverdojo.app/tracks/f1-26/miami.html). The limits, defaults and effects are Apex estimates. A given click can have a different effect in EA’s game.

| Group | What changes in Apex |
| --- | --- |
| Front and rear wings | Downforce, aero balance, drag and the reference braking point |
| Differential on and off throttle | Resistance to rotation, plus available rear traction on power |
| Front and rear camber and toe | Cornering stiffness, lateral grip, braking or drive capacity, rolling drag |
| Front and rear springs, bars and ride heights | Transient response, kerb grip, roll balance, floor load and drag |
| Brake pressure and front bias | Requested effort and its split between axles. Either axle can lock independently with ABS off |
| Four tyre pressures | Load-weighted stiffness, grip and rolling resistance. Outside tyres count more in a bend |
| Fuel | Mass, acceleration and downforce per kilogram. Fuel load is fixed for the attempt |

Older saved times, stars and ghosts remain in their original local storage. Version 0.11 starts fresh comparisons because the physics changed. Existing car and battery preferences carry forward.

### Test early braking against energy recovery

Choose **Formula → Options → Practice tools → Compare braking & energy** to see the [four reference runs](dist/Energy.png). The early and late cases change brake onset by −12 m and +6 m respectively. Lift first releases the throttle 58 m ahead of the base point. The table measures brake application when pressure builds, so the readings can differ slightly from the cues.

Compare recovered energy (**In**) and deployed energy (**Out**) separately. A higher final charge can come from spending less. Try the 5% and 55% shortcut, keeping the deployment setting the same. Then try a smaller remaining harvest allowance in **Options → Car & battery**. The lab counts actual simulated energy transactions. It never awards time for unused charge. The result covers only the measured section and cannot establish how much energy would be useful later in a race.

### Optional Xbox link

Choose **Formula → Options → Xbox laps → Start listening**. Keep the console and Mac on the same local network. In the game's telemetry settings, enable UDP, turn off broadcast, enter the Mac IP shown by Apex, choose port **20777** and select the appropriate 2025 or 2026 packet format. Allow local network access if macOS requests it. See [EA's telemetry formats](https://forums.ea.com/blog/f1-games-game-info-hub-en/ea-sports%E2%84%A2-f1%C2%AE25-2026-season-pack-udp-specification/12187347) and the [console setup guide](https://simracingtelemetry.com/games/F12025/).

Drive through the start line, complete a valid lap without pit stops or flashbacks and cross again. Leave the Mac app running. With listening enabled the app reads the first UDP sender until stopped. It keeps the last six accepted laps locally, including player pedal, speed, steering, gear, lap position and available energy data. Stop and restart listening if you change console or sender. Use **Clear saved laps** to remove the recordings.

Choose a lap and a braking zone. Apex orders the zones by time lost against the fastest saved lap with matching track ID, season and session type. Choose a drill to load a similar bend with the measured approach speed (limited to 150–340 km/h), starting charge and remaining harvest allowance when available. The zone detector looks for pronounced braking from at least 150 km/h, so it will miss some lifts, linked turns and sections crossing the line. A zone-specific comparison is meaningful only when setup and session conditions are similar.

### Model limits

Apex integrates a dynamic single-track model in steps of at most 1/120 s. The [two-axle bicycle model](https://www.mathworks.com/help/driving/ref/bicyclemodel.html) is the basis for calculating front and rear slip angles, forces and yaw moments. Each axle shares grip between braking or acceleration and cornering. Tyre forces change velocity, while moments change body heading. The model blends in rolling geometry near rest. Weight shifts under braking and acceleration, and front and rear kerb contact affect grip independently. Sound follows tyre usage and scrub. Steering feedback estimates front tyre load and loss of aligning torque.

The 2025 and 2026 profiles use different power splits, masses and aero assumptions. The system models a 4 MJ battery, limits deployment to available energy and bases regeneration on driven-axle braking and overrun. Friction braking at the front contributes no recovery. Remaining allowance, charge headroom and power limits still apply. The instructor uses the same vehicle dynamics with automatic shifts and aero.

These are educational estimates. The simulation groups each axle into a tyre pair. It approximates lateral load transfer, differential locking and suspension effects. It has no detailed suspension travel model, measured tyre curves, individual wheel angular dynamics or race-length thermal and fuel strategy. It has not been calibrated against the proprietary EA model or real P1 kart telemetry. The Xbox link selects a similar training scenario using recorded speeds and battery data.

## Practise a corner

[Watch a Turn 1 run](dist/Corner-Practice.gif) · [Compare clean lines](dist/Corner-Review.png) · [Review a wall touch](dist/Corner-Contact.png)

1. Choose **Karting → Change track or kart → One corner → T01**. Press **Space** for a rolling start.
2. Use **A / D** to steer, **W** for green, release both pedals for pale green and press **S** for red. At P1 in the electric kart, try lifting for Turn 1 without braking.
3. Press **R** to retry immediately. In **Details**, drag over the pedal strips to compare both paths at the same position. Lime shows your path, dashed cyan shows the demo and a red dot marks contact.
4. Choose **Done** from the result to return to full laps.

To isolate pedal timing, choose **Options → Practice tools → Pedals only** after picking a corner. The game steers and helps with keyboard pressure. Analogue pedals keep their full range. Choose **Drive this corner** in the same menu to steer again.

Earn a star for each goal. Avoid contact, keep the average line gap within 14% of track width and meet the exit speed target. The target uses 90% of the lower of the planned and simulated exit speeds, rounded up to whole km/h. The replay time comes from driving the demo inputs through the live physics. If that run hits a wall, the game flags the comparison as experimental and omits its time. This can happen with the Formula car at P1.

Your highest star count and quickest clean time are saved per track, vehicle, turn and control mode. Corner runs never update full-lap records or ghosts.

## Optional lean practice

In **Practice**, select P1 Hindmarsh and the electric kart. On track, pause and choose **Practice tools → Lean only**. The electric kart follows the reference lap at half speed. The game controls steering, accelerator and brakes. You control the driver’s torso. The helmet still looks through the corner.

**Start small.** Keys **A / D** or **← / →** hold a steady 25% lean by default. Use **↑ / ↓** or **W / S** to change the amount by five percentage points while holding a direction. The slider goes from 5% to 100%. Keys **1, 2, 3, 4** select 25%, 50%, 75% or 100%. These percentages describe the available torso movement. The gamepad stick stays proportional.

**Timing exercise.** Wait for the [direction cue](dist/Lean-Timing.png), lean briefly and let go at the [release cue](dist/Lean-Release.png). The countdown uses real seconds at the selected playback speed. The body returns smoothly to centre. Your input stays in control if you hold the key longer.

The cue uses up to the final 0.6 seconds of simulated time before the demo apex. It shortens the window when the load builds late or corners are close together. At half speed that gives up to 1.2 seconds to practise. The apex is a repeatable teaching landmark for this game. The timing and lean percentages are estimates. [TeamSport’s technique guide](https://www.team-sport.co.uk/bruces-blog/how-to-lean-in-go-karting) discusses the general entry, apex and exit phases.

1. Choose **T01** and click **Show me**. The kart freezes at the apex while the driver tries leaning in, sitting centred and leaning out. The example uses your selected amount and pauses for comparison. Follow the live prompts for timing. The coloured ring tracks the shift. The two curved paths show how far the rear tyres have to travel.
2. Compare the tyres. A solid rear axle makes both wheels spin at the same rate. The inside wheel has less ground to cover, so the tyres have to slip against the track. The resulting resistance is called scrub. Lightening the inside rear can reduce that resistance. In this left bend a small shift right helps the simulated kart turn with less speed loss. In **T04** the sides reverse.
3. Take over with **A** or **D**. Release to centre. The arrow keys, on-screen buttons and the left stick with Gamepad selected also work. **Freeze at apex** pauses at the demo line’s closest approach to the inside of the turn. Press **Space** anywhere to try it.
4. Press **Space** to continue. Try **Repeat** on a single bend and **R** to retry. Use **Pace** to practise between quarter and full speed. Press **C** for chase, driver or body cam.

After a moving attempt, look under the map for release timing, wrong-side feedback and your streak. In **Drive**, hold **Q / E** for left or right lean at the percentage you practised. Release to centre. The menu and **1–4** presets let you adjust the amount in Drive.

**Wheel highlights** — In Body cam and Chase, cyan means your lean has made the tyre lighter and amber means heavier. Each label shows the tyre’s share of rear axle load with a centred driver, followed by its share with your current lean. White means no meaningful change. The diagram uses the same colours in Driver view. Use the turn and drag comparison to judge the effect.

**Reading the comparison** — The load percentage is the share of rear axle weight. Speed loss is the instantaneous deceleration due to scrub alone, expressed in km/h per second. The turning percentage estimates how the loaded solid axle changes the front turning moment relative to neutral at the same speed and steering angle. A 1% gain here does not imply a 1% faster lap. The model does not simulate every grip or chassis effect of leaning.

[Watch the comparison and moving drill](dist/Lean-Practice.gif) · [See the rear load display](dist/Lean.png)

The bars estimate each tyre’s share of the **rear axle** load. A lighter inside rear can reduce resistance to rotation in the solid-axle model. If the tyre is already unloaded, there’s no extra benefit from unloading it further in this model. The drill keeps the line and speed fixed so you can isolate the effect of body position. The numbers are illustrative and cannot tell you which posture is fastest in a real kart.

## Race a ghost

In **Time Trial**, press **Esc** or the controller Menu button and open **Choose ghost**. **Best lap** and **Last clean lap** replay your saved drives for the same circuit, direction, kart, electric power and conditions. **Club** and **Pro** follow the simulated reference at 74% and 93% pace. Choose **Solo** to drive alone. The cyan ghost fades as you draw alongside and you can drive through it.

The upper-right **vs PB** readout compares your elapsed time with your fastest clean lap at the same point on track. Green negative numbers mean you're ahead, and red positive numbers mean you're behind. Each completed sector shows how much you gained or lost in that sector. Older records that contain only sector times give you comparisons at the gates until you set a new best. [Driving HUD](dist/Timing-HUD.png)

In Time Trial, a black-and-white flag stays beside your name for the rest of an invalid lap. The upper-right clock and three splits keep running. In the [pause menu](dist/Clean-Laps.png), purple marks the quickest splits among your ten fastest clean laps. The theoretical best adds the three highlighted sector times.

## ScadBox kart and scenery models

The rear body camera shows each kart’s running gear. The electric rental carries a sealed battery and finned controller. The four-stroke rental has a shrouded engine and the two-stroke sprint kart has a tapered expansion chamber. The RT8 shares the rental power unit and adds a padded rear guard. The barrier tyres appear at Port Elliot, Nuriootpa and P1 Hindmarsh. At P1, the extinguisher sits beside the finish beam and the service lift is parked by the infield. These are visual models fitted to the simulator’s existing dimensions. [In-game views](dist/Paddock-Models.jpg)

To edit a part, choose it under **Asset library** in ScadBox and export a coloured OBJ with the same name beside the design. Keep its MTL with it. Running `./build.sh` bakes and bundles the meshes. [Editable model library](Models/PortElliot/Paddock/Paddock.scad)

## Port Elliot Pits

Select **Outdoor → Port Elliot Pits** for the historic Brickyard Road circuit. Forward runs clockwise, heading north past the shed. The pit entry branches left on this straight, passes the kart staging area and rejoins at the bend just north of the shed. The default four-stroke wears the yellow bumpers, black side pods and red steering cover seen in period photos. The reconstruction uses the reviewed centreline, a provisional 430 m lap and 5 m racing width. The timing line, race direction and pit connections are estimates. [Circuit study and period photos](dist/Port-Elliot-Pits.html)

Brickyard Road, Port Elliot Road, Brittain Street, the Mitre 10 footprint and its access roads follow the supplied OpenStreetMap export. The surviving shed measures about 23.3 × 6.7 m. Its north wall anchors the scene and the period reconstruction extends it roughly 7 m to the south. The wider district uses modern mapped footprints, woodland and streets with estimated roofs and planting. The separate one-arcsecond elevation tile is sampled at 24 m, then at 48 m beyond 2.3 km north. The landscape is a regional approximation. Building heights, road widths and yard surfaces are estimates. Map geometry © OpenStreetMap contributors. [Site preview](dist/Port-Elliot-Site.jpg) · [Map and elevation sources](Tools/Port-Elliot-Site-Notice.txt)

The hire kart's rigid bodywork comes from the editable ScadBox model. Its dimensions are fitted to the game's axles and estimated from period photographs. The build packs the coloured export into a mesh shared by the pit fleet and the race karts. [Kart model](Models/PortElliot/HireKart.scad) · [Garage and chase comparison](dist/Port-Elliot-Kart-Comparison.png) · [ScadBox workflow and timing report](Models/PortElliot/ScadBox-review.md)

## The Bend Kartdrome and Monarto

From the paused Karting screen, open **Change track or kart** and select the venue. At **The Bend Kartdrome**, choose Sprint (440 m, 6 turns), Challenge (680 m, 11 turns) or Grand Prix (1,172 m, 16 turns). The start of Challenge is on the infield link. At **Monarto**, choose clockwise or anticlockwise, then A (1,020 m), B (840 m), C (780 m) or D (580 m). Each layout and direction has its own timing, ghosts and corner drills. [The Bend karting and circuit diagrams](https://www.thebend.com.au/karting) · [Monarto layouts](https://www.gokartclubofsa.au/the-track)

The Bend starts with a **Sodi RT8**. Its 390 cc four-stroke, rollbar, four-point harness, adjustable seat and advertised maximum of 70 km/h follow the venue specification. Seat position in **Options → Driving preferences** moves the seat, driver and cockpit viewpoint. Acceleration, braking, grip and engine sound are simulated estimates. Monarto starts with the trainer’s two-stroke club kart and allows the usual kart choices. [RT8 preview](dist/Bend-RT8.png) · [Monarto grid](dist/Monarto-Grid.png)

At Monarto, the pit access road has a simulated 30 km/h limit that drops to 12 km/h beside the timing cabin. Trackside boards and the HUD show the active limit. Shared bends, shortcuts and pit-side buildings follow the supplied aerials. The clockwise Monarto onboard shows blue-and-white kerbs, painted tyre stacks and a raised timing cabin on the grid straight. The venue diagrams determine which branches are driven. Each route is scaled to its nominal lap length. Road widths, kerbs, barriers, timing lines and individual corner radii are approximate. The Bend uses level pavement. Bend numbers follow the venue diagrams. Monarto numbers follow the driving order used by the trainer. [The Bend GP map](dist/Bend-GP.png) · [Monarto A map](dist/Monarto-A.png) · [Clockwise onboard on the pit straight](https://www.youtube.com/watch?v=gF0MQYsCilw&t=30s)

The Bend and Monarto each ship with a regional Terrarium elevation tile for offline racing. The three Bend routes share one geographic frame, as do the two Adelaide layouts. The map is sampled at approximately 31 m per pixel here. All four Monarto layouts and both directions share their site’s surface. The grid position and heading are aligned approximately from the venue location and aerial image. Gravity affects acceleration, coasting, braking and the pedal forecast. If the tile is unavailable, the garage identifies the flat fallback and offers a retry. Each session keeps its starting surface, and flat and terrain lap records are stored separately. Australia terrain data © Commonwealth of Australia (Geoscience Australia) 2017, distributed by Mapzen. [Terrain Tiles dataset](https://registry.opendata.aws/terrain-tiles/) · [Attribution and data sources](https://github.com/tilezen/joerd/blob/master/docs/attribution.md)

## Adelaide rental tracks

Select **Race → Circuits → Australia** for the Pooraka aerial estimate. Kartmania remains blocked. Choose **Drift City · Onboard study** here to drive the [recorded path](Validation/Rentals/DriftCity.md) offline. Only the filmed direction is offered. Width, ramps, height and scale are estimates. The incompatible prototype has been retired.

**Pooraka in 0.40.6** follows the supplied aerial. The return beside the workshop ends at a stop board. Stop and hold the brake for 1.25 seconds to transfer to the separate launch area. Older best laps are kept apart. [See the new route, cockpit lap and pit views](dist/Pooraka%20Review/index.html).

The Pooraka direction and gates remain unverified. **Custom reverse** is a simulator option. [Reference details](CIRCUIT_ACCURACY.md)

## Circuit Lab only · Northern Adelaide

These models have no confirmed route trace. The following launch instructions and review images are for the offline developer lab only.

|Venue|Practice layouts|Default kart|
|---|---|---|
|OZ EKARTS · Holden Hill|188 m indoor, 10 turns|Electric, up to 35 km/h|
|Southern Go Kart Club · Waterloo Corner|Championship 982 m or Classic 760 m, both directions|2-stroke|
|X Karts · Evanston South|Adult 350 m or Junior 220 m, separate outdoor circuits|Petrol or electric respectively|

[Numbered maps and in-game views](dist/Northern%20Adelaide%20Review/index.html) · [Sources and limitations](CIRCUIT_ACCURACY.md)

These are fictional route studies at reference lengths. The outlines, gates and elevations are estimates. Junior uses a provisional 30 km/h electric limit. Selecting a different kart is a game option. Only Southern has evidence here for both directions.

## Circuit Lab only · Mallala Kartdrome

Choose **Race → Circuits → Australia → Mallala Kartdrome**. Confirm once to enter the garage. The suggested 390 cc Sodi RT8 stands in for the RT10. Clockwise follows a documented meeting. Reverse is a custom game option.

[See the numbered plan, cockpit lap and race screens](dist/Mallala%20Review/index.html). The lap matches the published 790 m. The nine game turns, width, staging area and background are provisional. [Read the evidence](CIRCUIT_ACCURACY.md#mallala-kartdrome--build-82).

## P1 Hindmarsh

The circuit follows the supplied plan and the venue’s published 300 m length, 5.5 m width and 13 turns. Lap 19 in the supplied onboard shows the grid leading into the first left, a shutter at the end of the back straight and a protected column on the inside of the sweeping right. These landmarks, the pale concrete slabs, tyre islands, roof lights and grid paint are modelled from the footage. Individual radii, building dimensions and the mural are approximations. The pit apron and exit are visible beside the grid. You can enter the pits from the grid straight during a session. [Circuit view](dist/P1-Hindmarsh.png) · [Venue specifications and corner guide](https://p1entertainment.com.au/go-karting/) · [Onboard lap 19](https://www.youtube.com/watch?v=iJTRRbRw_NI&t=507s)

The [Turn 1 entry lesson](dist/P1-Entry.png) distinguishes lifting off the accelerator from pressing the brake. P1 describes a wide approach with reduced throttle. The electric demo implements this as a lift on a broad arc and then partial power. It also joins the lefts at T02 and T03, avoids a brake stab between chicane apexes and delays the T07 apex. The in-app guide summarises the venue’s advice for every bend.

**How accurate is it?** The venue gives qualitative advice. It does not supply the simulator’s pedal percentages, timing, exact lines or apex speeds. The demo plans a path, then estimates how fast it can be driven. The lesson planner and Drive share a combined braking and turning model. Rear-braked karts give up more cornering capacity under braking than the Formula car in this approximation. Drive integrates steering, tyre response and axle scrub, so speed varies even when you follow the demo throttle trace. The automated tests check that the electric kart can negotiate the first left without using the brake or touching the wall. They cannot validate real kart performance. Treat Formula here as a hypothetical comparison. Follow the venue’s instructions for real driving.

The 21 laps on the video’s timing overlay have a median of **27.396 s** and a best of **26.300 s** on lap 19. The second onboard shows a **25.777 s** session best on its results screen at 20:24. Its numbered rear hoops and the parked red maintenance lift are visible in the P1 scene. The supplied adult all-time leaderboard shows **20.226**, **20.531** and **20.583 s**. Conditions and kart settings for those laps are unknown. **Options → Lap times** shows both filmed sessions and the all-time record alongside your own times. [Second onboard results at 20:24](https://www.youtube.com/watch?v=uQUkzEt5B70&t=1224s)

The simulated electric guide travels 274.0 m in **25.878 s**. The benchmark driver completed two clean flying laps of **27.216 s**, peaking at 48.2 km/h. The electric governor is set to 50 km/h as a modelling assumption. The recordings provide lap times but no calibrated speed or pedal trace. A repeatable thumbstick run from the outside approach clears Turn 1 at 90% throttle. A brief lift at the same entry speed leaves more margin on exit.

Run the app executable with `--p1-benchmark` to reproduce the guide and driven lap times. From the stripe to the column in the right-hand complex is about 20 s in the first video and 20.5 s on the guide. The return takes about 6 s in the video and 5.4 s on the guide. These are visual split estimates. P1 ghosts and times use a new layout key for the revised T7–T8 tyre island. Enter the pit loop beside the final corner and rejoin on the grid straight. The simulated pit limiter is 12 km/h. A visit excludes that lap from clean records.

The square track signals glow green during a lap and amber when paused. Select **Options → Driving preferences → Camera → Driver** to see the three-spoke wheel, gloved hands and boots working the left brake and right accelerator, or choose **Circuit** for the full layout. [Grid preview](dist/P1-Grid.png) · [Kart cockpit](dist/P1-Cockpit.png)

## Indoor circuits and measurements

[Indoor venue art review](Indoor.md) · [Compare 21 driver views](dist/Indoor/index.html). The indoor buildings use a structural grid, recessed workshops and spectator rooms, modular rail hardware and wear along the simulated driving line. The rooms and fittings are visual reconstructions. The circuit and map cameras lift the roof to keep the driving layout legible.

**Auscarts Port Melbourne** pairs its 450 m, 12-turn circuit with a 6.5 hp GT5 R rental preset. The lab-only oval study **Rumble in Fort Wayne** pairs the 2026 indoor oval with a 360 lb four-stroke clone-class preset. The Melbourne banking and the Fort Wayne groove use estimated profiles. Each circuit preview identifies the reconstruction. [Auscarts track](https://www.auscarts.com.au/track/) · [Fort Wayne 2026 event](https://waynedalenews.com/2026/12/indoor-racing-returns-to-fort-wayne-for-annual-rumble/)

**Circuit Lab only** · The following UK venue names are research targets. The layouts, links and levels are fictional studies.

Run the installed executable with `--p1-accuracy` to compare the linked left against the two onboards. Use `--track-accuracy "Auscarts Port Melbourne"` for the measured mesh length and a lap through the player physics. Both reports also accept a JSON file of measured track-edge pairs. [Kart circuit measurements](dist/Kart-Track-Measurements.txt) · [Measurement procedure and limitations](Calibration.md)

## Start with one corner

In **Karting → Options → Practice tools → Corner lessons**, use the corner name and arrows to pick a bend. Select a lesson to pause at its key moment. Click Replay to run the whole section, or drag the scrubber to move both drivers. The white tick marks the geometric centre of the bend.

- **Body position** holds the vehicle, speed and path constant. The driver's helmet turns to look through the corner. Watch the stripe on the back of the helmet and the angle of the shoulders. The left view is neutral. Change the top Lean selector to compare either a small outside shift or an inside shift. The two bars for each driver split an estimated rear axle load between the tyres. A lower inside reading illustrates less resistance to rotation on a solid axle.
- **Braking** lets you compare two vehicles at the same point on track. At Summit, the Formula example begins braking about 34 metres before the 4-stroke because it arrives much faster. The red bars are fractions of each vehicle's available braking. The aligned videos follow the primary vehicle's clock, so the second view's apparent motion does not indicate its speed. Use the km/h displays.
- **Racing line** overlays both paths on [one diagram](dist/P1-Lines.png). Click **Entry**, **Turn in**, **Apex** and **Exit** to pause and read each explanation. Rings mark the selected event. The dots track the vehicles at the same distance along the course. Turn-in uses 20% of the peak steering input towards the bend on approach. Select **3D replay** for the overhead cameras, then **Explain** to return.
- **Try both lines** appears when comparing a kart with Formula. The simulator recalculates speeds for the same kart on both paths, including the approach and the next straight. In [Turn 13](dist/P1-Experiment.png), the electric kart takes a shorter path on its own line. Try the Formula line and check whether a faster exit repays the extra distance by Turn 1. These rolling comparisons use each path’s own entry speed. The examples illustrate tradeoffs and are not optimised lap records.
- **Exit** compares speeds at the end of the bend. Watch how the drivers reapply throttle and unwind steering. In linked corners there may be very little room to accelerate.

A neutral stance is a useful starting point. A modest shift can affect how a kart rotates, but its usefulness depends on grip, seat fit and setup. Compare [Formula Fast's beginner advice](https://formulafast.co.uk/go-karting-driving-tips/) with [TeamSport's explanation of leaning](https://www.team-sport.co.uk/bruces-blog/how-to-lean-in-go-karting). Steering geometry and chassis behaviour also affect the inside rear, as described in [Tillett's seat setup guide](https://www.internationalkarting.com.au/files/TILLETT_DATA/TILLETT_Seat_Positioning_Text_by_Steve_Tillett.pdf). Turning the head to look ahead and deliberately moving the torso are separate movements here.

## Try a lap

Choose **Karting → Options → Practice tools → Watch a lap** to follow the full lap. The menu beside the camera switches kart posture. The Body cam gives a close rear view. Study opens a table of measured points from both paths.


Sound effects start enabled. **Settings → Sound** controls the stereo mix and volume. Adjust keyboard steering response in **Options → Controls**.

The Demo graph and scrubber use distance around the centreline. Both vehicles are sampled at the same place, even when lap times differ. The grey band marks the geometric middle of the current bend. The Study panel measures the nearest approach to the inside kerb separately. The first brake reading covers the approach from the previous turn's exit to this bend's midpoint. Linked corners sometimes share one braking event.

## What to look for

| Profile | Exercise |
| --- | --- |
| 4-stroke petrol rental | Watch how long it takes to regain speed. Try one steering input and a short coast through the turn. |
| Electric rental | Compare the stronger low-speed drive and stronger lift-off deceleration with the petrol rental at Auscarts. |
| 2-stroke petrol sprint | Keep momentum through the linked turns. This example has a stronger mid-speed power band and less lift-off deceleration. |
| Formula | Watch the initial brake application and how pressure tapers as speed drops. This is a hypothetical high-downforce car on the same layout. |

The kart lesson uses a simple rear-braked, solid-axle baseline. Unloading the inside rear helps a kart rotate. Technique varies with kart class and corner. See [Kenton Koch on the transition from karts to cars](https://www.motorsport.com/imsa-others/news/kenton-koch-column-from-karts-to-cars-a-tricky-transition/568544/) and [Davide Forè on cornering](https://tkart.it/en/news/features/davide-fore-best-deal-types-bend). For the relationship between speed, aero load and brake pressure, see [Mercedes on Formula One braking](https://www.mercedesamgf1.com/news/insight-hitting-the-brakes-in-monza).

## Controls

| Input | Action |
| --- | --- |
| Space | Play or pause |
| C | Cycle chase, body cam, driver, overhead and circuit views |
| R | Restart the lap demonstration or driving session |
| L | Toggle the coloured guide |
| Lessons or demo · ← / → | Pause and step one metre back or forward |
| Demo · skip buttons or corner name | Select a bend |
| Lean only · A / D or ← / → | Hold the selected lean left or right, including while paused |
| Lean only · W / S or ↑ / ↓ | Increase or decrease the lean amount in 5% steps |
| Lean only · 1 / 2 / 3 / 4 | Select 25%, 50%, 75% or 100% |
| Drive · W / S or ↑ / ↓ | Accelerate / brake |
| Drive · A / D or ← / → | Steer |
| Gamepad | Left stick for steering, right trigger for throttle and left trigger for braking |

Choose **Options → Controls** for input settings. Pause is automatic when the app loses focus. Press Space to continue.

## Connecting a wheel

1. Connect the base and pedals. In Controls select **Racing wheel** and check the three bars. This mode requests exclusive access to a wheel recognised by [Apple Game Controller](https://developer.apple.com/documentation/gamecontroller/racing-wheel-device-support). Switching input releases it.
2. If the device only appears as a generic joystick or driving controller, choose **USB axes**. Centre the wheel and release the pedals. Select **Steer right** and turn right. Return to centre. Select **Throttle** and press the accelerator. Release it, then repeat for **Brake**. The mapper learns direction and supports separate USB controllers. Each control needs a distinct analogue axis.
3. Check that steering rests at 0% in the middle, both pedals rest at 0% and each moves the expected bar. For twitchy steering, open **Steering response → Use calm steering**. Its 1× gain, 1% dead zone and 35% curve turn 10% rim movement into about 6% kart steering while preserving full lock. The live readout compares physical rim travel with the steering sent to the kart. Classic’s **Centre weight** adjusts resistance around centre. **All-speed FFB** adds 50% steering effort by default and adjusts from +0% to +100%. **Low-speed extra** adds another 30% by default through 36 km/h and fades out by 60 km/h. It adjusts from +0% to +150%. At high steering loads the boost tapers as torque approaches the limit. The saved force limit applies throughout. Apex saves each assignment as you make it and restores it when the wheel or pedals connect, including after launch. Driving controls shows which saved axes are still waiting for their device.
4. For a stiff brake pedal, hold your hardest comfortable press and choose **Use pressure**. The live brake bar should now read 100% at that pressure. **Full brake at** sets that endpoint. **Progressive brake** is on by default and applies about 36% braking at half the calibrated travel. Turn it off for a linear pedal.
5. On the USB R3, the D-pad moves through menus, A selects, B goes back and Menu pauses or resumes. **D-pad up** cycles the camera while driving. Choose **Map menu buttons** to bind another rim layout. Apex saves the completed button map for that wheel model.

In **Driving controls**, move between rows with the D-pad or arrows. Select a slider to edit it, hold left or right to change it, then confirm or go back to leave the row. Changes save immediately. Back also cancels an unfinished axis assignment. On the gamepad page use the D-pad while moving the stick to check the live target after the response curve.

In **Steering response**, match **Wheel range** to the total rotation configured on your base. Turn to the angle where you want maximum steering and choose **Set lock from wheel** while holding that position. Either direction works. For example, 135° each way gives 270° total. The graph shows where you reach full steering and how much movement the dead zone discards. This changes steering gain in Apex. It does not program the hardware rotation.

Wheel input raises the speedometer, pedal bars and minimap by default. The timing, instruments and minimap scale with the game window. Under **Settings → Driving preferences**, choose **Large** for more magnification or adjust **HUD height** for wheel clearance. Apex remembers both choices.

Apex keeps the Mac and its display awake during active play, including wheel-only races. Pausing, leaving the race or switching to another app restores normal idle sleep.

Sound follows the macOS output, including an HDMI TV. With sound on, **Settings** shows the active device. Choose **Test sound** to play a short tone at the game volume. A working stream stays open. If the device is still starting, repeated presses request one tone once playback is ready. The device name appears once Core Audio starts consuming playback buffers.

After reproducing a problem, press **Option–Command–C** or choose **Help → Copy Diagnostics** and paste the report into your message. **Copy diagnostics** is also available in Settings. The report includes the build, saved and active wheel axes, recent pedal and force commands, and the audio output type, playback errors and stereo signal levels. The last six seconds of sampled driving remain available while paused. Reports stay on your Mac until you share one.

## MOZA R3 force feedback · experimental

This build supports optional USB force feedback for the R3. Regression tests use a descriptor captured from a physical PC-mode R3 (346E:0005) and a simulated USB transport. The test pulse checks the physical response and direction on your base. MOZA lists [Xbox and Windows PC support](https://support.mozaracing.com/en/support/solutions/articles/70000668605-moza-r3-wheel-base-support) for the Xbox bundle.

1. Secure the base. Connect the wheelbase USB cable to the Mac with the pedals still connected to the base. With the ESX wheel, hold **S1 + S2 for five seconds** to switch from Xbox to PC mode. Look for pulsing red, yellow and green LEDs. See [MOZA’s Xbox instructions](https://support.mozaracing.com/en/support/solutions/articles/70000663979-xbox-faq).
2. Choose **Settings → Controls and wheel → USB axes**. Map the three inputs as described above. The **Racing wheel** and **Gamepad** options are input only. A recognised R3 steering axis and a compatible USB descriptor are required before the test becomes available.
3. Centre the wheel, release both pedals, keep hands clear and press **Test pulse**. Apex requests one 70 ms pulse at 3% of the reported range. Watch the wheel. Once it has stopped, centre it again. Select **Left** or **Right** to identify the observed pull and enable feedback. If uncertain, select **No pull / cancel**. Never guess the direction.
4. Start in **Drive** at low speed. The steering should resist turning. Pausing stops wheel output, and resuming brings it back. To disable it, choose **Switch off** in the wheel settings. Switching apps suspends force until you return to driving. Apex saves the confirmed pull direction for the mapped wheel. Quitting, disconnecting or switching inputs stops output. When the same USB steering binding returns, feedback resumes on the next driving input. A base with a serial number can move USB ports. For a base identified by its port, use the same port to restore the confirmation. **Switch off** clears that confirmation.
5. The **Force limit** starts at 6% and can be adjusted up to 60%. Apex remembers the chosen limit between launches. Wheel settings show the peak command and how often active writes reach 95% of the chosen limit. Changing profile or reconnecting starts a fresh comparison. Frequent requests near the limit can hide variation in effort. Try reducing gain while keeping the same force limit. Classic adds a light road texture while rolling. Steering resistance builds with front tyre load through smooth turns, eases as the fronts slide and pulses on ripple strips. Driving forces are suspended during demos and automatic steering.
6. If the wheel maps but the test fails, **Copy USB details** copies the hardware IDs, HID report descriptor when available and the status message. It does not transmit anything. Keep feedback off and use steering and pedals while investigating.

**Check the force being sent.** In **Steering response**, Output off means there is no armed effect. After 20 nonzero writes, USB / limit shows the typical command and the 95th percentile relative to your current cap. A median of 50% at a 6% cap corresponds to a 3% command. These figures describe software output. They cannot measure torque at your hands. Changing the force limit, profile or gain clears the sample history.

**Try the R3 column profile.** Keep the base secured. Check the direction test if the binding or wheel has changed. Begin with a low force limit, especially if an earlier build saved a high value. Choose **R3 column** once armed. In **Steering response**, match **Wheel range** to the configured rotation on the base. Leave **Column gain** at 1.00× initially. Existing steering and brake calibration stays in place. At rest, paused or reversing the column profile gives no force. Stop and switch off feedback if it pulls into a turn or starts oscillating.

On a clear Monarto practice run, compare small corrections, a steady bend, one left-right transition and a kerb with Classic at the same limit. Pause and resume. Copy diagnostics after each run and note the wheelbase rotation, firmware settings and where steering felt light or delayed. The report separates time waiting in the queue from time spent issuing USB reports. It counts gaps of at least one 70 ms effect duration between active game requests and between completed writes. A long game gap points to update pacing. Long write gaps with steady requests merit a closer look at the USB timings. The report cannot measure actual delivered torque. The optional developer overlay is available by launching `"dist/Apex Kart Lab.app/Contents/MacOS/Apex" --ffb-lab` from the repository root.

The column profile unloads when the rate limit would keep pulling in the old direction. Diagnostics count releases and report the longest interval from a release request to an opposite write returning, including the intervening game tick. This is host timing. The wheel does not report the torque actually delivered.


Implementation uses the [USB Physical Interface Device specification](https://www.usb.org/sites/default/files/pid1_01.pdf) and the two [R3 hardware IDs](https://github.com/torvalds/linux/blob/master/drivers/hid/hid-ids.h). It allocates one short constant-force effect and renews it while driving. The app sends no firmware commands or global gain changes. The requested timeout depends on the wheel honouring its descriptor. No third-party driver or system configuration changes are installed.

Apex estimates steering torque from its simulated front axle. The signed lateral tyre force supplies the main restoring force, with less leverage as the front tyres scrub. Damping increases with rim speed during a quick change of lock. The output can then unload the previous turn and reverse torque during the steering movement. Surface texture adds a smaller alternating force. Two open-source references for the tyre contribution are [VDrift’s front-wheel feedback calculation](https://github.com/VDrift/vdrift/blob/master/src/physics/cardynamics.cpp#L1127-L1128) and [Project Chrono’s slip-dependent alignment torque](https://github.com/projectchrono/chrono/blob/main/src/chrono_vehicle/wheeled_vehicle/tire/ChTMeasyTire.cpp#L361-L385).

## Build and verify

Open Package.swift in Xcode and run the Apex executable, or use a terminal from the project directory with Xcode and the Metal toolchain installed.

```sh
./build.sh              # Build, package Metal resources and sign locally
./build.sh test         # Includes every kart corner and 336 Formula setup limit runs
./build.sh preview      # Render dashboard PNGs into .build
./build.sh replay       # Export four short GIFs to dist
"dist/Apex Kart Lab.app/Contents/MacOS/Apex" --formula-replay
```

The Swift package has no external dependencies. The release app includes a compiled Metal library and shader source. Choose **Driving preferences → Graphics quality** for Performance, Balanced or Ultra. The [rendering review](Graphics.md) covers the lighting and materials, quality presets, matched screenshots and GPU profiling. Use `--metal-review dist/Graphics/Metal` to capture the live Metal pipeline and its GPU timings. Use `--graphics-review dist/Graphics/After` for software captures with the same cameras, geometry and shared lighting code. The software previews omit temporal and other GPU-specific effects.

## Kart circuits and comparison car limits

P1 Hindmarsh is an approximation based on the supplied map, onboard footage and venue guide. All vehicle parameters and demonstration lines are illustrative. The demo smooths a sequence of line targets, estimates curvature and solves forward acceleration and backward braking limits around a closed loop. The driving model integrates a speed-dependent bicycle model in steps up to 1/120 s, with combined grip limits, steering scrub, yaw and tyre response, kerbs and glancing barrier contact and local centreline projection. The demonstration follows a planned path and does not drive the manual physics model. A standing first lap will be slower than the rolling demonstration.

P1 uses its own lap-time calibration. Actual venues vary. Speeds, braking points and lap times are illustrative. The rear-load display and small wheel lift are illustrative. A simplified model combines lateral acceleration, deceleration, steering and upper body displacement. It does not solve three-dimensional chassis flex or measure real tyre forces. The karts use fixed drive ratios and simplified engine and tyre curves. Outdoor weather and dynamic tyre behaviour use repeatable presets and estimated coefficients. Published vehicle specifications and onboard timing comparisons are listed in the calibration notes. It is a visual learning tool and solo time trial. Use the venue's briefing and instructor guidance for real driving.


The offline Circuit Lab retains prototype studies for South Garda, Le Mans, Wackersdorf, Åsum Ring, Bahrain, Trackhouse, Canary Wharf, Queenstown, Granja Viana and Killarney, alongside Volt, Dubai, Genk, Suzuka South, Algarve and historic Kranji. The simulator scales each estimated route to its published length. See the [calibration notes](Calibration.md) for the other dimensions confirmed at each site.

## Development and validation

[Compare driver fit and motion](dist/Reach%20Review/index.html) · [Monarto grid study](dist/Site%20Review/index.html) · [Australian circuit evidence](AUSTRALIAN_CIRCUIT_REGISTRY.md). The comparisons use local developer outputs.

See the [roadmap](DEVELOPMENT_ROADMAP.md), [resume notes](DEVELOPMENT_PROGRESS.md), [technical decisions](TECHNICAL_DECISIONS.md) and [validation results](VALIDATION_RESULTS.md) for the 0.39.2 development build.

Run `swift run -c release PhysicsLab` to compare the standard and four-contact kart under identical commands. Use **Inspect** to switch between them, **Step** for one 120 Hz tick and **Replay** to reuse the recorded inputs. In the game, start `"dist/Apex Kart Lab.app/Contents/MacOS/Apex" --four-contact` and select **Practice** to try the experimental solver. Normal launches and competitive modes retain the standard solver.

After a release build, `.build/release/PhysicsLab --recovery recovery.csv` compares hard braking and progressive slowing from the same increasing-speed skidpad run. Use `.build/release/PhysicsLab --crawl crawl.csv` to check low pedal travel, turning and release to rest. Both write new measurements without changing the game settings.

**Steering response** includes the physical **Wheel range** and the total travel to **Kart lock**. Setting the range describes the steering base to the game. The physical end stops stay as configured on the base. The driving display options include **Driver field of view**, measured vertically.

[Compare driving controls, R3 setup, gamepad response and the two updated venues](dist/Connection%20Review/index.html).

[Compare the menu layouts at six display sizes](dist/Rig%20Review/index.html). Drag the divider to see the previous build. The menu captures use native SwiftUI and a software scene preview. See the [Force Feedback Lab](Validation/Rig/forces.png) and the [latest validation notes](VALIDATION_RESULTS.md) for steering and race measurements.

[Inspect the 0.39.2 P1 and Robinson Park comparisons](dist/Recovery/index.html). Both sides use the updated dynamics.

In Physics Lab choose **Force feedback** for an offline [comparison](Validation/Rig/forces.png). Select a manoeuvre, dynamics model and lock. Drag through the run and disable contributions individually. The lab never connects to a wheel. Export the full trace with `.build/release/PhysicsLab --forces /tmp/forces.csv` and verify with `python3 Tools/Validation/force_check.py /tmp/forces.csv`.

In Physics Lab choose **Brake response**. Compare the sprint kart at three points on the increasing-speed skidpad. Select direct or filtered pedals and drag the brake cap or time cursor. The orange line always uses the full filtered reference. The cap affects the laboratory replay only. [View the charts](Validation/Recovery/braking.png) or export all 72 branches with `.build/release/PhysicsLab --brake-sweep /tmp/brake-sweep.csv` after a release build.

## Reviewing a finish

[Results at six display sizes](dist/Results%20Review/index.html) · [P1 fleet comparison](dist/P1%20Fleet%20Comparison.mp4)

Provisional means another kart can still finish. Gaps are relative to the leader. Lap review compares clean laps with your quickest clean lap in this race. Corner losses use the personal reference available when you drove that lap. An orange × marks a sector with contact. Invalid laps stay available for review until you leave or restart. Online, use Return to lobby to keep the group together.
