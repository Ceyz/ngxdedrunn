param(
    [string]$ServerHost = "127.0.0.1",
    [int]$Port = 28960,
    [string]$Password = "",
    [int]$FirstIndex = 1970,
    [int]$LastIndex = 2001
)

$ErrorActionPreference = "Stop"

$invokeRconPath = Join-Path $PSScriptRoot "invoke-cod4-rcon.ps1"
if (-not (Test-Path -LiteralPath $invokeRconPath)) {
    throw "Missing helper script: $invokeRconPath"
}

$status = & $invokeRconPath -ServerHost $ServerHost -Port $Port -Password $Password -Command "status"
$menus = @()

for ($index = $FirstIndex; $index -le $LastIndex; $index++) {
    $raw = & $invokeRconPath -ServerHost $ServerHost -Port $Port -Password $Password -Command ("showconfigstring {0}" -f $index)
    $menuName = ""

    foreach ($line in ($raw -split "`r?`n")) {
        if ($line -match '^\s*(?:Configstring\s+)?(\d+)\s*:\s*(.*)$') {
            $menuName = $Matches[2].Trim()
            break
        }
        if ($line -match '^\s*CS len is \d+\s+CS is:\s*(.*)$') {
            $menuName = $Matches[1].Trim()
            break
        }
    }

    if ($menuName) {
        $menus += [pscustomobject]@{
            Index = $index
            Menu = $menuName
        }
    }
}

[pscustomobject]@{
    QueriedAt = (Get-Date).ToString("s")
    Host = $ServerHost
    Port = $Port
    Status = $status
    Menus = $menus
}
