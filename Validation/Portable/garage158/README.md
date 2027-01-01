# Build 158 · rival checks and Garage input

[Fixed steering and three head directions](looks.jpg). Top row is the Mac software preview. Lower row is the portable renderer via ANGLE and SwiftShader on macOS. Each column uses the same synthetic neighbour stimulus at 10 m/s for 24 fixed ticks. The front three-quarter inspection pose is deliberately staged for visibility. It does not represent normal race traffic. The light response and suit still differ.

The shared HelmetFrame now feeds both the Apple vehicle mesh and portable shader. The EK35 authoring pass records the neck and the first helmet vertex for each steering sample. Rebuild the scene with the reader and shaders. EK34 has no pivot data. The portable driver's torso remains baked into the steering samples. The head follows awareness, bank, braking and contact independently.

Run StudioReview --attention and Tools/Validation/TrialAdapter/run.sh with EMU_GAZE_CHECK=1, EMU_GAME_CAPTURE and EMU_EGL after staging. The three pairwise comparisons on frames 700–702 changed 1824, 1819 and 1973 pixels within the helmet window and zero elsewhere. Frame 703 returned exactly to neutral. The shared tests cover the previous rotation order and a kart that first draws alongside during braking.

[Compact Customise with an 18-character name](compact.jpg). Keyboard and controller orbit steps now remain continuous through zero. Changing rows with the pointer ends name entry before routing the tap. Hardware input handoff is still pending.

Mac 1.0 (158) passed strict deep signature verification. 115 selected release XCTest cases passed using the [157 suites](../garage157/README.md). All four Apple device and simulator SDK links passed. The portable kit regenerated the rival mesh, reused unchanged venue worlds and loaded all 18 layouts. The 600-frame eight-kart CPU check measured 0.055 ms simulation, 0.363 ms overlay and 0.084 ms stereo synthesis per frame versus 0.051, 0.344 and 0.083 in 157. Concurrent work varied. This does not measure shader cost, GPU frame pacing or native Windows.

The portable adapter completed 15 scripted journeys, including race restarts, lap and timed checkpoints, reversed grids and final clean-up.
