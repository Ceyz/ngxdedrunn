param(
    [int]$GamePort = 28961,
    [int]$HttpPort = 8000
)

$ErrorActionPreference = "Stop"

New-NetFirewallRule -DisplayName "CoD4 NGX Deathrun UDP $GamePort" -Direction Inbound -Action Allow -Protocol UDP -LocalPort $GamePort -Profile Any -ErrorAction SilentlyContinue | Out-Null
New-NetFirewallRule -DisplayName "CoD4 NGX Deathrun TCP $HttpPort" -Direction Inbound -Action Allow -Protocol TCP -LocalPort $HttpPort -Profile Any -ErrorAction SilentlyContinue | Out-Null

Write-Host "Firewall rules added or already present."
Write-Host "Router port forwarding still has to be configured manually:"
Write-Host ("- UDP {0} -> your PC" -f $GamePort)
Write-Host ("- TCP {0} -> your PC" -f $HttpPort)
