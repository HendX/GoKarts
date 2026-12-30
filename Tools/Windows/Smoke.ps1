$ErrorActionPreference = 'Stop'
$root = Resolve-Path "$PSScriptRoot/../.."
$files = (Get-ChildItem "$root/Sources/RacingCore/*.swift").FullName
$exe = Join-Path ([System.IO.Path]::GetTempPath()) ("ApexCore-" + [guid]::NewGuid() + ".exe")
try {
    & swiftc -module-name RacingCore -package-name Apex -DPORTABLE_VECTORS -O -parse-as-library @files "$PSScriptRoot/Smoke.swift" -o $exe
    if ($LASTEXITCODE -ne 0) { throw 'Core build failed' }
    & $exe
    if ($LASTEXITCODE -ne 0) { throw 'Core smoke failed' }
} finally {
    Remove-Item $exe -ErrorAction SilentlyContinue
}
