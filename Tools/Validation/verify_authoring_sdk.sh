#!/bin/bash
# Local SDK self-test, using only tools supplied with macOS.
set -eu
sdk=$(cd "$(dirname "$0")" && pwd)
tool="$sdk/TrackStudio"
mkdir "${1:?Specify a new workspace}"
cd "$1"
"$tool" --version | cmp - "$sdk/version.json"
"$tool" --catalogue >catalogue.json
"$tool" --init start.json
sed -e 's/shed-four/banksia-hall/g' -e 's/Shed Four/Banksia Hall/g' -e 's/"x" : 39/"x" : 42/g' start.json >banksia.json
"$tool" --check banksia.json --trials --tour views >trials.json
"$tool" --package banksia.json banksia.emutrack
"$tool" --check banksia.emutrack --trials --tour imported >import.json
"$tool" --extract banksia.emutrack copy.json
cmp banksia.json copy.json
diff -qr views imported
sed 's/Banksia Hall/Altered Hall/g' banksia.emutrack >altered.emutrack
if "$tool" --check altered.emutrack >rejection.json; then exit 1; fi
if "$tool" --init copy.json >overwrite.json; then exit 1; fi
cmp banksia.json copy.json
echo "Package, simulation, four views, integrity and overwrite checks passed"
