[CmdletBinding()]
param(
    [string]$BlenderPath = "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe"
)

$ErrorActionPreference = "Stop"
$projectDir = Split-Path -Parent $PSScriptRoot
$suiteScript = Join-Path $PSScriptRoot "blender_scripts\build_blender53_suite.py"
$baristaAnimScript = Join-Path $PSScriptRoot "blender_scripts\build_barista_animations.py"
$furnitureScript = Join-Path $PSScriptRoot "blender_scripts\build_cafe_furniture.py"
$espressoScript = Join-Path $PSScriptRoot "blender_scripts\build_furniture.py"

if (-not (Test-Path -LiteralPath $BlenderPath)) {
    $cmd = Get-Command blender.exe -ErrorAction SilentlyContinue
    if ($cmd) {
        $BlenderPath = $cmd.Source
    } else {
        throw "Blender 5.3 executable tidak ditemukan di: $BlenderPath"
    }
}

Write-Host "Using Blender CLI: $BlenderPath" -ForegroundColor Cyan
& $BlenderPath --background --python-exit-code 1 --python $suiteScript
if ($LASTEXITCODE -ne 0) {
    throw "Blender 5.3 asset suite export gagal dengan kode $LASTEXITCODE."
}

if (Test-Path -LiteralPath $baristaAnimScript) {
    & $BlenderPath --background --python-exit-code 1 --python $baristaAnimScript
    if ($LASTEXITCODE -ne 0) {
        throw "Blender 5.3 barista animation export gagal dengan kode $LASTEXITCODE."
    }
}
if (Test-Path -LiteralPath $furnitureScript) {
    & $BlenderPath --background --python-exit-code 1 --python $furnitureScript
    if ($LASTEXITCODE -ne 0) {
        throw "Blender cafe furniture export gagal dengan kode $LASTEXITCODE."
    }
}
if (Test-Path -LiteralPath $espressoScript) {
    & $BlenderPath --background --python-exit-code 1 --python $espressoScript
    if ($LASTEXITCODE -ne 0) {
        throw "Blender espresso export gagal dengan kode $LASTEXITCODE."
    }
}

Write-Host "Semua aset GLB & SeatAnchor Blender 5.3 berhasil diekspor ke $projectDir\assets\models" -ForegroundColor Green
