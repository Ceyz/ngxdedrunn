$ErrorActionPreference = "Stop"

$statePath = Join-Path $PSScriptRoot "local_test_state.json"

if (-not (Test-Path -LiteralPath $statePath)) {
    Write-Host "No local test state file was found."
    return
}

$state = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
$pids = @()

if ($state.ClientPid -and $state.ClientPid -gt 0) {
    $pids += [int]$state.ClientPid
}

if ($state.ServerPid -and $state.ServerPid -gt 0) {
    $pids += [int]$state.ServerPid
}

foreach ($procId in ($pids | Select-Object -Unique)) {
    try {
        Stop-Process -Id $procId -Force -ErrorAction Stop
        Write-Host ("Stopped PID {0}" -f $procId)
    }
    catch {
        Write-Warning ("Unable to stop PID {0}: {1}" -f $procId, $_.Exception.Message)
    }
}

Remove-Item -LiteralPath $statePath -Force
Write-Host ("Removed {0}" -f $statePath)
