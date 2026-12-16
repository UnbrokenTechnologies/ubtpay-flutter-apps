<#
.SYNOPSIS
  Detects and configures Flutter, JDK, and Android SDK Command-line Tools on Windows without Android Studio.
#>
[CmdletBinding()]
param(
  [string]$AndroidSdkRoot = $env:ANDROID_HOME,
  [string]$JdkDir = $env:JAVA_HOME,
  [switch]$PersistUserEnv,
  [switch]$SkipLicenses
)

$ErrorActionPreference = "Stop"

function Write-Section([string]$Title) {
  Write-Host "`n=== $Title ===" -ForegroundColor Cyan
}

Write-Section "1. Detecting installed tools"
$tools = @("flutter", "java", "adb", "sdkmanager.bat")
foreach ($t in $tools) {
  $cmd = Get-Command $t -ErrorAction SilentlyContinue
  if ($cmd) {
    Write-Host "[OK] $t -> $($cmd.Source)" -ForegroundColor Green
  } else {
    Write-Host "[MISSING] $t not found on PATH" -ForegroundColor Yellow
  }
}

# Resolve Flutter
$flutterCmd = Get-Command flutter -ErrorAction SilentlyContinue
if (-not $flutterCmd) {
  throw "Flutter SDK not found. Download stable ZIP from https://docs.flutter.dev/get-started/install/windows/mobile, extract to C:\src\flutter, and add C:\src\flutter\bin to PATH."
}
& flutter --version
if ($LASTEXITCODE -ne 0) { throw "flutter --version failed." }

# Resolve JDK (prefer JAVA_HOME or standard Program Files installs)
if (-not $JdkDir -or -not (Test-Path (Join-Path $JdkDir "bin\java.exe"))) {
  $javaExe = (Get-Command java -ErrorAction SilentlyContinue).Source
  if ($javaExe -and $javaExe -notmatch "javapath") {
    $JdkDir = Split-Path (Split-Path $javaExe -Parent) -Parent
  } else {
    $candidates = @(
      (Get-ChildItem "C:\Program Files\Java\jdk-*" -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1 -ExpandProperty FullName),
      (Get-ChildItem "C:\Program Files\Eclipse Adoptium\jdk-*" -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1 -ExpandProperty FullName),
      (Get-ChildItem "C:\Program Files\Microsoft\jdk-*" -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1 -ExpandProperty FullName)
    ) | Where-Object { $_ }
    $JdkDir = $candidates | Select-Object -First 1
  }
}

if (-not $JdkDir -or -not (Test-Path (Join-Path $JdkDir "bin\java.exe"))) {
  throw "Compatible JDK (17 or 21/22) not found. Install Microsoft OpenJDK / Eclipse Temurin 17+ from https://adoptium.net/ and set JAVA_HOME."
}

Write-Host "Resolved JAVA_HOME: $JdkDir" -ForegroundColor Green
& (Join-Path $JdkDir "bin\java.exe") -version

# Resolve Android SDK Root
if (-not $AndroidSdkRoot -or -not (Test-Path $AndroidSdkRoot)) {
  $fallbacks = @(
    "C:\Android\Sdk",
    (Join-Path $env:LOCALAPPDATA "Android\Sdk")
  )
  foreach ($f in $fallbacks) {
    if (Test-Path $f) { $AndroidSdkRoot = $f; break }
  }
}
if (-not $AndroidSdkRoot) {
  $AndroidSdkRoot = "C:\Android\Sdk"
}

$sdkManager = Join-Path $AndroidSdkRoot "cmdline-tools\latest\bin\sdkmanager.bat"
if (-not (Test-Path $sdkManager)) {
  throw "Android Command-line Tools missing at '$sdkManager'. Download 'Command line tools only' from https://developer.android.com/studio#command-line-tools-only and extract so sdkmanager.bat lives at <SDK>\cmdline-tools\latest\bin\sdkmanager.bat."
}

Write-Section "2. Configuring environment variables & Flutter paths"
$env:JAVA_HOME = $JdkDir
$env:ANDROID_HOME = $AndroidSdkRoot
$env:ANDROID_SDK_ROOT = $AndroidSdkRoot

$requiredPathEntries = @(
  (Join-Path $JdkDir "bin"),
  (Join-Path $AndroidSdkRoot "platform-tools"),
  (Join-Path $AndroidSdkRoot "cmdline-tools\latest\bin")
)
$currentEntries = ($env:Path -split ";") | Where-Object { $_ }
foreach ($entry in $requiredPathEntries) {
  if ($currentEntries -notcontains $entry) {
    $env:Path = "$entry;$env:Path"
  }
}

if ($PersistUserEnv) {
  [Environment]::SetEnvironmentVariable("JAVA_HOME", $JdkDir, "User")
  [Environment]::SetEnvironmentVariable("ANDROID_HOME", $AndroidSdkRoot, "User")
  $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
  $userEntries = ($userPath -split ";") | Where-Object { $_ }
  foreach ($entry in $requiredPathEntries) {
    if ($userEntries -notcontains $entry) {
      $userPath = if ($userPath) { "$userPath;$entry" } else { $entry }
    }
  }
  [Environment]::SetEnvironmentVariable("Path", $userPath, "User")
  Write-Host "Updated User environment variables (JAVA_HOME, ANDROID_HOME, Path)." -ForegroundColor Green
}

& flutter config --android-sdk "$AndroidSdkRoot"
if ($LASTEXITCODE -ne 0) { throw "flutter config --android-sdk failed." }
& flutter config --jdk-dir "$JdkDir"
if ($LASTEXITCODE -ne 0) { throw "flutter config --jdk-dir failed." }

Write-Section "3. Resolving Android SDK packages from project Gradle config"
$repoRoot = Split-Path $PSScriptRoot -Parent
$gradleKts = Join-Path $repoRoot "app\android\app\build.gradle.kts"
$gradleGroovy = Join-Path $repoRoot "app\android\app\build.gradle"
$compileSdk = "35"
if (Test-Path $gradleKts) {
  $content = Get-Content $gradleKts -Raw
  if ($content -match "compileSdk\s*=\s*(\d+)") { $compileSdk = $matches[1] }
} elseif (Test-Path $gradleGroovy) {
  $content = Get-Content $gradleGroovy -Raw
  if ($content -match "compileSdk(?:Version)?\s*=?\s*(\d+)") { $compileSdk = $matches[1] }
}
$buildTools = "$compileSdk.0.0"
Write-Host "Installing/verifying: platform-tools, platforms;android-$compileSdk, build-tools;$buildTools"

& $sdkManager "--sdk_root=$AndroidSdkRoot" "platform-tools" "platforms;android-$compileSdk" "build-tools;$buildTools"
if ($LASTEXITCODE -ne 0) { throw "sdkmanager failed to install required SDK packages." }

if (-not $SkipLicenses) {
  Write-Section "4. Accepting Android SDK licences (interactive)"
  & flutter doctor --android-licenses
}

Write-Section "5. Running flutter doctor -v"
& flutter doctor -v
Write-Host "`nNote: Visual Studio warning only affects Windows desktop builds; Android builds do NOT need Visual Studio or Android Studio." -ForegroundColor Gray
