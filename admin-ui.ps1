param(
    [string]$GameRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path,
    [string]$ServerHost = "127.0.0.1",
    [int]$GamePort = 28960,
    [string]$RconPassword = "codex_rcon",
    [int]$ListenPort = 8765,
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"
$usermapsRoot = Join-Path $GameRoot "usermaps"

if (-not (Test-Path -LiteralPath $usermapsRoot)) {
    throw "usermaps was not found at $usermapsRoot"
}

function Write-AsciiLine {
    param(
        [System.IO.StreamWriter]$Writer,
        [string]$Text
    )

    $Writer.Write($Text + "`r`n")
}

function Send-BytesResponse {
    param(
        [System.IO.Stream]$Stream,
        [int]$StatusCode,
        [string]$StatusText,
        [string]$ContentType,
        [byte[]]$BodyBytes,
        [bool]$IncludeBody
    )

    $writer = [System.IO.StreamWriter]::new($Stream, [Text.Encoding]::ASCII, 8192, $true)
    Write-AsciiLine -Writer $writer -Text ("HTTP/1.1 {0} {1}" -f $StatusCode, $StatusText)
    Write-AsciiLine -Writer $writer -Text ("Content-Type: {0}" -f $ContentType)
    Write-AsciiLine -Writer $writer -Text ("Content-Length: {0}" -f $BodyBytes.Length)
    Write-AsciiLine -Writer $writer -Text "Cache-Control: no-store"
    Write-AsciiLine -Writer $writer -Text "Connection: close"
    Write-AsciiLine -Writer $writer -Text ""
    $writer.Flush()

    if ($IncludeBody -and $BodyBytes.Length -gt 0) {
        $Stream.Write($BodyBytes, 0, $BodyBytes.Length)
        $Stream.Flush()
    }
}

function Send-TextResponse {
    param(
        [System.IO.Stream]$Stream,
        [int]$StatusCode,
        [string]$StatusText,
        [string]$Body,
        [string]$ContentType = "text/plain; charset=utf-8",
        [bool]$IncludeBody = $true
    )

    $bytes = [Text.Encoding]::UTF8.GetBytes($Body)
    Send-BytesResponse -Stream $Stream -StatusCode $StatusCode -StatusText $StatusText -ContentType $ContentType -BodyBytes $bytes -IncludeBody $IncludeBody
}

function Send-JsonResponse {
    param(
        [System.IO.Stream]$Stream,
        [int]$StatusCode,
        [string]$StatusText,
        [object]$Payload,
        [bool]$IncludeBody = $true
    )

    $body = $Payload | ConvertTo-Json -Depth 6
    Send-TextResponse -Stream $Stream -StatusCode $StatusCode -StatusText $StatusText -Body $body -ContentType "application/json; charset=utf-8" -IncludeBody $IncludeBody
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

function Get-PrettyMapName {
    param([string]$MapName)

    $label = $MapName -replace "^(mp_deathrun_|mp_dr_)", ""
    $label = $label -replace "_", " "
    $label = [Globalization.CultureInfo]::InvariantCulture.TextInfo.ToTitleCase($label)

    if ([string]::IsNullOrWhiteSpace($label)) {
        return $MapName
    }

    return $label
}

function Get-InstalledDeathrunMaps {
    $mapDirectories = Get-ChildItem -LiteralPath $usermapsRoot -Directory |
        ForEach-Object {
            $mapName = Get-MapBaseName -DirectoryPath $_.FullName

            [pscustomobject]@{
                FolderName = $_.Name
                FullName = $_.FullName
                MapName = $mapName
            }
        }

    return $mapDirectories |
        Where-Object { $_.MapName -match "^(mp_deathrun_|mp_dr_)" } |
        Group-Object MapName |
        ForEach-Object {
            $selected = $_.Group |
                Sort-Object @{ Expression = { $_.FolderName -ne $_.MapName } }, FolderName |
                Select-Object -First 1

            [pscustomobject]@{
                MapName = $selected.MapName
                FolderName = $selected.FolderName
                PrettyName = Get-PrettyMapName -MapName $selected.MapName
            }
        } |
        Sort-Object MapName
}

function Get-QueryParameters {
    param([string]$RawTarget)

    $query = @{}
    $parts = $RawTarget -split "\?", 2

    if ($parts.Count -lt 2 -or [string]::IsNullOrWhiteSpace($parts[1])) {
        return $query
    }

    foreach ($pair in ($parts[1] -split "&")) {
        if ([string]::IsNullOrWhiteSpace($pair)) {
            continue
        }

        $nameValue = $pair -split "=", 2
        $name = [Uri]::UnescapeDataString($nameValue[0].Replace("+", " "))
        $value = if ($nameValue.Count -gt 1) {
            [Uri]::UnescapeDataString($nameValue[1].Replace("+", " "))
        }
        else {
            ""
        }

        $query[$name] = $value
    }

    return $query
}

function Send-RconCommand {
    param(
        [string]$Command
    )

    $udpClient = [System.Net.Sockets.UdpClient]::new()
    $udpClient.Client.ReceiveTimeout = 2000

    try {
        $udpClient.Connect($ServerHost, $GamePort)

        $prefix = [byte[]](255, 255, 255, 255)
        $commandBytes = [Text.Encoding]::ASCII.GetBytes(("rcon {0} {1}" -f $RconPassword, $Command))
        $packet = New-Object byte[] ($prefix.Length + $commandBytes.Length)

        [Array]::Copy($prefix, 0, $packet, 0, $prefix.Length)
        [Array]::Copy($commandBytes, 0, $packet, $prefix.Length, $commandBytes.Length)
        [void]$udpClient.Send($packet, $packet.Length)

        $remoteEndPoint = [System.Net.IPEndPoint]::new([System.Net.IPAddress]::Any, 0)

        try {
            $responseBytes = $udpClient.Receive([ref]$remoteEndPoint)
            $response = [Text.Encoding]::ASCII.GetString($responseBytes)
            $response = $response -replace "^[\xFF]+", ""
            $response = $response -replace "[^\x09\x0A\x0D\x20-\x7E]", ""

            if ([string]::IsNullOrWhiteSpace($response)) {
                return "Commande envoyee."
            }

            return $response.Trim()
        }
        catch [System.Net.Sockets.SocketException] {
            return "Commande envoyee. Aucune reponse recue du serveur."
        }
    }
    finally {
        $udpClient.Dispose()
    }
}

function New-MapCardMarkup {
    param([pscustomobject]$Map)

    return @"
<button class="map-card" type="button" data-map="$($Map.MapName.ToLowerInvariant())" data-label="$($Map.PrettyName.ToLowerInvariant())" onclick="loadMap('$($Map.MapName)')">
  <span class="map-title">$($Map.PrettyName)</span>
  <span class="map-code">$($Map.MapName)</span>
  <span class="map-folder">Dossier: $($Map.FolderName)</span>
</button>
"@
}

function New-IndexPage {
    param([object[]]$Maps)

    $cards = New-Object System.Text.StringBuilder

    foreach ($map in $Maps) {
        [void]$cards.AppendLine((New-MapCardMarkup -Map $map))
    }

    return @"
<!doctype html>
<html lang="fr">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>NGX Deathrun Admin</title>
  <style>
    :root {
      --bg: #0b0f17;
      --panel: rgba(14, 22, 35, 0.84);
      --panel-strong: rgba(18, 28, 44, 0.96);
      --border: rgba(130, 177, 255, 0.22);
      --text: #eef3ff;
      --muted: #9fb2d2;
      --accent: #7bdff6;
      --accent-2: #ffd166;
      --good: #94f7a1;
      --bad: #ff8f8f;
      --shadow: 0 24px 60px rgba(0, 0, 0, 0.35);
    }

    * { box-sizing: border-box; }

    body {
      margin: 0;
      min-height: 100vh;
      color: var(--text);
      font-family: "Segoe UI Variable", "Trebuchet MS", sans-serif;
      background:
        radial-gradient(circle at top left, rgba(123, 223, 246, 0.18), transparent 30%),
        radial-gradient(circle at top right, rgba(255, 209, 102, 0.16), transparent 24%),
        linear-gradient(160deg, #05070b 0%, #101829 60%, #07111d 100%);
    }

    .shell {
      width: min(1120px, calc(100% - 32px));
      margin: 24px auto;
      padding: 24px;
      border: 1px solid var(--border);
      border-radius: 24px;
      background: var(--panel);
      box-shadow: var(--shadow);
      backdrop-filter: blur(14px);
    }

    .hero {
      display: grid;
      gap: 12px;
      margin-bottom: 18px;
    }

    .eyebrow {
      font-size: 12px;
      letter-spacing: 0.22em;
      text-transform: uppercase;
      color: var(--accent);
    }

    h1 {
      margin: 0;
      font-size: clamp(28px, 4vw, 46px);
      line-height: 1;
    }

    .meta {
      display: flex;
      flex-wrap: wrap;
      gap: 10px;
      color: var(--muted);
      font-size: 14px;
    }

    .pill {
      padding: 8px 12px;
      border-radius: 999px;
      background: rgba(255, 255, 255, 0.04);
      border: 1px solid rgba(255, 255, 255, 0.08);
    }

    .toolbar {
      display: grid;
      grid-template-columns: minmax(0, 1fr) auto auto;
      gap: 12px;
      margin: 18px 0;
    }

    .search {
      width: 100%;
      border: 1px solid rgba(255, 255, 255, 0.12);
      border-radius: 14px;
      padding: 14px 16px;
      font-size: 16px;
      color: var(--text);
      background: rgba(7, 12, 22, 0.7);
      outline: none;
    }

    .action {
      border: 0;
      border-radius: 14px;
      padding: 0 18px;
      font-size: 14px;
      font-weight: 700;
      color: #081019;
      background: linear-gradient(135deg, var(--accent), #b9fbc0);
      cursor: pointer;
    }

    .action.secondary {
      color: var(--text);
      background: rgba(255, 255, 255, 0.06);
      border: 1px solid rgba(255, 255, 255, 0.1);
    }

    .status {
      min-height: 50px;
      margin-bottom: 18px;
      padding: 14px 16px;
      border-radius: 16px;
      border: 1px solid rgba(255, 255, 255, 0.08);
      background: var(--panel-strong);
      color: var(--muted);
      white-space: pre-wrap;
    }

    .status.good {
      border-color: rgba(148, 247, 161, 0.3);
      color: var(--good);
    }

    .status.bad {
      border-color: rgba(255, 143, 143, 0.3);
      color: var(--bad);
    }

    .grid {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(220px, 1fr));
      gap: 12px;
    }

    .map-card {
      display: grid;
      gap: 6px;
      width: 100%;
      text-align: left;
      padding: 16px;
      border: 1px solid rgba(255, 255, 255, 0.09);
      border-radius: 18px;
      background:
        linear-gradient(140deg, rgba(255, 255, 255, 0.05), rgba(255, 255, 255, 0.02)),
        rgba(9, 16, 28, 0.78);
      color: var(--text);
      cursor: pointer;
      transition: transform 120ms ease, border-color 120ms ease, background 120ms ease;
    }

    .map-card:hover {
      transform: translateY(-2px);
      border-color: rgba(123, 223, 246, 0.35);
      background:
        linear-gradient(140deg, rgba(123, 223, 246, 0.12), rgba(255, 209, 102, 0.08)),
        rgba(9, 16, 28, 0.88);
    }

    .map-title {
      font-size: 17px;
      font-weight: 700;
    }

    .map-code,
    .map-folder,
    .hint {
      color: var(--muted);
      font-family: Consolas, "Courier New", monospace;
      font-size: 12px;
    }

    .footer {
      margin-top: 18px;
      color: var(--muted);
      font-size: 13px;
    }

    @media (max-width: 760px) {
      .toolbar {
        grid-template-columns: 1fr;
      }
    }
  </style>
</head>
<body>
  <main class="shell">
    <section class="hero">
      <div class="eyebrow">NGX Deathrun Admin</div>
      <h1>Charge n'importe quelle map installee</h1>
      <div class="meta">
        <div class="pill">$($Maps.Count) maps detectees</div>
        <div class="pill">RCON vers ${ServerHost}:$GamePort</div>
        <div class="pill">UI locale sur 127.0.0.1:$ListenPort</div>
      </div>
    </section>

    <section class="toolbar">
      <input id="search" class="search" type="search" placeholder="Filtrer par nom de map ou code interne...">
      <button class="action secondary" type="button" onclick="window.location.reload()">Rafraichir</button>
      <button class="action" type="button" onclick="checkStatus()">Tester le RCON</button>
    </section>

    <section id="status" class="status">Pret. Clique sur une map pour envoyer `map &lt;nom&gt;` au serveur.</section>

    <section id="grid" class="grid">
$($cards.ToString())
    </section>

    <section class="footer">
      <div class="hint">Cette UI ne depend pas de la rotation des 20 maps. Elle liste toutes les maps valides trouvees dans `usermaps`.</div>
    </section>
  </main>

  <script>
    const search = document.getElementById('search');
    const statusBox = document.getElementById('status');
    const cards = Array.from(document.querySelectorAll('.map-card'));

    function setStatus(text, tone) {
      statusBox.textContent = text;
      statusBox.className = 'status' + (tone ? ' ' + tone : '');
    }

    function applyFilter() {
      const needle = search.value.trim().toLowerCase();
      let visible = 0;

      for (const card of cards) {
        const haystack = card.dataset.map + ' ' + card.dataset.label;
        const show = needle === '' || haystack.includes(needle);
        card.style.display = show ? '' : 'none';
        if (show) visible += 1;
      }

      if (needle && visible === 0) {
        setStatus('Aucune map ne correspond a ce filtre.', 'bad');
      } else if (!statusBox.dataset.locked) {
        setStatus('Pret. Clique sur une map pour envoyer `map <nom>` au serveur.', '');
      }
    }

    async function callApi(url, okMessage) {
      statusBox.dataset.locked = '1';
      setStatus('Envoi de la commande...', '');

      try {
        const response = await fetch(url, { cache: 'no-store' });
        const payload = await response.json();

        if (!response.ok || !payload.ok) {
          throw new Error(payload.error || payload.response || 'Commande refusee');
        }

        setStatus(okMessage + '\\n\\n' + payload.response, 'good');
      } catch (error) {
        setStatus(error.message, 'bad');
      } finally {
        delete statusBox.dataset.locked;
      }
    }

    function loadMap(mapName) {
      callApi('/load?map=' + encodeURIComponent(mapName), 'Map demandee: ' + mapName);
    }

    function checkStatus() {
      callApi('/status', 'Test RCON termine.');
    }

    search.addEventListener('input', applyFilter);
  </script>
</body>
</html>
"@
}

$maps = Get-InstalledDeathrunMaps

if ($maps.Count -eq 0) {
    throw "No usable deathrun maps were found in $usermapsRoot"
}

if ($DryRun) {
    Write-Host ("Installed maps: {0}" -f $maps.Count)
    Write-Host ("RCON target: {0}:{1}" -f $ServerHost, $GamePort)
    Write-Host ("Admin UI: http://127.0.0.1:{0}/" -f $ListenPort)
    return
}

$listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, $ListenPort)
$listener.Server.NoDelay = $true
$listener.Start()

Write-Host ("Admin UI listening on http://127.0.0.1:{0}/" -f $ListenPort)
Write-Host ("Controlling server at {0}:{1}" -f $ServerHost, $GamePort)
Write-Host "Leave this window open while you use the admin UI."

while ($true) {
    $client = $listener.AcceptTcpClient()

    try {
        $stream = $client.GetStream()
        $reader = [System.IO.StreamReader]::new($stream, [Text.Encoding]::ASCII, $false, 8192, $true)
        $requestLine = $reader.ReadLine()

        if ([string]::IsNullOrWhiteSpace($requestLine)) {
            continue
        }

        while ($true) {
            $headerLine = $reader.ReadLine()
            if ([string]::IsNullOrEmpty($headerLine)) {
                break
            }
        }

        $parts = $requestLine.Split(" ")
        if ($parts.Count -lt 2) {
            Send-TextResponse -Stream $stream -StatusCode 400 -StatusText "Bad Request" -Body "Malformed request"
            continue
        }

        $method = $parts[0].ToUpperInvariant()
        $rawTarget = $parts[1]
        $path = ($rawTarget -split "\?", 2)[0]
        $includeBody = $method -eq "GET"

        if ($method -notin @("GET", "HEAD")) {
            Send-TextResponse -Stream $stream -StatusCode 405 -StatusText "Method Not Allowed" -Body "GET and HEAD only" -IncludeBody $includeBody
            continue
        }

        switch ($path) {
            "/" {
                $maps = Get-InstalledDeathrunMaps
                $html = New-IndexPage -Maps $maps
                Send-TextResponse -Stream $stream -StatusCode 200 -StatusText "OK" -Body $html -ContentType "text/html; charset=utf-8" -IncludeBody $includeBody
            }
            "/load" {
                $maps = Get-InstalledDeathrunMaps
                $query = Get-QueryParameters -RawTarget $rawTarget
                $requestedMap = $query["map"]

                if ([string]::IsNullOrWhiteSpace($requestedMap)) {
                    Send-JsonResponse -Stream $stream -StatusCode 400 -StatusText "Bad Request" -Payload @{
                        ok = $false
                        error = "Parametre map manquant."
                    } -IncludeBody $includeBody
                    continue
                }

                $selectedMap = $maps | Where-Object { $_.MapName -eq $requestedMap } | Select-Object -First 1
                if (-not $selectedMap) {
                    Send-JsonResponse -Stream $stream -StatusCode 404 -StatusText "Not Found" -Payload @{
                        ok = $false
                        error = "Map inconnue ou non installee: $requestedMap"
                    } -IncludeBody $includeBody
                    continue
                }

                try {
                    $response = Send-RconCommand -Command ("map {0}" -f $selectedMap.MapName)

                    Send-JsonResponse -Stream $stream -StatusCode 200 -StatusText "OK" -Payload @{
                        ok = $true
                        map = $selectedMap.MapName
                        response = $response
                    } -IncludeBody $includeBody

                    Write-Host ("[{0}] map {1}" -f (Get-Date -Format "HH:mm:ss"), $selectedMap.MapName)
                }
                catch {
                    Send-JsonResponse -Stream $stream -StatusCode 500 -StatusText "Internal Server Error" -Payload @{
                        ok = $false
                        error = $_.Exception.Message
                    } -IncludeBody $includeBody
                }
            }
            "/status" {
                try {
                    $response = Send-RconCommand -Command "status"

                    Send-JsonResponse -Stream $stream -StatusCode 200 -StatusText "OK" -Payload @{
                        ok = $true
                        response = $response
                    } -IncludeBody $includeBody
                }
                catch {
                    Send-JsonResponse -Stream $stream -StatusCode 500 -StatusText "Internal Server Error" -Payload @{
                        ok = $false
                        error = $_.Exception.Message
                    } -IncludeBody $includeBody
                }
            }
            default {
                Send-TextResponse -Stream $stream -StatusCode 404 -StatusText "Not Found" -Body "Not found" -IncludeBody $includeBody
            }
        }
    }
    catch {
        Write-Warning $_.Exception.Message
    }
    finally {
        $client.Close()
    }
}
