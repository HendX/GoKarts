# Indoor catalogue and Garage • Windows source kit

[Mac references on the left and host adapter on the right](comparison.jpg) · [18 grids](grids.jpg) · [Part changes](parts.jpg) · [Inspection turntable](garage.mp4) · [Earlier Windows kit](../weekend/README.md)

The left column uses the existing Apple parity review circuit picker, Garage video and isolated build 150 race HUD. The right column is the portable 3D runtime on macOS through ANGLE and SwiftShader, captured at 960 × 540. The race situations differ. These images support a layout review only. The silent turntable samples 120 evenly spaced views at 20 fps. It does not measure frame pacing.

## Reproduction and checks

- On a Mac with the authoring dependencies, run `bash Tools/Windows/stage-vm.sh`. For this review the author reused the testable Apex objects under `.build/arc/rc145/check` via EMU_SCENE_BUILD. The 2.1 GiB local kit is development content only. Copy the entire Windows-Check directory to a Windows development machine and use Play.cmd. See Readme.txt for prerequisites and controls.
- Run `EMU_LAYOUT_LAPS=1 bash Tools/Windows/compare.sh`. [Host comparison](lastcompare.txt) shows one lap on each layout in each vector implementation. This runs the driving model with scripted steering. It does not validate human handling, circuit authenticity or every race format. The 40 numeric comparisons and 21 checkpoint transfers in both directions also passed.
- With EMU_EGL pointing at a local ANGLE library and EMU_GAME_CAPTURE at an existing directory, run `EMU_GARAGE_MOVIE=1 bash Tools/Windows/Scene/review.sh`. [Renderer review](gridlog.txt) covers all 18 starting grids in catalogue order, an equipped Ember kart with Midnight suit and Wattle helmet, number 28, discarded changes and a new session object reading the same preference suite. Three scripted mode journeys run on Hindmarsh. The two MAE values refer only to the original Hindmarsh reference poses. [Final adapter rerun](adapter.txt) includes the footer contrast adjustment.
- [CPU benchmark](finalbench.txt) from `bash Tools/Validation/TrialAdapter/bench.sh` averages 600 frames of eight-kart simulation, HUD composition and mixing. It excludes GPU rendering, presentation, asset loading, audio device latency and Windows drivers.

## Limits

The kit uses the Mac offline indoor list including the labelled Elizabeth South study. It grants development access to eight kit presets. Body, helmet and suit with gloves are independent. Number changes affect the rear plate only. The driver identity remains stable for timing. The garment split is checked against each complete authored kit. The full combination matrix has not been visually validated.

Native Windows build, cold-launch persistence, WGL, XInput, sound output, performance and Steam remain unverified. The browser uses fixed orientation and a five-card window. The Garage retains a vertical category list, coupled gloves and a single rental model. Individual paint regions, complete wrap range, unlocks, store, more settings, responsive layout and full Mac HUD detail remain open. No new ScadBox issue was demonstrated.
