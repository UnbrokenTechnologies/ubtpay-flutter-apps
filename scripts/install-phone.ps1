<#
.SYNOPSIS
  Installs a built APK on a connected Android phone via adb install -r without auto-uninstalling on signature mismatch.
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)]
  [string]$ApkPath,
  [string]$DeviceId
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $ApkPath)) {
  throw "APK not found at: $ApkPath"
}

$adbLines = (& adb devices) | Select-Object -Skip 1 | Where-Object { $_ -match "\sdevice\b" }
if (-not $adbLines) {
  throw "No authorized Android device connected. Run 'adb devices -l' to troubleshoot."
}

if (-not $DeviceId) {
  $ids = $adbLines | ForEach-Object { ($_ -split "\s+")[0] }
  if ($ids.Count -gt 1) {
    throw "Multiple devices connected ($($ids -join ', ')). Pass -DeviceId <id>."
  }
  $DeviceId = $ids[0]
}

Write-Host "Installing '$ApkPath' onto device '$DeviceId'..." -ForegroundColor Cyan
$output = & adb -s $DeviceId install -r $ApkPath 2>&1
$output | ForEach-Object { Write-Host $_ }

if ($LASTEXITCODE -ne 0) {
  if ($output -match "INSTALL_FAILED_UPDATE_INCOMPATIBLE") {
    Write-Warning "Signature mismatch detected (INSTALL_FAILED_UPDATE_INCOMPATIBLE)."
    Write-Warning "This script NEVER auto-uninstalls existing data. If switching between Debug/Demo and Release-signed APKs, back up data and uninstall the old package manually."
  }
  exit $LASTEXITCODE
}

Write-Host "[OK] APK installed successfully." -ForegroundColor Green
