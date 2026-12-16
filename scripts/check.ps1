<#
.SYNOPSIS
  Runs formatting, static analysis, unit/widget tests, backend tests, and builds a Demo debug APK.
#>
[CmdletBinding()]
param(
  [switch]$SkipApk,
  [switch]$SkipBackend
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path $PSScriptRoot -Parent
$appDir = Join-Path $repoRoot "app"
$backendDir = Join-Path $repoRoot "backend"
$demoConfig = Join-Path $repoRoot "config\demo.json"

function Assert-Ok([string]$StepName) {
  if ($LASTEXITCODE -ne 0) {
    throw "$StepName failed with exit code $LASTEXITCODE"
  }
}

if (-not $SkipBackend -and (Test-Path (Join-Path $backendDir "package.json"))) {
  Write-Host "`n=== Backend Typecheck & Tests ===" -ForegroundColor Cyan
  Push-Location $backendDir
  try {
    & npm run typecheck; Assert-Ok "Backend typecheck"
    & npm test; Assert-Ok "Backend tests"
  } finally {
    Pop-Location
  }
}

Write-Host "`n=== Flutter Pub Get, Format, Analyze & Test ===" -ForegroundColor Cyan
Push-Location $appDir
try {
  & flutter pub get; Assert-Ok "flutter pub get"
  & dart format --output=none --set-exit-if-changed lib test integration_test; Assert-Ok "dart format check"
  & flutter analyze; Assert-Ok "flutter analyze"
  & flutter test; Assert-Ok "flutter test"

  if (-not $SkipApk) {
    Write-Host "`n=== Building Demo Debug APK ===" -ForegroundColor Cyan
    & flutter build apk --debug "--dart-define-from-file=$demoConfig"
    Assert-Ok "flutter build apk --debug (demo)"

    $apk = Join-Path $appDir "build\app\outputs\flutter-apk\app-debug.apk"
    if (Test-Path $apk) {
      $hash = (Get-FileHash -Path $apk -Algorithm SHA256).Hash
      $sizeMb = [math]::Round((Get-Item $apk).Length / 1MB, 2)
      Write-Host "[OK] Demo Debug APK: $apk ($sizeMb MB, SHA256=$hash)" -ForegroundColor Green
    }
  }
} finally {
  Pop-Location
}
