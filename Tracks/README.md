# Track Studio • authoring and migration

[Open the Mac developer host](../Tools/TrackStudio.command) from a checkout with the Apple toolchain. It builds release tests first. To reopen a different draft run `Tools/TrackStudio.command path/to/draft.json`. The game catalogue and developer host remain separate.

## Migration gate • 192

[Direction inventory](../Validation/TrackStudio/migration.csv) · [Batch and image signatures](../Validation/TrackStudio/reference.sha256) · [Visual comparison](../Validation/TrackStudio/comparison.jpg)

51 venues, 63 existing layouts and 103 runs are partial. None are fully converted or untouched. Count one physical site for both Adelaide configurations and group shared venue layouts, including The Bend, Monarto, Stratford, Southern, X Karts and Moore Park. Reverse runs are separate evidence. The editor-only Club oval is outside the legacy inventory. The original 97 catalogue runs and six forward fixtures remain separate from release admission.

**Track Format 1.0 remains experimental and unfrozen.** [Authoring guide and CLI](AUTHORING.md) · [Supported draft capabilities](authoring.json). The playtest build number and schema versions are independent.

|Inventory|Total|Fully migrated|Partial|Awaiting|Fully verified|Canonical production|Independent scene comparisons|
|---|---:|---:|---:|---:|---:|---:|---:|
|Venues|51|0|51|0|0|0|51|
|Layouts|63|0|63|0|0|0|63|
|Directions|103|0|103|0|0|0|103|

Run the catalogue verification below with --dashboard. It reconciles the inventory with JSON IDs, layout counts and reversibility. A venue earns a gate only when all its directions meet it. Independent means the comparison circuit is compiled from a scene document. All 103 now follow that path. No candidate receives a reference circuit.

[Venues](Venues) contains JSON components for scene versions 7–13 extracted directly from the original models. Keep [the v1 editing sample](dock-12.json) as a regression fixture. No changes to real-world evidence or geometry. Reuse of a venue model does not establish accuracy, redistribution rights or endorsement. Preserve existing estimates and unresolved issues in the circuit evidence register.

### Production cutover checklist

- [x] All 51 archived venue documents and 63 layouts validate and reproduce byte-for-byte. Keep the original 103 route keys pinned in reference.sha256. New tracks start in JSON.
- [x] Compile all 51 sites without catalogue context. All 113 catalogue and 309 focused CPU pairs use independent scenes. Recheck the full set before any production switch.
- [ ] Match gameplay and complete scenes including pits, assets and rights, GPU lighting, rendered audio, hardware performance and cold restoration. Resolve significant regressions, stalled pilots, deadline findings and slow outliers. A grid-only hall must not acquire a pit lane.
- [ ] Package the validated documents and assets. Switch the shared catalogue to the canonical loader, fail explicitly on invalid data and run the full regression suite on that production path.
- [ ] Remove redundant construction, extractors and temporary comparison code once the production path passes. Retain regression evidence. Review the compatibility contract and freeze 1.0 only then.

### Sampled profile

- The same [schema](track.schema.json) and TrackDocument loader accept sampled.v2, provenance legacy-model, up to 4 MiB. Each layout carries the nominal width, ordered coaching bends and a ribbon. No external dependencies in this profile. The source of the import remains the working Swift implementation until cutover. Do not hand-maintain two versions.
- Each centre vector is X, Y, forward X, forward Y. Ordinal zero marks the beam. Distances are metres. Step and length retain original station arithmetic. Each cross vector holds width, centre Z and two positive offsets to the left and right barrier faces. Deck triples are the raw Z, bank and width, before interpolation. Store dry grip independently of the floor material preset.
- compileRoad creates runtime sections, cross sections, bends, deck and emitter data without a venue lookup. Reverse runs share the original samples and exchange sides. A reversed site frame also rotates the plan 180 degrees. Its reflected Y must preserve negative zero. Reverse bends preserve original station arithmetic and names. Lights use batch plus ordinal, with position and shader kind in center, direction and span in axis. Sparse reverse vectors preserve start-line and other direction-sensitive changes. These are packed emitters, not complete lighting rigs.
- Archived v2 samples support inspection and Save copy only. The v1 fillet controls cannot represent them. Unknown fields fail before editing. Extract a scene profile to compare the full circuit. The application and server still use the original catalogue.

### Infrastructure profile

[Four-site comparison](../Validation/TrackStudio/infrastructure.jpg) shows the original, candidate and absolute pixel difference for Hindmarsh, Stratford, Monarto and Port Elliot. The image pairs in the review directory are the lossless evidence. The contact sheet is resized.

- Version 3 (infrastructure.v3) reuses the sampled ribbon. Site data includes the local height grid and service roads. Layouts carry the plan and terrain registration, wall offsets, kerbs, two starting orders, barrier openings, deck crossings and pit data. Masks use bit 0 for left and bit 1 for right. Empty face masks mean solid on both sides. Empty kerb masks use the shared kerb rules. Pit width is a half-width in metres. Pit sections retain the original local axes. Monarto uses a separate rotated frame, while the other venues reverse about the timing line.
- Versions 3 and 4 still read with explicit comparison context. Re-extract older samples from the original venue sources to add missing fields. Preserve the original files. The game and server continue to load the existing catalogue.

### Scene profile

- [Last eight layouts](../Validation/TrackStudio/remaining.jpg) show original, independent and absolute pixel difference. Version 12 uses warehouse stagingStation in metres (Canberra), one-based offsetTurn (Holden Hill), bowl [local X, Y, radius, depth] (Port Melbourne), deck underpass [start, end] as fractions of forward length (Drift City), and enclosed yard openings with distinct petrol powerGearing and speed cap (Kartmania). Retain the original asymmetric boundaries, roof and closed access on reversal.
- Version 13 uses one forward outdoor direction with 18 grid places and no pit lane. Store bridge station, lettering and garage count per layout. Use either a surveyed street frame with local origin, unit forward axis, translation, frontage stations and skyline points (both Adelaide layouts) or coast offset and turbine points (Gulf Coast Raceway). Garage rows follow the survey axis. A road sample tangent introduces a small rotation. Formula inspection uses the preview driver at 0.65 target scale because the rental pilot times out on both sources. Compare two clean solo traces separately from normal seven-rival races.

- [Linked courses and local grounds](../Validation/TrackStudio/twins.jpg) show legacy, independent and difference images. Version 11 adds Southern and X Karts (two layouts each), Mallala, Alpine Park, Saltpan, Dock 12 and Fort Wayne. Indoor warehouse fitout is linked or grandstand. Outdoor mountains use the site turf. The windmill uses a one-based turn. Optional layoutBanners override the banner by layout ID. This prevents Junior inheriting the Adult text. Elevation and racing geometry remain the original model.
- With edging, specify five 24-bit RGB integers in shoulder, kerb A/B and barrier A/B order. Supply either tieIns (ascending forward station pair in metres) or paddock. Paddock origins map both layout IDs to local XY translations in metres. Draw the other forward ribbon at the difference of origins. Shared spurs clip common pavement and omit rails near the join. Separate loops keep both boundaries. Sign, trim RGB and bay count belong to the shared building. Re-extract from the original source for the added components. A version-number edit cannot supply these fields.

- [Warehouse and outdoor comparisons](../Validation/TrackStudio/grounds.jpg) show the reference, JSON and absolute difference for Moore Park Infield, Canary Wharf, Bahrain, Le Mans and Kranji. Version 10 adds nine warehouses and twelve outdoor sites. Use exactly one of warehouse and grounds. All three Moore Park layouts share the former. It controls the graphic, wall pattern, rail shade, service bay, depth and absence of pit access. Forward-only layouts have no reverse boxes.
- Grounds supplies turf, banner, vegetation, timing display, reverse apex bias and an optional garage. Garage fields specify bay count and pitch, palette, roof, landscape, tree and pole counts, optional one-based mound turn and preview distances. A missing local terrain grid means flat. Optional petrol gearing separates the torque curve speed from the limiter. Older profiles omit all three extensions. Re-extract legacy samples to upgrade. These remain migration inputs, outside the fictional authoring kit.
- One site uses scene.v9, two use scene.v8 and thirteen use scene.v7. All four previous scene.v5 and seven scene.v6 files still load and round-trip unchanged. Pass only layout ID and direction to comparisonCircuit. The compiler rejects injected context and builds a neutral indoor or outdoor circuit without world, kart layout or deck route IDs. Shared mesh, lighting, camera, race and collision code queries installed components. Names are display data. Ten grid boxes are painted. Only eight are raced.
- [The Bend Kartdrome](../Validation/TrackStudio/complex.jpg) adds six directions. Left to right, original, document and absolute difference. Version 9 stores a shared reference plan, terrain, service roads, shed and pad footprints, service bays, tree belt and palette in the site. Each layout supplies its own registration, route tint, closure segments and forward pit samples (Grand Prix 166, Sprint 123, Challenge 69). Transform the shared plan through the layout frame before sampling terrain. The service road is distinct from each layout’s drivable branch. Use the original model to re-extract missing metadata from sampled.v2. Never infer it from a centreline.
- [Pooraka and Nuriootpa](../Validation/TrackStudio/split.jpg) add three runs. Version 8 stores separate arrival and departure polylines in the shared plan frame. Swap and reverse the paths before resampling returns at Pooraka. Leave the gap unpaved. The return stop spans the lane at the authored offset beyond its last sample. Both dimensions are metres. Pooraka retains grid starts in both directions. Nuriootpa keeps forward pit starts only and widens the straight from the last to first corner. Preserve its mapped kerbs separately from Monarto cells.
- The flat rental yard supplies workshops, signs, solar treatment, fence, parking island and trees. The sprint park supplies local and district terrain, tyre walls, sheds, service bays, marshal posts, trees and poles. Share projected tyre chains between contacts, drawing, panel clearance and the editor. Distant industrial blocks, parking slabs, boundary details and some building internals still use procedural constants.
- [Six compact decks](../Validation/TrackStudio/aprons.jpg) add one forward run each at Bibra Lake, Joondalup, Malaga, Braybrook, Campbellfield and Moorabbin. Layout infrastructure stores the marked apron endpoints and half-width in metres, approach station and corner reserve. Require a closed racing ribbon without pit, rotating frame, reverse grid or reverse mask. Keep both pit-start flags off. The apron footprint informs slab, hall and editor geometry. Do not infer a real pit junction.
- Version 7 ties block zones to the charging hall, tower supports, palette and shelter belt to the paddock, and roof, openings, sign, landmark frame and pole height to the coastal neighbourhood. Site dimensions stay in the original plan units until projected through the site frame. Reverse travel swaps the block side. Collision, sound and rendering share the test. Detailed construction still uses procedural Swift builders.
- [Wandsworth, Edmonton and Warrington](../Validation/TrackStudio/decks.jpg) add six runs. Hall bounds and ceiling lights belong to the layout because the three Stratford layouts occupy different extents. The light grid stores first XY and spacing XY. The lights vector stores inclusive last indices, height and signed half-length (negative along X). The building stays fixed on reversal. Board station, outside clearance and facing use the driving direction. Covered approach endpoints are distances before the finish. Sloped and curved baffles are mutually exclusive. The third tier controls signage and landmark height.
- [Timing and lighting comparison](../Validation/TrackStudio/displays.jpg) shows legacy, JSON and absolute differences. DisplayReview checks nine renderer states per direction and captures seven of them, 721 paired frames (700 kart and 21 Formula). [Prior build signatures](../Validation/TrackStudio/signals.sha256) cover selected start and caution meshes, board vertices, emitter selection, glow, sky and animated rail inputs. Use --signals-only for a fast check without images. 63 directions render nine board faces. Wandsworth and Port Elliot lack separate start panels in the reference. The close camera uses the reference board transform. Outdoor shots compare cockpit day and dusk showers. These scripted states complement live race tests.
- Finish data supplies road RGB, indoor palette, procedural seed, baffle type, rail lighting endpoints and ordered mural IDs. IDs 0–7 each select four consecutive atlas slices starting at layer 8. A dedicated mural reserves its design outside the bay sequence. Unused designs may remain when there are fewer eligible bays.
- [Material references](../Validation/TrackStudio/materials.sha256) were derived from build 184 engine objects with six further directions each captured on builds 185 and 186 plus three on 187 and six on 188, 39 on 189 and 15 on 190 and ten on 191. Compare per-batch material streams, complete print quads with packed UVs and 40 atlas layers across nine mip levels. All 8,392 groups and 287 placements match across 103 directions. 388 day and night print pairs also matched. [Print comparison](../Validation/TrackStudio/prints.jpg) shows representative day and night pairs and absolute differences. The inspector moves inside the bay to avoid intervening decks. This does not guarantee sightlines from a racing kart.
- PitReview matched 102 qualifying pairs, 204 heats and 200 finals across the 49 kart sites, plus four deadline controls. Compare 10 Hz trajectories, results and resumed grids. GP and Cup run separately. Hindmarsh Custom includes missed returns. Keep 33 no-time cases with player 27 last. Preserve the paired stalls at reverse Warrington, Killarney and reverse Prokart in qualifying, Granja GP final, South Garda and reverse Suzuka Cup heats and Edmonton and Canary Wharf Cup finals. Only retry those rounds after exact trace agreement. In both directions at Algarve and Le Mans five karts total were still running at the former 25 s cutoff. Pin those slots at 25 s. All finish before classification with one guide lap clamped to 25–120 s for qualifying without pit return. Pit rules and regular race limits are unchanged. Restoring checkpoints in process leaves cold restart untested.

- Hindmarsh includes charger bays, storage, wall and acoustic footprints and signal anchors. Locate turn panels from the current bend and offset. Baking world points caused a reverse-direction vertex mismatch. Stratford shares one deck specification across three ribbons for support and lamp spacing, clearance and fascia.
- Monarto and Port Elliot carry extended terrain registered against local heights. Monarto adds service and control positions, sheds, pads and per-layout closures. Port Elliot embeds the north grid, local roads, buildings, yard and kart placements, plus district footprints, streets and canopy. Preserve [terrain credits](../Sources/Apex/Terrain/Attribution.txt) and [Port Elliot ODbL notice](../Tools/Port-Elliot-Site-Notice.txt) with derived data. These imports confer no new distribution permission.
- Session inputs include vehicle, directional pit eligibility, release interval, return deadline parameters, grid drop, electric limit, petrol speed, reference mass, power, torque and guide tuning. Shared race code runs for both builds. Compare qualifying traces every 0.1 s, finish, clean best or no time, penalty, classification and next grid. All migrated deck tracks start on the grid without pit returns.
- 63 layouts across 103 directions gave 97,919 centre samples, 148 replay impacts, 103 matched seven-rival fields and 309 equal CPU pairs. Compared widths, gradients, kerbs, face openings, pit zones, slots where defined, contacts, grid, paths and rails. See the pinned batch totals below. Indoor acoustic inputs are checked separately. On-track display legibility, individual non-atlas assets, rendered audio and GPU lighting remain open.
- Studio Save copy reproduced all 51 files byte-for-byte. All 103 trials reported clean solo runs and seven finishes. Split pits retained 18 matching cockpit pairs. Native and portable host vectors matched 129,717 rows. Matrix pairs and ai_finished refer to the smaller catalogue pass.
- Warmed course construction on Mac, median over 103 direction medians of eight alternating pairs. First pass 13.71 ms legacy and 13.24 ms document. Repeat after other checks 12.96 and 12.93 ms. Nuriootpa consistently regressed (30.45 → 39.71 and 31.23 → 40.38 ms). Profile the independent path before switching. Excludes decoding, I/O and frame rendering.
- Same-host 190 → 191 independent terrain queries, five paired runs of five 500,000-sample loops, median of medians with equal sums. Monarto D 10.30 → 4.95 ms, Bend GP 17.99 → 5.05 ms, Nuriootpa 4.71 → 4.45 ms. Cache the reference plan and projected origin once per installation. Retain Float operation order.

### Remaining feature audit

|Owner|Current evidence and required work|
|---|---|
|Circuit, KartLayout, DeckRoute, WorldCircuit, GrandPrix|Sampled geometry and coaching bends. Extract map frames, terrain tiles, mixed floor ranges, overpasses, continuous gradients, kerb maps and runoff. Preserve Adelaide and Monarto frames and named direction exceptions.|
|Lap, Drive, pit and event planners|Reference guide, eight boxes, sampled pit branches and rails. Migrate timing gates, pit queues, speed zones, release and recovery poses, invalidation, session overrides and checkpoints. Exercise heat progression and penalties.|
|Course, CircuitMesh, IndoorVenue, IndoorTyres, DeckMesh, KartSite, WorldScenery|Static batches and instance transforms. Extract building footprints, roof structure, service zones, barriers, distant terrain, vegetation, landmarks and placement rules with stable IDs. Include procedural seeds and explicit overrides.|
|TrackDetails, TrackFitout, TrackTimingScreen, TrackBackdrop, HallLighting, OutdoorLighting and shaders|Packed vertex data includes normals, UV payloads and material codes. Identify individual sign, decal, texture, finish, light and animation resources. Compare dynamic displays, night, weather, sky, fog and exposure.|
|HallAcoustics, ventilators, audio mix|Hindmarsh acoustic walls imported. Verify fan assets, occlusion, reverb and rendered output.|

### Private authoring SDK

See [the local kit guide](SDK.md). After release tests and before any playtest rebuild, run these from the checkout. The SDK build substitutes the resource locator to remove the generated absolute SwiftPM fallback. The CLI and interactive host share code. Use the same Apple Silicon host for these tests. Keep the kit private pending licence and distribution review.

```sh
bash Tools/Validation/run.sh TrackStudio --version
python3 -B Tools/Validation/check_track_authoring.py
bash Tools/Validation/build_authoring_sdk.sh dist/EmuKarts-TrackSDK-0.2.0-macOS-arm64
bash Tools/Validation/check_sdk_isolation.sh dist/EmuKarts-TrackSDK-0.2.0-macOS-arm64
```

Use a fresh output directory. Two scripted local sessions create distinct fictional plans from coordinates in isolated Mac workspaces. Shearwater Shed contains Wharf. Wattle Works contains Foundry and Short. Each sandbox denies network, checkout access, sibling access and kit writes. Compare draft and package views, recordings, pilot laps, AI and byte-stable repackaging. Independent humans, a clean machine, explicit pit creation and shipping game import remain open.

### Reproduce after release tests, before a playtest rebuild

Use a new directory. Extract to scratch and inspect differences. Never overwrite approved data to remove a failure. For local investigations append site IDs after the directory for --focus, --extract or --compare. Only submit complete runs to the inventory verifier.

```sh
out=$(mktemp -d .build/migration.XXXXXX)
bash Tools/Validation/run.sh MigrateTracks --extract "$out/sites"
diff -qr Tracks/Venues "$out/sites"
bash Tools/Validation/run.sh MigrateTracks --compare "$out/check"
python3 Tools/Validation/verify_migration.py "$out/check" --dashboard
bash Tools/Validation/compare_tracks.sh "$out/check"
bash Tools/Validation/run.sh MigrateTracks --focus "$out/physical"
python3 Tools/Validation/verify_migration.py "$out/physical" --focus
bash Tools/Validation/compare_tracks.sh "$out/physical" --remaining
cp "$out/physical/pairs/comparison.jpg" "$out/remaining.jpg"
bash Tools/Validation/compare_tracks.sh "$out/physical" --twins
bash Tools/Validation/compare_tracks.sh "$out/physical" --focus
bash Tools/Validation/run.sh PitReview --migration --rounds
bash Tools/Validation/run.sh DecalReview "$out/prints" --migration
bash Tools/Validation/compare_tracks.sh "$out/prints" --prints
bash Tools/Validation/run.sh DisplayReview "$out/displays"
bash Tools/Validation/compare_tracks.sh "$out/displays" --displays
# Save this sheet separately since the decks view reuses the output name.
cp "$out/physical/pairs/comparison.jpg" "$out/infrastructure.jpg"
bash Tools/Validation/compare_tracks.sh "$out/physical" --decks
cp "$out/physical/pairs/comparison.jpg" "$out/decks.jpg"
bash Tools/Validation/compare_tracks.sh "$out/physical" --aprons
cp "$out/physical/pairs/comparison.jpg" "$out/aprons.jpg"
bash Tools/Validation/compare_tracks.sh "$out/physical" --split
cp "$out/physical/pairs/comparison.jpg" "$out/split.jpg"
bash Tools/Validation/compare_tracks.sh "$out/physical" --complex
bash Tools/Validation/run.sh MigrateTracks --cost "$out/cost"
cp "$out/physical/pairs/comparison.jpg" "$out/complex.jpg"
bash Tools/Validation/compare_tracks.sh "$out/physical" --grounds
for site in $(python3 -c 'import csv
print(" ".join(sorted({r["site"] for r in csv.DictReader(open("Validation/TrackStudio/migration.csv")) if r["profile"].startswith("scene.")})))'); do
  bash Tools/Validation/run.sh TrackStudio "Tracks/Venues/$site.json" --review "$out/$site" --trials --compare-pits
  cmp "Tracks/Venues/$site.json" "$out/$site/copy.json"
done
bash Tools/Windows/compare.sh
```

The pinned reference was built with the preceding engine objects. Check each batch CSV by ID before accepting any change. SHA-256 covers ordered triangle streams, instance poses, emitters and flags. A changed hash requires inspection of the source channels. Counts across direction runs include repeated geometry. The 1,797 nonempty batches contain 72,626,493 vertices, 62,148 instance poses, 138 distinct packed material codes and 1,506 emitter records.

The CPU preview uses the same reference pose and motion in both passes. Every run includes the approach 6 m before the first apex. Five featured runs add chase and circuit views at 43% distance. Featured captures are 768×432, others 384×216. All 113 PNG pairs matched exactly on the Mac host. The comparison sheet shows original, partial conversion and absolute difference before resizing. Same-host approval requires exact matches. PNG encoder or toolchain changes need review. No GPU or cross-device tolerance inferred.

Each direction replays 960 scripted input ticks at 120 Hz through Drive, comparing position, forward, speed, station, yaw, impact and invalidation traces exactly. 148 impacts across 97 runs. Five featured runs also match two-lap seed 17 seven-rival trajectories and finishes with the player inactive. Add recorded player runs, targeted scrapes, pit and kerb strikes, night and pit views, and multi-session tests before cutover.

Cycle 191 median per-site file decode and validation 7.94 ms, maximum 113.32 ms. Median compileRoad 0.037 ms. Median legacy and candidate course creation 14.346 and 15.195 ms. Single host samples during parallel validation exclude file I/O, fixture construction, post-build emitter replacement and rendering. No production performance conclusion. Measure asset loading, cache invalidation, peak memory and sustained frame pacing independently.

## Edit → check → drive

[Split pit editing](../Validation/TrackStudio/pit-edit.jpg) · In Pooraka or Nuriootpa choose Return or Exit and drag the outlined anchors. Snap rounds displacement to 0.25 m. Turn snap off for fine edits. The overlay previews the proposed path. Release to rebuild and save one undo step. Moves over 10 m, segments under 3 cm, folds exceeding 120° and compiler failures leave the previous document intact with a message. Verify actual rail clearance and traffic in both directions separately before using edits. The six recorded movements are disposable tests. They do not revise either venue.

[Blank grid to driver view](../Validation/TrackStudio/drawing.jpg) · In a fictional fillet draft choose **New indoor**. Name the venue, set the radius and click tangent intersections on the metre grid. Start right of the timing beam. Finish left of it on the orange line. The first point and clicks within two metres of the line snap to it. Use Undo point to correct an invalid loop or Cancel to keep the current document. Close circuit validates and creates the 7 m wide layout as one undoable edit. Adjust width and handles, save a copy, then test drive. Only the draft compiler generates its hall, barriers and timing. Manual pit and fixture authoring remains open.

[Scene editor views](../Validation/TrackStudio/editor.jpg) · Open a migrated scene with `Tools/TrackStudio.command Tracks/Venues/bibra-lake.json`. Select a layout and direction where available. Click near a bend or use the arrows, then choose Driver view. Plan returns to the compiled barriers, grid, pit rails or painted apron, lamp grid and board or landmark. Measurements change by 0.25 per step. Hall and apron edits belong to this layout. Building and block edits affect every layout at the site. Each edit increments contentVersion. Invalid drafts disable preview, drive and save until repaired or undone. Save a separate copy. Sample-only files remain inspection-only.

[Before and after](../Validation/TrackStudio/handles.jpg) • Top row shows Dock 12 before and after adding handles. Bottom row shows Lantern Works and its edited copy. On a fictional fillet loop select **Duplicate layout**, then drag a white or orange intersection, yellow radius point or cyan outer edge. Width changes the whole layout. Snap toggles quarter metres. The closing straight stays on the beam. Each valid drag records one edit. Invalid releases revert. **Drive from here** starts 8 m before the selected apex.

[Insert a corner](../Validation/TrackStudio/insert.jpg) by dragging the mint plus between the selected and following turns. The timing straight stays fixed. Remove corner joins adjacent segments after validation. Sequential sketch labels update without renaming authored bends. Undo restores selection.

Start from [Dock 12](dock-12.json). Select Standard or Club, select Gantry on Standard, increase Radius four steps to 13 m. Width affects the layout. X and Y position the intersection of the two tangents, so moving one affects both adjoining straights. The plan shows actual sampled barrier faces. Invalid edits block driving and saving. Undo or repair the indicated constraint. Undo and redo retain up to 80 edits across layouts.

[Split pit inspector](../Validation/TrackStudio/pits.jpg) • Choose Circuit, Return or Exit. Yellow and pink paths show travel arrows and paved width. Orange marks the return stop. The white marker selects the Start, Middle or End sample for Driver view. Plan restores the same zoom. Adjust half-width, stop offset and fence or pole height in 0.25 m steps. Save a copy before leaving. In review mode --compare-pits on original documents checks both branches and stop endpoints against the original game, exports rail JSON and compares six cockpit PNG pairs per direction. Omit the flag for intentionally edited layouts.

Circuit Driver view inspects the approach 8 m before the selected apex. Adjacent equal names group into one bend. Run trial rebuilds from a snapshot on a worker and reports solo and field results. Test drive starts at the beam with the game's Drive and Viewport. Use arrow keys and Escape to return. Save copy validates every layout and atomically writes JSON. Save before closing, as there is no autosave. Assign a new venue ID for a fork and increment contentVersion for published revisions.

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
bash Tools/Validation/run.sh TrackStudio Tracks/dock-12.json --review .build/studio-current --edit-test
.build/check-TrackStudio Tracks/Examples/lantern.json --review .build/lantern-current --edit-test
python3 -B Tools/Validation/check_track_authoring.py
```

Cycle 181 compared the same extractor linked to prior and current release objects. All 78 files matched exactly including 46 fixed images. 97 catalogue directions plus six additional forward fixtures cover 103 records. Matrix legacy cells are engine regression controls only. Hashes cover road sections, barrier and kerb samples, available pit paths and rails, eight grid positions and guide data. Missing lanes mean no sampled branch. They do not establish collision responses, pit operation or visual parity on other devices. Use exact same-host checks first. Investigate every difference before approving new references. For other backends report measured deltas and justify tolerances before acceptance. Require direct old/document comparisons, contact replay, racing, pit and camera checks and applicable platform runs before changing routing or retiring legacy code.

## Persistent acceptance scenarios

|Scenario|Evidence or outstanding gate|
|---|---|
|Create from empty|Hosted mouse events drew a loop, rejected a bad closing line, removed and replaced a point, then closed. Reopened 205.398 m, 15.559 s second clean lap, seven finishes, zero AI impacts. Midpoint drag, rejection, removal and undo checked|
|Reproduce indoor venue|Dock 12 Standard shadow comparison, exact points, tangents, barrier points, guide times and one driver image|
|Change radius and drive|12 → 13 m, 319.08847 → 318.65927 m. Scripted throttle 2.193 m in 1 s, return retained selection. Live keys pending|
|Move pit entry|Split lane anchors implemented. Six scripted moves persisted with undo. Live mouse control, approach and merge on edited geometry pending|
|Two shared layouts|Duplicate, move, resize, validate, reopen, drive from corner, undo and redo tested in Dock 12 and Lantern Works. Kiln copy 360.823 m, seven finishes and five AI impacts. Busy traffic needs review. Live pointer input pending|
|Edit barrier lighting|Pending material and fixture bindings and renderer comparison|
|New multi-kart race|Club 259.965 m, seven Pro AI finished two laps, one impact. Player inactive, seed 17|
|Save and reopen|Fresh decode, value equality, undo and redo verified. Cold launch and save panel pending|
|Transfer package|Two offline SDK 0.2.0 scripted sessions, three layouts, revision 1 round trip. Clean machine and game integration pending|
|Multiple platforms|Mac host only. Execute same draft on each target|
|Headless server|Pending server load and client content identity check|
|Preserve built-ins|Legacy controls above. Repeat after every migration|

Second clean solo laps were 25.788 s Standard, 25.768 s edited and 18.407 s Club. All six laps clean. Standard matched all seven legacy finish times and two impacts. Edited had seven finishes and zero impacts. These are deterministic smoke tests, not a difficulty rating.
