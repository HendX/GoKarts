# Elizabeth rental response and circuit titles

Control Preview remains the baseline in the parent directory. The second Xbox report reproduced a limitation of the partial-stick fix. In the IndoorSteering timing-line test (13 m/s entry, full throttle and full stick, 350 ms), Elizabeth already used 98% of the model front tyres. More steering input could not recover the grip gap. Changing to Hindmarsh's indoor rental baseline raised absolute yaw rate from 0.6768 to 0.9072 rad/s and rack angle from 4.1707° to 5.1668°. The Hindmarsh row is unchanged. Compare [the new sample](after.csv) with [Control Preview](../after.csv). The 16 m/s initial condition exceeds both governors and is unsuitable for a like-speed comparison.

Repeat with bash Tools/Validation/run.sh IndoorSteering after release tests. DrivingEventTests checks held steering in both directions at 120 Hz through 500 ms. The probe at 500 ms showed 0.931 rad/s at 13.13 m/s on both layouts. The match holds at these starts and does not establish identical behaviour uphill or through the tighter lower arc.

MobileReview 0.55 --stick and 0.75 --stick in the native host completed all nine runs each. Only Elizabeth changed. [Lower demand](lap55.csv) 34.85 to 30.78 s with zero impacts. [Higher demand](lap75.csv) 26.75 to 25.28 s with one impact before and after. These are synthetic steering runs. No device feel, accuracy or real-world timing claims.

MenuReview --shipping --paused small tv and --shipping --indoor small capture the Mac SwiftUI screens with CPU scene previews. [Pause](trial-pause-small.png) and [4K reduced](tv-check.png). Physical Xbox, TV and iOS play remain open.

[Final selection screen](elizabeth-small.png) omits unconfirmed distance and turn count at Elizabeth. Circuit evidence and offline admission remain separate from presentation.
