# Hindmarsh 3D driving trial

[Full lap](lap.mp4) · [Build and simulation log](stage.txt) · [Host review](review.txt) · [Windows controls](../../../Tools/Windows/Readme.txt)

Play.cmd launches a single 3D time trial from the staged Windows source kit. The former [2D trial](../trial/driving.jpg) is retained as a diagnostic. The shared scene and play loop have run on a Mac with a test adapter. The Windows-specific host has yet to compile or run on Windows. Both sets of images here were made on the Mac.

| Camera | Mac CPU reference | Portable offscreen renderer | Normalised mean absolute channel difference |
|---|---|---|---:|
| Cockpit | [Reference](mac-driver.png) | [GL](driver.png) | 0.02406 |
| Chase | [Reference](mac-chase.png) | [GL](chase.png) | 0.02262 |

These are two fixed 960 × 540 comparisons at the start line without the HUD. The references use the game's Scene.preview path. They do not establish parity with live Metal. The test caught a timing board moving with the kart, missing fixture shadows, a fixed dashboard and missing glow. The board now stays on the wall, the wheel digits update with speed and time, a world-space shadow map covers the hall and a second HDR pass spreads light from emissive materials. Differences remain around contact shadows, the cockpit floor, reflections and bright edges.

## What ran

- A clean Swift release build and the previous release objects produced identical scene, shader and reference files. The exporter uses the actual mesh generators, projections, 40 texture layers, sky probe and lighting definitions. The material conversion is specific to Lighting.h and needs the shader link check after edits.
- The portable Swift loop submitted 22 frames to a local ANGLE ES 3 context using SwiftShader. Scripted actions exercised held confirmation, camera toggle, throttle, focus loss, disconnect, resume, reset, resize and exit. The test uses simulated window and controller events. It checks HUD commands but omits GDI composition.
- Both vector modes finished in 3,799 physics steps. The staged pack rendered 634 samples from the 1,900-state automated lap trace, switching camera every eight seconds. The silent video is encoded at 20 fps. The offscreen review, including compilation, software rendering, readback and encoding, took 69.61 s. Playback speed does not measure hardware performance.
- No ScadBox failure was observed. Repeated venue detail and five steering poses per camera are expanded by this prototype exporter. Its 258 MiB scene is an optimisation opportunity in the game pipeline.

## Repeat

Run bash Tools/Windows/stage-vm.sh from the Mac checkout. For host validation set EMU_EGL to an absolute local ANGLE libEGL path and VK_ICD_FILENAMES to the local SwiftShader manifest. Run bash Tools/Windows/Scene/review.sh --movie with ImageMagick and FFmpeg available. The shader check uses ES 3.0. The Windows adapter requests desktop GLSL 330.

On Windows copy all of .build/Windows-Check and run Play.cmd with Swift, Visual Studio C++ build tools, Windows SDK and an OpenGL 3.3 driver. Verify desktop shader compilation, live HUD, first lap, camera changes and focus recovery. Record adapter, resolution and swap timings in both cameras. Repeat with Steam Input on and off.

Remaining scope includes live driver loads and gaze, chase smoothing, animated venue details, full Metal-equivalent reflection and shadow passes, HUD styling, audio, menus, traffic and other modes. The static timing board is a starting-state representation. Nintendo SDK, toolchain and hardware validation remain gated.
