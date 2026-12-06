# Gets TDLib for Windows (tdjson.dll + OpenSSL + zlib) into .\tdlib via vcpkg.
# First run builds TDLib from source: expect 20-60 minutes. Later runs are instant.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$out = Join-Path $root 'tdlib'

if (Test-Path (Join-Path $out 'tdjson.dll')) {
  Write-Host 'TDLib is already in .\tdlib — nothing to do.'
  exit 0
}

$vcpkg = $env:VCPKG_ROOT
if (-not $vcpkg -and (Test-Path 'C:\vcpkg\vcpkg.exe')) { $vcpkg = 'C:\vcpkg' }
if (-not $vcpkg) {
  $vcpkg = Join-Path $HOME 'vcpkg'
  if (-not (Test-Path $vcpkg)) {
    Write-Host 'Cloning vcpkg (Microsoft, github.com/microsoft/vcpkg)...'
    git clone https://github.com/microsoft/vcpkg $vcpkg
  }
}
if (-not (Test-Path (Join-Path $vcpkg 'vcpkg.exe'))) {
  & (Join-Path $vcpkg 'bootstrap-vcpkg.bat') -disableMetrics
}

Write-Host 'Building TDLib with vcpkg. Go make some tea...'
& (Join-Path $vcpkg 'vcpkg.exe') install tdlib:x64-windows
if ($LASTEXITCODE -ne 0) { throw 'vcpkg failed to build TDLib' }

New-Item -ItemType Directory -Force $out | Out-Null
$bin = Join-Path $vcpkg 'installed\x64-windows\bin'
Copy-Item (Join-Path $bin '*.dll') $out
if (-not (Test-Path (Join-Path $out 'tdjson.dll'))) { throw "tdjson.dll not found in $bin" }
Write-Host "Done. TDLib is in $out"
