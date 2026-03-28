param(
    [string]$GameRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path,
    [string[]]$Maps,
    [int]$GamePortStart = 28970,
    [int]$ProbeTimeoutSeconds = 25,
    [int]$MaxMaps = 0,
    [switch]$OnlyUnknown,
    [string]$ResultsPath = (Join-Path $PSScriptRoot "map_validation_results.tsv"),
    [string]$ValidatedMapsPath = (Join-Path $PSScriptRoot "validated_maps.txt")
)

$ErrorActionPreference = "Stop"

$serverExe = Join-Path $GameRoot "cod4x18_dedrun.exe"
$usermapsRoot = Join-Path $GameRoot "usermaps"
$xassetNum = "weapons=200 xmodel=1600 xanim=3200 material=3200 image=3200 fx=600"

if (-not (Test-Path -LiteralPath $serverExe)) {
    throw "Could not find $serverExe"
}

if (-not (Test-Path -LiteralPath $usermapsRoot)) {
    throw "Could not find $usermapsRoot"
}

function Get-MapBaseName {
    param([string]$DirectoryPath)

    $ffFile = Get-ChildItem -LiteralPath $DirectoryPath -File -Filter *.ff -ErrorAction SilentlyContinue |
        Where-Object { $_.BaseName -notmatch "_load$" } |
        Select-Object -First 1

    if ($ffFile) {
        return $ffFile.BaseName
    }

    return $null
}

function Get-InstalledMaps {
    Get-ChildItem -LiteralPath $usermapsRoot -Directory |
        ForEach-Object {
            $mapName = Get-MapBaseName -DirectoryPath $_.FullName

            if (-not [string]::IsNullOrWhiteSpace($mapName) -and $mapName -match "^(mp_deathrun_|mp_dr_)") {
                [pscustomobject]@{
                    FolderName = $_.Name
                    MapName = $mapName
                }
            }
        } |
        Group-Object MapName |
        ForEach-Object { $_.Group | Select-Object -First 1 } |
        Sort-Object MapName
}

function Test-StatusQuery {
    param([int]$Port)

    $encoding = [System.Text.Encoding]::GetEncoding(28591)
    $payload = [byte[]](0xFF, 0xFF, 0xFF, 0xFF) + $encoding.GetBytes("getstatus")
    $udp = [System.Net.Sockets.UdpClient]::new()

    try {
        $udp.Client.ReceiveTimeout = 2500
        $udp.Connect("127.0.0.1", $Port)
        [void]$udp.Send($payload, $payload.Length)

        $remote = [System.Net.IPEndPoint]::new([System.Net.IPAddress]::Any, 0)
        $response = $udp.Receive([ref]$remote)
        return ($response.Length -gt 0)
    }
    catch {
        return $false
    }
    finally {
        $udp.Dispose()
    }
}

function Stop-DedicatedServer {
    Get-Process cod4x18_dedrun -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
}

function Read-ExistingStatuses {
    param([string]$Path)

    $statusByMap = @{}

    if (-not (Test-Path -LiteralPath $Path)) {
        return $statusByMap
    }

    foreach ($line in Get-Content -LiteralPath $Path -ErrorAction SilentlyContinue) {
        if ([string]::IsNullOrWhiteSpace($line) -or $line.StartsWith("timestamp`t")) {
            continue
        }

        $parts = $line -split "`t"
        if ($parts.Count -lt 3) {
            continue
        }

        $statusByMap[$parts[1]] = $parts[2]
    }

    return $statusByMap
}

function Read-ValidatedMapNames {
    param([string]$Path)

    if (-not (Test-Path -LiteralPath $Path)) {
        return @()
    }

    return @(Get-Content -LiteralPath $Path -ErrorAction SilentlyContinue |
        ForEach-Object { $_.Trim() } |
        Where-Object { $_ -match "^(mp_deathrun_|mp_dr_)" } |
        Select-Object -Unique)
}

$installedMaps = Get-InstalledMaps
$requestedMaps = if ($Maps.Count -gt 0) {
    $installedMaps | Where-Object { $Maps -contains $_.MapName }
}
else {
    $installedMaps
}

$existingStatuses = Read-ExistingStatuses -Path $ResultsPath
$seedValidatedMaps = Read-ValidatedMapNames -Path $ValidatedMapsPath

if ($OnlyUnknown) {
    $requestedMaps = $requestedMaps | Where-Object { -not $existingStatuses.ContainsKey($_.MapName) }
}

if ($MaxMaps -gt 0) {
    $requestedMaps = $requestedMaps | Select-Object -First $MaxMaps
}

if ($requestedMaps.Count -eq 0) {
    Write-Host "No maps selected for validation."
    return
}

if (-not (Test-Path -LiteralPath $ResultsPath)) {
    Set-Content -LiteralPath $ResultsPath -Value "timestamp`tmap`tstatus`tport`ttitle" -Encoding ASCII
}

$port = $GamePortStart
$resultLines = New-Object "System.Collections.Generic.List[string]"

foreach ($map in $requestedMaps) {
    Stop-DedicatedServer
    Start-Sleep -Seconds 1

    $arguments = @(
        "+set", "dedicated", "2",
        "+set", "fs_game", "mods/ngx_deathrun",
        "+set", "net_port", "$port",
        "+set", "sv_hostname", "NGX Validation Probe",
        "+set", "rcon_password", "codex_rcon",
        "+set", "g_gametype", "dm",
        "+set", "r_xassetnum", $xassetNum,
        "+map", $map.MapName
    )

    Write-Host ("Validating {0} on UDP {1}..." -f $map.MapName, $port)
    $process = Start-Process -FilePath $serverExe -WorkingDirectory $GameRoot -ArgumentList $arguments -PassThru
    $deadline = (Get-Date).AddSeconds($ProbeTimeoutSeconds)
    $status = "alive_unresponsive"
    $title = ""

    while ((Get-Date) -lt $deadline) {
        $probeProcess = Get-Process -Id $process.Id -ErrorAction SilentlyContinue

        if (-not $probeProcess) {
            $status = "exited"
            break
        }

        $title = $probeProcess.MainWindowTitle

        if ($title -like "*System Crash*") {
            $status = "crash"
            break
        }

        if (Test-StatusQuery -Port $port) {
            $status = "stable"
            break
        }

        Start-Sleep -Seconds 2
    }

    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $resultLines.Add(("{0}`t{1}`t{2}`t{3}`t{4}" -f $timestamp, $map.MapName, $status, $port, $title))
    Write-Host ("  -> {0}" -f $status)

    Stop-DedicatedServer
    Start-Sleep -Seconds 1
    $port++
}

Add-Content -LiteralPath $ResultsPath -Value $resultLines -Encoding ASCII

$latestStatusByMap = Read-ExistingStatuses -Path $ResultsPath
$validatedMaps = New-Object "System.Collections.Generic.List[string]"

foreach ($mapName in $seedValidatedMaps) {
    if (-not $latestStatusByMap.ContainsKey($mapName)) {
        $validatedMaps.Add($mapName)
    }
}

($latestStatusByMap.GetEnumerator() |
    Where-Object { $_.Value -eq "stable" } |
    ForEach-Object { $_.Key }) | ForEach-Object {
        if (-not $validatedMaps.Contains($_)) {
            $validatedMaps.Add($_)
        }
    }

$validatedMaps = $validatedMaps | Sort-Object

[IO.File]::WriteAllLines($ValidatedMapsPath, [string[]]$validatedMaps, [Text.Encoding]::ASCII)

Write-Host ""
Write-Host ("Validation results written to {0}" -f $ResultsPath)
Write-Host ("Validated maps written to {0}" -f $ValidatedMapsPath)
Write-Host ("Stable maps available: {0}" -f $validatedMaps.Count)
