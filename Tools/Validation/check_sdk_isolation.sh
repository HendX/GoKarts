#!/bin/bash
# Mac test harness only. The distributed kit does not need sandbox-exec.
set -eu
cd "$(dirname "$0")/../.."
kit="${1:?Path to assembled SDK}"
# Keep paths out of policy source. sandbox-exec resolves profile parameters.
kit="$(cd "$kit" && pwd -P)"
base=$(mktemp -d /private/tmp/emu-author.XXXXXXXX)
echo "$base"
root=$(pwd -P)
cp -R "$kit" "$base/Kit"
cd "$base"
chmod -R a-w Kit
mkdir first second
for here in first second;do
    if [ "$here" = first ]; then other=second; else other=first;fi
    policy='(version 1)(allow default)
        (deny file-read* file-write* (subpath (param "ROOT")) (subpath (param "OTHER")))
        (deny file-write* (subpath (param "KIT")))(deny network*)'
    sandbox=(sandbox-exec -D "ROOT=$root" -D "OTHER=$base/$other" -D "KIT=$base/Kit" -p "$policy")
    (
        cd "$here"
        # Each session writes its own design inside the sandbox. Neither
        # relies on a checkout path or renames an existing example.
        "${sandbox[@]}" /bin/bash -eu -s "$here" >self.log <<'AUTHOR'
tool=../Kit/TrackStudio
"$tool" --version >version.json
"$tool" --catalogue >catalogue.json
if [ "$1" = first ]; then
    name=shearwater
    /bin/bash ../Kit/verify.sh new
    cat >"$name.json" <<'DESIGN'
{
  "id": "shearwater",
  "name": "Shearwater Shed",
  "schemaVersion": 1,
  "contentVersion": 1,
  "profile": "indoor.fillet.v1",
  "units": "metres",
  "provenance": "fictional",
  "layouts": [
    {
      "id": "wharf",
      "name": "Wharf",
      "width": 7,
      "turns": [
        {"id": "bend-1","name": "Turn 1","x": 51,"y": 0,"radius": 14},
        {"id": "bend-2","name": "Turn 2","x": 51,"y": 37,"radius": 18},
        {"id": "bend-3","name": "Turn 3","x": 0,"y": 58,"radius": 20},
        {"id": "bend-4","name": "Turn 4","x": -51,"y": 37,"radius": 18},
        {"id": "bend-5","name": "Turn 5","x": -51,"y": 0,"radius": 14}
      ]
    }
  ]
}
DESIGN
else
    name=wattle
    cat >"$name.json" <<'DESIGN'
{
  "id": "wattle",
  "name": "Wattle Works",
  "schemaVersion": 1,
  "contentVersion": 1,
  "profile": "indoor.fillet.v1",
  "units": "metres",
  "provenance": "fictional",
  "layouts": [
    {
      "id": "foundry",
      "name": "Foundry",
      "width": 7,
      "turns": [
        {"id": "bend-1","name": "Turn 1","x": 64,"y": 0,"radius": 15},
        {"id": "bend-2","name": "Turn 2","x": 64,"y": 64,"radius": 15},
        {"id": "bend-3","name": "Turn 3","x": 16,"y": 64,"radius": 13},
        {"id": "bend-4","name": "Turn 4","x": 16,"y": 27,"radius": 12},
        {"id": "bend-5","name": "Turn 5","x": -18,"y": 27,"radius": 12},
        {"id": "bend-6","name": "Turn 6","x": -18,"y": 64,"radius": 13},
        {"id": "bend-7","name": "Turn 7","x": -64,"y": 64,"radius": 15},
        {"id": "bend-8","name": "Turn 8","x": -64,"y": 0,"radius": 15}
      ]
    },
    {
      "id": "short",
      "name": "Short",
      "width": 7,
      "turns": [
        {"id": "bend-1","name": "Turn 1","x": 64,"y": 0,"radius": 15},
        {"id": "bend-2","name": "Turn 2","x": 64,"y": 36,"radius": 13},
        {"id": "bend-3","name": "Turn 3","x": 10,"y": 36,"radius": 14},
        {"id": "bend-4","name": "Turn 4","x": -18,"y": 64,"radius": 12},
        {"id": "bend-5","name": "Turn 5","x": -64,"y": 64,"radius": 15},
        {"id": "bend-6","name": "Turn 6","x": -64,"y": 0,"radius": 15}
      ]
    }
  ]
}
DESIGN
fi
"$tool" --check "$name.json" --trials --tour views >test.json
"$tool" --package "$name.json" "$name.emutrack"
"$tool" --check "$name.emutrack" --trials --tour imported --record drive >import.json
diff -qr views imported
"$tool" --extract "$name.emutrack" copy.json
"$tool" --package copy.json roundtrip.emutrack
cmp "$name.emutrack" roundtrip.emutrack
test -s drive/0-*.gif
AUTHOR
    ) &
    if [ "$here" = first ];then a=$!;else b=$!;fi
done
wait "$a"
wait "$b"
diff -qr Kit "$kit"
echo "Both workspaces passed"
