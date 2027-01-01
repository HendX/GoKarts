# Sprint recovery · local 1.0 (154)

[Offscreen resume screen](resume.jpg) · [test output](results.txt)

Previously returning home discarded the portable meeting. After classification the home menu now offers the next heat with venue, grid position, format and skill. There is one local slot. Classifying a new opening heat replaces it. Only the matching final consumes it. Menu preferences now write at adjustment time, including the camera shortcut. The earlier load path had no corresponding save call.

The portable journey creates an isolated preferences suite, completes the first heat, constructs a fresh game and preferences handle, selects Resume event and checks the starting order and full meeting including points. It also verifies return focus from settings, no resume after completion, invalid bytes, and reloaded camera, audio and duration. The timed eight-kart journey drives the resumed second heat. The lap scenario verifies a reopened start and separately drives the ordinary next-heat path. Apple tests guard against removal by a different venue, duration, format, skill or lighting choice. These are in-process checks. Verify forced termination, user switching and native write failures separately.

## Repeat

- Run release XCTest with RaceMeetingTests, WorldRaceTests, ControllerFlowTests, ShippingTests, ConsumerTests and PauseMenuTests. Run Mobile/cross-check.sh for each device and simulator SDK. SDK links alone establish no execution.
- Use EMU_LAYOUT_LAPS=1 bash Tools/Windows/compare.sh. The native and fallback vector paths each drove all 18 layouts. For frame 135 use Tools/Validation/TrialAdapter/run.sh with an existing EMU_GAME_CAPTURE directory and EMU_EGL pointing to a local SwiftShader-capable ANGLE library. The screenshot is the portable renderer hosted on macOS.
- Run Tools/Validation/portable-package.sh and then .build/portable-package/.build/release/RaceCheck Sources/Apex .build/vector-parity/native.txt from the checkout. The SwiftPM runner uses the same simulation and input checks without the window or graphics adapters. The default build system encountered a sandbox denial during dSYM creation. The native SwiftPM path passed.
- For an installed cross SDK pass --swift-sdk and its actual identifier to the package script. Stage Sources/Apex assets and Validation/Portable catalogue fixtures with matching relative paths on the target. Supply the asset root and reference text to RaceCheck on the device. This is a command-line diagnostic only. No Android application, JNI integration, Linux runtime or Vulkan support is inferred.
