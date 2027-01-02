# Track Studio • authoring and migration

[Open the Mac developer host](../Tools/TrackStudio.command) from a checkout with the Apple toolchain. It builds release tests first. To reopen a different draft run `Tools/TrackStudio.command path/to/draft.json`. The game catalogue and developer host remain separate.

## Edit → check → drive

Start from [Dock 12](dock-12.json). Select Standard or Club, select Gantry on Standard, increase Radius four steps to 13 m. Width affects the layout. X and Y position the intersection of the two tangents, so moving one affects both adjoining straights. The plan shows actual sampled barrier faces. Invalid edits block driving and saving. Undo or repair the indicated constraint. Undo and redo retain up to 80 edits across layouts.

Driver view inspects the approach 8 m before the selected apex. Adjacent equal names group into one bend. Run trial rebuilds from a snapshot on a worker and reports solo and field results. Test drive starts at the beam with the game's Drive and Viewport. Use arrow keys and Escape to return. Save copy validates every layout and atomically writes JSON. Save before closing, as there is no autosave. Assign a new venue ID for a fork and increment contentVersion for published revisions.

[Plan](../Validation/TrackStudio/plan.jpg) · [Changed radius and trial](../Validation/TrackStudio/inspection.jpg) · [First second](../Validation/TrackStudio/drive.jpg)

## Portable contract

[JSON Schema](track.schema.json) describes structure. RacingCore [TrackDocument](../Sources/RacingCore/TrackDocument.swift) enforces the contract and cross-field rules at runtime. Read bounded bytes with load, then compile each requested layout by stable ID. Use encoded for canonical key ordering. Compiled Circuit → Lap feeds simulation, contacts, guide and grid. Course adds the game scene. Keep camera, selection, undo history and derived meshes out of authored content. Use the same compiler on the server without loading graphics. The server transport and production catalogue are not wired yet.

Version 1 supports only local fictional indoor.fillet.v1. Coordinates are metres in the track plane, origin at the timing beam, forward +X, left +Y. Ordered tangent intersections close implicitly. The last and first lie on Y=0 on opposite sides of the beam. Straights join exact circular arcs with cuts of radius × tan(half the heading change). The shared sampler generates sections at ≤0.8 m spacing. No automatic scaling. IDs are scoped to document, layout and turn. Documents ≤128 KiB contain 1–8 layouts of 4–64 turns. Reject unsupported keys, versions, invalid names, nonfinite or excessive dimensions, insufficient inner radius, reversals, tangent overlap and sampled nonlocal corridor conflicts. The last check is approximate, quadratic and flat only. It cannot certify wall clearance.

The generic indoor runtime still supplies Dock 12 identity, environment, floor, barriers, lighting, grid and timing defaults. Do not publish drafts as separate venues yet. No explicit pits, assets, lighting, material references or packages in v1. Reject unknown versions. For incompatible changes add a versioned decoder and deterministic upgrade with round-trip fixtures, preserving the original and stable references. Keep independent content and schema revisions. Future packages need a manifest, bounded relative asset IDs, hashes, rights, units and dependency versions. Reject traversal, links, executable content and over-budget assets before staging or installing. No untrusted imports. Cache keys must cover compiler, document, assets and target capabilities.

## Baseline and migration gate

[Per-direction matrix](../Validation/TrackStudio/migration.csv) · [Pre-change fingerprints](../Validation/TrackStudio/baseline.csv) · [Catalogue dimensions and grades](../Validation/Circuits/routes-After.csv)

CircuitID dispatches Venue, KartLayout, DeckRoute, WorldCircuit and GrandPrix. Matrix family records the resulting Circuit branch. Venue and GP plans include tangent fillets. Preserve the other constructors' measured ribbons, direction transforms, local width and site frames, deck height and horizontal distance compensation, terrain and venue overrides. Never flatten them to fit this profile. Track conditions, surface response, banking, pit branches, grid, sectors, kerbs, scene assets, materials and light placement need separate parity checks before a switch. Inventory each override with its source and rights under the [circuit protocol](../CIRCUIT_RESEARCH_PROTOCOL.md). Extend profiles first with sampled stations, elevation, bank, widths, surface ranges and stable track-relative anchors. Store explicit overrides separately from generated defaults so a segment edit cannot erase manual work.

After release tests run from the root

```sh
bash Tools/Validation/run.sh CircuitReview .build/circuits-current
diff -u Validation/TrackStudio/baseline.csv .build/circuits-current/baseline.csv
bash Tools/Validation/run.sh TrackStudio Tracks/dock-12.json --review .build/studio-current
```

Cycle 181 compared the same extractor linked to prior and current release objects. All 78 files matched exactly including 46 fixed images. 97 catalogue directions plus six additional forward fixtures cover 103 records. Matrix legacy cells are engine regression controls only. Hashes cover road sections, barrier and kerb samples, available pit paths and rails, eight grid positions and guide data. Missing lanes mean no sampled branch. They do not establish collision responses, pit operation or visual parity on other devices. Use exact same-host checks first. Investigate every difference before approving new references. For other backends report measured deltas and justify tolerances before acceptance. Require direct old/document comparisons, contact replay, racing, pit and camera checks and applicable platform runs before changing routing or retiring legacy code.

## Persistent acceptance scenarios

|Scenario|Evidence or outstanding gate|
|---|---|
|Create from empty|Pending new document, insert, drag, close and recovery|
|Reproduce indoor venue|Dock 12 Standard shadow comparison, exact points, tangents, barrier points, guide times and one driver image|
|Change radius and drive|12 → 13 m, 319.08847 → 318.65927 m. Scripted throttle 2.193 m in 1 s, return retained selection. Live keys pending|
|Move pit entry|Pending anchors, player and AI approach, return and merge|
|Two shared layouts|Standard and Club in one file, layout creation UI pending|
|Edit barrier lighting|Pending material and fixture bindings and renderer comparison|
|New multi-kart race|Club 259.965 m, seven Pro AI finished two laps, one impact. Player inactive, seed 17|
|Save and reopen|Fresh decode, value equality, undo and redo verified. Cold launch and save panel pending|
|Transfer package|Pending manifest, sandbox validation and independent install|
|Multiple platforms|Mac host only. Execute same draft on each target|
|Headless server|Pending server load and client content identity check|
|Preserve built-ins|Legacy controls above. Repeat after every migration|

Second clean solo laps were 25.788 s Standard, 25.768 s edited and 18.407 s Club. All six laps clean. Standard matched all seven legacy finish times and two impacts. Edited had seven finishes and zero impacts. These are deterministic smoke tests, not a difficulty rating.
