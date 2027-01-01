# Indoor preview · 30 December 2026

## 31 December 2026 · unified Apple offline catalogue

The ordinary Apple builds now offer the same 16 tiles and 18 layouts as the Mac playtest. That includes 15 provisional venues and the single separately counted Elizabeth South onboard study. No geometry, provenance or accuracy status changed. The dated preview notes below describe earlier builds.

On the Mac host, ConsumerReview passed 36 Time Trial and Quick Race start, pause, restart, exit and restore checks, with no auto-resume for the study. MobileReview at 0.55 finished 18 races. Adding `--stick --sprint` completed two rounds per layout. Using `--stick --trial --centre` completed two laps per layout and restored every clean best. These tests exercise shared session logic. They do not verify mobile hardware, steering feel or real-world accuracy.

## 31 December 2026 · expanded Apple test roster

Twelve provisional indoor venues plus one uncounted study. The iPhone, iPad and TV review builds gain Oxley, Bibra Lake, Joondalup, Malaga, Braybrook, Campbellfield and Moorabbin from the Mac preview. Oxley uses a custom clockwise direction. Pit footprints remain non-drivable. NSW still needs an identifiable diagram and matching direction evidence. No new reconstruction or measured geometry.

[Race sessions](apple-races.csv) and [trial comparison](apple-trials.csv) use the release Mac host with the shared mobile SoloRun. Run `bash Tools/Validation/run.sh MobileReview 0.75 --stick --indoor-preview` for Quick Race. Repeat with --sprint, --gp, --meeting and --custom, once each with and without --timed. 26 Quick Races and 104 events completed across 13 selections. Each of the 286 event rounds checks the starting order, reloads unfinished events from a fresh defaults instance or checks the final cleared the checkpoint. Timed events retain lap-based qualifying. These are simulated sessions using a test driver, not hardware journeys.

Use 0.55 with --stick --indoor-preview --trial to drive two laps. The pace-line pilot failed to save a clean time on Kingston and Oxley. Adding --centre changes the test driver's aim and shortens lookahead, retaining full contact rules. Every selection then had a clean best with matching ghost duration after reopening. Inspect those two venues and Port Melbourne with a controller before changing gameplay. Port Melbourne recorded eight impacts in the lap-based Quick Race.

SwiftUI host stills at 245 × 76 and 330 × 190 showed merged roads in the smallest previews. Rechecked all six PowerPlay maps after fitting projected bounds and thinning strokes. Device motion, live Metal performance, touch, remote navigation and TV ghost cache persistence remain unverified.

[Grid views](indoor.jpg) · [1000 × 700](small.jpg) · [3840 × 2160](tv.jpg) · [Previous and current HUD](hud.jpg) · [Previous and current floor highlights](gloss.jpg)

Local variant of 0.44.1. Mac release executable plus current Metal library in a separately signed local bundle. iOS 17 device SDK link with the validation harness frontend sandbox flag, both shader builds and local Mac signature verification passed. No Simulator, live Metal, StoreKit or physical device run. CPU images at fixed braking and SwiftUI previews are resized for comparison. HUD captures share the same driver input, rivals can vary. MenuReview --shipping --indoor small tv, LightReview and GridReview --moving reproduce these views.

Five candidate venues, eight candidate layouts, plus one distinct offline study. The two additional selections reuse existing models. No new measured dimensions or independent verification. See [turn-order check](../../Tools/Validation/port_order.py), [filmed study](../Rentals/DriftCity.md) and [release roster history](../Release/README.md). Port Melbourne uses the original forward ID. Elizabeth South retains its separate filmed ID and in-game uncertainty labels. It cannot be reversed, entered online, used for mastery or auto-restored through Drive Again. It can be selected again. The discarded prototype remains inaccessible. No distribution approval.

67 targeted XCTest passes, Metal device skip, zero failures. Twelve protocol tests passed. Newly exported route, turn and study CSVs matched exactly. [18 mode journeys](port-journeys.txt) covered selection, garage, start, pause, resume, retry, exit and normal restore or study exclusion. Session section of release.py checked against these outputs. Older distribution zip files were not rebuilt or certified.

[Raw 0.55](stress55.csv) · [Stick 0.55](port55.csv) · [Stick 0.75](port75.csv). Host SoloRun at 60 Hz with three opponents. MobileReview --stick numerically inverts Low demand before feeding raw stick travel, retaining the dead zone and live steering filter. No player control or physics changes. Both calibrated runs finished all nine selections. The original 0.75 raw pilot failed to finish Port Melbourne in preflight. Even calibrated it recorded eight impacts there. Investigate manual steering and traffic before release. Static mesh estimates of 23 MiB at Port Melbourne and 13 MiB at Elizabeth South exclude render targets and runtime allocations. No GPU timing claim.
