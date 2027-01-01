# Local 1.0 (150) · Quick Race and driving trial

## Apple review

[Build and test extract](apple.txt) · [journeys](journey.txt). The Mac SwiftUI ImageRenderer captured actual dashboard views from the release objects with review input and silent audio. The build 149 comparison used the same race seed and a corrected validation guard. The old harness assumed two clean laps. The pilot drove one clean and two invalid laps. The check now requires both kinds, all three crossings and the expected review focus. No driving logic changed.

| Screen | Earlier | Current | Observation |
|---|---|---|---|
| Settings | [149](before-settings-small.jpg) | [150](after-settings-small.jpg) | Same pixels on Mac after extracting the category list. |
| Flag | [149](before-flag-small.jpg) | [150](after-flag-small.jpg) | Provisional order stays visible. |
| Results | [149](before-classified-small.jpg) | [150](after-classified-small.jpg) | All four finish times, gaps and lap review remain visible. |
| Timing tower | [150 first pass](before-race-hud.jpg) | [150 corrected](after-race-hud.jpg) | Inherited foreground made the clock dark in isolation. Explicit white restores contrast. |

The shared summary used by the other Apple targets was rendered on Mac with the race state at the flag and after classification. Widths are component widths in points. This checks the table independently of the platform container.

| Width | Provisional | Classified |
|---|---|---|
| 276 | [compact](flag-summary-276.jpg) | [compact](classified-summary-276.jpg) |
| 560 | [medium](flag-summary-560.jpg) | [medium](classified-summary-560.jpg) |
| 820 | [large](flag-summary-820.jpg) | [large](classified-summary-820.jpg) |

Three laps at Hindmarsh took 92.627 s. The review drove through the finish, advanced the field, wrapped lap selection in both directions, entered setup and started a fresh race with simulated wheel and pad actions. Two timed rounds each at Hindmarsh and Canberra crossed after the minute expired. The regression suite covers DNF ordering, the eight-driver window and the 25-second cutoff. Mac local Quick Race still has its own finish advancement. Mobile uses the bounded SoloRun path. Verify prolonged finishers across both.

Device and simulator links passed for iOS and tvOS. This host lacks a functioning simulator service, Metal device and interactive window session. Phone, tablet and TV screenshots, focus behaviour, thermal performance and full live races remain open. Replay the eight-driver case with large text and a controller on each.

## CPU profile

Median of three alternating release runs per build, 12 warmup and 144 measured frames per configuration. Raw CSV files alongside. Frame preparation in milliseconds includes CPU mesh generation. GPU presentation, SwiftUI layout, memory pressure and device frame pacing are unmeasured.

| Venue | Rivals | 149 p50 / p95 | 150 p50 / p95 |
|---|---:|---:|---:|
| Hindmarsh | 0 | 0.696 / 0.790 | 0.669 / 0.714 |
| Hindmarsh | 3 | 2.235 / 2.349 | 2.214 / 2.283 |
| Nuriootpa | 0 | 0.713 / 0.737 | 0.701 / 0.711 |
| Nuriootpa | 3 | 2.329 / 2.418 | 2.341 / 2.435 |

The last Nuriootpa run reached 3.033 ms p95. No sustained frame rate claim follows from these samples.

## Portable driving trial

[Run log](portable.txt) · [ready](ready.jpg) · [driving](driving.jpg) · [pause](paused.jpg) · [finish](finish.jpg) · [complete lap](lap.mp4)

The clip rasterises 634 SVG frames emitted by the portable display list with automated steering, at 20 fps on the Mac. It shows an overhead diagnostic view. Native GDI, XInput, Windows compilation, 3D rendering, audio, Steam and Nintendo execution are unverified. Both vector configurations finished in 3,799 physics ticks. The reported display-list cost excludes drawing.

Run bash Tools/Validation/TrialAdapter/run.sh for the synthetic 22-frame host test. Run bash Tools/Windows/stage-vm.sh for vector comparison and staging. Set EMU_TRIAL_CAPTURE to a directory and EMU_TRIAL_FILM=1 for the SVG sequence. On Windows with Swift, MSVC build tools and Windows SDK installed, copy the entire .build/Windows-Check directory and run Play.cmd. Enter or A starts, pauses, resumes and retries. Use arrows or WASD, or left stick and triggers. R or B resets. Esc quits. Also run Check.cmd, exercise focus loss and disconnect, resize the window, finish a lap manually and repeat with Steam Input enabled and disabled. No Windows binary is included.

No circuit, ScadBox asset or authoring change was required. No new ScadBox issue reproduced.
