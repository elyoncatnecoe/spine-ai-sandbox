<#
  check-isolation.ps1
  Snapshot / compare your OWN Spine data directory, to prove the sandbox never touches it.
  Usage:
    powershell -ExecutionPolicy Bypass -File check-isolation.ps1                # create baseline
    powershell -ExecutionPolicy Bypass -File check-isolation.ps1 -Verify        # compare with baseline
  If your Spine data dir is not the default, pass -UserDir.
#>
param(
  [switch]$Verify,
  [switch]$Init,
  [string]$UserDir = "$env:USERPROFILE\Spine",
  [string]$Baseline
)
$ErrorActionPreference = 'Stop'
if (-not $Baseline) { $Baseline = Join-Path $PSScriptRoot '_baseline_userdir.json' }

if (-not (Test-Path -LiteralPath $UserDir)) {
  Write-Host "Spine data directory not found: $UserDir" -ForegroundColor Yellow
  Write-Host "If your Spine data lives elsewhere, pass -UserDir, e.g.:"
  Write-Host '  powershell -File check-isolation.ps1 -UserDir "D:\Somewhere\Spine"'
  Write-Host '(Baseline on a missing directory would always report OK, so we stop here instead.)'
  exit 2
}

function Snap([string]$d) {
  $h = @{}
  Get-ChildItem -LiteralPath $d -Recurse -File -Force -ErrorAction SilentlyContinue | ForEach-Object {
    $h[$_.FullName.Substring($d.Length + 1)] = @($_.Length, $_.LastWriteTimeUtc.Ticks)
  }
  return $h
}

$snap = Snap $UserDir
if (-not $Verify) {
  $snap | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $Baseline -Encoding UTF8
  Write-Host "Baseline written to $Baseline ($($snap.Count) files, dir $UserDir)"
  return
}

if (-not (Test-Path -LiteralPath $Baseline)) { Write-Host "No baseline yet; run once without -Verify"; exit 1 }
$old = Get-Content -LiteralPath $Baseline -Raw | ConvertFrom-Json
$names = @($old.PSObject.Properties.Name)
$chg = @()
foreach ($k in $names) {
  if (-not $snap.ContainsKey($k)) { $chg += "deleted: $k"; continue }
  if ($snap[$k][0] -ne $old.$k[0] -or $snap[$k][1] -ne $old.$k[1]) { $chg += "changed: $k" }
}
foreach ($k in $snap.Keys) { if ($names -notcontains $k) { $chg += "added: $k" } }

if ($chg.Count -eq 0) { Write-Host "OK: $UserDir was not modified" -ForegroundColor Green }
else { Write-Host "!! changed !!" -ForegroundColor Red; $chg | ForEach-Object { Write-Host "  $_" } }
