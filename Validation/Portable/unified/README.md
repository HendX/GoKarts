# Local 1.0 (152) · timed racing and catalogue

[Apple setup on the left, portable on the right](setup.jpg) uses offscreen SwiftUI and a 960×540 OpenGL capture. Compare the fields and choice order. The portable presenter now uses the Apple tiles, but still displays the map instead of the live kart and lacks lighting and kart shortcuts. The captured skill settings differ. [Portable before and after](before-after.jpg) shows the intermediate arrow-only setup and the revised choice tiles above the previous weekend HUD and current clock. The HUD runs use different outfits. These are visual reviews, not pixel matches.

[Race sequence](clock.jpg) shows the running clock, final lap after expiry, eight-kart Sprint and overall standings. [Renderer log](renderer.txt) records scripted drives on macOS ANGLE with SwiftShader. One-minute Quick Race reached the flag at 62.807 s and the two timed Sprint heats at 69.712 and 64.617 s. One-lap heats and a Time Trial lap also ran. All 18 grids loaded with mixed cosmetics. Hindmarsh driver and chase reference errors were 0.0241 and 0.0226 against a 0.05 threshold. No live GPU comparison or listening test.

## Repeatable checks

- Run Mobile/cross-check.sh for each Apple SDK and the release XCTest suite with the racing tests. [Apple evidence](apple.txt) covers the selected 271 tests, offscreen MenuReview with --results, SDK links and local signature. Metal and window tests require another host.
- Run EMU_LAYOUT_LAPS=1 bash Tools/Windows/stage-vm.sh with the release author build. CatalogueExport regenerates venues.json and outlines.json with the scene. Compare both files with the ParityReview export and the fixtures in Validation/Portable using cmp. All matched byte for byte. [Host checks](host.txt) include 40 numerical comparisons, a lap per layout in both vector implementations and checkpoint exchange in both directions. The last UI restage reused the previously baked worlds.
- Set EMU_EGL to a local SwiftShader-capable ANGLE library and run bash Tools/Windows/Scene/review.sh. Inspect frames 39, 40, 43, 130 and 142. Run bash Tools/Validation/TrialAdapter/bench.sh for the [600-frame CPU sample](bench.txt). This excludes GPU work, display, OS input and audio output. It cannot establish frame rate on any target.

The source kit is for development only. It includes offline study content. No native Windows, Steam, mobile runtime or Nintendo execution is represented here.
