<#
.SYNOPSIS
  Builds (if missing or -Rebuild) and serves the Flutter Web preview on http://127.0.0.1:4173.
  Uses config\sandbox.json automatically when present (real Supabase), otherwise config\demo.json.
  NOTE: Browser preview is NOT evidence of Android Razorpay payment functionality.
#>
[CmdletBinding()]
param(
  [ValidateSet("auto", "sandbox", "demo")]
  [string]$Mode = "auto",
  [switch]$Rebuild,
  [int]$Port = 4173
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path $PSScriptRoot -Parent
$appDir = Join-Path $repoRoot "app"
$webIndex = Join-Path $appDir "build\web\index.html"
$sandboxCfg = Join-Path $repoRoot "config\sandbox.json"
$demoCfg = Join-Path $repoRoot "config\demo.json"

$cfg = if ($Mode -eq "sandbox") {
  $sandboxCfg
} elseif ($Mode -eq "demo") {
  $demoCfg
} elseif (Test-Path $sandboxCfg) {
  $sandboxCfg
} else {
  $demoCfg
}

if (-not (Test-Path $cfg)) {
  throw "Config file not found: $cfg"
}

if ($Rebuild -or -not (Test-Path $webIndex)) {
  Push-Location $appDir
  try {
    & flutter build web --no-wasm-dry-run "--dart-define-from-file=$cfg"
    if ($LASTEXITCODE -ne 0) { throw "flutter build web failed" }
  } finally {
    Pop-Location
  }
}

$env:PORT = "$Port"
& node (Join-Path $PSScriptRoot "serve-web-demo.mjs")
