<#
.SYNOPSIS
  Runs the FINALE Godot test suite and prints a summary table.

.DESCRIPTION
  Headless tests run first, then the window drives (they open a game window; leave the mouse alone).
  Each test writes its full output to <OutDir>\<name>.log. A test fails on a non-zero exit code, a
  "FAIL" check line, or any GDScript parse/script error (Godot can exit 0 after one).

  Not run here: balance.gd, run_balance.gd, combo_balance.gd and run_sim.gd, gauntlet_sim.gd (measurements, not pass/fail),
  gameplay_demo.gd (video recorder) and glb_render.gd (renders model sheets).

.EXAMPLE
  powershell -File tools\run_tests.ps1 -Quick        # sim + season_check + gauntlet_check + ui_drive, ~4 min
.EXAMPLE
  powershell -File tools\run_tests.ps1 -Headless     # headless group only, ~7 min
.EXAMPLE
  powershell -File tools\run_tests.ps1               # everything, ~15 min
.EXAMPLE
  powershell -File tools\run_tests.ps1 -Only sim,hit_probe
#>
param(
    [switch]$Quick,
    [switch]$Headless,
    [string[]]$Only,
    [int]$TimeoutSec = 600,
    [string]$Godot = "H:\Godot_v4.7.2-stable_win64_console.exe",
    [string]$OutDir = (Join-Path $env:TEMP "finale_tests")
)

$ErrorActionPreference = "Stop"
$project = (Resolve-Path (Join-Path $PSScriptRoot "..\godot")).Path

# name, needs a window, resolution
$all = @(
    @{ Name = "sim";            Window = $false },
    @{ Name = "combo_sim";      Window = $false },
    @{ Name = "season_check";   Window = $false },
    @{ Name = "gauntlet_check"; Window = $false },
    @{ Name = "audio_check";    Window = $false },
    @{ Name = "fx_check";       Window = $false },
    @{ Name = "glb_check";      Window = $false },
    @{ Name = "ui_drive";       Window = $true; Res = "1600x900" },
    @{ Name = "hit_probe";      Window = $true; Res = "1366x768" },
    @{ Name = "season_drive";   Window = $true; Res = "1600x900" },
    @{ Name = "gauntlet_drive"; Window = $true; Res = "1600x900" },
    @{ Name = "debug_drive";    Window = $true; Res = "1600x900" },
    @{ Name = "coach_drive";    Window = $true; Res = "1600x900" },
    @{ Name = "town_gallery";   Window = $true; Res = "1600x900" },
    @{ Name = "juice_drive";    Window = $true; Res = "1600x900" },
    @{ Name = "course_drive";   Window = $true; Res = "1600x900" },
    @{ Name = "gimmick_drive";  Window = $true; Res = "1600x900" },
    @{ Name = "chef_drive";     Window = $true; Res = "1600x900" },
    @{ Name = "chef_rig_drive"; Window = $true; Res = "1600x900" },
    @{ Name = "fx_drive";       Window = $true; Res = "1600x900" }
)

if ($Only) {
    $names = $Only | ForEach-Object { $_ -split "," } | ForEach-Object { $_.Trim() }
    $tests = $all | Where-Object { $names -contains $_.Name }
    $unknown = $names | Where-Object { -not ($all.Name -contains $_) }
    if ($unknown) { throw "Unknown test(s): $($unknown -join ', '). Known: $($all.Name -join ', ')" }
} elseif ($Quick) {
    $tests = $all | Where-Object { @("sim", "season_check", "gauntlet_check", "ui_drive") -contains $_.Name }
} elseif ($Headless) {
    $tests = $all | Where-Object { -not $_.Window }
} else {
    $tests = $all
}

if (-not (Test-Path $Godot)) { throw "Godot binary not found: $Godot" }
New-Item -ItemType Directory -Force $OutDir | Out-Null

# A fresh clone or worktree has no class cache yet; class_name scripts would fail to parse.
if (-not (Test-Path (Join-Path $project ".godot\global_script_class_cache.cfg"))) {
    Write-Host "Importing project (first run in this checkout)..."
    & $Godot --headless --path $project --import *> (Join-Path $OutDir "_import.log")
}

$results = @()
foreach ($t in $tests) {
    $log = Join-Path $OutDir "$($t.Name).log"
    $err = Join-Path $OutDir "$($t.Name).err.log"
    $gargs = @("--path", "`"$project`"")
    if ($t.Window) { $gargs += @("--resolution", $t.Res) } else { $gargs = @("--headless") + $gargs }
    $gargs += @("--script", "res://tests/$($t.Name).gd")
    if ($t.Window) {
        $shots = Join-Path $OutDir $t.Name
        New-Item -ItemType Directory -Force $shots | Out-Null
        $gargs += @("--", "`"$shots`"")
    }
    Write-Host ("{0,-15} running..." -f $t.Name) -NoNewline
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $p = Start-Process -FilePath $Godot -ArgumentList $gargs -NoNewWindow -PassThru `
        -RedirectStandardOutput $log -RedirectStandardError $err
    $null = $p.Handle  # keeps ExitCode readable after exit in PS 5.1
    $timedOut = -not $p.WaitForExit($TimeoutSec * 1000)
    if ($timedOut) {
        try { $p.Kill() } catch {}
        $p.WaitForExit()
    }
    $sw.Stop()
    $text = (Get-Content $log -Raw -ErrorAction SilentlyContinue) + (Get-Content $err -Raw -ErrorAction SilentlyContinue)
    $parse = $text -match "Parse Error"
    $scriptErrors = ([regex]::Matches([string]$text, "SCRIPT ERROR")).Count
    if ($timedOut) { $status = "TIMEOUT" }
    # A GDScript runtime error aborts the test script, and Godot can still exit 0 afterwards;
    # so a "FAIL" check line or any SCRIPT ERROR also counts as a fail.
    elseif ($p.ExitCode -ne 0 -or $parse -or $scriptErrors -gt 0 -or $text -match "(?m)^FAIL") { $status = "FAIL" }
    else { $status = "PASS" }
    $secs = [math]::Round($sw.Elapsed.TotalSeconds)
    Write-Host (" {0} ({1} s)" -f $status, $secs)
    $results += [pscustomobject]@{
        Test = $t.Name; Result = $status; Seconds = $secs; ScriptErrors = $scriptErrors; Log = $log
    }
}

Write-Host ""
$results | Format-Table -AutoSize | Out-String -Width 200 | Write-Host
$bad = @($results | Where-Object { $_.Result -ne "PASS" })
if ($bad.Count) {
    Write-Host ("{0} of {1} failed: {2}" -f $bad.Count, $results.Count, ($bad.Test -join ", ")) -ForegroundColor Red
    exit 1
}
Write-Host ("All {0} passed." -f $results.Count) -ForegroundColor Green
exit 0
