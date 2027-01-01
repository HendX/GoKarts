# Controller navigation · 1.0 (153)

[Captured test output](results.txt) · [Reference race images](../unified/clock.jpg)

A continuous right input from t=0 through 2 seconds produced 11, 12, 13, 13 and 13 moves at 30, 60, 90, 120 and 144 polls per second in the preceding portable kit. The shared scheduler now produces 13 at each rate. Deadlines advance from the previous deadline instead of the delayed poll. Long stalls discard missed repeats. Tests allow one sample of polling jitter. These are synthetic input samples, not display FPS or end-to-end latency measurements.

The first scripted playthrough caught an ignored first direction when a neutral sample coincided with activation. The regression test checks both that case and a controller arriving with its stick held. Mobile PadMenu uses the common stick hysteresis and horizontal repeat for venue browsing, setup, settings and colours. Button confirmation remains edge-triggered. Native TV focus and touch gestures stay with the system adapters.

## Recheck

- Run release Swift tests filtered to ControllerFlowTests, RaceMeetingTests, PauseMenuTests, PadRumbleTests and ConsumerTests. All 69 passed. Run Mobile/cross-check.sh with each listed SDK and python3 Tools/Validation/apple_resources.py. These are links and resource checks only.
- Run EMU_LAYOUT_LAPS=1 bash Tools/Windows/compare.sh and bash Tools/Validation/TrialAdapter/run.sh with a staged scene. Both vector paths completed all 18 layouts. The host adapter exercised pause, controller arrival, disconnect and return. For graphics, rerun the adapter with EMU_EGL set to an authorised local ANGLE library with SwiftShader and EMU_GAME_CAPTURE set to an existing output directory. Compare 960×540 RGBA frames 39, 40, 43, 130 and 142 to the same scenario from the preceding cycle. All five matched. This checks visual stability only.
- On real devices, hold sideways across venues, change direction near a diagonal, confirm while holding, switch controllers with a displaced stick, release then navigate, background and resume. Check that no held confirmation launches a session and the first fresh input moves once. Measure physical response and frame pacing separately.

No live Mac window, Apple mobile runtime, Windows PC or console was validated. Audio peak is a recording-sink check only. No ScadBox operation was involved.
