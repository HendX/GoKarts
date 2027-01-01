# Hindmarsh interactive race review

[Race start with sound](quick-race.mp4) · [Apple and portable comparison](comparison.jpg) · [Windows source kit controls](../../../Tools/Windows/Readme.txt)

The left column uses the previous build 150 Mac home, isolated HUD and classification captures. The right column uses this iteration's offscreen portable build. These show layout and content differences across sessions. Only the two grid views below have matched cameras and conditions.

## What ran

A Mac host ran the production Swift race logic with a scripted input adapter and ANGLE software graphics. The [movie](quick-race.mp4) contains 200 frames at 960 × 540 covering ten simulated seconds. Each output frame samples three 60 Hz control updates. Audio comes directly from the game mixer at 48 kHz stereo. This offline recording does not measure Windows frame rate or device latency.

| Journey | Observations |
|---|---|
| [Home](frame-01.jpg), [setup](frame-05.jpg), [audio](frame-33.jpg) | The controller and keyboard share explicit action state. The background follows a presentation kart around the existing route. The menu uses the Apple CircuitLivery, raceTile, wordmark and timing glyphs baked at authoring time. The overlay layout is still separately composed. |
| [Trial](frame-30.jpg) | Rolling approach and one completed lap. The session continued until the test used Pause and Main menu. |
| [Driver](frame-11.jpg), [chase](frame-13.jpg), [pause](frame-16.jpg) | Held keyboard direction, a camera change, loss of focus, reconnect with held-input protection, pad confirmation, disconnection, resume and exit passed through the play loop. Physical XInput and window behaviour remain unverified. |
| [Timed Quick Race](frame-40.jpg) | Four karts. One minute expired during lap two. Player flag at 62.807 seconds. A separate [eight-kart grid](frame-70.jpg) showed the five-row tower. |
| [Classification](frame-41.jpg), [previous lap](frame-42.jpg) | The [results retest](results.txt) recorded both laps, verified sector sums within 1 ms and reviewed the invalid and best laps. Returned through Race setup with the same duration. |
| [Race Event](frame-61.jpg), [standings](frame-62.jpg) | Completed two one-lap Sprint heats. The second grid matched the event's reverse order. Both rounds were scored before leaving standings. |

The longer journeys use a direct steering pilot. Applying thumbstick response to that command initially stranded the pilot. The input boundary now distinguishes direct, digital and thumbstick steering. A results capture also exposed a camera inside an overlapping kart after the flag. The elevated results camera now follows the player's cooldown pose.

## Measurements and reproduction

- [Stage log](stage.txt) covers native and portable host vector builds, 40 telemetry rows and two-way exchange of 21 event checkpoints. [Host review](review.txt) covers the adapter and renderer. Matched camera mean absolute channel differences versus Mac CPU previews were 0.02406 for cockpit and 0.02262 for chase, normalised to 0–1. These are stills without HUD, traffic or live Metal post-processing.
- [Eight-kart CPU sample](bench.txt) averages 600 optimised Swift host updates including the countdown, with separate simulation, overlay and 800-frame stereo block timings. It excludes platform I/O, GPU upload, rendering and display.
- Run `bash Tools/Windows/stage-vm.sh` from the Mac checkout. Then run `bash Tools/Validation/TrialAdapter/bench.sh`. For offscreen review, set EMU_EGL to a local ANGLE library configured for software Vulkan and run `bash Tools/Windows/Scene/review.sh` or `bash Tools/Validation/TrialAdapter/record.sh`. The recording script needs ffmpeg and ImageMagick.
- The 350 MiB EK34 scene contains the course, lighting data and redundant steering samples for seven numbered opponents. EKUI holds the premultiplied interface assets. No venue geometry changed. Pose interpolation, fixed menu raster resolution and repeated vertex storage remain constraints. No ScadBox-specific defect was demonstrated.

## Release boundaries

No Windows or authorised Nintendo build ran here. WGL, Windows Swift and SDK compilation, waveOut buffering, controller hotplug, preferences across launches, Windows GPU performance and Steam integration remain open. The playable kit includes only Hindmarsh. Additional venues, garage, qualifying, the full Apple settings and results detail, ghost records, progression, store and online play remain outside this build. The mixer omits the Apple Course ventilation and room-specific acoustic queries. Portability currently relies on a generated Swift source subset with explicit extraction boundaries. It still requires a compatible compiler on each target.
