# Author a fictional indoor circuit

Use this guide with [the schema](track.schema.json), [capabilities](authoring.json) and [Dock 12](dock-12.json). This developer draft profile is experimental. Its schema number 1 predates Track Format 1.0. Use only fictional designs in the kit. Real venues require the separate research and migration process.

1. Choose a fictional venue and dimensions. Start a UTF-8 JSON object under 128 KiB. Every key below is required. No extra keys, nulls, external assets or scripts.
2. Set schemaVersion to 1, contentVersion to 1 for a new file (positive integer through 2147483647), profile to "indoor.fillet.v1", units to "metres", provenance to "fictional". Give the venue, each layout and each turn an id and a name. IDs use 1–48 lowercase ASCII letters, digits or hyphens. Keep IDs stable and unique among siblings. Names need 1–80 Unicode scalars, visible text and no control characters.
3. Set layouts to an array of 1–8 objects. Each takes id, name, width (4–12 metres across the whole road) and turns (4–64 objects in driving order). Each turn takes id, name, x, y, radius. Use metre coordinates between −500 and 500. The points are intersections of straight tangents before rounding.
4. The beam is (0,0). Travel right along +X. Left of the kart is +Y. First and last y must be zero. The final turn connects automatically to the first across the beam.

```
 +Y
  ↑       3 ────── 2
  │       │        │
  │       4 → (0,0) → 1     +X →
```

5. Use radii greater than half the width and at most 200. A turn cuts radius × tan(absolute heading change / 2) off each adjacent straight. For a right angle this equals the radius. Keep at least 0.05 m between cuts and more than 1 m from each closing cut to the beam. Keep 1 m minimum edge length, 60–1600 m total unrounded perimeter, heading changes strictly between 0.01 and π−0.01 radians. Leave generous gaps between nonadjacent roads. Compilation rejects sampled overlaps. Prefer roomy corners for the first AI trial.
6. The indoor preset generates the environment and racing infrastructure. No selectable asset IDs, manual pits, elevation, banking, width changes within a layout or custom surface overrides exist in this profile. Never invent keys to request them.

## Validate, inspect and race

Start with [Shed Four](Examples/shed-four.json) for the minimum four corners, [Dock 12](dock-12.json) for a known indoor fixture or [Lantern Works](Examples/lantern.json) for independent loops with a common venue identity. Keep each variant's full turn list. Never append the first point. For a 7 m road with two consecutive 90° bends of radii 14 and 12 m, leave at least 26.05 m between tangent intersections.

In the local Mac SDK run the bundled TrackStudio executable directly. See the README beside the executable for package creation, extraction, review and --tour. The following build commands apply only to the game checkout. Use a fresh output folder. The command builds the host and writes one JSON result to stdout. Build diagnostics go to stderr. After a successful release test build, pass `--reuse-build` before `--check` to skip SwiftPM. Rebuild after any change to the game sources.

```sh
Tools/TrackStudio.command --check Tracks/Examples/lantern.json --trials --preview .build/lantern-preview
.build/check-TrackStudio --check Tracks/Examples/shed-four.json --trials
```

- Check exit status and `ok`. Without optional flags the compiler returns layout ID, direction, length and width in metres, bend count and sample count. Preview adds a driver PNG per layout and direction. Trials require positive one-second throttle travel, clean solo laps and all seven AI finishers. Inspect `aiImpacts` separately. An AI finish does not guarantee clean traffic.
- On failure check `error`, `hint` and, when available, `location`, `property` and `layout`. JSON paths use zero-based indices. For example, replacing the first numeric radius with a quoted string produces `/layouts/0/turns/0/radius`. Geometry messages can name both adjacent turns. Reduce overlapping cuts or extend the straight. For a corridor overlap, separate the two reported sections. Recheck every layout after each change.
- Open the same file without `--check`. Inspect the plan, choose a corner and select **Drive from here**. Save a copy, reopen and check again. Keep generated PNGs and caches outside the authored document. This workflow covers trusted developer drafts only. Local review packages support only this fictional profile. Custom assets and production admission remain unavailable.

An independent author working from this guide, schema, capabilities and example produced Lantern Works. Kiln measured 360.047 m and Sprint 313.636 m. Both finished two clean solo laps and seven AI finishes, with three AI impacts on Kiln and none on Sprint.
