[CmdletBinding()]
param(
    [string]$GodotPath = "$PSScriptRoot/../../godot/Godot_v4.7.2-stable_win64_console.exe",
    [string]$SdkRoot = "$PSScriptRoot/../../Android/Sdk",
    [switch]$Install
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$GodotPath = (Resolve-Path -LiteralPath $GodotPath).Path
$releaseFolder = New-Item -ItemType Directory -Force -Path (Join-Path $PSScriptRoot 'releases')
$apk = Join-Path $releaseFolder.FullName 'Roleplay.apk'

function Invoke-RoleplayGodot([string[]]$Arguments) {
    $output = @(& $GodotPath --headless --path $PSScriptRoot @Arguments 2>&1)
    $code = $LASTEXITCODE
    $output | ForEach-Object { Write-Host "$_" }
    if ($code -ne 0 -or ($output -match 'SCRIPT ERROR:|Parse Error:|^ERROR:')) {
        throw "Roleplay export failed ($code)."
    }
}

Invoke-RoleplayGodot @('--editor', '--import', '--quit')
Invoke-RoleplayGodot @('--export-debug', 'Android', $apk)

if ($Install) {
    $adb = Join-Path $SdkRoot 'platform-tools/adb.exe'
    & $adb -e wait-for-device
    if ($LASTEXITCODE -ne 0) { throw 'Android Emulator is unavailable.' }
    & $adb -e install -r --no-incremental $apk
    if ($LASTEXITCODE -ne 0) { throw 'Roleplay APK install failed.' }
    $package = 'com.ayubtjan.roleplay'
    $launcher = & $adb -e shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.LAUNCHER $package | Select-Object -Last 1
    if ($LASTEXITCODE -ne 0 -or $launcher -notmatch "^$package/") { throw 'Roleplay launcher was not found.' }
    & $adb -e shell am start -W -n $launcher.Trim()
    if ($LASTEXITCODE -ne 0) { throw 'Roleplay launch failed.' }
}

