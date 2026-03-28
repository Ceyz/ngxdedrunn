param(
    [string]$GameRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path,
    [string]$ConnectAddress = "127.0.0.1:28960",
    [string]$FsGame = "mods/ngx_deathrun",
    [string]$ProtocolVersion = "021",
    [switch]$NoConnect,
    [switch]$Windowed,
    [switch]$UseInstallClient,
    [switch]$LegacyMode
)

$ErrorActionPreference = "Stop"

$appDataClientExe = Join-Path $env:LOCALAPPDATA "CallofDuty4MW\\bin\\iw3mp.exe"
$installClientExe = Join-Path $GameRoot "iw3mp.exe"
$statePath = Join-Path $PSScriptRoot "client_debug_state.json"

$clientExe = $null
if (-not $UseInstallClient -and (Test-Path -LiteralPath $appDataClientExe)) {
    $clientExe = $appDataClientExe
}
elseif (Test-Path -LiteralPath $installClientExe) {
    $clientExe = $installClientExe
}

if (-not $clientExe) {
    throw "No usable client executable was found."
}

$usingAppDataClient = [string]::Equals(
    $clientExe,
    $appDataClientExe,
    [System.StringComparison]::OrdinalIgnoreCase
)

$clientArgs = @()

if ($LegacyMode) {
    $clientArgs += @(
        "+set", "legacymode", "1"
    )
}
elseif ($usingAppDataClient) {
    # Modern CoD4x client expects the versioned DLL folder name here.
    $clientArgs += @(
        "+set", "protocolversion", $ProtocolVersion,
        "+set", "fs_basepath", $GameRoot
    )
}

$clientArgs += @(
    "+set", "fs_game", $FsGame,
    "+set", "developer", "1",
    "+set", "developer_script", "1",
    "+set", "logfile", "2",
    "+set", "com_introPlayed", "1",
    "+set", "intro", "0"
)

if ($Windowed -or $usingAppDataClient) {
    $clientArgs += @(
        "+set", "r_fullscreen", "0"
    )
}

if (-not $NoConnect) {
    $clientArgs += @(
        "+connect", $ConnectAddress
    )
}

$workingDirectory = Split-Path -Path $clientExe -Parent
$clientProc = Start-Process -FilePath $clientExe -WorkingDirectory $workingDirectory -ArgumentList $clientArgs -PassThru

Start-Sleep -Seconds 8
$liveProc = Get-Process -Id $clientProc.Id -ErrorAction SilentlyContinue

$state = [pscustomobject]@{
    StartedAt = (Get-Date).ToString("s")
    ClientExe = $clientExe
    WorkingDirectory = $workingDirectory
    UsingAppDataClient = $usingAppDataClient
    ProtocolVersion = if ($LegacyMode) { "" } else { $ProtocolVersion }
    ConnectAddress = if ($NoConnect) { "" } else { $ConnectAddress }
    ProcessId = $clientProc.Id
    IsAlive = [bool]$liveProc
    MainWindowTitle = if ($liveProc) { $liveProc.MainWindowTitle } else { "" }
}

$state | ConvertTo-Json | Set-Content -LiteralPath $statePath -Encoding ASCII
$state
