<#
.SYNOPSIS
  Creates an upload/release keystore (interactive, outside repo) and builds a verified signed APK/AAB.
#>
[CmdletBinding()]
param(
  [ValidateSet("Demo", "Sandbox", "Production")]
  [string]$Mode = "Demo",
  [string]$ApplicationId,
  [string]$ConfigFile,
  [switch]$InitKeystore,
  [switch]$SplitPerAbi,
  [switch]$AppBundle,
  [string]$KeystoreOutPath = (Join-Path $env:USERPROFILE ".ubtpay-keys\ubtpay-release.jks"),
  [string]$KeyAlias = "ubtpay"
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path $PSScriptRoot -Parent
$appDir = Join-Path $repoRoot "app"
$androidDir = Join-Path $appDir "android"
$keyPropsPath = Join-Path $androidDir "key.properties"

if ($InitKeystore) {
  if (Test-Path $KeystoreOutPath) {
    throw "Refusing to overwrite existing keystore at '$KeystoreOutPath'. Back up and use a different path if creating a new key."
  }
  $parent = Split-Path $KeystoreOutPath -Parent
  if (-not (Test-Path $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
  $keytool = if ($env:JAVA_HOME) { Join-Path $env:JAVA_HOME "bin\keytool.exe" } else { "keytool" }
  Write-Host "Generating private RSA 2048-bit release keystore at: $KeystoreOutPath" -ForegroundColor Cyan
  & $keytool -genkeypair -v -keystore $KeystoreOutPath -keyalg RSA -keysize 2048 -validity 10000 -alias $KeyAlias
  if ($LASTEXITCODE -ne 0) { throw "keytool failed." }
  Write-Host "`nIMPORTANT: Back up '$KeystoreOutPath' and passwords securely offline. Losing it prevents future APK updates!" -ForegroundColor Yellow
  return
}

if (-not $ApplicationId) {
  $ApplicationId = switch ($Mode) {
    "Demo" { "in.ubtpay.app.demo" }
    "Sandbox" { "in.ubtpay.app.sandbox" }
    "Production" { "in.ubtpay.app" }
  }
}

if (-not $ConfigFile) {
  $ConfigFile = switch ($Mode) {
    "Demo" { Join-Path $repoRoot "config\demo.json" }
    "Sandbox" { Join-Path $repoRoot "config\sandbox.json" }
    "Production" { Join-Path $repoRoot "config\production.json" }
  }
}

if (-not (Test-Path $ConfigFile)) {
  throw "Missing Dart-define config file: $ConfigFile"
}

$hasKeyProps = Test-Path $keyPropsPath
$hasEnvSigning = [bool]($env:UBTPAY_KEYSTORE_PATH -and $env:UBTPAY_STORE_PASSWORD -and $env:UBTPAY_KEY_ALIAS -and $env:UBTPAY_KEY_PASSWORD)

if (-not $hasKeyProps -and -not $hasEnvSigning) {
  Write-Host "`n[BLOCKED] Release signing credentials not found." -ForegroundColor Yellow
  Write-Host "No debug-key fallback is allowed for release builds." -ForegroundColor Yellow
  Write-Host "Next steps:"
  Write-Host "  1. Create a private keystore once: .\scripts\build-release.ps1 -InitKeystore"
  Write-Host "  2. Copy app\android\key.properties.example to app\android\key.properties (ignored by git) OR set UBTPAY_KEYSTORE_PATH, UBTPAY_STORE_PASSWORD, UBTPAY_KEY_ALIAS, UBTPAY_KEY_PASSWORD."
  Write-Host "  3. Re-run: .\scripts\build-release.ps1 -Mode $Mode"
  exit 2
}

if (-not $hasEnvSigning -and $hasKeyProps) {
  $kpRaw = Get-Content $keyPropsPath -Raw
  if ($kpRaw -match "CHANGE_ME|YOUR_USER") {
    Write-Host "`n[BLOCKED] app\android\key.properties still contains placeholder values (CHANGE_ME / YOUR_USER)." -ForegroundColor Yellow
    Write-Host "Update storeFile (e.g. C:\\Users\\$env:USERNAME\\.ubtpay-keys\\ubtpay-release.jks), storePassword, and keyPassword before building." -ForegroundColor Yellow
    exit 2
  }
}

$cfgRaw = Get-Content $ConfigFile -Raw
if ($cfgRaw -match "REPLACE_WITH_") {
  Write-Host "`n[BLOCKED] $ConfigFile still contains placeholder values (REPLACE_WITH_*)." -ForegroundColor Yellow
  exit 2
}

$pubspec = Get-Content (Join-Path $appDir "pubspec.yaml") -Raw
$versionLine = if ($pubspec -match "version:\s*([^\r\n]+)") { $matches[1].Trim() } else { "unknown" }

Push-Location $appDir
try {
  $commonArgs = @(
    "--release",
    "--dart-define-from-file=$ConfigFile",
    "--dart-define=APP_ID=$ApplicationId"
  )
  # Pass Gradle property for applicationId override
  $gradleIdArg = "-PapplicationId=$ApplicationId"

  if ($AppBundle) {
    Write-Host "`n=== Building Signed AAB ($Mode, $ApplicationId) ===" -ForegroundColor Cyan
    & flutter build appbundle @commonArgs
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    $aab = Join-Path $appDir "build\app\outputs\bundle\release\app-release.aab"
    if (Test-Path $aab) {
      $hash = (Get-FileHash -Path $aab -Algorithm SHA256).Hash
      Write-Host "AAB: $aab | Package: $ApplicationId | Version: $versionLine | SHA256: $hash" -ForegroundColor Green
    }
  } else {
    Write-Host "`n=== Building Signed Universal APK ($Mode, $ApplicationId) ===" -ForegroundColor Cyan
    $apkArgs = @("build", "apk") + $commonArgs
    if ($SplitPerAbi) { $apkArgs += "--split-per-abi" }
    & flutter @apkArgs
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

    $outDir = Join-Path $appDir "build\app\outputs\flutter-apk"
    $rawApk = Join-Path $outDir "app-release.apk"
    if (Test-Path $rawApk) {
      $namedApk = Join-Path $outDir ("ubtpay-" + $Mode.ToLower() + "-" + $versionLine.Replace("+", "-") + ".apk")
      Copy-Item $rawApk $namedApk -Force

      # Verify signature with apksigner
      $sdkRoot = if ($env:ANDROID_HOME) { $env:ANDROID_HOME } else { "C:\Android\Sdk" }
      $apksigner = Get-ChildItem (Join-Path $sdkRoot "build-tools") -Filter "apksigner.bat" -Recurse -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | Select-Object -First 1 -ExpandProperty FullName
      if ($apksigner) {
        Write-Host "`n=== Verifying APK Signature ===" -ForegroundColor Cyan
        & $apksigner verify --verbose --print-certs $namedApk
        if ($LASTEXITCODE -ne 0) { throw "apksigner verification failed!" }
      }

      $item = Get-Item $namedApk
      $hash = (Get-FileHash -Path $namedApk -Algorithm SHA256).Hash
      Write-Host "`n=== Release Artifact Summary ===" -ForegroundColor Green
      Write-Host "APK Path : $namedApk"
      Write-Host "Package  : $ApplicationId"
      Write-Host "Version  : $versionLine"
      Write-Host "Size     : $([math]::Round($item.Length / 1MB, 2)) MB ($($item.Length) bytes)"
      Write-Host "SHA-256  : $hash"
    }
  }
} finally {
  Pop-Location
}
