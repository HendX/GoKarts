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
        if [ "$here" = first ];then
            "${sandbox[@]}" /bin/bash ../Kit/verify.sh new >self.log
        else
            "${sandbox[@]}" /bin/bash -ec '
                tool=../Kit/TrackStudio
                sed -e "s/lantern/red-gum/g" -e "s/Lantern Works/Red Gum/g" ../Kit/Tracks/Examples/lantern.json >gum.json
                "$tool" --check gum.json --trials --tour views >test.json
                "$tool" --package gum.json gum.emutrack
                "$tool" --check gum.emutrack --trials --tour imported >import.json
                diff -qr views imported
                "$tool" --extract gum.emutrack copy.json
            ' >self.log
        fi
    ) &
    if [ "$here" = first ];then a=$!;else b=$!;fi
done
wait "$a"
wait "$b"
diff -qr Kit "$kit"
echo "Both workspaces passed"
