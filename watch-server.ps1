param(
    [string]$GameRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path,
    [string]$ServerName = "NGX Deathrun",
    [string]$FastDlBaseUrl = "",
    [int]$AdvertisedPublicPort = 0,
    [string]$RconPassword = "codex_rcon",
    [int]$GamePort = 28961,
    [int]$MaxRotationMaps = 20,
    [ValidateSet("Chunked", "Random")]
    [string]$RotationMode = "Chunked",
    [switch]$ResetRotationCursor,
    [string]$ValidatedMapsPath = (Join-Path $PSScriptRoot "validated_maps.txt"),
    [switch]$UseValidatedMaps,
    [switch]$LanMode,
    [switch]$DryRun,
    [int]$RestartDelaySeconds = 5,
    [int]$CrashLogTailLines = 80,
    [int]$QuickCrashThresholdSeconds = 20,
    [int]$MaxQuickCrashes = 0,
    [int]$QuickCrashBackoffSeconds = 5,
    [int]$MaxRestartDelaySeconds = 45
)

$ErrorActionPreference = "Stop"
$watchdogMutexName = "Local\NGXDeathrunWatchdog_{0}" -f $GamePort
$createdMutex = $false
$watchdogMutex = [System.Threading.Mutex]::new($true, $watchdogMutexName, [ref]$createdMutex)

if (-not $createdMutex) {
    Write-Warning ("[watchdog] Another watchdog is already active for UDP {0}. Close the other launcher window before starting a new one." -f $GamePort)
    exit 1
}

$startServerScript = Join-Path $PSScriptRoot "start-server.ps1"
if (-not (Test-Path -LiteralPath $startServerScript)) {
    throw "start-server.ps1 was not found at $startServerScript"
}

$serverProcessNames = @(
    "cod4x18_dedrun",
    "iw3mp"
)

function Get-OutputText {
    param(
        [Parameter(Mandatory = $true)]
        $Record
    )

    if ($Record -is [System.Management.Automation.InformationRecord]) {
        return [string]$Record.MessageData
    }

    if ($Record -is [System.Management.Automation.WarningRecord]) {
        return [string]$Record.Message
    }

    if ($Record -is [System.Management.Automation.ErrorRecord]) {
        return [string]$Record.Exception.Message
    }

    return $Record.ToString()
}

function Get-PortOccupant {
    param([int]$Port)

    try {
        $udpEntry = Get-NetUDPEndpoint -ErrorAction Stop |
            Where-Object { $_.LocalPort -eq $Port } |
            Select-Object -First 1

        if (-not $udpEntry) {
            return $null
        }

        $process = Get-Process -Id $udpEntry.OwningProcess -ErrorAction SilentlyContinue

        return [pscustomobject]@{
            Port = $Port
            ProcessId = $udpEntry.OwningProcess
            ProcessName = if ($process) { $process.ProcessName } else { "unknown" }
        }
    }
    catch {
        return $null
    }
}

function Get-MostRecentLogPath {
    param(
        [string[]]$Paths
    )

    $latest = $null
    foreach ($path in $Paths) {
        if (-not (Test-Path -LiteralPath $path)) {
            continue
        }

        $item = Get-Item -LiteralPath $path
        if (-not $latest -or $item.LastWriteTime -gt $latest.LastWriteTime) {
            $latest = $item
        }
    }

    if ($latest) {
        return $latest.FullName
    }

    return $null
}

function Show-RecentCrashLog {
    param(
        [string[]]$Paths,
        [int]$TailLines
    )

    $logPath = Get-MostRecentLogPath -Paths $Paths
    if (-not $logPath) {
        return
    }

    try {
        Write-Host ""
        Write-Host ("[watchdog] Recent log tail from {0}" -f $logPath)
        Get-Content -LiteralPath $logPath -Tail $TailLines | ForEach-Object { Write-Host $_ }
    }
    catch {
        Write-Warning ("[watchdog] Failed to read crash log {0}: {1}" -f $logPath, $_.Exception.Message)
    }
}

$logCandidates = @(
    (Join-Path $PSScriptRoot "qconsole.log"),
    (Join-Path $PSScriptRoot "mods\ngx_deathrun\qconsole.log"),
    (Join-Path $PSScriptRoot "console_mp.log"),
    (Join-Path $GameRoot "main\qconsole.log")
)

$launchNumber = 0
$quickCrashCount = 0
$limitQuickCrashes = ($MaxQuickCrashes -gt 0)

try {
    while ($true) {
        $launchNumber++
        $serverPid = $null
        $startFailed = $false
        $launchStartedAt = Get-Date

        $startArgs = @{
            GameRoot = $GameRoot
            ServerName = $ServerName
            FastDlBaseUrl = $FastDlBaseUrl
            AdvertisedPublicPort = $AdvertisedPublicPort
            RconPassword = $RconPassword
            GamePort = $GamePort
            MaxRotationMaps = $MaxRotationMaps
            RotationMode = $RotationMode
            ValidatedMapsPath = $ValidatedMapsPath
        }

        if ($ResetRotationCursor) {
            $startArgs["ResetRotationCursor"] = $true
        }
        if ($UseValidatedMaps) {
            $startArgs["UseValidatedMaps"] = $true
        }
        if ($LanMode) {
            $startArgs["LanMode"] = $true
        }
        if ($DryRun) {
            $startArgs["DryRun"] = $true
        }

        Write-Host ""
        Write-Host ("[watchdog] Launch attempt #{0} at {1}" -f $launchNumber, (Get-Date -Format "yyyy-MM-dd HH:mm:ss"))

        try {
            & $startServerScript @startArgs 6>&1 3>&1 2>&1 | ForEach-Object {
                $line = Get-OutputText -Record $_
                Write-Host $line

                if ($line -match "Server process started with PID (\d+)") {
                    $serverPid = [int]$Matches[1]
                }
            }
        }
        catch {
            $startFailed = $true
            Write-Warning ("[watchdog] start-server.ps1 failed: {0}" -f $_.Exception.Message)
        }

        if ($DryRun) {
            break
        }

        if (-not $serverPid) {
            $portOccupant = Get-PortOccupant -Port $GamePort
            if ($portOccupant -and ($serverProcessNames -icontains $portOccupant.ProcessName)) {
                $serverPid = $portOccupant.ProcessId
                Write-Host ("[watchdog] Adopted running server PID {0} from UDP {1} after launch." -f $serverPid, $GamePort)
            }
        }

        if ($serverPid) {
            $serverProcess = Get-Process -Id $serverPid -ErrorAction SilentlyContinue
            if ($serverProcess) {
                Write-Host ("[watchdog] Watching server PID {0}. Close this window to stop auto-restart." -f $serverPid)
                Wait-Process -Id $serverPid -ErrorAction SilentlyContinue
            }
            else {
                Write-Warning ("[watchdog] Server PID {0} was not running after launch." -f $serverPid)
            }
        }
        else {
            Write-Warning "[watchdog] No server PID was captured from launcher output."
        }

        $runtimeSeconds = [int](([DateTime]::Now) - $launchStartedAt).TotalSeconds
        $isQuickCrash = $startFailed -or (-not $serverPid) -or ($runtimeSeconds -lt $QuickCrashThresholdSeconds)

        if ($isQuickCrash) {
            $quickCrashCount++
        }
        else {
            $quickCrashCount = 0
        }

        $restartDelay = $RestartDelaySeconds
        if ($isQuickCrash -and $QuickCrashBackoffSeconds -gt 0) {
            $restartDelay += ($quickCrashCount - 1) * $QuickCrashBackoffSeconds
        }

        if ($MaxRestartDelaySeconds -gt 0) {
            $restartDelay = [Math]::Min($restartDelay, $MaxRestartDelaySeconds)
        }

        if ($startFailed) {
            Write-Warning ("[watchdog] Startup failed. Restart in {0}s. Close this window to stop auto-restart." -f $restartDelay)
        }
        else {
            Write-Warning ("[watchdog] Server exited after {0}s. Restart in {1}s. Close this window to stop auto-restart." -f $runtimeSeconds, $restartDelay)
        }

        Show-RecentCrashLog -Paths $logCandidates -TailLines $CrashLogTailLines

        if ($isQuickCrash) {
            Write-Warning ("[watchdog] Quick failure streak: {0}" -f $quickCrashCount)
        }

        if ($limitQuickCrashes -and $quickCrashCount -ge $MaxQuickCrashes) {
            Write-Warning ("[watchdog] Stopping auto-restart after {0} quick failures (< {1}s). Fix the crash, then relaunch once." -f $quickCrashCount, $QuickCrashThresholdSeconds)
            break
        }

        Start-Sleep -Seconds $restartDelay
    }
}
finally {
    if ($watchdogMutex) {
        try {
            $watchdogMutex.ReleaseMutex() | Out-Null
        }
        catch {
        }
        $watchdogMutex.Dispose()
    }
}
