param(
    [Parameter(Mandatory = $true)]
    [string]$Command,
    [string]$ServerHost = "127.0.0.1",
    [int]$Port = 28960,
    [string]$Password = "",
    [int]$TimeoutMs = 2500
)

$ErrorActionPreference = "Stop"

function Resolve-RconPassword {
    param(
        [string]$ExplicitPassword
    )

    if ($ExplicitPassword) {
        return $ExplicitPassword
    }

    $cfgCandidates = @(
        (Join-Path $PSScriptRoot "server_runtime.cfg"),
        (Join-Path $PSScriptRoot "q3config_server.cfg")
    )

    foreach ($cfgPath in $cfgCandidates) {
        if (-not (Test-Path -LiteralPath $cfgPath)) {
            continue
        }

        foreach ($line in Get-Content -LiteralPath $cfgPath) {
            if ($line -match '^\s*seta?\s+rcon_password\s+"?([^"\r\n]+)"?') {
                return $Matches[1]
            }
        }
    }

    throw "Unable to resolve an RCON password. Pass -Password or generate server_runtime.cfg first."
}

$resolvedPassword = Resolve-RconPassword -ExplicitPassword $Password
$encoding = [System.Text.Encoding]::GetEncoding(28591)
$payload = [byte[]](0xFF, 0xFF, 0xFF, 0xFF) + $encoding.GetBytes("rcon $resolvedPassword $Command")

$udp = [System.Net.Sockets.UdpClient]::new()
try {
    $udp.Client.ReceiveTimeout = $TimeoutMs
    $udp.Connect($ServerHost, $Port)
    [void]$udp.Send($payload, $payload.Length)

    $remote = [System.Net.IPEndPoint]::new([System.Net.IPAddress]::Any, 0)
    $responseBytes = $udp.Receive([ref]$remote)
    $responseText = $encoding.GetString($responseBytes)
    $responseText = $responseText -replace "^[\u00FF]+print\s*", ""
    $responseText.Trim()
}
finally {
    $udp.Dispose()
}
