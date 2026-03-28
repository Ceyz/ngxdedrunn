param(
    [string]$GameRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path,
    [int]$GamePort = 28960,
    [int]$ServerWaitSeconds = 6,
    [switch]$NoClient,
    [switch]$WindowedClient
)

$ErrorActionPreference = "Stop"

$serverExeCandidates = @(
    (Join-Path $GameRoot "cod4x18_dedrun.exe"),
    (Join-Path $GameRoot "iw3mp.exe")
)

$serverExe = $serverExeCandidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
$appDataClientExe = Join-Path $env:LOCALAPPDATA "CallofDuty4MW\\bin\\iw3mp.exe"
$clientExeCandidates = @(
    $appDataClientExe,
    (Join-Path $GameRoot "iw3mp.exe")
)
$clientExe = $clientExeCandidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
$statePath = Join-Path $PSScriptRoot "local_test_state.json"
$xassetNum = "weapons=200 xmodel=1600 xanim=3200 material=3200 image=3200 fx=600"

if (-not $serverExe) {
    throw "No usable local server executable was found in $GameRoot"
}

if (-not $NoClient -and -not (Test-Path -LiteralPath $clientExe)) {
    throw "iw3mp.exe was not found at $clientExe"
}

& (Join-Path $PSScriptRoot "start-server.ps1") -GameRoot $GameRoot -ServerName "NGX Deathrun Local Test" -LanMode -DryRun

$serverArgs = @(
    "+set", "dedicated", "2",
    "+set", "fs_game", "mods/ngx_deathrun",
    "+set", "net_ip", "127.0.0.1",
    "+set", "net_port", "$GamePort",
    "+set", "developer", "1",
    "+set", "developer_script", "1",
    "+set", "logfile", "2",
    "+set", "r_xassetnum", $xassetNum,
    "+exec", "server_runtime.cfg"
)

$serverProc = Start-Process -FilePath $serverExe -WorkingDirectory $GameRoot -ArgumentList $serverArgs -PassThru
Write-Host ("Local test server started with PID {0} using {1}" -f $serverProc.Id, $serverExe)

Start-Sleep -Seconds $ServerWaitSeconds

$clientProc = $null

if (-not $NoClient) {
    $clientArgs = @(
        "+set", "fs_game", "mods/ngx_deathrun",
        "+set", "developer", "1",
        "+set", "developer_script", "1",
        "+set", "logfile", "2",
        "+set", "com_introPlayed", "1",
        "+set", "intro", "0"
    )

    if ([string]::Equals($clientExe, $appDataClientExe, [System.StringComparison]::OrdinalIgnoreCase)) {
        $clientArgs = @(
            "+set", "protocolversion", "021",
            "+set", "fs_basepath", $GameRoot
        ) + $clientArgs
    }

    if ($WindowedClient -or [string]::Equals($clientExe, $appDataClientExe, [System.StringComparison]::OrdinalIgnoreCase)) {
        $clientArgs += @(
            "+set", "r_fullscreen", "0"
        )
    }

    $clientArgs += @(
        "+connect", ("127.0.0.1:{0}" -f $GamePort)
    )

    $clientWorkingDirectory = Split-Path -Path $clientExe -Parent
    $clientProc = Start-Process -FilePath $clientExe -WorkingDirectory $clientWorkingDirectory -ArgumentList $clientArgs -PassThru
    Write-Host ("Local test client started with PID {0}" -f $clientProc.Id)
}

$state = [pscustomobject]@{
    StartedAt = (Get-Date).ToString("s")
    ServerExe = $serverExe
    ClientExe = if ($clientProc) { $clientExe } else { "" }
    GamePort = $GamePort
    ServerPid = $serverProc.Id
    ClientPid = if ($clientProc) { $clientProc.Id } else { 0 }
}

$state | ConvertTo-Json | Set-Content -LiteralPath $statePath -Encoding ASCII

Write-Host ("State file written to {0}" -f $statePath)
Write-Host "Use arreter-test-local.ps1 to stop the local test processes."
