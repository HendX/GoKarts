# Qualifying preview · 30 December 2026

## Player flow

Choose Race Event, then a circuit. Sprint runs two heats with a reversed second grid. Cup adds a points-seeded final. GP runs two laps together from a standing grid followed by the configured final. The first clean lap counts, including time from release. Pole goes to the fastest valid lap. Exact ties use the original seed. A driver without a time starts behind all qualifiers. Earlier clean times survive a later invalid lap. Qualifying awards no points and does not break points ties. The normal 25-second post-player classification window still applies. It can disadvantage slower entrants and needs review.

The [Thomastown operator](https://ozekartsvic.com.au/events-parties/grand-prix-bucks) describes practice, timed qualifying and a ten-lap race. [Kingston](https://hyperdrivetas.com.au/) also advertises practice, qualifying and a final. These inform the sequence only. Our shorter four-driver presets are generic. No claims about venue starts, pit access or scoring. No extra practice mode.

On mobile, advancing stores one local checkpoint. In Event, select that same track and choose Resume. Right stick click cycles presets and left stick click resumes on supported pads. Touch provides both actions. The checkpoint restores race length, difficulty, lights, preset and accepted rounds, recalculating points and grid. It restarts the next session from the grid. Another advancement replaces the slot. Leaving a completed event clears its matching save. The Mac remembers the preset only. Neither platform restores an in-flight lap. Test background termination, player profile changes, interrupted writes and round retries on hardware.

## Evidence

* [Mac runs](preset-runs.txt) contain clean times by driver ID, venue, zero-based round, player flag time, starting order, classified IDs, standings and points. The driver ID 27 is internal. Each run asserts the physical field order matches the scheduled grid. GP and Cup covered all five options with one-lap races. Sprint used one-minute heats at Hindmarsh and Canberra. At Holden Hill only drivers 2 and 3 set clean times. The final started 2, 3, 1, 27.
* [Mobile host](gp-mobile.csv) used MobileReview 0.75 --gp --stick, a synthetic driver and a property list round trip at each advance. All five finals ran after recovery. 62 impacts over ten sessions, 26 at Port Melbourne. With 0.55, all ten completed without impacts. No touch or hardware inference.
* MobileReview 0.90 --gp --stick --trace failed qualifying only at Port Melbourne. At 48, 96 and 144 seconds the driver was inside the pit branch near the stripe, with zero credited laps. The traffic-aware pilot also timed out there. Review the approach under real steering input before changing it. Preserve the pit exclusion. Trace columns are layout, round, elapsed sample seconds, laps, station, distance run, km/h, impact count and pit flag.
* MenuReview --shipping --meeting --gp small tv wide renders Mac menu views at 1000 × 700, 3840 × 2160 and 3440 × 1440. Omit --gp for Cup or replace with --timed for Sprint. Inspect the schedule, no-time rows, final slot and results. Offscreen SwiftUI previews do not establish live GPU performance.
* BrandReview dist/Brand-Review.png renders three internal applications of the existing helmeted mascot at two icon sizes and banner scale. The ochre plate has the clearest competing colour at small sizes. Check the original green and cream against this variant on real home screens. No production asset substitution or name clearance.

## Next gates

Custom session lengths, configurable points and flags, mobile timed racing, fair session-end handling, more robust recovery, verified pit and formation routes with skip/recovery, full field behaviour, keyboard and pad focus, accessible text, device tests and genuine interrupted-event tests remain open.
