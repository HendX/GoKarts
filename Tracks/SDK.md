# Emu Karts Track Authoring SDK · Mac preview 0.2.0

Private local review on Apple Silicon. Keep the extracted folder together. The executable is locally signed. No Xcode, checkout, account, server or installation step is needed to run this kit. Use trusted local drafts. The SDK and included game artwork, meshes and textures are for internal testing only. Do not redistribute them. Geometry compilation and previews use the game engine and its CPU renderer. This kit has no Metal parity or release certification.

## First circuit

From the kit directory, reserve a new workspace outside it. Assign each author a separate workspace. The example below uses a fictional name. Run the self-test separately with `bash verify.sh /path/to/new-test-folder`.

```sh
kit="$PWD"
mkdir ../my-hall && cd ../my-hall
"$kit/TrackStudio" --init hall.json
"$kit/TrackStudio" hall.json
```

Drag the mint plus on the outgoing segment of the selected corner to create a bend. The timing straight is protected. Remove corner reconnects the neighbouring segments when the result passes validation. Undo restores geometry and selection.

Edit the venue name, unique lowercase ID and dimensions in the JSON before sharing. Open the file in Studio, adjust the handles, use Test drive, then Save copy as revision.json. Increase contentVersion for each delivered change. To stay entirely in the terminal, edit hall.json directly and save the result as revision.json.

```sh
"$kit/TrackStudio" --check revision.json --tour views --trials >report.json
"$kit/TrackStudio" --package revision.json hall.emutrack
"$kit/TrackStudio" --check hall.emutrack --trials --tour imported --record drive
"$kit/TrackStudio" --extract hall.emutrack recovered.json
"$kit/TrackStudio" hall.emutrack
```

## Author and LLM contract

- Run `--version` and `--catalogue` first. Read [the short field guide](Tracks/AUTHORING.md), [schema](Tracks/track.schema.json) and [working examples](Tracks/Examples). Use the indoor.fillet.v1 branch only. The other profiles in the engineering schema are internal. Track Format 1.0 is unfrozen.
- Use only your workspace. Never patch the SDK or overwrite another author's files. If blocked, record the SDK version, command, minimal failing draft, observed diagnostic, expected result and missing capability in an issue JSON file beside the draft.
- Use fictional venues only. The engine generates the warehouse, barriers, grid, timing beam and lighting using its standard indoor defaults, including Dock 12 signage. No external assets, custom pit paths, material overrides, arbitrary code or real venue packages are accepted. Leave unsupported features out.
- Check every layout and inspect the four images before and after changes. Re-run trials. Supply the package, report, preview folder and design notes separately. A successful simulation establishes playability under these tests only. It cannot establish accuracy or usage rights.

## Command reference

Run TrackStudio with a draft or package for interactive use. Run it without arguments for Dock 12. CLI options emit JSON to stdout, exit 0 for success or 1 on error. Use fresh paths for generated files and folders.

|Arguments|Purpose|
|---|---|
|--version, --catalogue|Print the version contract or machine-readable capabilities, one option at a time|
|--init new.json|Copy the minimum Shed Four template|
|--check file|Validate and compile every layout. Return measured road width, length, bend and sample counts|
|--check file --preview new-folder|Render the first bend from the driver's seat|
|--check file --tour new-folder|Add chase, overhead and circuit views halfway through the bend list|
|--check file --record new-folder|Record up to six seconds of the standing-start pilot per layout as a silent 640×360 cockpit GIF. The CPU renderer samples every twelfth physics tick at 10 fps. Read frames, fps and recording in the report. Use a separate folder from --tour.|
|--check file --trials|Exercise throttle, two pilot laps and a seven-rival two-lap race. Inspect clean status, seconds, impacts and finish count. Combine with either image option|
|--package file.json new.emutrack|Validate and compile a draft, then create a package. Trials are separate|
|--extract file.emutrack new.json|Check compatibility and integrity, then recover editable JSON|

Package revision 1 is one canonical UTF-8 JSON envelope with a manifest and an inline track. No file extraction paths, scripts or dependencies outside the matching kit. The manifest records the exact SDK version, profile, venue and layout IDs, content version, fictional provenance, review licence and SHA-256 of the engine-encoded document. The check detects changes and supplies no authorship guarantee. Never hand-edit a package. Keep the draft and matching SDK. To try a later kit, first extract with the original, then revalidate a copy with the new kit. Draft limit 128 KiB, envelope limit 256 KiB. SDK 0.2.0 reads revision 1 from 0.1.0 and 0.2.0. It writes 0.2.0. Later producer versions require a compatibility review. Studio can open packages for review and driving. The shipping game has no package importer yet.
