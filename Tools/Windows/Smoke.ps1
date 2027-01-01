param([string]$Reference, [switch]$Controller, [switch]$Play)
$ErrorActionPreference = 'Stop'
$root = Resolve-Path "$PSScriptRoot/../.."
$files = (Get-ChildItem "$root/Sources/RacingCore/*.swift").FullName
$exe = Join-Path ([System.IO.Path]::GetTempPath()) ("ApexCore-" + [guid]::NewGuid() + ".exe")
$events = "$exe.events.json"
try {
    & swiftc --version
    if ($LASTEXITCODE -ne 0) { throw 'Swift unavailable' }
    & swiftc -I "$PSScriptRoot/XInput" -DBAKED_SCENE -module-name RacingCore -package-name Apex -DPORTABLE_VECTORS -O -parse-as-library @files "$root/Sources/Apex/ControllerInput.swift" "$PSScriptRoot/Routes.swift" "$PSScriptRoot/Journeys.swift" "$PSScriptRoot/Spatial.swift" "$PSScriptRoot/Weekend.swift" "$PSScriptRoot/Overlay.swift" "$PSScriptRoot/SharedEngine.swift" "$PSScriptRoot/Xbox.swift" "$PSScriptRoot/VenueProof.swift" "$PSScriptRoot/Playable.swift" "$root/Sources/Apex/IndexedMesh.swift" "$PSScriptRoot/Smoke.swift" -o $exe
    if ($LASTEXITCODE -ne 0) { throw 'Core build failed' }
    if ($Play) {
        & $exe --play "$root/Scene"
        if ($LASTEXITCODE -ne 0) { throw 'Trial failed' }
        return
    }
    & $exe --save-events $events
    if ($LASTEXITCODE -ne 0) { throw 'Event save failed' }
    & $exe --resume-events $events
    if ($LASTEXITCODE -ne 0) { throw 'Event resume failed' }
    $inputs = @("$root/Sources/Apex")
    if ($Reference) { $inputs += (Resolve-Path -LiteralPath $Reference).Path }
    & $exe @inputs
    if ($LASTEXITCODE -ne 0) { throw 'Core smoke failed' }
    if ($Controller) {
        & $exe "$root/Sources/Apex" --controller
        if ($LASTEXITCODE -ne 0) { throw 'Xbox input check failed' }
    }
} finally {
    Remove-Item $events -ErrorAction SilentlyContinue
    Remove-Item $exe -ErrorAction SilentlyContinue
}
