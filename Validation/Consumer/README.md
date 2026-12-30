# Driver studio and contact sound · 0.43.1 (100)

30 December 2026 · Internal candidate only. [Release blockers](../../RELEASE_READINESS.md)

## Listening comparison

[Original](before.wav) · [Replacement](after.wav) · [Original levels](before.txt) · [New levels](after.txt)

Use the same moderate playback level. Each stereo render starts outdoors, then repeats in the P1 start-line acoustic field at 3.2 seconds. Each half has four isolated contacts at strengths 0.18, 0.58, 1 and 0.75. The new sequence alternates left and right across tyre, plastic, own bumper and kart. These are controlled inputs without engines. The old voice did not distinguish those materials. Compare the transient, the ringing after it and the room tail separately. Loudness differs.

The first revision still sounded pitched in the listening pass. Shorter irregular excitation and damped modes gave a rougher thud on the revised mono audition. The stereo files need headphone, phone speaker and in-race review. Listen for fatigue, repeat chatter along a wall, loss under motor sound and over-loud close contacts. A glancing scrape needs separate evaluation. No user acceptance yet.

At 48 kHz the maximum absolute output across the eight windows fell from 0.584 to 0.298. No frame reached 0.929 in either isolated render. Each log row gives indoor flag, zero-based strike, peak, stereo RMS and frames at or above that threshold. Run from root after release tests with bash Tools/Validation/run.sh ImpactReview /tmp/impact.raw and convert signed little-endian interleaved 16-bit stereo PCM at 48000 Hz to WAV. Only the new renderer is current.

The simulation supplies severity, side and slide information. Use mapped P1 block runs for plastic versus tyres, a generic bumper response elsewhere and separate kart contact. No inferred barrier survey. One voice limits weak retriggers for 80 ms. Critical checks include a second stronger impact, mobile cue coincidence, pause, device interruption and indoor/outdoor transitions. Engine, tyres and room geometry remain separate work.

## Free and optional content

Keep the [seven normal routes](../Release/README.md) at four venues free in Race and Time Trial. Mac keeps the existing garage, mobile uses the recommended vehicle. No extra class, track bundle, subscription or full-game entitlement. The other models lack release clearance. Any later class needs distinct dynamics, class timing, access rules and support on both interfaces. Any later pack needs a fixed list of included layout IDs and licence clearance.

Driver name and number, five colours and four independent slots are free. P1 fleet plastics retain their factory finish with configurable accents. Orange, Mint and Orchid reward new clean laps across 1, 3 and 7 different consumer layouts. Replay is unlimited. Old PB files are preserved separately and do not prove a newly recorded clean lap. Local progress and profile do not sync across installations. Locked previews can be discarded. No performance parameters depend on appearance.

Coast grants Gold and Lagoon for all four slots through one non-consumable product, apex.cosmetics.coast.v1. No other content is included. The price in the [local fixture](../../Tools/Validation/Coast.storekit) is a test value only. No live product, listing, commercial licence or analytics SDK was created. Keep the venue edition separate. Decide product value, price, identifiers and [universal purchase](https://developer.apple.com/help/glossary/universal-purchase) before making any store records.

## Purchase test gate

ClubStore listens for [transaction updates](https://developer.apple.com/documentation/storekit/transaction/updates), checks [current entitlements](https://developer.apple.com/documentation/storekit/transaction/currententitlements) and provides user-initiated [sync](https://developer.apple.com/documentation/storekit/appstore/sync%28%29). Saved colour choices do not confer ownership. No private receipt cache. Verify StoreKit offline behaviour on each device. Check [review rules](https://developer.apple.com/app-store/review/guidelines/#in-app-purchase) before release.

1. In a duplicate development scheme select Coast.storekit under Run options locally. Confirm the localized price and preview all slots. Cancel and decline, then simulate failure. No grant, no blocked racing.
2. Approve a pending request after leaving the sheet and repeat across relaunch. Verify one permanent unlock, no duplicate charge prompt and successful re-equip after restart. Exercise interrupted purchase completion.
3. Revoke in the transaction manager. Confirm the equipped look falls back safely, including after restart. Test missing product and offline launch both before and after purchase.
4. In an authorised sandbox build check Restore on another device with the same account, account changes, concurrent updates, failed sync and refund. Verify the production archive excludes the fixture. Recheck privacy disclosures and review notes before distribution.

These are pending procedures. The automated tests exercise saved state, unlock rules and removal of access with injected ownership. They do not execute a StoreKit transaction.

## Build 100 evidence

[Three local package checks and 14 session journeys](checks.txt) · [Home](home.jpg) · [Garage, home, pause and circuit selection](menus.jpg) · [Three looks and plate views](looks.jpg)

Run python3 Tools/Validation/release.py after packaging and release tests. The harness decodes the local fixture and checks its product ID and type against ClubStore. It rejects packaged StoreKit fixtures, exercises the current reward thresholds with an isolated preference suite and checks identity on start, resume and restart. The journey includes leaving and restoring the event. Granting stamps directly in this check does not simulate seven clean finishes.

All seven conservative diagnostics reproduced [the reference](../Release/run55.csv) exactly including 3 P1 and 5 Canberra contacts. Static mesh estimates span 14–86 MiB. No new sustained performance measurement. RigControl 2160 data rows and StickReview 80 data rows matched [wheel and stick controls](../Rig/controls-0392.csv) and [controller traces](../Playtest/stick.csv) byte for byte. No physical input, latency or wheel feel result follows from this.

The host review used SwiftUI ImageRenderer and CPU scene previews. Both menu sizes (1000×700 and 3840×2160) retained four visible home choices. Rear views showed 27 and 58 with distinct trim. StudioReview captures the top of the editor without the native scroller because ImageRenderer left the scroller blank. The text field and stepper remained placeholder symbols. Their appearance and editing, lower store section, gameplay animation, live Metal and physical TV readability need separate testing. No iPhone or iPad session ran. CoreSimulatorService rejected the connection. Local Mac signature, Simulator package and unsigned device package are development evidence only.
