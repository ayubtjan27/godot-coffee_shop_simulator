[CmdletBinding()]
param(
    [string]$GodotPath,
    [string]$SdkRoot,
    [string]$AvdName = "Medium_Phone_API_37.0",
    [ValidateRange(1, 20)][int]$EmulatorBootTimeoutMinutes = 8,
    [switch]$SetupAll,
    [switch]$SetupGodot,
    [switch]$SetupJava,
    [switch]$SetupAndroidSdk,
    [switch]$SetupOnly,
    [switch]$SkipBuild,
    [switch]$NoInstall,
    [switch]$OpenEditor,
    [string]$BlenderPath = "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe",
    [switch]$SkipBlender,
    [switch]$SkipTests
)

$ErrorActionPreference = "Stop"
$projectDir = $PSScriptRoot
$gameRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$localGodotFolder = Join-Path $gameRoot "godot"
$localAndroidStudioJbr = Join-Path $gameRoot "Android\Android Studio\jbr"

$apkPath = Join-Path $projectDir "releases\downloads\CoffeeShopSimulator.apk"
$sdkCandidates = @(
    $SdkRoot,
    (Join-Path $gameRoot "Android\Sdk"),
    $env:ANDROID_SDK_ROOT,
    $env:ANDROID_HOME,
    (Join-Path $env:LOCALAPPDATA "Android\Sdk")
) | Where-Object { $_ }

$sdkRootResolved = $sdkCandidates |
    Where-Object { Test-Path -LiteralPath (Join-Path $_ "platform-tools\adb.exe") } |
    Select-Object -First 1

$godotInstallDir = Join-Path $env:LOCALAPPDATA "CoffeeShopSimulator\Godot\4.3"
$java17InstallDir = Join-Path $env:LOCALAPPDATA "CoffeeShopSimulator\JDK17"

function Resolve-GodotExecutable {
    function Get-GodotConsolePath {
        param([string]$Path)
        if ($Path -match '_win64\.exe$') {
            $consolePath = $Path -replace '_win64\.exe$', '_win64_console.exe'
            if (Test-Path -LiteralPath $consolePath -PathType Leaf) {
                return $consolePath
            }
        }
        return $Path
    }

    if ($GodotPath) {
        if (-not (Test-Path -LiteralPath $GodotPath -PathType Leaf)) {
            throw "Godot executable tidak ditemukan: $GodotPath"
        }
        return Get-GodotConsolePath -Path (Resolve-Path -LiteralPath $GodotPath).Path
    }

    if (Test-Path -LiteralPath $localGodotFolder -PathType Container) {
        $localExe = Get-ChildItem -LiteralPath $localGodotFolder -Filter "Godot_v*_win64.exe" -File -Recurse |
            Where-Object { $_.Name -notmatch '_console\.exe$' } |
            Select-Object -First 1
        if ($localExe) {
            return Get-GodotConsolePath -Path $localExe.FullName
        }
    }

    $candidates = @(
        $env:GODOT_BIN,
        (Join-Path $godotInstallDir "Godot_v4.3-stable_win64.exe"),
        (Join-Path $env:LOCALAPPDATA "Programs\Godot\Godot_v4.3-stable_win64.exe")
    ) | Where-Object { $_ }

    foreach ($candidate in $candidates) {
        if (Test-Path -LiteralPath $candidate -PathType Leaf) {
            return Get-GodotConsolePath -Path (Resolve-Path -LiteralPath $candidate).Path
        }
    }

    $command = Get-Command godot.exe -ErrorAction SilentlyContinue
    if ($command) {
        return Get-GodotConsolePath -Path $command.Source
    }
    return $null
}

function Get-GodotVersionInfo {
    param([string]$ExePath)
    $rawVersion = (& $ExePath --version 2>&1) -join " "
    if ($rawVersion -match '^(\d+\.\d+(?:\.\d+)?)\.([a-zA-Z0-9_]+)') {
        return @{
            Full = $rawVersion.Trim()
            MajorMinor = $Matches[1]
            Status = $Matches[2]
            ReleaseTag = "$($Matches[1])-$($Matches[2])"
            TemplateFolder = "$($Matches[1]).$($Matches[2])"
        }
    }
    throw "Gagal membaca versi Godot dari output: $rawVersion"
}

function Resolve-Java17Home {
    $candidates = @(
        $localAndroidStudioJbr,
        $env:JAVA_HOME,
        $java17InstallDir,
        (Join-Path $env:ProgramFiles "Android\Android Studio\jbr"),
        (Join-Path $env:LOCALAPPDATA "Programs\Android Studio\jbr"),
        (Join-Path $env:LOCALAPPDATA "Android\Android Studio\jbr")
    ) | Where-Object { $_ }

    foreach ($candidate in $candidates) {
        $java = Join-Path $candidate "bin\java.exe"
        if (-not (Test-Path -LiteralPath $java)) {
            continue
        }
        $prevErrorAction = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        $versionLines = @(& $java -version 2>&1)
        $ErrorActionPreference = $prevErrorAction

        $versionText = $versionLines -join " "
        if ($versionText -match 'version "(17|21|25)(?:\.|")') {
            return (Resolve-Path -LiteralPath $candidate).Path
        }
    }
    throw "Godot Android export memerlukan JDK (17/21/25). Jalankan .\runCoffeeShopSimulator.ps1 -SetupJava -SetupOnly."
}

function Download-FileRobust {
    param(
        [Parameter(Mandatory = $true)][string]$Url,
        [Parameter(Mandatory = $true)][string]$Destination
    )
    if (Test-Path -LiteralPath $Destination) {
        Remove-Item -LiteralPath $Destination -Force
    }
    $curl = Get-Command curl.exe -ErrorAction SilentlyContinue
    if ($curl) {
        & curl.exe -L --fail --retry 3 --retry-delay 3 -o $Destination $Url
        if ($LASTEXITCODE -ne 0) {
            throw "Gagal mengunduh file dengan curl dari: $Url"
        }
    } else {
        $ProgressPreference = 'SilentlyContinue'
        Invoke-WebRequest -Uri $Url -OutFile $Destination -UseBasicParsing
    }
}

function Install-Java17 {
    $java = Join-Path $java17InstallDir "bin\java.exe"
    if (-not (Test-Path -LiteralPath $java)) {
        $archive = Join-Path $env:TEMP "CoffeeShopSimulator-JDK17.zip"
        $extractDir = Join-Path $env:TEMP ("CoffeeShopJDK17-" + [guid]::NewGuid().ToString("N"))
        try {
            Write-Host "Mengunduh Eclipse Temurin JDK 17..." -ForegroundColor Cyan
            Download-FileRobust `
                -Url "https://api.adoptium.net/v3/binary/latest/17/ga/windows/x64/jdk/hotspot/normal/eclipse" `
                -Destination $archive
            Expand-Archive -LiteralPath $archive -DestinationPath $extractDir -Force
            $jdkRoot = Get-ChildItem -LiteralPath $extractDir -Directory | Select-Object -First 1
            if (-not $jdkRoot -or -not (Test-Path -LiteralPath (Join-Path $jdkRoot.FullName "bin\java.exe"))) {
                throw "Arsip Temurin tidak berisi JDK 17 yang valid."
            }
            New-Item -ItemType Directory -Path (Split-Path -Parent $java17InstallDir) -Force | Out-Null
            if (Test-Path -LiteralPath $java17InstallDir) {
                Remove-Item -LiteralPath $java17InstallDir -Recurse -Force
            }
            Move-Item -LiteralPath $jdkRoot.FullName -Destination $java17InstallDir
        } finally {
            Remove-Item -LiteralPath $archive -Force -ErrorAction SilentlyContinue
            Remove-Item -LiteralPath $extractDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
    $env:JAVA_HOME = $java17InstallDir
    $env:PATH = "$(Join-Path $java17InstallDir 'bin');$env:PATH"
    return $java17InstallDir
}

function Install-GodotAndTemplates {
    $existingExe = Resolve-GodotExecutable
    if (-not $existingExe) {
        $releaseName = "4.3-stable"
        $godotZip = Join-Path $env:TEMP "Godot_v$releaseName`_win64.exe.zip"
        $godotUrl = "https://github.com/godotengine/godot/releases/download/$releaseName/Godot_v$releaseName`_win64.exe.zip"

        New-Item -ItemType Directory -Path $godotInstallDir -Force | Out-Null
        Write-Host "Godot lokal tidak ditemukan. Mengunduh Godot 4.3 ke $godotInstallDir ..." -ForegroundColor Cyan
        Download-FileRobust -Url $godotUrl -Destination $godotZip
        Expand-Archive -LiteralPath $godotZip -DestinationPath $godotInstallDir -Force
        Remove-Item -LiteralPath $godotZip -Force
        $existingExe = Resolve-GodotExecutable
    } else {
        Write-Host "Menggunakan Godot lokal: $existingExe" -ForegroundColor Green
    }

    $verInfo = Get-GodotVersionInfo -ExePath $existingExe
    $targetTemplatesDir = Join-Path $env:APPDATA "Godot\export_templates\$($verInfo.TemplateFolder)"
    $androidDebugTpl = Join-Path $targetTemplatesDir "android_debug.apk"

    if (Test-Path -LiteralPath $androidDebugTpl -PathType Leaf) {
        Write-Host "Export templates untuk Godot $($verInfo.Full) sudah tersedia di $targetTemplatesDir" -ForegroundColor Green
        return
    }

    $localTpz = $null
    if (Test-Path -LiteralPath $localGodotFolder -PathType Container) {
        $localTpz = Get-ChildItem -LiteralPath $localGodotFolder -Filter "*.tpz" -File -Recurse | Select-Object -First 1
    }

    $templatesZip = Join-Path $env:TEMP "Godot_v$($verInfo.ReleaseTag)_export_templates.zip"
    $extractDir = Join-Path $env:TEMP ("GodotTemplates-" + [guid]::NewGuid().ToString("N"))

    try {
        if ($localTpz) {
            Write-Host "Menemukan file template lokal: $($localTpz.FullName)" -ForegroundColor Green
            Copy-Item -LiteralPath $localTpz.FullName -Destination $templatesZip -Force
        } else {
            $templatesUrl = "https://github.com/godotengine/godot/releases/download/$($verInfo.ReleaseTag)/Godot_v$($verInfo.ReleaseTag)_export_templates.tpz"
            Write-Host "Mengunduh export templates Godot $($verInfo.ReleaseTag) (file ~800MB, harap tunggu)..." -ForegroundColor Cyan
            Download-FileRobust -Url $templatesUrl -Destination $templatesZip
        }

        if (-not (Test-Path -LiteralPath $templatesZip) -or (Get-Item $templatesZip).Length -lt 50MB) {
            throw "File export templates tidak valid atau terpotong. Coba jalankan ulang perintah setup."
        }

        Write-Host "Mengekstrak export templates..." -ForegroundColor Cyan
        Expand-Archive -LiteralPath $templatesZip -DestinationPath $extractDir -Force
        $sourceDir = Join-Path $extractDir "templates"
        if (-not (Test-Path -LiteralPath $sourceDir -PathType Container)) {
            throw "Arsip export templates tidak memiliki direktori 'templates'."
        }
        New-Item -ItemType Directory -Path $targetTemplatesDir -Force | Out-Null
        Copy-Item -Path (Join-Path $sourceDir "*") -Destination $targetTemplatesDir -Recurse -Force
        Write-Host "Export templates berhasil dipasang ke $targetTemplatesDir" -ForegroundColor Green
    } finally {
        Remove-Item -LiteralPath $templatesZip -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $extractDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

function Set-GodotEditorSetting {
    param(
        [Parameter(Mandatory = $true)][string]$SettingsPath,
        [Parameter(Mandatory = $true)][string]$Key,
        [Parameter(Mandatory = $true)][string]$Value
    )

    $escapedKey = [regex]::Escape($Key)
    $line = "$Key = `"$($Value.Replace('\', '/'))`""
    $content = if (Test-Path -LiteralPath $SettingsPath) {
        Get-Content -LiteralPath $SettingsPath -Raw
    } else {
        "[gd_resource type=`"EditorSettings`" format=3]`n`n[resource]`n"
    }
    $pattern = "(?m)^$escapedKey\s*=.*$"
    if ([regex]::IsMatch($content, $pattern)) {
        $content = [regex]::Replace($content, $pattern, [System.Text.RegularExpressions.MatchEvaluator]{
            param($match)
            $line
        })
    } else {
        $content = $content.TrimEnd() + "`n$line`n"
    }
    Set-Content -LiteralPath $SettingsPath -Value $content -Encoding UTF8
}

function Write-TextFileWithRetry {
    param(
        [Parameter(Mandatory = $true)][string]$FilePath,
        [Parameter(Mandatory = $true)][string]$Content,
        [Parameter(Mandatory = $true)][System.Text.Encoding]$Encoding
    )
    for ($attempt = 1; $attempt -le 12; $attempt++) {
        try {
            [System.IO.File]::WriteAllText($FilePath, $Content, $Encoding)
            return
        } catch [System.IO.IOException] {
            if ($attempt -eq 12) {
                throw
            }
            Start-Sleep -Milliseconds 300
        }
    }
}

function Invoke-Godot {
    param([Parameter(Mandatory = $true)][string[]]$Arguments)
    & $godotExe @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "Godot gagal (exit code $LASTEXITCODE): $($Arguments -join ' ')"
    }
}

function Get-AndroidDevice {
    $devices = @(Get-AndroidDeviceStates)
    $ready = $devices | Where-Object { $_.State -eq "device" } | Select-Object -First 1
    if ($ready) {
        return $ready.Id
    }
    return $null
}

function Get-AndroidDeviceStates {
    $lines = @(& $script:adb devices)
    if ($LASTEXITCODE -ne 0) {
        throw "ADB tidak dapat membaca daftar perangkat."
    }
    foreach ($line in $lines) {
        if ("$line" -match '^(\S+)\s+(device|offline|unauthorized)$' -and $Matches[1] -ne "List") {
            [pscustomobject]@{
                Id = $Matches[1]
                State = $Matches[2]
            }
        }
    }
}

function Start-AndroidEmulator {
    if (-not $script:sdkRootResolved) {
        throw "Android SDK tidak ditemukan. Pastikan folder $(Join-Path $gameRoot 'Android\Sdk') tersedia."
    }
    $script:adb = Join-Path $script:sdkRootResolved "platform-tools\adb.exe"
    $emulatorExe = Join-Path $script:sdkRootResolved "emulator\emulator.exe"
    if (-not (Test-Path -LiteralPath $emulatorExe)) {
        throw "Android Emulator tidak ditemukan di $emulatorExe."
    }
    & $script:adb start-server | Out-Null
    $device = Get-AndroidDevice
    $emulatorProcess = $null
    $stdoutLog = $null
    $stderrLog = $null
    if (-not $device) {
        $avdList = @(& $emulatorExe -list-avds)
        if ($LASTEXITCODE -ne 0 -or $avdList.Count -eq 0) {
            throw "Tidak ada AVD yang ditemukan. Buat AVD terlebih dahulu melalui Android Studio."
        }
        if ($AvdName -notin $avdList) {
            $fallbackAvd = $avdList[0]
            Write-Host "AVD '$AvdName' tidak ditemukan. Menggunakan AVD tersedia: $fallbackAvd" -ForegroundColor Yellow
            $AvdName = $fallbackAvd
        }
        Write-Host "Menjalankan Android Emulator: $AvdName" -ForegroundColor Cyan
        $logSuffix = [guid]::NewGuid().ToString("N")
        $stdoutLog = Join-Path $env:TEMP "CoffeeShopEmulator-$logSuffix.stdout.log"
        $stderrLog = Join-Path $env:TEMP "CoffeeShopEmulator-$logSuffix.stderr.log"
        $emulatorProcess = Start-Process `
            -FilePath $emulatorExe `
            -ArgumentList @("-avd", $AvdName, "-no-snapshot-load", "-no-boot-anim") `
            -RedirectStandardOutput $stdoutLog `
            -RedirectStandardError $stderrLog `
            -PassThru
    } else {
        Write-Host "Menggunakan perangkat Android yang sudah tersambung: $device" -ForegroundColor Green
    }

    $deadline = (Get-Date).AddMinutes($EmulatorBootTimeoutMinutes)
    while ((Get-Date) -lt $deadline) {
        $deviceStates = @(Get-AndroidDeviceStates)
        $readyDevice = $deviceStates | Where-Object { $_.State -eq "device" } | Select-Object -First 1
        $device = if ($readyDevice) { $readyDevice.Id } else { $null }
        if ($device) {
            $bootStatus = @(& $script:adb -s $device shell getprop sys.boot_completed 2>$null)
            $bootAnimation = @(& $script:adb -s $device shell getprop init.svc.bootanim 2>$null)
            if (
                $LASTEXITCODE -eq 0 -and
                ($bootStatus -join "").Trim() -eq "1" -and
                ($bootAnimation -join "").Trim() -ne "running"
            ) {
                Write-Host "Android siap: $device" -ForegroundColor Green
                return $device
            }
        }
        if ($emulatorProcess) {
            $emulatorProcess.Refresh()
            if ($emulatorProcess.HasExited) {
                $logTail = @()
                if (Test-Path -LiteralPath $stderrLog) {
                    $logTail = @(Get-Content -LiteralPath $stderrLog -Tail 12)
                }
                $diagnostic = if ($logTail.Count -gt 0) { $logTail -join "`n" } else { "Tidak ada keluaran error dari emulator." }
                throw "Proses Android Emulator berhenti sebelum Android siap (exit code $($emulatorProcess.ExitCode)).`n$diagnostic`nPeriksa konfigurasi AVD '$AvdName' dan akselerasi virtualisasi."
            }
        }
        Start-Sleep -Seconds 3
    }
    $deviceStates = @(Get-AndroidDeviceStates)
    $stateSummary = if ($deviceStates.Count -gt 0) {
        ($deviceStates | ForEach-Object { "$($_.Id)=$($_.State)" }) -join ", "
    } else {
        "ADB belum melihat perangkat."
    }
    $processSummary = "Proses emulator tidak ditemukan."
    if ($emulatorProcess) {
        $emulatorProcess.Refresh()
        $processSummary = if ($emulatorProcess.HasExited) {
            "Proses emulator berhenti dengan exit code $($emulatorProcess.ExitCode)."
        } else {
            "Proses emulator masih berjalan (PID $($emulatorProcess.Id))."
        }
    }
    $logSummary = ""
    if ($stderrLog -and (Test-Path -LiteralPath $stderrLog)) {
        $logSummary = "`nLog emulator: $stderrLog"
    }
    throw "Android belum selesai boot dalam $EmulatorBootTimeoutMinutes menit. Status perangkat: $stateSummary. $processSummary$logSummary`nPeriksa AVD di Android Studio, ruang disk, dan akselerasi virtualisasi. Coba tingkatkan waktu tunggu dengan -EmulatorBootTimeoutMinutes 12."
}

if (-not (Test-Path -LiteralPath $projectDir -PathType Container)) {
    throw "Direktori proyek Godot tidak ditemukan: $projectDir"
}

if ($SetupAll) {
    $SetupGodot = $true
    $SetupJava = $true
    $SetupAndroidSdk = $true
}

if ($SetupGodot) {
    Install-GodotAndTemplates
}
if ($SetupJava -and -not (Test-Path -LiteralPath (Join-Path $localAndroidStudioJbr "bin\java.exe"))) {
    Install-Java17 | Out-Null
}
if ($SetupOnly -and -not $SetupAndroidSdk) {
    Write-Host "Setup toolchain yang dipilih sudah selesai." -ForegroundColor Green
    return
}

$godotExe = Resolve-GodotExecutable
if (-not $godotExe) {
    throw "Godot tidak ditemukan di $(Join-Path $gameRoot 'godot') maupun sistem. Jalankan .\runCoffeeShopSimulator.ps1 -SetupGodot."
}
$verInfo = Get-GodotVersionInfo -ExePath $godotExe
$templatesDir = Join-Path $env:APPDATA "Godot\export_templates\$($verInfo.TemplateFolder)"
Write-Host "Godot terdeteksi: $($verInfo.Full) ($godotExe)" -ForegroundColor Green

if ($OpenEditor) {
    $godotGuiExe = $godotExe -replace '_win64_console\.exe$', '_win64.exe'
    if (-not (Test-Path -LiteralPath $godotGuiExe)) {
        $godotGuiExe = $godotExe
    }
    Start-Process -FilePath $godotGuiExe -ArgumentList @("--editor", "--path", $projectDir)
    Write-Host "Godot Editor dibuka untuk proyek Coffee Shop Simulator." -ForegroundColor Green
    return
}

if (-not $sdkRootResolved) {
    throw "Android SDK tidak ditemukan di $(Join-Path $gameRoot 'Android\Sdk'). Atur ANDROID_SDK_ROOT atau gunakan -SdkRoot."
}
$sdkRootResolved = (Resolve-Path -LiteralPath $sdkRootResolved).Path
$env:ANDROID_HOME = $sdkRootResolved
$env:ANDROID_SDK_ROOT = $sdkRootResolved
$env:ANDROID_USER_HOME = Join-Path $gameRoot "Android\.android"
New-Item -ItemType Directory -Path $env:ANDROID_USER_HOME -Force | Out-Null

$installedPlatforms = @(Get-ChildItem -LiteralPath (Join-Path $sdkRootResolved "platforms") -Directory -ErrorAction SilentlyContinue)
$installedBuildTools = @(Get-ChildItem -LiteralPath (Join-Path $sdkRootResolved "build-tools") -Directory -ErrorAction SilentlyContinue)

if ($SetupAndroidSdk) {
    if ($installedPlatforms.Count -eq 0 -or $installedBuildTools.Count -eq 0) {
        $sdkManager = Join-Path $sdkRootResolved "cmdline-tools\latest\bin\sdkmanager.bat"
        if (-not (Test-Path -LiteralPath $sdkManager)) {
            throw "sdkmanager tidak ditemukan: $sdkManager. Pasang SDK Platforms & Build-Tools melalui Android Studio."
        }
        $yesStream = 1..30 | ForEach-Object { "y" }
        $yesStream | & $sdkManager "--sdk_root=$sdkRootResolved" --licenses | Out-Null
        & $sdkManager "--sdk_root=$sdkRootResolved" "platform-tools" "platforms;android-37" "build-tools;36.0.0"
        if ($LASTEXITCODE -ne 0) {
            throw "Android SDK components gagal dipasang. Pasang langsung via SDK Manager di Android Studio."
        }
    } else {
        Write-Host "Menggunakan Android SDK lokal (Platforms: $($installedPlatforms.Name -join ', '); Build-Tools: $($installedBuildTools.Name -join ', '))" -ForegroundColor Green
    }
    if ($SetupOnly) {
        Write-Host "Android SDK dependencies untuk Godot sudah disiapkan." -ForegroundColor Green
        return
    }
}

if ($installedPlatforms.Count -eq 0 -or $installedBuildTools.Count -eq 0) {
    throw "Komponen Godot Android belum lengkap di $sdkRootResolved (butuh minimal 1 SDK Platform dan Build-Tools)."
}

if (-not (Test-Path -LiteralPath $templatesDir -PathType Container)) {
    throw "Export templates Godot belum terpasang di $templatesDir. Jalankan .\runCoffeeShopSimulator.ps1 -SetupGodot."
}

$java17Home = Resolve-Java17Home
$debugKeystorePath = Join-Path $env:ANDROID_USER_HOME "debug.keystore"
if (-not (Test-Path -LiteralPath $debugKeystorePath)) {
    $keytool = Join-Path $java17Home "bin\keytool.exe"
    Write-Host "Membuat debug.keystore..." -ForegroundColor Cyan
    & $keytool -genkey -v -keystore $debugKeystorePath -storepass android -alias androiddebugkey -keypass android -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US" | Out-Null
}

$settingsCandidates = @(
    (Join-Path $env:APPDATA "Godot\editor_settings-$($verInfo.MajorMinor).tres"),
    (Join-Path $env:APPDATA "Godot\editor_settings-4.7.tres"),
    (Join-Path $env:APPDATA "Godot\editor_settings-4.tres")
) | Select-Object -Unique

foreach ($sPath in $settingsCandidates) {
    New-Item -ItemType Directory -Path (Split-Path -Parent $sPath) -Force | Out-Null
    Set-GodotEditorSetting -SettingsPath $sPath -Key "export/android/android_sdk_path" -Value $sdkRootResolved
    Set-GodotEditorSetting -SettingsPath $sPath -Key "export/android/java_sdk_path" -Value $java17Home
    Set-GodotEditorSetting -SettingsPath $sPath -Key "export/android/debug_keystore" -Value $debugKeystorePath
    Set-GodotEditorSetting -SettingsPath $sPath -Key "export/android/debug_keystore_user" -Value "androiddebugkey"
    Set-GodotEditorSetting -SettingsPath $sPath -Key "export/android/debug_keystore_pass" -Value "android"
}

if (-not $SkipBuild -and -not $SkipBlender) {
    $blenderExport = Join-Path $projectDir "tools\export_blender53_assets.ps1"
    if (Test-Path -LiteralPath $BlenderPath -PathType Leaf) {
        Write-Host "[1/4] Mengekspor aset 3D Blender 5.3 (POS 2026, bar kopi, stasiun es batu, kantong takeaway, kursi + SeatAnchor)..." -ForegroundColor Cyan
        & $blenderExport -BlenderPath $BlenderPath
        if (-not $?) {
            throw "Ekspor aset Blender 5.3 gagal. Gunakan -SkipBlender untuk memakai GLB terakhir."
        }
    } else {
        Write-Host "[1/4] Blender tidak ditemukan di $BlenderPath; memakai GLB yang sudah ada." -ForegroundColor Yellow
    }
}

if (-not $SkipBuild -and -not $SkipTests) {
    Write-Host "[2/4] Menjalankan seluruh tes verifikasi Godot..." -ForegroundColor Cyan
    & (Join-Path $projectDir "tools\run_all_tests.ps1") -GodotPath $godotExe
    if (-not $?) {
        throw "Tes verifikasi Godot gagal; APK tidak dibuat. Gunakan -SkipTests untuk melewati tes."
    }
}

if (-not $NoInstall) {
    Write-Host "[3/4] Menyiapkan Android Emulator..." -ForegroundColor Cyan
    $deviceId = Start-AndroidEmulator
}

if (-not $SkipBuild) {
    New-Item -ItemType Directory -Path (Split-Path -Parent $apkPath) -Force | Out-Null
    $presetPath = Join-Path $projectDir "export_presets.cfg"
    $projectSettingsPath = Join-Path $projectDir "project.godot"
    $originalPreset = [System.IO.File]::ReadAllText($presetPath)
    $originalProjectSettings = [System.IO.File]::ReadAllText($projectSettingsPath)
    $buildCode = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    try {
        $updatedPreset = [regex]::Replace(
            $originalPreset,
            '(?m)^version/code=.*$',
            "version/code=$buildCode"
        )
        $updatedProjectSettings = [regex]::Replace(
            $originalProjectSettings,
            '(?m)^config/version_code=.*$',
            "config/version_code=$buildCode"
        )
        if ($updatedPreset -eq $originalPreset -or $updatedProjectSettings -eq $originalProjectSettings) {
            throw "Preset atau project.godot tidak memiliki version code yang bisa diatur."
        }
        $utf8WithoutBom = New-Object System.Text.UTF8Encoding($false)
        Write-TextFileWithRetry -FilePath $presetPath -Content $updatedPreset -Encoding $utf8WithoutBom
        Write-TextFileWithRetry -FilePath $projectSettingsPath -Content $updatedProjectSettings -Encoding $utf8WithoutBom
        Write-Host "Mengimpor resource Godot..." -ForegroundColor Cyan
        Invoke-Godot -Arguments @("--headless", "--editor", "--path", $projectDir, "--import", "--quit")
        Write-Host "[4/4] Mengekspor APK Android ke $apkPath ..." -ForegroundColor Cyan
        Invoke-Godot -Arguments @("--headless", "--path", $projectDir, "--export-debug", "Android", $apkPath)
    } finally {
        if ($utf8WithoutBom) {
            Write-TextFileWithRetry -FilePath $presetPath -Content $originalPreset -Encoding $utf8WithoutBom
            Write-TextFileWithRetry -FilePath $projectSettingsPath -Content $originalProjectSettings -Encoding $utf8WithoutBom
        }
    }
} elseif (-not (Test-Path -LiteralPath $apkPath -PathType Leaf)) {
    throw "APK belum tersedia untuk -SkipBuild: $apkPath"
}

if (-not (Test-Path -LiteralPath $apkPath -PathType Leaf)) {
    throw "Build selesai tetapi APK tidak ditemukan: $apkPath"
}
$apkSizeMb = [math]::Round((Get-Item -LiteralPath $apkPath).Length / 1MB, 2)
Write-Host "APK siap ($apkSizeMb MB): $apkPath" -ForegroundColor Green

if (-not $NoInstall) {
    $pkgName = "com.example.coffee_shop_simulator"
    & $adb -s $deviceId install -r -d $apkPath
    if ($LASTEXITCODE -ne 0) {
        $prevErrorAction = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        & $adb -s $deviceId uninstall $pkgName 2>&1 | Out-Null
        $ErrorActionPreference = $prevErrorAction
        & $adb -s $deviceId install -r $apkPath
        if ($LASTEXITCODE -ne 0) {
            throw "Instalasi APK gagal pada $deviceId."
        }
    }
    & $adb -s $deviceId shell monkey -p $pkgName -c android.intent.category.LAUNCHER 1
    if ($LASTEXITCODE -ne 0) {
        throw "APK terpasang, tetapi aplikasi tidak berhasil dibuka otomatis."
    }
    Write-Host "Coffee Shop Simulator (Godot 4.7 + Blender 5.3) berjalan di $deviceId." -ForegroundColor Green
}