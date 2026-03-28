param(
    [string]$GameRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path,
    [int]$MaxPages = 15,
    [int]$MaxDownloads = 0,
    [int]$ThrottleSeconds = 1,
    [string[]]$OnlySlugs = @(),
    [switch]$ForceRedownload,
    [switch]$SkipExtraction
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$cacheRoot = Join-Path $PSScriptRoot "_codex_map_sync"
$markdownRoot = Join-Path $cacheRoot "markdown"
$archiveRoot = Join-Path $cacheRoot "archives"
$tempRoot = Join-Path $cacheRoot "temp"
$logPath = Join-Path $cacheRoot "sync.log"
$usermapsRoot = Join-Path $GameRoot "usermaps"
$rarExe = "C:\Program Files\WinRAR\Rar.exe"
$sevenZipExe = @(
    "C:\Program Files\7-Zip\7z.exe",
    "C:\Program Files (x86)\7-Zip\7z.exe",
    "C:\Program Files\NVIDIA Corporation\NVIDIA GeForce Experience\7z.exe"
) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1

foreach ($path in @($cacheRoot, $markdownRoot, $archiveRoot, $tempRoot, $usermapsRoot)) {
    New-Item -ItemType Directory -Force -Path $path | Out-Null
}

function Write-Log {
    param([string]$Message)

    $line = "[{0}] {1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $Message
    $line | Tee-Object -FilePath $logPath -Append
}

function Invoke-TextDownload {
    param(
        [string]$SourceUrl,
        [string]$DestinationPath
    )

    $args = @(
        "-L",
        "-A", "Mozilla/5.0",
        "--silent",
        "--show-error",
        "--max-time", "120",
        $SourceUrl,
        "-o", $DestinationPath
    )

    & curl.exe @args | Out-Null

    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $DestinationPath)) {
        throw "Unable to fetch text from $SourceUrl"
    }

    return Get-Content -LiteralPath $DestinationPath -Raw
}

function Get-JinaUrl {
    param([string]$SourceUrl)

    return "https://r.jina.ai/http://$SourceUrl"
}

function Get-PageUrl {
    param([int]$PageNumber)

    if ($PageNumber -le 1) {
        return "https://www.moddb.com/mods/braxs-death-run-mod/addons"
    }

    return "https://www.moddb.com/mods/braxs-death-run-mod/addons/page/$PageNumber"
}

function Get-AddonUrlsFromPage {
    param([string]$PageText)

    $regex = "https://www\.moddb\.com/mods/braxs-death-run-mod/addons/[a-z0-9][a-z0-9\-]*"
    return [regex]::Matches($PageText, $regex) |
        ForEach-Object { $_.Value } |
        Sort-Object -Unique
}

function Get-DownloadInfo {
    param([string]$AddonPageText)

    $filename = $null
    $filenamePatterns = @(
        "(?ms)#####\s+Filename\s+(?<filename>[^\r\n]+?\.(?:zip|rar|7z))\s*(?:\r?\n|$)",
        "(?m)^\s*(?<filename>[^\r\n]+?\.(?:zip|rar|7z))\s*$"
    )

    foreach ($pattern in $filenamePatterns) {
        $match = [regex]::Match($AddonPageText, $pattern)

        if ($match.Success) {
            $filename = $match.Groups["filename"].Value.Trim()
            break
        }
    }

    if ([string]::IsNullOrWhiteSpace($filename)) {
        throw "Could not locate the archive filename on the addon page"
    }

    $startMatch = [regex]::Match($AddonPageText, "https://www\.moddb\.com/addons/start/(?<id>\d+)")

    if (-not $startMatch.Success) {
        throw "Could not locate the download start id on the addon page"
    }

    $sizeMatch = [regex]::Match($AddonPageText, "\[(?<size>[^\]]*?)\s*Download Now\]\(https://www\.moddb\.com/addons/start/\d+")
    $displaySize = ""

    if ($sizeMatch.Success) {
        $displaySize = $sizeMatch.Groups["size"].Value.Trim()
    }

    [pscustomobject]@{
        ArchiveName = $filename
        DisplaySize = $displaySize
        StartId = $startMatch.Groups["id"].Value.Trim()
    }
}

function Get-MirrorUrl {
    param([string]$StartId)

    $targetUrl = "https://www.moddb.com/addons/start/$StartId"
    $localPath = Join-Path $markdownRoot "start-$StartId.txt"
    $text = Invoke-TextDownload -SourceUrl (Get-JinaUrl $targetUrl) -DestinationPath $localPath
    $match = [regex]::Match($text, "https://www\.moddb\.com/downloads/mirror/\d+/\d+/[A-Za-z0-9]+")

    if (-not $match.Success) {
        throw "Could not locate a signed mirror link for addon id $StartId"
    }

    return $match.Value
}

function Get-DirectDownloadUrl {
    param([string]$MirrorUrl)

    $idToken = ($MirrorUrl -replace "[^A-Za-z0-9]", "_")
    $localPath = Join-Path $markdownRoot "mirror-$idToken.txt"
    $text = Invoke-TextDownload -SourceUrl (Get-JinaUrl $MirrorUrl) -DestinationPath $localPath

    $patterns = @(
        'Failed to interpret (?<url>https://[^\s]+?\.(?:zip|rar|7z)(?:\?[^:\s]+)?)',
        'https://[^\s''"]+?\.(?:zip|rar|7z)(?:\?[^:\s''"]+)?'
    )
    $match = $null

    foreach ($pattern in $patterns) {
        $candidate = [regex]::Match($text, $pattern)

        if ($candidate.Success) {
            $match = $candidate
            break
        }
    }

    if ($null -eq $match -or -not $match.Success) {
        throw "Could not resolve the final CDN URL from $MirrorUrl"
    }

    $rawValue = if ($match.Groups["url"].Success) { $match.Groups["url"].Value } else { $match.Value }
    return $rawValue.TrimEnd(':', ')', ']', ',', '"', "'")
}

function Download-ArchiveFile {
    param(
        [string]$DirectUrl,
        [string]$ArchivePath
    )

    $args = @(
        "-L",
        "-A", "Mozilla/5.0",
        "--silent",
        "--show-error",
        "--fail",
        "--retry", "5",
        "--retry-delay", "5"
    )

    if ((Test-Path -LiteralPath $ArchivePath) -and (Get-Item -LiteralPath $ArchivePath).Length -gt 0) {
        $args += @("-C", "-")
    }

    $args += @(
        $DirectUrl,
        "-o", $ArchivePath
    )

    & curl.exe @args

    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $ArchivePath)) {
        if (Test-Path -LiteralPath $ArchivePath) {
            Remove-Item -LiteralPath $ArchivePath -Force -ErrorAction SilentlyContinue
        }

        throw "Archive download failed for $ArchivePath"
    }
}

function Get-DeployRoot {
    param([string]$ExtractPath)

    $children = Get-ChildItem -LiteralPath $ExtractPath -Force

    if ($children.Count -eq 1 -and $children[0].PSIsContainer) {
        if ($children[0].Name -in @("usermaps", "Mods", "mods", "main", "zone")) {
            return $ExtractPath
        }

        $nestedChildren = Get-ChildItem -LiteralPath $children[0].FullName -Force -ErrorAction SilentlyContinue

        if ($nestedChildren.Count -gt 0) {
            return $children[0].FullName
        }
    }

    return $ExtractPath
}

function Expand-ZipArchive {
    param(
        [string]$ArchivePath,
        [string]$ExtractPath
    )

    Expand-Archive -LiteralPath $ArchivePath -DestinationPath $ExtractPath -Force
}

function Expand-RarArchive {
    param(
        [string]$ArchivePath,
        [string]$ExtractPath
    )

    & tar.exe -xf $ArchivePath -C $ExtractPath
    $tarExitCode = $LASTEXITCODE
    $hasExtractedItems = @(Get-ChildItem -LiteralPath $ExtractPath -Force -ErrorAction SilentlyContinue).Count -gt 0

    if ($tarExitCode -eq 0 -or ($tarExitCode -eq 1 -and $hasExtractedItems)) {
        return
    }

    if (-not (Test-Path -LiteralPath $rarExe)) {
        throw "RAR extraction failed with tar.exe and Rar.exe was not found at $rarExe"
    }

    $process = Start-Process -FilePath $rarExe -ArgumentList @("x", "-o+", "-idq", $ArchivePath, $ExtractPath) -PassThru -Wait

    if ($process.ExitCode -gt 1) {
        throw "Rar extraction failed for $ArchivePath with exit code $($process.ExitCode)"
    }
}

function Expand-7ZipArchive {
    param(
        [string]$ArchivePath,
        [string]$ExtractPath
    )

    if (-not [string]::IsNullOrWhiteSpace($sevenZipExe)) {
        & $sevenZipExe x "-o$ExtractPath" $ArchivePath -y

        if ($LASTEXITCODE -eq 0) {
            return
        }
    }

    & tar.exe -xf $ArchivePath -C $ExtractPath

    if ($LASTEXITCODE -ne 0) {
        throw "7z extraction failed for $ArchivePath with exit code $LASTEXITCODE"
    }
}

function Get-CanonicalMapName {
    param(
        [string]$SourcePath,
        [string]$FallbackName = ""
    )

    $ffFile = Get-ChildItem -LiteralPath $SourcePath -File -Filter *.ff -ErrorAction SilentlyContinue |
        Where-Object { $_.BaseName -notmatch "_load$" } |
        Select-Object -First 1

    if ($ffFile) {
        return $ffFile.BaseName
    }

    if (-not [string]::IsNullOrWhiteSpace($FallbackName)) {
        return $FallbackName
    }

    return Split-Path -Path $SourcePath -Leaf
}

function Deploy-MapFolder {
    param(
        [string]$SourceDir,
        [string]$FallbackName = ""
    )

    $canonicalName = Get-CanonicalMapName -SourcePath $SourceDir -FallbackName $FallbackName
    $target = Join-Path $usermapsRoot $canonicalName
    New-Item -ItemType Directory -Force -Path $target | Out-Null
    Copy-Item -Path (Join-Path $SourceDir "*") -Destination $target -Recurse -Force
    return $canonicalName
}

function Deploy-MapDirectoriesFromRoot {
    param([string]$SourceRoot)

    $deployedMapNames = New-Object "System.Collections.Generic.List[string]"

    foreach ($dir in Get-ChildItem -LiteralPath $SourceRoot -Directory -Force -ErrorAction SilentlyContinue) {
        $ffFile = Get-ChildItem -LiteralPath $dir.FullName -File -Filter *.ff -ErrorAction SilentlyContinue |
            Where-Object { $_.BaseName -notmatch "_load$" } |
            Select-Object -First 1

        if ($ffFile) {
            $deployedMapNames.Add((Deploy-MapFolder -SourceDir $dir.FullName -FallbackName $dir.Name))
        }
    }

    return $deployedMapNames
}

function Deploy-ExtractedContent {
    param(
        [string]$ExtractPath,
        [string]$MapHint
    )

    $deployRoot = Get-DeployRoot -ExtractPath $ExtractPath
    $items = Get-ChildItem -LiteralPath $deployRoot -Force
    $topNames = $items.Name

    $containsGameRootPaths = $topNames | Where-Object { $_ -in @("usermaps", "Mods", "mods", "main", "zone") }
    $containsMapDirs = $items | Where-Object { $_.PSIsContainer -and $_.Name -match "^mp_" }
    $containsMapFiles = $items | Where-Object { -not $_.PSIsContainer -and $_.Name -match "\.(ff|iwd)$" }

    if ($containsGameRootPaths) {
        $usermapsPath = Join-Path $deployRoot "usermaps"
        $deployedMapNames = @()

        if (Test-Path -LiteralPath $usermapsPath) {
            $deployedMapNames = Deploy-MapDirectoriesFromRoot -SourceRoot $usermapsPath
        }

        $otherItems = $items | Where-Object { $_.Name -ne "usermaps" }
        if ($otherItems.Count -gt 0) {
            Copy-Item -Path ($otherItems | ForEach-Object { $_.FullName }) -Destination $GameRoot -Recurse -Force
        }

        if ($deployedMapNames.Count -gt 0) {
            return "game-root+usermaps"
        }

        return "game-root"
    }

    if ($containsMapDirs) {
        $deployedMapNames = Deploy-MapDirectoriesFromRoot -SourceRoot $deployRoot

        if ($deployedMapNames.Count -gt 0) {
            return "usermaps"
        }
    }

    if ($containsMapFiles) {
        $canonicalName = Get-CanonicalMapName -SourcePath $deployRoot -FallbackName $MapHint
        $target = Join-Path $usermapsRoot $canonicalName
        New-Item -ItemType Directory -Force -Path $target | Out-Null
        Copy-Item -Path (Join-Path $deployRoot "*") -Destination $target -Recurse -Force
        return "map-folder"
    }

    Copy-Item -Path (Join-Path $deployRoot "*") -Destination $GameRoot -Recurse -Force
    return "fallback-root"
}

Write-Log "Scanning ModDB addon catalog through r.jina.ai"

$addonUrls = New-Object "System.Collections.Generic.List[string]"
$seen = New-Object "System.Collections.Generic.HashSet[string]"

for ($page = 1; $page -le $MaxPages; $page++) {
    $pageUrl = Get-PageUrl -PageNumber $page
    $pageCache = Join-Path $markdownRoot ("catalog-page-{0:D2}.txt" -f $page)
    $pageText = Invoke-TextDownload -SourceUrl (Get-JinaUrl $pageUrl) -DestinationPath $pageCache
    $pageAddonUrls = Get-AddonUrlsFromPage -PageText $pageText

    $newUrls = 0
    foreach ($addonUrl in $pageAddonUrls) {
        if ($seen.Add($addonUrl)) {
            $addonUrls.Add($addonUrl)
            $newUrls++
        }
    }

    Write-Log ("Catalog page {0}: {1} addon(s), {2} new" -f $page, $pageAddonUrls.Count, $newUrls)

    if ($newUrls -eq 0) {
        Write-Log "No new addons were discovered on this page, stopping pagination."
        break
    }
}

$catalogPath = Join-Path $cacheRoot "catalog.txt"
$addonUrls | Set-Content -LiteralPath $catalogPath

Write-Log ("Total addons queued: {0}" -f $addonUrls.Count)

$downloaded = 0
$skipped = 0
$failed = 0

foreach ($addonUrl in $addonUrls) {
    $slug = Split-Path -Path $addonUrl -Leaf

    if ($OnlySlugs.Count -gt 0 -and $slug -notin $OnlySlugs) {
        continue
    }

    if ($MaxDownloads -gt 0 -and $downloaded -ge $MaxDownloads) {
        Write-Log "Reached the requested download limit for this run."
        break
    }

    try {
        $addonCache = Join-Path $markdownRoot ("addon-{0}.txt" -f $slug)
        $addonText = Invoke-TextDownload -SourceUrl (Get-JinaUrl $addonUrl) -DestinationPath $addonCache
        $downloadInfo = Get-DownloadInfo -AddonPageText $addonText
        $mapHint = ([IO.Path]::GetFileNameWithoutExtension($downloadInfo.ArchiveName) -replace "\.\d+$", "")
        $archivePath = Join-Path $archiveRoot $downloadInfo.ArchiveName
        $targetMapPath = Join-Path $usermapsRoot $mapHint

        if (-not $ForceRedownload -and $mapHint -match "^mp_" -and (Test-Path -LiteralPath $targetMapPath)) {
            Write-Log ("Skipping {0} because {1} already exists." -f $slug, $targetMapPath)
            $skipped++
            continue
        }

        Write-Log ("Resolving {0} -> {1} ({2})" -f $slug, $downloadInfo.ArchiveName, $downloadInfo.DisplaySize)

        $mirrorUrl = Get-MirrorUrl -StartId $downloadInfo.StartId
        $directUrl = Get-DirectDownloadUrl -MirrorUrl $mirrorUrl

        if ($ForceRedownload -and (Test-Path -LiteralPath $archivePath)) {
            Remove-Item -LiteralPath $archivePath -Force
        }

        Write-Log ("Downloading {0}" -f $downloadInfo.ArchiveName)
        Download-ArchiveFile -DirectUrl $directUrl -ArchivePath $archivePath

        if (-not $SkipExtraction) {
            $extractPath = Join-Path $tempRoot $slug

            if (Test-Path -LiteralPath $extractPath) {
                Remove-Item -LiteralPath $extractPath -Recurse -Force
            }

            New-Item -ItemType Directory -Force -Path $extractPath | Out-Null

            switch ([IO.Path]::GetExtension($archivePath).ToLowerInvariant()) {
                ".zip" { Expand-ZipArchive -ArchivePath $archivePath -ExtractPath $extractPath }
                ".rar" { Expand-RarArchive -ArchivePath $archivePath -ExtractPath $extractPath }
                ".7z" { Expand-7ZipArchive -ArchivePath $archivePath -ExtractPath $extractPath }
                default { throw "Unsupported archive format: $archivePath" }
            }

            $deployMode = Deploy-ExtractedContent -ExtractPath $extractPath -MapHint $mapHint
            Write-Log ("Extracted {0} using mode {1}" -f $downloadInfo.ArchiveName, $deployMode)
        }

        $downloaded++
        Start-Sleep -Seconds $ThrottleSeconds
    }
    catch {
        Write-Log ("FAILED {0}: {1}" -f $slug, $_.Exception.Message)
        $failed++
    }
}

Write-Log ("Finished. Downloaded: {0}, skipped: {1}, failed: {2}" -f $downloaded, $skipped, $failed)
