$ErrorActionPreference = "Stop"

$modRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$oat = Join-Path $modRoot "_codex_map_sync\\research\\dev_env\\oat\\oat-windows\\Linker.exe"
$zoneSource = Join-Path $modRoot "_codex_oat_build\\zone_source"
$outDir = Join-Path $modRoot "_codex_oat_build\\zone_out"
$baseFastfile = Join-Path $modRoot "mod.ff"
$customBaseFastfile = Join-Path $modRoot "mod.ff.bak-20260328-155448-clientbroken"
$xmDump = Join-Path $modRoot "_codex_audit\\xm_mod_assets_dump_iwi"
$verifyDump = Join-Path $modRoot "_codex_oat_build\\verify_latest"
$customStage = Join-Path $modRoot "_codex_oat_build\\custom_stage"
$assetPaths = @(
    (Join-Path $modRoot "_codex_oat_build\\raw"),
    $customStage,
    (Join-Path $modRoot "_codex_oat_build\\import_assets")
) -join ";"

if (!(Test-Path $oat)) {
    throw "Linker.exe introuvable: $oat"
}

if (Test-Path $customBaseFastfile) {
    $baseFastfile = $customBaseFastfile
}

function Copy-Tree {
    param(
        [string]$SourceRoot,
        [string]$DestinationRoot
    )

    if (!(Test-Path $SourceRoot)) {
        return
    }

    New-Item -ItemType Directory -Force -Path $DestinationRoot | Out-Null
    Copy-Item (Join-Path $SourceRoot "*") $DestinationRoot -Recurse -Force
}

function Copy-XmImages {
    Get-ChildItem (Join-Path $xmDump "images") -File |
        Where-Object { $_.Name -notin @('$black.iwi', '$identitynormalmap.iwi', '$white.iwi') } |
        ForEach-Object {
            Copy-Item $_.FullName (Join-Path $customStage "images\\$($_.Name)") -Force
        }
}

function Copy-StageImageAlias {
    param(
        [string]$SourcePath,
        [string]$DestinationName
    )

    if (Test-Path $SourcePath) {
        Copy-Item $SourcePath (Join-Path $customStage "images\\$DestinationName") -Force
    }
}

New-Item -ItemType Directory -Force -Path $outDir | Out-Null
Remove-Item $customStage -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force -Path (Join-Path $customStage "images") | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $customStage "materials") | Out-Null

Copy-Tree (Join-Path $verifyDump "xmodel") (Join-Path $customStage "xmodel")
Copy-Tree (Join-Path $verifyDump "model_export") (Join-Path $customStage "model_export")
Copy-Tree (Join-Path $verifyDump "materials") (Join-Path $customStage "materials")
Copy-Tree (Join-Path $verifyDump "images") (Join-Path $customStage "images")
Copy-Tree (Join-Path $verifyDump "sound") (Join-Path $customStage "sound")
Copy-Tree (Join-Path $xmDump "materials") (Join-Path $customStage "materials")
Copy-XmImages
Copy-StageImageAlias (Join-Path $modRoot "sr\\assets\\images\\hud_icon_usp_45.iwi") "hud_usp_45.iwi"

Remove-Item (Join-Path $customStage "xmodel\\ch_crate64x64.json") -Force -ErrorAction SilentlyContinue
Remove-Item (Join-Path $customStage 'images\$black.iwi') -Force -ErrorAction SilentlyContinue
Remove-Item (Join-Path $customStage 'images\$white.iwi') -Force -ErrorAction SilentlyContinue
Remove-Item (Join-Path $customStage 'images\$identitynormalmap.iwi') -Force -ErrorAction SilentlyContinue

$parabolicKnife = Join-Path $customStage "xmodel\\weapon_parabolic_knife.json"
if (Test-Path $parabolicKnife) {
    @'
{
    "$schema": "http://openassettools.dev/schema/xmodel.v1.json",
    "_game": "iw3",
    "_type": "xmodel",
    "_version": 2,
    "collLod": 0,
    "flags": 0,
    "lods": [
        {
            "distance": 1000000.0,
            "file": "model_export/weapon_parabolic_knife_lod0.glb"
        }
    ],
    "type": "rigid"
}
'@ | Set-Content -NoNewline $parabolicKnife
}

& $oat `
    --verbose `
    --asset-search-path $assetPaths `
    --source-search-path $zoneSource `
    --output-folder $outDir `
    -l $baseFastfile `
    mod

$built = Join-Path $outDir "mod.ff"
if (!(Test-Path $built)) {
    throw "Le build n'a pas produit mod.ff"
}

Write-Host "Built:" $built
