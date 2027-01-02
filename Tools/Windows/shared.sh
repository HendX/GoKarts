# Source from repository root. Compile the same Swift files directly in
# the single-module baked runtime and copy those files unchanged to the VM.
shared_sources=(
    Tools/Windows/Scene/PaintCatalogue.swift
    Sources/Apex/EventTiming.swift
    Sources/Apex/RivalDriver.swift
    Sources/Apex/RivalTraffic.swift
    Sources/Apex/RivalRecovery.swift
    Sources/Apex/SprintExhaust.swift
    Sources/Apex/Effects.swift
    Sources/Apex/TrafficSound.swift
    Sources/Apex/AcousticScreen.swift
    Sources/Apex/SideTraffic.swift
    Sources/Apex/SoloRun.swift
    Sources/Apex/DriverAttention.swift
    Sources/Apex/EngineVoice.swift
    Sources/Apex/DiffuseReturn.swift
    Sources/Apex/HindmarshGuide.swift
    Sources/Apex/MeetingCheckpoint.swift
    Sources/Apex/MenuActions.swift
    Sources/Apex/RaceOrder.swift
    Sources/Apex/ControllerInput.swift
    Sources/Apex/IndexedMesh.swift
)

runtime_sources=(
    Sources/RacingCore/*.swift
    "${shared_sources[@]}"
    Tools/Windows/{Routes,Journeys,Spatial,Weekend,Overlay,Xbox,VenueProof,Playable}.swift
)
check_sources=("${runtime_sources[@]}" Tools/Windows/Smoke.swift)

# Swift requires unique basenames within a module. Fail before a collision
# can silently overwrite another input. Remove obsolete generated files only.
stage_check_sources() (
    set -eu
    local dest=$1 file scratch
    scratch=$(mktemp -d .build/check-sources.XXXXXXXX)
    trap 'rm -rf "$scratch"' EXIT
    for file in "${check_sources[@]}"; do
        if [[ -e "$scratch/${file##*/}" ]]; then
            echo "Duplicate Swift input: $file" >&2
            exit 1
        fi
        cp "$file" "$scratch/"
    done
    mkdir -p "$dest"
    rsync -ac --delete --include='*.swift' --exclude='*' "$scratch/" "$dest/"
)
