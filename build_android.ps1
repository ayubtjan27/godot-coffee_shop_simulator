<#
.SYNOPSIS
    Export Roleplay for Android and optionally launch it on an emulator.
.EXAMPLE
    .\build_android.ps1 -RebuildAssets -Install
.EXAMPLE
    .\build_android.ps1 -Install -AvdName Medium_Phone_API_37.0
#>
[CmdletBinding()]
param(
    [string]$GodotPath = "$PSScriptRoot/../../godot/Godot_v4.7.2-stable_win64_console.exe",
    [string]$SdkRoot = "$PSScriptRoot/../../Android/Sdk",
    [switch]$Install,
    [switch]$RebuildAssets,
    [string]$BlenderPath,
    [string]$AvdName,
    [ValidateRange(10, 1800)]
    [int]$BootTimeoutSeconds = 240
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$GodotPath = (Resolve-Path -LiteralPath $GodotPath).Path
$releaseFolder = New-Item -ItemType Directory -Force -Path (Join-Path $PSScriptRoot 'releases')
$apk = Join-Path $releaseFolder.FullName 'Roleplay.apk'

function Resolve-RoleplayBlender {
    if ($BlenderPath) {
        return (Resolve-Path -LiteralPath $BlenderPath).Path
    }
    foreach ($candidate in @(
        "$PSScriptRoot/../../blender/blender.exe",
        "$env:ProgramFiles/Blender Foundation/Blender 5.3/blender.exe"
    )) {
        if (Test-Path -LiteralPath $candidate -PathType Leaf) {
            return (Resolve-Path -LiteralPath $candidate).Path
        }
    }
    $command = Get-Command blender.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($command) { return $command.Path }
    throw 'Blender tidak ditemukan. Gunakan -BlenderPath dengan lokasi blender.exe.'
}

function Invoke-RoleplayBlender([string]$Executable, [string]$Script, [string[]]$ScriptArguments = @()) {
    Write-Host "Blender $Script"
    $scriptPath = Join-Path $PSScriptRoot $Script
    & $Executable --background --python-exit-code 1 --python $scriptPath @ScriptArguments
    if ($LASTEXITCODE -ne 0) { throw "Ekspor aset Blender gagal ($LASTEXITCODE) untuk $Script." }
}

function Invoke-RoleplayGodot([string[]]$Arguments) {
    $output = @(& $GodotPath --headless --path $PSScriptRoot @Arguments 2>&1)
    $code = $LASTEXITCODE
    foreach ($line in $output) {
        if ("$line" -notmatch '(?i)--(?:ks|key)-pass\b') { Write-Host "$line" }
    }
    if ($code -ne 0 -or ($output -match 'SCRIPT ERROR:|Parse Error:|^ERROR:')) {
        throw "Godot gagal ($code) saat menjalankan $($Arguments[0])."
    }
}

function Find-RoleplayEmulator([string]$Name) {
    $devices = @(& $adb devices)
    if ($LASTEXITCODE -ne 0) { throw 'ADB gagal membaca daftar perangkat.' }
    $serials = @(foreach ($line in $devices) {
        if ($line -match '^(emulator-\d+)\s+\S+') { $Matches[1] }
    })
    if ($Name) {
        $serials = @(foreach ($serial in $serials) {
            $reportedName = @(& $adb -s $serial emu avd name 2>$null)
            if ($LASTEXITCODE -eq 0 -and $reportedName -ccontains $Name) { $serial }
        })
    }
    if ($serials.Count -gt 1) {
        throw 'Ada beberapa emulator yang cocok. Pilih satu dengan -AvdName atau tutup instance yang lain.'
    }
    if ($serials.Count -eq 1) { return $serials[0] }
}

function Wait-RoleplayEmulator([string]$Name) {
    $serial = Find-RoleplayEmulator $Name
    $emulatorProcess = $null
    if (-not $serial) {
        $emulator = (Resolve-Path -LiteralPath (Join-Path $SdkRoot 'emulator/emulator.exe')).Path
        $avds = @(& $emulator -list-avds | Where-Object { $_.Trim() })
        if ($LASTEXITCODE -ne 0) { throw 'Android Emulator gagal membaca daftar AVD.' }
        if ($avds.Count -eq 0) { throw 'Belum ada AVD. Buat satu lewat Android Studio Device Manager.' }
        if (-not $Name -and $avds.Count -gt 1) {
            throw "Pilih AVD dengan -AvdName. AVD tersedia: $($avds -join ', ')."
        }
        if (-not $Name) { $Name = $avds[0] }
        if ($avds -cnotcontains $Name) {
            throw "AVD '$Name' tidak ditemukan. AVD tersedia: $($avds -join ', ')."
        }
        Write-Host "Membuka Android Emulator $Name"
        $emulatorProcess = Start-Process -FilePath $emulator -ArgumentList @('-avd', ('"{0}"' -f $Name), '-gpu', 'host') -WindowStyle Normal -PassThru
    } else {
        Write-Host "Memakai Android Emulator $serial yang sudah aktif."
    }

    Write-Host "Menunggu Android siap, maksimum $BootTimeoutSeconds detik."
    $timer = [Diagnostics.Stopwatch]::StartNew()
    do {
        if (-not $serial) { $serial = Find-RoleplayEmulator $Name }
        if ($serial) {
            $bootCompleted = @(& $adb -s $serial shell getprop sys.boot_completed 2>$null)
            if ($LASTEXITCODE -eq 0 -and $bootCompleted -contains '1') { return $serial }
        }
        if ($emulatorProcess -and $emulatorProcess.HasExited -and $emulatorProcess.ExitCode -ne 0) {
            throw "Android Emulator '$Name' berhenti saat startup ($($emulatorProcess.ExitCode))."
        }
        Start-Sleep -Seconds 2
    } while ($timer.Elapsed.TotalSeconds -lt $BootTimeoutSeconds)
    throw "Android Emulator belum siap setelah $BootTimeoutSeconds detik."
}

if ($RebuildAssets) {
    $blender = Resolve-RoleplayBlender
    Invoke-RoleplayBlender $blender 'art/avatar/build_characters.py' @('--', '--player-only')
    Invoke-RoleplayBlender $blender 'art/avatar/build_dialogue_portraits.py'
    Invoke-RoleplayBlender $blender 'art/world/build_coffee_manager_suite.py'
    Invoke-RoleplayBlender $blender 'art/world/build_coffee_public_access.py'
    Invoke-RoleplayBlender $blender 'art/world/build_coffee_campus.py'
    Invoke-RoleplayBlender $blender 'art/world/build_coffee_roadside.py'
    Invoke-RoleplayBlender $blender 'art/world/build_district.py' @('--', '--export-only')
    Invoke-RoleplayBlender $blender 'art/world/build_galaxy_roads.py'
    Invoke-RoleplayBlender $blender 'art/world/build_melati_neighborhood.py'
    Invoke-RoleplayBlender $blender 'art/vehicle/build_city_scooter.py'
    Invoke-RoleplayBlender $blender 'art/vehicle/build_city_cars.py'
}

Write-Host 'Godot mengimpor aset proyek'
Invoke-RoleplayGodot @('--editor', '--import', '--quit')

Write-Host 'Godot mengekspor APK debug'
$stagingApk = Join-Path $releaseFolder.FullName ("Roleplay-{0}.apk" -f [guid]::NewGuid().ToString('N'))
try {
    Invoke-RoleplayGodot @('--export-debug', 'Android', $stagingApk)
    if (-not (Test-Path -LiteralPath $stagingApk -PathType Leaf)) { throw 'Godot tidak menghasilkan APK.' }
    Move-Item -LiteralPath $stagingApk -Destination $apk -Force
    if (Test-Path -LiteralPath "$stagingApk.idsig" -PathType Leaf) {
        Move-Item -LiteralPath "$stagingApk.idsig" -Destination "$apk.idsig" -Force
    } elseif (Test-Path -LiteralPath "$apk.idsig" -PathType Leaf) {
        Remove-Item -LiteralPath "$apk.idsig"
    }
} finally {
    Remove-Item -LiteralPath $stagingApk, "$stagingApk.idsig" -ErrorAction SilentlyContinue
}

Write-Host "APK tersimpan di $apk"
if ($Install) {
    $adb = (Resolve-Path -LiteralPath (Join-Path $SdkRoot 'platform-tools/adb.exe')).Path
    $serial = Wait-RoleplayEmulator $AvdName
    Write-Host "Memasang Roleplay di $serial"
    & $adb -s $serial install -r --no-incremental $apk
    if ($LASTEXITCODE -ne 0) { throw 'Pemasangan APK Roleplay gagal.' }

    $package = 'com.ayubtjan.roleplay'
    $launcher = & $adb -s $serial shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.LAUNCHER $package | Select-Object -Last 1
    if ($LASTEXITCODE -ne 0 -or -not $launcher -or -not $launcher.Trim().StartsWith("$package/")) {
        throw 'Activity peluncur Roleplay tidak ditemukan.'
    }
    $launch = @(& $adb -s $serial shell am start -S -W -n $launcher.Trim() 2>&1)
    $launchCode = $LASTEXITCODE
    $launch | ForEach-Object { Write-Host "$_" }
    if ($launchCode -ne 0 -or -not ($launch -match '^Status:\s+ok\s*$')) {
        throw 'Roleplay gagal dibuka di emulator.'
    }
}

