[CmdletBinding()]
param(
    [string]$GodotPath = "$PSScriptRoot/../../godot/Godot_v4.7.2-stable_win64_console.exe",
    [switch]$CheckCloud
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$GodotPath = (Resolve-Path -LiteralPath $GodotPath).Path

function Invoke-RoleplayGodot([string[]]$Arguments) {
    $output = @(& $GodotPath --headless --path $PSScriptRoot @Arguments 2>&1)
    $code = $LASTEXITCODE
    $output | ForEach-Object { Write-Host "$_" }
    if ($code -ne 0 -or ($output -match 'SCRIPT ERROR:|Parse Error:|^ERROR:')) {
        throw "Godot verification failed ($code)."
    }
}

$originalAppData = [Environment]::GetEnvironmentVariable('APPDATA', 'Process')
$tempDirectory = (Resolve-Path -LiteralPath ([IO.Path]::GetTempPath())).Path
$fixtureName = 'RoleplayVerify-' + [guid]::NewGuid().ToString('N')
$fixtureDirectory = New-Item -ItemType Directory -Path (Join-Path $tempDirectory $fixtureName)
try {
    $env:APPDATA = $fixtureDirectory.FullName
    Invoke-RoleplayGodot @('--editor', '--import', '--quit')
    $tests = @(
        'test_start_screen', 'test_character_models', 'test_barista_movement',
        'test_pickup_flow', 'test_customer_queue', 'test_barista_navigation',
        'test_hud_layout', 'test_comprehensive_upgrade', 'test_world_zones'
    )
    foreach ($test in $tests) {
        Write-Host "Running $test"
        Invoke-RoleplayGodot @('--script', "res://verification/coffee_shop/$test.gd")
    }
    foreach ($phase in @('--verify-fresh', '--verify-restart')) {
        Invoke-RoleplayGodot @('--fixed-fps', '60', '--script', 'res://verification/test_roleplay.gd', '--', '--roleplay-test', $phase)
    }
    if ($CheckCloud) {
        Invoke-RoleplayGodot @('--script', 'res://verification/coffee_shop/test_cloud_api.gd')
    }
} finally {
    [Environment]::SetEnvironmentVariable('APPDATA', $originalAppData, 'Process')
    $resolvedFixture = (Resolve-Path -LiteralPath $fixtureDirectory.FullName).Path
    if ([IO.Path]::GetDirectoryName($resolvedFixture) -eq $tempDirectory -and
        [IO.Path]::GetFileName($resolvedFixture) -eq $fixtureName) {
        Remove-Item -LiteralPath $resolvedFixture -Recurse -Force
    }
}

