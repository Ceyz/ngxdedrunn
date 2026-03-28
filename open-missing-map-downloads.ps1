param(
    [int]$BatchSize = 5,
    [int]$StartIndex = 0,
    [switch]$NoOpen
)

$ErrorActionPreference = "Stop"

$modRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$gameRoot = Split-Path -Parent (Split-Path -Parent $modRoot)
$markdownRoot = Join-Path $modRoot "_codex_map_sync\markdown"
$researchRoot = Join-Path $modRoot "_codex_map_sync\research"
$usermapsRoot = Join-Path $gameRoot "usermaps"
$queueCsvPath = Join-Path $researchRoot "missing-map-addons.csv"

New-Item -ItemType Directory -Force -Path $researchRoot | Out-Null

function Get-InstalledPlayableMapNames {
    param([string]$Root)

    if (-not (Test-Path -LiteralPath $Root)) {
        return @()
    }

    return @(Get-ChildItem -LiteralPath $Root -Directory -ErrorAction SilentlyContinue |
        ForEach-Object {
            $ffFile = Get-ChildItem -LiteralPath $_.FullName -File -Filter *.ff -ErrorAction SilentlyContinue |
                Where-Object { $_.BaseName -notmatch "_load$" } |
                Select-Object -First 1

            if ($ffFile) {
                $ffFile.BaseName.ToLowerInvariant()
            }
        } |
        Where-Object { $_ } |
        Sort-Object -Unique)
}

function Get-MissingAddonQueue {
    param(
        [string]$MarkdownPath,
        [string[]]$InstalledMaps
    )

    if (-not (Test-Path -LiteralPath $MarkdownPath)) {
        return @()
    }

    $installedLookup = New-Object "System.Collections.Generic.HashSet[string]" ([StringComparer]::InvariantCultureIgnoreCase)
    foreach ($mapName in $InstalledMaps) {
        [void]$installedLookup.Add($mapName)
    }

    $rows = foreach ($file in Get-ChildItem -LiteralPath $MarkdownPath -File -Filter "addon-*.txt" -ErrorAction SilentlyContinue) {
        $content = Get-Content -LiteralPath $file.FullName -Raw -ErrorAction SilentlyContinue
        if (-not $content) {
            continue
        }

        $filenameMatch = [regex]::Match($content, '##### Filename\s+\r?\n\s*([A-Za-z0-9_\-]+)\.(rar|zip|7z)', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
        if (-not $filenameMatch.Success) {
            continue
        }

        $archiveBase = $filenameMatch.Groups[1].Value.Trim().ToLowerInvariant()
        if ($archiveBase -notmatch '^(mp_deathrun_|mp_dr_|mp_fnrp_|mp_vc_|mp_pxg_|mp_cm_)') {
            continue
        }

        if ($installedLookup.Contains($archiveBase)) {
            continue
        }

        $startMatch = [regex]::Match($content, 'https://www\.moddb\.com/addons/start/(\d+)', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
        $sourceMatch = [regex]::Match($content, 'URL Source: (https://www\.moddb\.com/[^\s]+)', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)

        $startId = ""
        $startUrl = ""
        if ($startMatch.Success) {
            $startId = $startMatch.Groups[1].Value
            $startUrl = "https://www.moddb.com/addons/start/$startId"
        }

        $addonUrl = ""
        if ($sourceMatch.Success) {
            $addonUrl = $sourceMatch.Groups[1].Value
        }

        [pscustomobject]@{
            MapName   = $archiveBase
            StartId   = $startId
            StartUrl  = $startUrl
            AddonUrl  = $addonUrl
            SourceTxt = $file.Name
        }
    }

    return @($rows |
        Group-Object MapName |
        ForEach-Object { $_.Group | Select-Object -First 1 } |
        Sort-Object MapName)
}

$installedMaps = Get-InstalledPlayableMapNames -Root $usermapsRoot
$queue = Get-MissingAddonQueue -MarkdownPath $markdownRoot -InstalledMaps $installedMaps
$queue = @($queue | Where-Object { $_.MapName -notin $installedMaps })

$queue |
    Export-Csv -NoTypeInformation -Encoding UTF8 -LiteralPath $queueCsvPath

Write-Host ("Installed playable maps: {0}" -f $installedMaps.Count)
Write-Host ("Missing addon queue: {0}" -f $queue.Count)
Write-Host ("Queue CSV: {0}" -f $queueCsvPath)

if ($StartIndex -lt 0) {
    $StartIndex = 0
}

$batch = @($queue | Select-Object -Skip $StartIndex -First $BatchSize)
if ($batch.Count -eq 0) {
    Write-Warning "No queue entries matched the requested batch range."
    return
}

Write-Host ("Batch range: {0}..{1}" -f $StartIndex, ($StartIndex + $batch.Count - 1))
$batch | Format-Table MapName, StartId, AddonUrl -AutoSize

if ($NoOpen) {
    return
}

foreach ($entry in $batch) {
    $url = $entry.StartUrl
    if (-not $url) {
        $url = $entry.AddonUrl
    }

    if ($url) {
        Start-Process $url | Out-Null
        Start-Sleep -Milliseconds 400
    }
}
