[CmdletBinding()]
param([string]$GodotPath)

$ErrorActionPreference = "Stop"
$projectDir = Split-Path -Parent $PSScriptRoot
$gameRoot = Split-Path -Parent (Split-Path -Parent $projectDir)
$localGodotFolder = Join-Path $gameRoot "godot"
$godotInstallDir = Join-Path $env:LOCALAPPDATA "CoffeeShopSimulator\Godot\4.3"

function Resolve-GodotConsole {
    if ($GodotPath -and (Test-Path -LiteralPath $GodotPath)) {
        return (Resolve-Path -LiteralPath $GodotPath).Path
    }
    if (Test-Path -LiteralPath $localGodotFolder) {
        $exe = Get-ChildItem -LiteralPath $localGodotFolder -Filter "Godot_v*_win64_console.exe" -File -Recurse | Select-Object -First 1
        if (-not $exe) {
            $exe = Get-ChildItem -LiteralPath $localGodotFolder -Filter "Godot_v*_win64.exe" -File -Recurse | Select-Object -First 1
        }
        if ($exe) { return $exe.FullName }
    }
    foreach ($cand in @(
        $env:GODOT_BIN,
        (Join-Path $godotInstallDir "Godot_v4.3-stable_win64_console.exe"),
        (Join-Path $godotInstallDir "Godot_v4.3-stable_win64.exe"),
        (Join-Path $env:LOCALAPPDATA "Programs\Godot\Godot_v4.3-stable_win64_console.exe"),
        (Join-Path $env:LOCALAPPDATA "Programs\Godot\Godot_v4.3-stable_win64.exe")
    )) {
        if ($cand -and (Test-Path -LiteralPath $cand)) { return $cand }
    }
    $cmd = Get-Command godot.exe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    throw "Godot 4 executable was not found."
}

$godot = Resolve-GodotConsole
Write-Host "Using Godot: $godot" -ForegroundColor Cyan

Write-Host "==> Importing new textures, icons, and scenes..." -ForegroundColor Cyan
& $godot --headless --editor --path $projectDir --import --quit
if ($LASTEXITCODE -ne 0) { throw "Godot resource import failed ($LASTEXITCODE)." }

$tests = @(
    "res://tools/test_start_screen.gd",
    "res://tools/test_character_models.gd",
    "res://tools/test_barista_movement.gd",
    "res://tools/test_pickup_flow.gd",
    "res://tools/test_customer_queue.gd",
    "res://tools/test_barista_navigation.gd",
    "res://tools/test_hud_layout.gd",
    "res://tools/test_comprehensive_upgrade.gd"
)

foreach ($test in $tests) {
    Write-Host "==> Running $test ..." -ForegroundColor Cyan
    & $godot --headless --path $projectDir --script $test
    if ($LASTEXITCODE -ne 0) {
        throw "Test FAILED ($LASTEXITCODE): $test"
    }
}

Write-Host "ALL GODOT VERIFICATION TESTS PASSED!" -ForegroundColor Green
