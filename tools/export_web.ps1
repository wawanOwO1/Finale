# Exports the Web build to godot/build/web and adds the OpenGame SDK next to index.html (RELEASE.md section 2).
#   powershell -File tools\export_web.ps1
param([string]$Godot = "H:\Godot_v4.7.2-stable_win64_console.exe")

$root = Split-Path $PSScriptRoot -Parent
$out = Join-Path $root "godot\build\web"
New-Item -ItemType Directory -Force $out | Out-Null

& $Godot --headless --path (Join-Path $root "godot") --export-release "Web" build/web/index.html
if ($LASTEXITCODE -ne 0) { Write-Host "Export failed (exit $LASTEXITCODE)"; exit 1 }

Copy-Item (Join-Path $PSScriptRoot "opengame_sdk\opengame-global.js*") $out -Force
# The manifest (title, kind, achievements) lives in git next to the SDK; the build folder is ignored.
Copy-Item (Join-Path $PSScriptRoot "opengame_sdk\opengame.json") $out -Force

$bad = @()
foreach ($f in "index.html", "index.pck", "index.wasm", "index.js", "opengame-global.js", "opengame-global.js.LEGAL.txt", "opengame.json") {
	if (-not (Test-Path (Join-Path $out $f))) { $bad += "missing $f" }
}
if (-not (Select-String -Path (Join-Path $out "index.html") -Pattern 'src="opengame-global.js"' -SimpleMatch -Quiet)) {
	$bad += "index.html does not load opengame-global.js (html/head_include in export_presets.cfg)"
}
if (Select-String -Path (Join-Path $out "index.pck") -Pattern "gauntlet_debug", "balance_runner" -SimpleMatch -Quiet) {
	$bad += "debug or test code in index.pck"
}
if ($bad) { $bad | ForEach-Object { Write-Host "PROBLEM: $_" }; exit 1 }
Write-Host "Web build OK: $out"
