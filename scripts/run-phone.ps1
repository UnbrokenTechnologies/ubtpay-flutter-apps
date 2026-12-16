<#
.SYNOPSIS
  Runs the Flutter app or integration tests on a connected physical Android phone via USB debugging.
#>
[CmdletBinding()]
param(
  [string]$DeviceId,
  [ValidateSet("demo", "sandbox")]
  [string]$Mode = "demo",
  [string]$ConfigFile,
  [switch]$IntegrationTest
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path $PSScriptRoot -Parent
$appDir = Join-Path $repoRoot "app"

if (-not $ConfigFile) {
  $ConfigFile = if ($Mode -eq "demo") {
    Join-Path $repoRoot "config\demo.json"
  } else {
    Join-Path $repoRoot "config\sandbox.json"
  }
}
if (-not (Test-Path $ConfigFile)) {
  throw "Config file not found: $ConfigFile. For sandbox, copy config\sandbox.example.json to config\sandbox.json and fill public keys."
}

Write-Host "`n=== Checking ADB devices ===" -ForegroundColor Cyan
& adb devices -l
$adbLines = (& adb devices) | Select-Object -Skip 1 | Where-Object { $_.Trim() -ne "" }

if ($adbLines | Where-Object { $_ -match "unauthorized" }) {
  Write-Warning "Device is 'unauthorized'. Unlock your phone and tap 'Allow USB debugging' on the RSA fingerprint popup."
}
if (-not $adbLines) {
  Write-Warning "No Android phone detected. Check: 1) USB data cable (not charge-only), 2) Developer Options -> USB Debugging ON, 3) Windows OEM USB / Google USB driver installed."
  exit 1
}

$readyIds = @()
foreach ($line in $adbLines) {
  if ($line -match "^(\S+)\s+device\b") {
    $readyIds += $matches[1]
  }
}

if (-not $DeviceId) {
  if ($readyIds.Count -eq 0) {
    throw "No authorized Android device found in 'device' state."
  } elseif ($readyIds.Count -gt 1) {
    Write-Host "Multiple devices connected:" -ForegroundColor Yellow
    $readyIds | ForEach-Object { Write-Host "  - $_" }
    throw "Pass -DeviceId <id> to choose the target device."
  }
  $DeviceId = $readyIds[0]
}

Write-Host "Using Android device: $DeviceId (mode=$Mode)" -ForegroundColor Green
& flutter devices

if ($Mode -eq "sandbox") {
  Write-Host "Forwarding device tcp:8787 -> host backend tcp:8787..." -ForegroundColor Cyan
  & adb -s $DeviceId reverse tcp:8787 tcp:8787
}

Push-Location $appDir
try {
  if ($IntegrationTest) {
    & flutter test integration_test -d $DeviceId "--dart-define-from-file=$ConfigFile"
  } else {
    & flutter run -d $DeviceId "--dart-define-from-file=$ConfigFile"
  }
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
} finally {
  Pop-Location
}
