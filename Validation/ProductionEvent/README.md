# Race Event preview · 30 December 2026

[Before](home-before.png) · [Home](home-small.png) · [Garage](event-setup-small.png) · [Heat](result-0-small.png) · [Final](result-2-small.png) · [TV](home-proof.png) · [Timed setup](event-setup-proof.png) · [Next grid](result-0-proof.png)

[Current presets, qualifying and recovery](GP.md) supersede the original preview below.

## Original playtest

Mac → Race Event → Hindmarsh → Electric → Heats + final → 1 lap. Leave the AI on Sport. Complete the first race, check your next grid position and advance with A. Retry heat two and confirm heat one still counts exactly once. Check the final grid against total points and return to Quick Race. Compare Canberra. Please report the round, device, place and any contact before lights out.

The game preset uses the existing four drivers and standing start. Heat one starts the player fourth. Heat two reverses classified finishers and leaves nonfinishers behind. In the longer preset, points set the final grid. Each race awards 10, 7, 5 and 3. DNFs score zero. Ties count back from the most recent finish, then use original seed order. A driver has 25 simulation seconds after the player finishes to classify. This bounds waiting, but can penalise lapped cars on long timed circuits. Results are computed from completed crossings. Only Next race commits a round. Exiting ends the meeting. No event save or store grant. Mobile uses lap counts and the three-race preset with accelerated post-flag settlement.

[Victorian regulations, heat grid provisions](https://kartingaustralia.mymedia.delivery/wp-content/uploads/2026/01/2026-Victorian-State-Regulations-Final-V2.pdf#page=3) support the concept of a reverse heat for small fields. These scoring, timeout and start rules are our own game choices. No claims about official venue formats. Qualifying order has unit tests only. Timed qualifying, marshal release, supported pit paths, formation, custom sessions and interruption recovery remain outstanding.

## Reproduce

After native release tests run in the repo root

```
bash Tools/Validation/run.sh MenuReview .build/event-preview --shipping --meeting small
.build/check-MenuReview .build/event-tv --shipping --meeting --timed tv
bash Tools/Validation/run.sh MobileReview 0.75 --stick --meeting
.build/check-MobileReview 0.75 --stick
.build/release/Apex --kart-performance
```

[Mac lap races](all-rounds.log) and [timed races](timed-rounds.log) list venue, zero-based round, player crossing seconds, actual starting order, classified finishers, standings and cumulative scores. Driver 27 is the player. Seed 78, controller-independent automated driver at 60 Hz. Inspect the two heats and final at all nine selectable layouts. For timed tests use two one-minute heats at the two benchmark venues. Mac UI captures are SwiftUI image renders with CPU game previews at 1000×700 and reduced 3840×2160. They cannot establish live Metal performance.

[Mobile session host](mobile-meeting.csv) used the same SoloRun as mobile with a synthetic stick, Club rivals and one lap per race. All 27 reached classification. 15 runs had contact, 47 impacts total, including 21 at Port Melbourne. Isolate the test driver's steering and rival contacts before changing physics. [Quick Race](quick.csv) matched the [previous output](../IndoorControl/Handling/lap75.csv) byte for byte.

[Motor and driving telemetry](production-karts.log) shows Port Melbourne’s 4-stroke took 7.36 s to 30 km/h while Hindmarsh and Canberra electrics took 1.73 s. Different venues and karts confound this comparison. Even on the same level Hindmarsh engine model, 4-stroke takes 5.94 s versus electric 1.66 s. Check low-speed exit response, gearing, audio and fleet choice before any speed change.

[Three unapproved identity studies](emu-concepts.png). Prefer the helmeted centre design for friendliness, with a simplified small-size version to test. Retain existing brand and app IDs. Search results do not establish trade mark or store availability. Keep this sheet outside distribution.
