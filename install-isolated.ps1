<#
  install-isolated.ps1
  Copy your own Spine install into an isolated sandbox so an AI/automation can use it
  without ever touching the copy you use yourself.

  Requires: you already have a licensed (already activated) Spine on this machine.
  This script contains and downloads NO Spine binaries and NO license data.
  It only copies files from your disk and exports the license from YOUR OWN registry.

  No path assumptions:
    - install dir comes from -Source (required)
    - version: -Version -> <install>\Spine\version.txt -> %USERPROFILE%\Spine\version.txt -> registry
    - editor build: <install>\Spine\updates -> %USERPROFILE%\Spine\updates, or -BuildPath
    - dry run first: -DryRun
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory=$true)][string]$Source,          # existing Spine install (Spine.exe / Spine.com / launcher\)
  [string]$Target = "$env:USERPROFILE\SpineAISandbox", # where the sandbox goes
  [string]$Version,                                    # auto-detected if omitted
  [string]$BuildPath,                                  # auto-detected if omitted
  [switch]$SkipExamples,
  [switch]$Force,
  [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
function Res([string]$p) { (Resolve-Path -LiteralPath $p).Path.TrimEnd('\') }
function Tp([string]$p) { Test-Path -LiteralPath $p }

# ---------- 0. validate source ----------
if (-not (Tp $Source)) { throw "Source not found: $Source" }
$src = Res $Source
foreach ($need in 'Spine.exe', 'Spine.com', 'launcher\jre') {
  if (-not (Tp (Join-Path $src $need))) { throw "Source does not look like a Spine install (missing $need): $src" }
}

# ---------- 1. validate target ----------
$targetExists = Tp $Target
if ($targetExists) {
  $t = Res $Target
  if ($t -eq $src) { throw "Target must not equal Source" }
  if ($t.StartsWith($src + '\') -or $src.StartsWith($t + '\')) { throw "Target and Source must not be nested" }
  if (-not $DryRun -and -not $Force -and (Get-ChildItem -LiteralPath $Target -Force -ErrorAction SilentlyContinue | Select-Object -First 1)) {
    throw "Target is not empty: $Target (add -Force to overwrite)"
  }
  $Target = $t
}

# ---------- 2. detect version (nothing hard-coded) ----------
$ver = $Version
$verSources = @(
  (Join-Path $src 'Spine\version.txt'),
  (Join-Path $env:USERPROFILE 'Spine\version.txt')
)
foreach ($vf in $verSources) {
  if (-not $ver -and (Tp $vf)) { $ver = (Get-Content -LiteralPath $vf -Raw).Trim() }
}
if (-not $ver) {
  $k = 'HKCU:\Software\JavaSoft\Prefs\com\esotericsoftware\spine\editor\launcher'
  if (Tp $k) { $ver = (Get-ItemProperty -LiteralPath $k).version }
}
if (-not $ver) { throw "Cannot determine Spine version. Pass -Version <x.y.z>, e.g. -Version 3.8.75" }

# ---------- 3. detect editor build dir (portable package OR official install layout) ----------
$cands = @()
if ($BuildPath) { $cands += $BuildPath }
$cands += (Join-Path $src 'Spine\updates')
$cands += (Join-Path $env:USERPROFILE 'Spine\updates')
$updSrc = $cands | Where-Object { Tp $_ } | Select-Object -First 1
if (-not $updSrc) {
  throw ("Cannot find an editor build directory. Tried:`n  " + ($cands -join "`n  ") + "`nUse -BuildPath to point at the folder that holds the editor build.")
}
$buildFiles = @()
if (Tp (Join-Path $updSrc $ver)) { $buildFiles = @(Join-Path $updSrc $ver) }
else { $buildFiles = @(Get-ChildItem -LiteralPath $updSrc -File -ErrorAction SilentlyContinue | Select-Object -ExpandProperty FullName) }
if (-not $buildFiles -or $buildFiles.Count -eq 0) { throw "Build directory is empty: $updSrc" }

# ---------- 4. plan ----------
$items = @('Spine.exe', 'Spine.com', 'license.rtf', 'launcher', 'scripts', 'runtimes', 'Spine')
if (-not $SkipExamples -and (Tp (Join-Path $src 'examples'))) { $items += 'examples' }
$copyList = @($items | Where-Object { Tp (Join-Path $src $_) })

Write-Host ''
Write-Host '--- Plan ---' -ForegroundColor Cyan
Write-Host "  Source install : $src"
Write-Host "  Sandbox target : $Target"
Write-Host "  Version        : $ver"
Write-Host "  Build dir      : $updSrc"
Write-Host "  Build files    : $(($buildFiles | ForEach-Object { Split-Path $_ -Leaf }) -join ', ')"
Write-Host "  Copy items     : $($copyList -join ', ')"
Write-Host ''
if ($DryRun) { Write-Host '(-DryRun: preview only, nothing was changed)' -ForegroundColor Yellow; return }

# ---------- 5. copy ----------
if (-not $targetExists) { New-Item -ItemType Directory -Path $Target -Force | Out-Null }
$Target = Res $Target
foreach ($it in $copyList) { Copy-Item -LiteralPath (Join-Path $src $it) -Destination $Target -Recurse -Force }

$updDst = Join-Path $Target 'home\Spine\updates'
New-Item -ItemType Directory -Path $updDst -Force | Out-Null
foreach ($bf in $buildFiles) { Copy-Item -LiteralPath $bf -Destination $updDst -Force }
Set-Content -LiteralPath (Join-Path $Target 'home\Spine\version.txt') -Value $ver -NoNewline -Encoding ASCII
Set-Content -LiteralPath (Join-Path $Target 'Spine\version.txt') -Value $ver -NoNewline -Encoding ASCII

# ---------- 6. move YOUR license into the sandbox (read your registry; no license data is bundled) ----------
$base = 'HKCU:\Software\JavaSoft\Prefs\com\esotericsoftware\spine\editor'
if (-not (Tp $base)) {
  throw "No Spine license found in the registry. Start YOUR OWN copy once and complete activation, then re-run this script."
}
$root = Join-Path $Target 'javaprefs\.java\.userPrefs\com\esotericsoftware\spine\editor'
New-Item -ItemType Directory -Path (Join-Path $root 'launcher') -Force | Out-Null
function Write-PrefsXml([string]$RegPath, [string]$OutFile) {
  $k = Get-Item -LiteralPath $RegPath
  $sb = '<?xml version="1.0" encoding="UTF-8" standalone="no"?><!DOCTYPE map SYSTEM "http://java.sun.com/dtd/preferences.dtd"><map MAP_XML_VERSION="1.0">'
  foreach ($n in $k.Property) {
    $v = '' + (Get-ItemProperty -LiteralPath $RegPath).$n
    $sb += '<entry key="' + $n + '" value="' + [System.Security.SecurityElement]::Escape($v) + '"/>'
  }
  $sb += '</map>'
  [System.IO.File]::WriteAllText($OutFile, $sb, (New-Object System.Text.UTF8Encoding($false)))
}
Write-PrefsXml $base (Join-Path $root 'prefs.xml')
if (Tp (Join-Path $base 'launcher')) { Write-PrefsXml (Join-Path $base 'launcher') (Join-Path $root 'launcher\prefs.xml') }

# ---------- 7. generate launchers (%~dp0, so the whole folder can be moved) ----------
$tpl = @'
@echo off
rem Spine sandbox launcher (@KIND@). User data + license stay inside this folder.
setlocal
set "SPINE_SANDBOX=%~dp0"
set "SPINE_SANDBOX=%SPINE_SANDBOX:~0,-1%"
set "_JAVA_OPTIONS=-Duser.home=%SPINE_SANDBOX%\home -Djava.util.prefs.userRoot=%SPINE_SANDBOX%\javaprefs"
"%SPINE_SANDBOX%\@EXE@" %*
endlocal
'@
Set-Content -LiteralPath (Join-Path $Target 'spine-sandbox-cli.cmd') -Value ($tpl -replace '@KIND@', 'CLI: import/export' -replace '@EXE@', 'Spine.com') -Encoding ASCII
Set-Content -LiteralPath (Join-Path $Target 'spine-sandbox.cmd') -Value ($tpl -replace '@KIND@', 'GUI' -replace '@EXE@', 'Spine.exe') -Encoding ASCII

# ---------- 8. guard rails ----------
# Any *.bat that does "reg import" (whatever it is named) or a spine.reg
# would rewrite the shared registry / %USERPROFILE%\Spine and break the user's own copy.
$danger = @()
if (Tp (Join-Path $Target 'spine.reg')) { $danger += 'spine.reg' }
foreach ($bat in Get-ChildItem -LiteralPath $Target -Filter '*.bat' -File -ErrorAction SilentlyContinue) {
  if ((Get-Content -LiteralPath $bat.FullName -Raw -ErrorAction SilentlyContinue) -match 'reg\s+import') { $danger += $bat.Name }
}
if ($danger.Count -gt 0) {
  Write-Warning ("DO NOT run: " + ($danger -join ', ') + " - it rewrites the shared registry and %USERPROFILE%\Spine, which would break your own copy.")
}

Write-Host ''
Write-Host "Done. Sandbox: $Target" -ForegroundColor Green
Write-Host "  GUI : $Target\spine-sandbox.cmd"
Write-Host "  CLI : $Target\spine-sandbox-cli.cmd"
Write-Host ''
& (Join-Path $PSScriptRoot 'check-isolation.ps1') -Init -Baseline (Join-Path $Target '_baseline_userdir.json')
