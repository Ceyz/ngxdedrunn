param(
    [int]$Port = 8000,
    [switch]$QuietPublicUrl,
    [switch]$QuietLocalUrl,
    [switch]$QuietPublicIp,
    [switch]$QuietLocalIp
)

$ErrorActionPreference = "Stop"

function Get-PreferredLocalIPv4 {
    $defaultRoutes = Get-NetRoute -AddressFamily IPv4 -DestinationPrefix "0.0.0.0/0" -ErrorAction SilentlyContinue |
        Where-Object { $_.NextHop -ne "0.0.0.0" } |
        Sort-Object RouteMetric, InterfaceMetric

    foreach ($route in $defaultRoutes) {
        $address = Get-NetIPAddress -AddressFamily IPv4 -InterfaceIndex $route.InterfaceIndex -ErrorAction SilentlyContinue |
            Where-Object {
                $_.IPAddress -notlike "169.254*" -and
                $_.IPAddress -ne "127.0.0.1"
            } |
            Sort-Object SkipAsSource |
            Select-Object -First 1

        if ($address) {
            return $address.IPAddress
        }
    }

    return $null
}

function Get-PublicIPv4 {
    $services = @(
        "https://api.ipify.org",
        "https://ifconfig.me/ip",
        "https://ipv4.icanhazip.com"
    )

    foreach ($service in $services) {
        try {
            $value = (& curl.exe -4 --silent --show-error --max-time 10 $service).Trim()
            if ($value -match "^\d{1,3}(\.\d{1,3}){3}$") {
                return $value
            }
        }
        catch {
        }
    }

    return $null
}

$localIp = Get-PreferredLocalIPv4
$publicIp = Get-PublicIPv4

if ($QuietPublicIp) {
    if ($publicIp) {
        Write-Output $publicIp
    }
    return
}

if ($QuietLocalIp) {
    if ($localIp) {
        Write-Output $localIp
    }
    return
}

if ($QuietPublicUrl) {
    if ($publicIp) {
        Write-Output ("http://{0}:{1}" -f $publicIp, $Port)
    }
    return
}

if ($QuietLocalUrl) {
    if ($localIp) {
        Write-Output ("http://{0}:{1}" -f $localIp, $Port)
    }
    return
}

if ($publicIp) {
    Write-Host ("FastDL Internet conseille : http://{0}:{1}" -f $publicIp, $Port)
}
else {
    Write-Warning "Impossible de detecter l'IP publique automatiquement."
}

if ($localIp) {
    Write-Host ("Test local / LAN : http://{0}:{1}" -f $localIp, $Port)
}

Write-Host "Pense a ouvrir/rediriger le port TCP 8000 sur ton routeur pour l'Internet."
