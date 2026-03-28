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
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"
$serverExeCandidates = @(
    (Join-Path $GameRoot "cod4x18_dedrun.exe"),
    (Join-Path $GameRoot "iw3mp.exe")
)
$gameExe = $serverExeCandidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
$usermapsRoot = Join-Path $GameRoot "usermaps"
$runtimeCfgPath = Join-Path $PSScriptRoot "server_runtime.cfg"
$xassetNum = "weapons=200 xmodel=1600 xanim=3200 material=3200 image=3200 fx=600"
$rotationListPath = Join-Path $PSScriptRoot "server_rotation.txt"
$rotationAllListPath = Join-Path $PSScriptRoot "server_rotation_all.txt"
$rotationCursorPath = Join-Path $PSScriptRoot "rotation_cursor.txt"
$connectInfoPath = Join-Path $PSScriptRoot "server_connect.txt"

if (-not (Test-Path -LiteralPath $gameExe)) {
    throw "No usable server executable was found in $GameRoot"
}

if (-not (Test-Path -LiteralPath $usermapsRoot)) {
    throw "usermaps was not found at $usermapsRoot"
}

function Escape-CvarValue {
    param([string]$Value)

    return ($Value -replace '"', "'")
}

function Escape-GscString {
    param([string]$Value)

    return (($Value -replace '\\', '\\\\') -replace '"', '\"')
}

function Get-DetectedConnectIp {
    param([ValidateSet("Public", "Local")] [string]$Kind)

    $detectScriptPath = Join-Path $PSScriptRoot "detect-fastdl-url.ps1"
    if (-not (Test-Path -LiteralPath $detectScriptPath)) {
        return $null
    }

    $switchName = if ($Kind -eq "Public") { "-QuietPublicIp" } else { "-QuietLocalIp" }

    try {
        $value = (& powershell -NoLogo -ExecutionPolicy Bypass -File $detectScriptPath $switchName 2>$null | Select-Object -First 1).Trim()
        if ([string]::IsNullOrWhiteSpace($value)) {
            return $null
        }
        return $value
    }
    catch {
        return $null
    }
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

function Test-UdpPortBound {
    param([int]$Port)

    try {
        return [bool](Get-NetUDPEndpoint -ErrorAction Stop | Where-Object { $_.LocalPort -eq $Port } | Select-Object -First 1)
    }
    catch {
        return $false
    }
}

function Test-ServerStatusQuery {
    param([int]$Port)

    $encoding = [System.Text.Encoding]::GetEncoding(28591)
    $payload = [byte[]](0xFF, 0xFF, 0xFF, 0xFF) + $encoding.GetBytes("getstatus")
    $udp = [System.Net.Sockets.UdpClient]::new()

    try {
        $udp.Client.ReceiveTimeout = 2000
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

function Get-LogTail {
    param(
        [string[]]$Paths,
        [int]$Tail = 40
    )

    $lines = New-Object "System.Collections.Generic.List[string]"

    foreach ($path in $Paths) {
        if (-not (Test-Path -LiteralPath $path)) {
            continue
        }

        $lines.Add(("--- {0} ---" -f $path))

        try {
            foreach ($line in (Get-Content -LiteralPath $path -Tail $Tail -ErrorAction Stop)) {
                $lines.Add($line)
            }
        }
        catch {
            $lines.Add(("[log read failed] {0}" -f $_.Exception.Message))
        }
    }

    return $lines
}

$serverProcessName = [System.IO.Path]::GetFileNameWithoutExtension($gameExe)
$portOccupant = Get-PortOccupant -Port $GamePort
if ($portOccupant) {
    if ($portOccupant.ProcessName -ieq $serverProcessName) {
        Write-Host ("Stopping existing server process PID {0} bound to UDP {1} before restart..." -f $portOccupant.ProcessId, $portOccupant.Port)
        Stop-Process -Id $portOccupant.ProcessId -Force -ErrorAction Stop
        Start-Sleep -Seconds 1
        $portOccupant = Get-PortOccupant -Port $GamePort
    }
}

if ($portOccupant) {
    throw ("UDP port {0} is already in use by PID {1} ({2}). Close the running CoD4 client/server on that port, or launch the client with a different net_port." -f $portOccupant.Port, $portOccupant.ProcessId, $portOccupant.ProcessName)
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

function Get-ValidatedMapNames {
    param([string]$Path)

    if (-not (Test-Path -LiteralPath $Path)) {
        return @()
    }

    return @(Get-Content -LiteralPath $Path -ErrorAction SilentlyContinue |
        ForEach-Object { $_.Trim() } |
        Where-Object { $_ -match "^(mp_deathrun_|mp_dr_|mp_vc_|mp_pxg_|mp_cm_)" } |
        Select-Object -Unique)
}

function Get-SrScriptedMapNames {
    param([string]$ModRoot)

    $mapsRoot = Join-Path $ModRoot "maps\mp"

    if (-not (Test-Path -LiteralPath $mapsRoot)) {
        return @()
    }

    return @(Get-ChildItem -LiteralPath $mapsRoot -File -Filter *.gsc -ErrorAction SilentlyContinue |
        ForEach-Object { $_.BaseName.Trim() } |
        Where-Object { $_ -match "^(mp_deathrun_|mp_dr_|mp_vc_|mp_pxg_|mp_cm_)" } |
        Select-Object -Unique |
        Sort-Object)
}

function Get-PrettyMapName {
    param([string]$MapName)

    $label = $MapName -replace "^(mp_deathrun_|mp_dr_|mp_vc_|mp_pxg_|mp_cm_)", ""
    $label = $label -replace "_", " "
    $label = [Globalization.CultureInfo]::InvariantCulture.TextInfo.ToTitleCase($label)

    if ([string]::IsNullOrWhiteSpace($label)) {
        return $MapName
    }

    return $label
}

function Get-KnownBadMapNames {
    return @()
}

function Ensure-NgxAdminConfig {
    param([string]$ConfigPath)

    if (Test-Path -LiteralPath $ConfigPath) {
        return
    }

    $configLines = @(
        "// Persistent settings for the NGX in-game admin map menu.",
        "// For public servers, set ngx_admin_first_is_host to 0 and fill ngx_admin_guids explicitly.",
        'set ngx_admin_menu "1"',
        'set ngx_admin_first_is_host "1"',
        'set ngx_admin_guids ""',
        'set ngx_admin_bind_key "p"',
        'set ngx_admin_bind_persist "1"'
    )

    [IO.File]::WriteAllLines($ConfigPath, $configLines, [Text.Encoding]::ASCII)
}

function Write-InGameAdminMapScript {
    param(
        [string]$GameRoot,
        [string]$ModRoot,
        [object[]]$Maps
    )

    $scriptTargets = @(
        (Join-Path $GameRoot "scripts\mp\ngx_admin_generated.gsc"),
        (Join-Path $ModRoot "scripts\mp\ngx_admin_generated.gsc")
    ) | Select-Object -Unique

    $scriptLines = New-Object "System.Collections.Generic.List[string]"
    $scriptLines.Add("get_maps()")
    $scriptLines.Add("{")
    $scriptLines.Add("    maps = [];")

    foreach ($map in $Maps) {
        $scriptLines.Add("    entry = spawnstruct();")
        $scriptLines.Add(('    entry.name = "{0}";' -f (Escape-GscString $map.MapName)))
        $scriptLines.Add(('    entry.label = "{0}";' -f (Escape-GscString (Get-PrettyMapName -MapName $map.MapName))))
        $scriptLines.Add("    maps[maps.size] = entry;")
    }

    $scriptLines.Add("")
    $scriptLines.Add("    return maps;")
    $scriptLines.Add("}")

    foreach ($scriptTarget in $scriptTargets) {
        New-Item -ItemType Directory -Force -Path (Split-Path -Path $scriptTarget -Parent) | Out-Null
        [IO.File]::WriteAllLines($scriptTarget, [string[]]$scriptLines, [Text.Encoding]::ASCII)
    }
}

function Write-InGameAdminMenuFile {
    param(
        [string]$GameRoot,
        [string]$ModRoot,
        [object[]]$Maps,
        [int]$PageSize = 24
    )

    $menuTargets = @(
        (Join-Path $GameRoot "ui_mp\scriptmenus\ngx_admin_mapmenu.menu"),
        (Join-Path $ModRoot "ui_mp\scriptmenus\ngx_admin_mapmenu.menu")
    ) | Select-Object -Unique
    $pageCount = [Math]::Max(1, [int][Math]::Ceiling($Maps.Count / [double]$PageSize))

    $lines = New-Object "System.Collections.Generic.List[string]"
    $lines.Add("// Generated by start-server.ps1")
    $lines.Add('#include "ui/menudef.h"')
    $lines.Add("")
    $lines.Add("{")

    $lines.Add("    menuDef")
    $lines.Add("    {")
    $lines.Add('        name "ngx_admin_main"')
    $lines.Add("        rect 0 0 640 480")
    $lines.Add("        fullScreen 0")
    $lines.Add("        blurworld 4")
    $lines.Add("        focusColor 1 1 1 1")
    $lines.Add("        onOpen")
    $lines.Add("        {")
    $lines.Add('            setDvar cl_bypassMouseInput "1";')
    $lines.Add('            scriptMenuResponse "open";')
    $lines.Add("        }")
    $lines.Add("        onClose")
    $lines.Add("        {")
    $lines.Add('            setDvar cl_bypassMouseInput "0";')
    $lines.Add('            scriptMenuResponse "close";')
    $lines.Add("        }")
    $lines.Add("        onESC")
    $lines.Add("        {")
    $lines.Add("            close self;")
    $lines.Add("        }")
    $lines.Add("")
    $lines.Add("        itemDef")
    $lines.Add("        {")
    $lines.Add('            name "main_bg"')
    $lines.Add("            rect 0 0 640 480 0 0")
    $lines.Add("            style 3")
    $lines.Add("            visible 1")
    $lines.Add("            type 0")
    $lines.Add('            background "bg_scriptmenu"')
    $lines.Add("            decoration")
    $lines.Add("        }")
    $lines.Add("        itemDef")
    $lines.Add("        {")
    $lines.Add('            name "main_panel"')
    $lines.Add("            rect 92 48 456 392 0 0")
    $lines.Add("            style 3")
    $lines.Add("            visible 1")
    $lines.Add("            type 0")
    $lines.Add('            background "white"')
    $lines.Add("            backcolor 0.05 0.08 0.13 0.94")
    $lines.Add("            border 1")
    $lines.Add("            bordersize 1")
    $lines.Add("            bordercolor 0.28 0.62 1 0.45")
    $lines.Add("            decoration")
    $lines.Add("        }")
    $lines.Add("        itemDef")
    $lines.Add("        {")
    $lines.Add('            name "main_title"')
    $lines.Add("            rect 124 90 392 24 0 0")
    $lines.Add("            visible 1")
    $lines.Add("            textfont UI_FONT_BIG")
    $lines.Add("            textscale 0.32")
    $lines.Add("            forecolor 0.95 0.98 1 1")
    $lines.Add("            textalign ITEM_ALIGN_LEFT")
    $lines.Add("            textalignx 0")
    $lines.Add("            textaligny 18")
    $lines.Add('            text "NGX Admin Home"')
    $lines.Add("            decoration")
    $lines.Add("        }")
    $lines.Add("        itemDef")
    $lines.Add("        {")
    $lines.Add('            name "main_subtitle"')
    $lines.Add("            rect 124 122 392 18 0 0")
    $lines.Add("            visible 1")
    $lines.Add("            textfont UI_FONT_SMALL")
    $lines.Add("            textscale 0.24")
    $lines.Add("            forecolor 0.57 0.83 1 1")
    $lines.Add("            textalign ITEM_ALIGN_LEFT")
    $lines.Add("            textalignx 0")
    $lines.Add("            textaligny 14")
    $lines.Add(('            text "{0}"' -f (Escape-GscString ("{0} SR maps ready - {1} pages in Change Map" -f $Maps.Count, $pageCount))))
    $lines.Add("            decoration")
    $lines.Add("        }")
    $lines.Add("        itemDef")
    $lines.Add("        {")
    $lines.Add('            name "main_maps"')
    $lines.Add("            rect 124 168 392 36 0 0")
    $lines.Add("            visible 1")
    $lines.Add("            style 3")
    $lines.Add("            type ITEM_TYPE_BUTTON")
    $lines.Add('            background "buttonback"')
    $lines.Add("            forecolor 0.95 0.98 1 1")
    $lines.Add("            backcolor 0.14 0.18 0.28 0.96")
    $lines.Add("            border 1")
    $lines.Add("            bordersize 1")
    $lines.Add("            bordercolor 0.28 0.62 1 0.45")
    $lines.Add('            text "Change Map"')
    $lines.Add("            textfont UI_FONT_SMALL")
    $lines.Add("            textscale 0.28")
    $lines.Add("            textstyle ITEM_TEXTSTYLE_SHADOWED")
    $lines.Add("            textalign ITEM_ALIGN_CENTER")
    $lines.Add("            textalignx 196")
    $lines.Add("            textaligny 24")
    $lines.Add("            action")
    $lines.Add("            {")
    $lines.Add('                open ngx_admin_page_0; close self;')
    $lines.Add("            }")
    $lines.Add("        }")
    $lines.Add("        itemDef")
    $lines.Add("        {")
    $lines.Add('            name "main_restart"')
    $lines.Add("            rect 124 218 392 36 0 0")
    $lines.Add("            visible 1")
    $lines.Add("            style 3")
    $lines.Add("            type ITEM_TYPE_BUTTON")
    $lines.Add('            background "buttonback"')
    $lines.Add("            forecolor 0.95 0.98 1 1")
    $lines.Add("            backcolor 0.16 0.23 0.16 0.96")
    $lines.Add("            border 1")
    $lines.Add("            bordersize 1")
    $lines.Add("            bordercolor 0.36 0.82 0.46 0.45")
    $lines.Add('            text "Restart Current Map"')
    $lines.Add("            textfont UI_FONT_SMALL")
    $lines.Add("            textscale 0.28")
    $lines.Add("            textstyle ITEM_TEXTSTYLE_SHADOWED")
    $lines.Add("            textalign ITEM_ALIGN_CENTER")
    $lines.Add("            textalignx 196")
    $lines.Add("            textaligny 24")
    $lines.Add("            action")
    $lines.Add("            {")
    $lines.Add('                exec "say !restart"; close self;')
    $lines.Add("            }")
    $lines.Add("        }")
    $lines.Add("        itemDef")
    $lines.Add("        {")
    $lines.Add('            name "main_fall_damage"')
    $lines.Add("            rect 124 268 392 36 0 0")
    $lines.Add("            visible 1")
    $lines.Add("            style 3")
    $lines.Add("            type ITEM_TYPE_BUTTON")
    $lines.Add('            background "buttonback"')
    $lines.Add("            forecolor 0.95 0.98 1 1")
    $lines.Add("            backcolor 0.23 0.17 0.08 0.96")
    $lines.Add("            border 1")
    $lines.Add("            bordersize 1")
    $lines.Add("            bordercolor 0.96 0.72 0.26 0.45")
    $lines.Add('            text "Toggle Fall Damage"')
    $lines.Add("            textfont UI_FONT_SMALL")
    $lines.Add("            textscale 0.28")
    $lines.Add("            textstyle ITEM_TEXTSTYLE_SHADOWED")
    $lines.Add("            textalign ITEM_ALIGN_CENTER")
    $lines.Add("            textalignx 196")
    $lines.Add("            textaligny 24")
    $lines.Add("            action")
    $lines.Add("            {")
    $lines.Add('                exec "say !falldamage"; close self;')
    $lines.Add("            }")
    $lines.Add("        }")
    $lines.Add("        itemDef")
    $lines.Add("        {")
    $lines.Add('            name "main_respawn"')
    $lines.Add("            rect 124 318 392 36 0 0")
    $lines.Add("            visible 1")
    $lines.Add("            style 3")
    $lines.Add("            type ITEM_TYPE_BUTTON")
    $lines.Add('            background "buttonback"')
    $lines.Add("            forecolor 0.95 0.98 1 1")
    $lines.Add("            backcolor 0.10 0.20 0.28 0.96")
    $lines.Add("            border 1")
    $lines.Add("            bordersize 1")
    $lines.Add("            bordercolor 0.22 0.70 0.92 0.45")
    $lines.Add('            text "Respawn Yourself"')
    $lines.Add("            textfont UI_FONT_SMALL")
    $lines.Add("            textscale 0.28")
    $lines.Add("            textstyle ITEM_TEXTSTYLE_SHADOWED")
    $lines.Add("            textalign ITEM_ALIGN_CENTER")
    $lines.Add("            textalignx 196")
    $lines.Add("            textaligny 24")
    $lines.Add("            action")
    $lines.Add("            {")
    $lines.Add('                exec "say !respawnme"; close self;')
    $lines.Add("            }")
    $lines.Add("        }")
    $lines.Add("        itemDef")
    $lines.Add("        {")
    $lines.Add('            name "main_close"')
    $lines.Add("            rect 124 368 392 36 0 0")
    $lines.Add("            visible 1")
    $lines.Add("            style 3")
    $lines.Add("            type ITEM_TYPE_BUTTON")
    $lines.Add('            background "buttonback"')
    $lines.Add("            forecolor 1 0.94 0.94 1")
    $lines.Add("            backcolor 0.27 0.11 0.11 0.96")
    $lines.Add("            border 1")
    $lines.Add("            bordersize 1")
    $lines.Add("            bordercolor 0.96 0.34 0.34 0.45")
    $lines.Add('            text "Close"')
    $lines.Add("            textfont UI_FONT_SMALL")
    $lines.Add("            textscale 0.28")
    $lines.Add("            textstyle ITEM_TEXTSTYLE_SHADOWED")
    $lines.Add("            textalign ITEM_ALIGN_CENTER")
    $lines.Add("            textalignx 196")
    $lines.Add("            textaligny 24")
    $lines.Add("            action")
    $lines.Add("            {")
    $lines.Add('                scriptMenuResponse "close";close self;')
    $lines.Add("            }")
    $lines.Add("        }")
    $lines.Add("        itemDef")
    $lines.Add("        {")
    $lines.Add('            name "main_help"')
    $lines.Add("            rect 124 414 392 24 0 0")
    $lines.Add("            visible 1")
    $lines.Add("            textfont UI_FONT_SMALL")
    $lines.Add("            textscale 0.22")
    $lines.Add("            forecolor 0.80 0.86 0.95 1")
    $lines.Add("            textalign ITEM_ALIGN_LEFT")
    $lines.Add("            textalignx 0")
    $lines.Add("            textaligny 12")
    $lines.Add('            text "Change Map opens the SR-only browser. Restart reloads this map. Respawn revives you. Chat still works with !map <name>."')
    $lines.Add("            decoration")
    $lines.Add("        }")
    $lines.Add("    }")
    $lines.Add("")

    for ($page = 0; $page -lt $pageCount; $page++) {
        $pageMaps = $Maps | Select-Object -Skip ($page * $PageSize) -First $PageSize

        $lines.Add("    menuDef")
        $lines.Add("    {")
        $lines.Add(('        name "ngx_admin_page_{0}"' -f $page))
        $lines.Add("        rect 0 0 640 480")
        $lines.Add("        fullScreen 0")
        $lines.Add("        blurworld 4")
        $lines.Add("        focusColor 1 1 1 1")
        $lines.Add("        onOpen")
        $lines.Add("        {")
        $lines.Add('            setDvar cl_bypassMouseInput "1";')
        $lines.Add("        }")
        $lines.Add("        onClose")
        $lines.Add("        {")
        $lines.Add('            setDvar cl_bypassMouseInput "0";')
        $lines.Add("        }")
        $lines.Add("        onESC")
        $lines.Add("        {")
        $lines.Add("            close self;")
        $lines.Add("        }")
        $lines.Add("")
        $lines.Add("        itemDef")
        $lines.Add("        {")
        $lines.Add(('            name "page_{0}_bg"' -f $page))
        $lines.Add("            rect 0 0 640 480 0 0")
        $lines.Add("            style 3")
        $lines.Add("            visible 1")
        $lines.Add("            type 0")
        $lines.Add('            background "bg_scriptmenu"')
        $lines.Add("            decoration")
        $lines.Add("        }")
        $lines.Add("        itemDef")
        $lines.Add("        {")
        $lines.Add(('            name "page_{0}_panel"' -f $page))
        $lines.Add("            rect 64 28 512 424 0 0")
        $lines.Add("            style 3")
        $lines.Add("            visible 1")
        $lines.Add("            type 0")
        $lines.Add('            background "white"')
        $lines.Add("            backcolor 0.05 0.08 0.13 0.94")
        $lines.Add("            border 1")
        $lines.Add("            bordersize 1")
        $lines.Add("            bordercolor 0.28 0.62 1 0.45")
        $lines.Add("            decoration")
        $lines.Add("        }")
        $lines.Add("        itemDef")
        $lines.Add("        {")
        $lines.Add(('            name "page_{0}_title"' -f $page))
        $lines.Add("            rect 88 52 464 24 0 0")
        $lines.Add("            visible 1")
        $lines.Add("            textfont UI_FONT_BIG")
        $lines.Add("            textscale 0.32")
        $lines.Add("            forecolor 0.95 0.98 1 1")
        $lines.Add("            textalign ITEM_ALIGN_LEFT")
        $lines.Add("            textalignx 0")
        $lines.Add("            textaligny 18")
        $lines.Add('            text "NGX Admin Map Loader"')
        $lines.Add("            decoration")
        $lines.Add("        }")
        $lines.Add("        itemDef")
        $lines.Add("        {")
        $lines.Add(('            name "page_{0}_subtitle"' -f $page))
        $lines.Add("            rect 88 82 464 18 0 0")
        $lines.Add("            visible 1")
        $lines.Add("            textfont UI_FONT_SMALL")
        $lines.Add("            textscale 0.24")
        $lines.Add("            forecolor 0.57 0.83 1 1")
        $lines.Add("            textalign ITEM_ALIGN_LEFT")
        $lines.Add("            textalignx 0")
        $lines.Add("            textaligny 14")
        $lines.Add(('            text "{0}"' -f (Escape-GscString ("Page {0}/{1} - {2} installed maps" -f ($page + 1), $pageCount, $Maps.Count))))
        $lines.Add("            decoration")
        $lines.Add("        }")

        for ($slot = 0; $slot -lt $pageMaps.Count; $slot++) {
            $map = $pageMaps[$slot]
            $column = [Math]::Floor($slot / 8)
            $row = $slot % 8
            $buttonX = 92 + ($column * 152)
            $buttonY = 114 + ($row * 32)
            $prettyName = Get-PrettyMapName -MapName $map.MapName

            $lines.Add("        itemDef")
            $lines.Add("        {")
            $lines.Add(('            name "page_{0}_map_{1}"' -f $page, $slot))
            $lines.Add(('            rect {0} {1} 140 28 0 0' -f $buttonX, $buttonY))
            $lines.Add("            visible 1")
            $lines.Add("            style 3")
            $lines.Add("            type ITEM_TYPE_BUTTON")
            $lines.Add('            background "buttonback"')
            $lines.Add("            forecolor 0.95 0.98 1 1")
            $lines.Add("            backcolor 0.14 0.18 0.28 0.96")
            $lines.Add("            border 1")
            $lines.Add("            bordersize 1")
            $lines.Add("            bordercolor 0.28 0.62 1 0.45")
            $lines.Add(('            text "{0}"' -f (Escape-GscString $prettyName)))
            $lines.Add("            textfont UI_FONT_SMALL")
            $lines.Add("            textscale 0.22")
            $lines.Add("            textstyle ITEM_TEXTSTYLE_SHADOWED")
            $lines.Add("            textalign ITEM_ALIGN_LEFT")
            $lines.Add("            textalignx 8")
            $lines.Add("            textaligny 18")
            $lines.Add("            action")
            $lines.Add("            {")
            $lines.Add(('                exec "say !map {0}"; close self;' -f (Escape-GscString $map.MapName)))
            $lines.Add("            }")
            $lines.Add("        }")
        }

        if ($page -gt 0) {
            $lines.Add("        itemDef")
            $lines.Add("        {")
            $lines.Add(('            name "page_{0}_prev"' -f $page))
            $lines.Add("            rect 92 388 126 28 0 0")
            $lines.Add("            visible 1")
            $lines.Add("            style 3")
            $lines.Add("            type ITEM_TYPE_BUTTON")
            $lines.Add('            background "buttonback"')
            $lines.Add("            forecolor 0.95 0.98 1 1")
            $lines.Add("            backcolor 0.12 0.18 0.28 0.96")
            $lines.Add("            border 1")
            $lines.Add("            bordersize 1")
            $lines.Add("            bordercolor 0.28 0.62 1 0.45")
            $lines.Add('            text "< Prev Page"')
            $lines.Add("            textfont UI_FONT_SMALL")
            $lines.Add("            textscale 0.24")
            $lines.Add("            textstyle ITEM_TEXTSTYLE_SHADOWED")
            $lines.Add("            textalign ITEM_ALIGN_CENTER")
            $lines.Add("            textalignx 63")
            $lines.Add("            textaligny 18")
            $lines.Add("            action")
            $lines.Add("            {")
            $lines.Add(('                open ngx_admin_page_{0}; close self;' -f ($page - 1)))
            $lines.Add("            }")
            $lines.Add("        }")
        }

        if ($page -lt ($pageCount - 1)) {
            $lines.Add("        itemDef")
            $lines.Add("        {")
            $lines.Add(('            name "page_{0}_next"' -f $page))
            $lines.Add("            rect 258 388 126 28 0 0")
            $lines.Add("            visible 1")
            $lines.Add("            style 3")
            $lines.Add("            type ITEM_TYPE_BUTTON")
            $lines.Add('            background "buttonback"')
            $lines.Add("            forecolor 0.95 0.98 1 1")
            $lines.Add("            backcolor 0.12 0.18 0.28 0.96")
            $lines.Add("            border 1")
            $lines.Add("            bordersize 1")
            $lines.Add("            bordercolor 0.28 0.62 1 0.45")
            $lines.Add('            text "Next Page >"')
            $lines.Add("            textfont UI_FONT_SMALL")
            $lines.Add("            textscale 0.24")
            $lines.Add("            textstyle ITEM_TEXTSTYLE_SHADOWED")
            $lines.Add("            textalign ITEM_ALIGN_CENTER")
            $lines.Add("            textalignx 63")
            $lines.Add("            textaligny 18")
            $lines.Add("            action")
            $lines.Add("            {")
            $lines.Add(('                open ngx_admin_page_{0}; close self;' -f ($page + 1)))
            $lines.Add("            }")
            $lines.Add("        }")
        }

        $lines.Add("        itemDef")
        $lines.Add("        {")
        $lines.Add(('            name "page_{0}_home"' -f $page))
        $lines.Add("            rect 424 388 124 28 0 0")
        $lines.Add("            visible 1")
        $lines.Add("            style 3")
        $lines.Add("            type ITEM_TYPE_BUTTON")
        $lines.Add('            background "buttonback"')
        $lines.Add("            forecolor 0.95 0.98 1 1")
        $lines.Add("            backcolor 0.14 0.18 0.28 0.96")
        $lines.Add("            border 1")
        $lines.Add("            bordersize 1")
        $lines.Add("            bordercolor 0.28 0.62 1 0.45")
        $lines.Add('            text "Admin Home"')
        $lines.Add("            textfont UI_FONT_SMALL")
        $lines.Add("            textscale 0.24")
        $lines.Add("            textstyle ITEM_TEXTSTYLE_SHADOWED")
        $lines.Add("            textalign ITEM_ALIGN_CENTER")
        $lines.Add("            textalignx 62")
        $lines.Add("            textaligny 18")
        $lines.Add("            action")
        $lines.Add("            {")
        $lines.Add('                open ngx_admin_main; close self;')
        $lines.Add("            }")
        $lines.Add("        }")
        $lines.Add("        itemDef")
        $lines.Add("        {")
        $lines.Add(('            name "page_{0}_help"' -f $page))
        $lines.Add("            rect 92 424 456 16 0 0")
        $lines.Add("            visible 1")
        $lines.Add("            textfont UI_FONT_SMALL")
        $lines.Add("            textscale 0.22")
        $lines.Add("            forecolor 0.80 0.86 0.95 1")
        $lines.Add("            textalign ITEM_ALIGN_LEFT")
        $lines.Add("            textalignx 0")
        $lines.Add("            textaligny 13")
        $lines.Add('            text "Pick a map to run !map automatically. Prev/Next changes page. Home returns to admin actions."')
        $lines.Add("            decoration")
        $lines.Add("        }")
        $lines.Add("    }")
        $lines.Add("")
    }

    $lines.Add("}")

    $pageStartIndex = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -eq '        name "ngx_admin_page_0"') {
            $pageStartIndex = $i - 2
            break
        }
    }

    $homeLines = New-Object "System.Collections.Generic.List[string]"
    $pageLines = New-Object "System.Collections.Generic.List[string]"

    if ($pageStartIndex -gt 0) {
        for ($i = 0; $i -lt $pageStartIndex; $i++) {
            $homeLines.Add($lines[$i])
        }
        $homeLines.Add("}")

        for ($i = 0; $i -lt 4; $i++) {
            $pageLines.Add($lines[$i])
        }
        for ($i = $pageStartIndex; $i -lt $lines.Count; $i++) {
            $pageLines.Add($lines[$i])
        }
    }
    else {
        foreach ($line in $lines) {
            $homeLines.Add($line)
            $pageLines.Add($line)
        }
    }

    foreach ($menuTarget in $menuTargets) {
        $menuDir = Split-Path -Path $menuTarget -Parent
        New-Item -ItemType Directory -Force -Path $menuDir | Out-Null
        [IO.File]::WriteAllLines($menuTarget, [string[]]$pageLines, [Text.Encoding]::ASCII)

        $namedTargets = New-Object "System.Collections.Generic.List[string]"
        $namedTargets.Add((Join-Path $menuDir "ngx_admin_main.menu"))
        $namedTargets.Add((Join-Path $menuDir "ngx_admin_mai.menu"))
        $namedTargets.Add((Join-Path $menuDir "main\\ngx_admn.menu"))

        foreach ($namedTarget in $namedTargets) {
            $namedLines = $homeLines
            $leafName = (Split-Path -Path $namedTarget -Leaf)

            if ($leafName -ieq "ngx_admn.menu" -or $leafName -ieq "ngx_admin_mai.menu") {
                $namedLines = New-Object "System.Collections.Generic.List[string]"

                foreach ($line in $homeLines) {
                    if ($line -eq '        name "ngx_admin_main"') {
                        if ($leafName -ieq "ngx_admn.menu") {
                            $namedLines.Add('        name "main/ngx_admn"')
                        }
                        else {
                            $namedLines.Add('        name "ngx_admin_mai"')
                        }
                    }
                    elseif ($line -eq '                open ngx_admin_main; close self;') {
                        if ($leafName -ieq "ngx_admn.menu") {
                            $namedLines.Add('                open main/ngx_admn; close self;')
                        }
                        else {
                            $namedLines.Add('                open ngx_admin_mai; close self;')
                        }
                    }
                    else {
                        $namedLines.Add($line)
                    }
                }
            }

            [IO.File]::WriteAllLines($namedTarget, [string[]]$namedLines, [Text.Encoding]::ASCII)
        }

        Get-ChildItem -Path $menuDir -Filter "ngx_admin_page_*.menu" -ErrorAction SilentlyContinue | Remove-Item -Force
    }
}

function Get-ChunkedRotationSlice {
    param(
        [object[]]$Maps,
        [int]$MaxMaps,
        [string]$CursorPath,
        [switch]$ResetCursor,
        [switch]$PersistCursor
    )

    if ($Maps.Count -le $MaxMaps) {
        return [pscustomobject]@{
            RotationMaps = $Maps
            StartIndex = 0
            NextIndex = 0
        }
    }

    if ($ResetCursor -and (Test-Path -LiteralPath $CursorPath)) {
        Remove-Item -LiteralPath $CursorPath -Force
    }

    $startIndex = 0

    if (Test-Path -LiteralPath $CursorPath) {
        $rawValue = (Get-Content -LiteralPath $CursorPath -Raw).Trim()
        $parsedValue = 0

        if ([int]::TryParse($rawValue, [ref]$parsedValue)) {
            $startIndex = $parsedValue
        }
    }

    $startIndex = $startIndex % $Maps.Count

    $rotationMaps = New-Object "System.Collections.Generic.List[object]"

    for ($offset = 0; $offset -lt $MaxMaps; $offset++) {
        $mapIndex = ($startIndex + $offset) % $Maps.Count
        $rotationMaps.Add($Maps[$mapIndex])
    }

    $nextIndex = ($startIndex + $MaxMaps) % $Maps.Count

    if ($PersistCursor) {
        Set-Content -LiteralPath $CursorPath -Value "$nextIndex" -Encoding ASCII
    }

    return [pscustomobject]@{
        RotationMaps = [object[]]$rotationMaps
        StartIndex = $startIndex
        NextIndex = $nextIndex
    }
}

function Ensure-CanonicalMapFolder {
    param(
        [string]$FolderPath,
        [string]$MapName
    )

    if ([string]::IsNullOrWhiteSpace($MapName)) {
        return $FolderPath
    }

    $currentName = Split-Path -Path $FolderPath -Leaf
    if ($currentName -eq $MapName) {
        return $FolderPath
    }

    $canonicalPath = Join-Path $usermapsRoot $MapName

    if (-not (Test-Path -LiteralPath $canonicalPath)) {
        New-Item -ItemType Directory -Force -Path $canonicalPath | Out-Null
        Copy-Item -Path (Join-Path $FolderPath "*") -Destination $canonicalPath -Recurse -Force
        Write-Host ("Normalized map folder: {0} -> {1}" -f $currentName, $MapName)
    }

    return $canonicalPath
}

$mapDirectories = @(Get-ChildItem -LiteralPath $usermapsRoot -Directory |
    ForEach-Object {
        $mapName = Get-MapBaseName -DirectoryPath $_.FullName
        $canonicalPath = Ensure-CanonicalMapFolder -FolderPath $_.FullName -MapName $mapName

        [pscustomobject]@{
            FolderName = Split-Path -Path $canonicalPath -Leaf
            FullName = $canonicalPath
            MapName = $mapName
        }
    })

$installedMaps = @($mapDirectories |
    Where-Object { $_.MapName -match "^(mp_deathrun_|mp_dr_|mp_vc_|mp_pxg_|mp_cm_)" } |
    Group-Object MapName |
    ForEach-Object {
        $_.Group |
            Sort-Object @{ Expression = { $_.FolderName -ne $_.MapName } }, FolderName |
            Select-Object -First 1
    } |
    Sort-Object MapName)

$blockedMapNames = Get-KnownBadMapNames
$blockedMapLookup = New-Object "System.Collections.Generic.HashSet[string]" ([StringComparer]::InvariantCultureIgnoreCase)
foreach ($blockedMapName in $blockedMapNames) {
    [void]$blockedMapLookup.Add($blockedMapName)
}

$blockedInstalledMaps = @($installedMaps | Where-Object { $blockedMapLookup.Contains($_.MapName) })
if ($blockedInstalledMaps.Count -gt 0) {
    Write-Warning ("Temporarily excluding unstable maps from admin menu and rotation: {0}" -f (($blockedInstalledMaps | ForEach-Object MapName) -join ", "))
}

$installedMaps = @($installedMaps | Where-Object { -not $blockedMapLookup.Contains($_.MapName) })

$incompleteMaps = @($mapDirectories |
    Where-Object {
        $_.FolderName -match "^(mp_deathrun_|mp_dr_|mp_vc_|mp_pxg_|mp_cm_)" -and
        [string]::IsNullOrWhiteSpace($_.MapName)
    } |
    Sort-Object FolderName)

if ($installedMaps.Count -eq 0) {
    throw "No usable deathrun maps were found in $usermapsRoot"
}

$validatedMapNames = Get-ValidatedMapNames -Path $ValidatedMapsPath
$scriptedMapNames = Get-SrScriptedMapNames -ModRoot $PSScriptRoot
$playableMaps = $installedMaps
$validatedMapsUsed = $false

$scriptedMapLookup = New-Object "System.Collections.Generic.HashSet[string]" ([StringComparer]::InvariantCultureIgnoreCase)
foreach ($scriptedMapName in $scriptedMapNames) {
    [void]$scriptedMapLookup.Add($scriptedMapName)
}

$adminMenuMaps = @($mapDirectories |
    Where-Object {
        -not [string]::IsNullOrWhiteSpace($_.MapName) -and
        $scriptedMapLookup.Contains($_.MapName)
    } |
    Group-Object MapName |
    ForEach-Object {
        $_.Group |
            Sort-Object @{ Expression = { $_.FolderName -ne $_.MapName } }, FolderName |
            Select-Object -First 1
    } |
    Sort-Object MapName)

if ($adminMenuMaps.Count -eq 0) {
    $adminMenuMaps = $installedMaps
}

if ($UseValidatedMaps -or $validatedMapNames.Count -gt 0) {
    if ($validatedMapNames.Count -eq 0) {
        Write-Warning ("Validated map list was requested but {0} is missing or empty. Falling back to all installed maps." -f $ValidatedMapsPath)
    }
    else {
        $validatedLookup = New-Object "System.Collections.Generic.HashSet[string]" ([StringComparer]::InvariantCultureIgnoreCase)

        foreach ($mapName in $validatedMapNames) {
            [void]$validatedLookup.Add($mapName)
        }

        $validatedMaps = @(
            foreach ($validatedMapName in $validatedMapNames) {
                $installedMaps | Where-Object { $_.MapName -ieq $validatedMapName } | Select-Object -First 1
            }
        ) | Where-Object { $_ }

        if ($validatedMaps.Count -gt 0) {
            $playableMaps = $validatedMaps
            $validatedMapsUsed = $true
        }
        else {
            Write-Warning ("Validated map list at {0} did not match any currently installed maps. Falling back to all installed maps." -f $ValidatedMapsPath)
        }
    }
}

$adminMenuMaps = $playableMaps

$ngxAdminConfigPath = Join-Path $PSScriptRoot "ngx_admin.cfg"
Ensure-NgxAdminConfig -ConfigPath $ngxAdminConfigPath
Write-InGameAdminMapScript -GameRoot $GameRoot -ModRoot $PSScriptRoot -Maps $adminMenuMaps
Write-InGameAdminMenuFile -GameRoot $GameRoot -ModRoot $PSScriptRoot -Maps $adminMenuMaps

if ($ResetRotationCursor -and (Test-Path -LiteralPath $rotationCursorPath)) {
    Remove-Item -LiteralPath $rotationCursorPath -Force
}

if ($playableMaps.Count -le $MaxRotationMaps) {
    $rotationMaps = $playableMaps
    $rotationStartIndex = 0
    $rotationNextIndex = 0
}
else {
    if ($RotationMode -eq "Random") {
        $rotationMaps = $playableMaps | Get-Random -Count $MaxRotationMaps | Sort-Object MapName
        $rotationStartIndex = -1
        $rotationNextIndex = -1
    }
    else {
        $rotationChunk = Get-ChunkedRotationSlice -Maps $playableMaps -MaxMaps $MaxRotationMaps -CursorPath $rotationCursorPath -PersistCursor:(-not $DryRun)
        $rotationMaps = $rotationChunk.RotationMaps
        $rotationStartIndex = $rotationChunk.StartIndex
        $rotationNextIndex = $rotationChunk.NextIndex
    }
}

$preferredBootMaps = @(
    "mp_deathrun_electory",
    "mp_deathrun_clockwork"
)

$bootMapEntry = $null
foreach ($preferredBootMap in $preferredBootMaps) {
    $bootMapEntry = $playableMaps | Where-Object { $_.MapName -ieq $preferredBootMap } | Select-Object -First 1
    if ($bootMapEntry) {
        break
    }
}

if (-not $bootMapEntry) {
    $bootMapEntry = $rotationMaps[0]
}

$rotationMaps = @($bootMapEntry) + @($rotationMaps | Where-Object { $_.MapName -ine $bootMapEntry.MapName })
$rotationMaps = @($rotationMaps | Select-Object -First $MaxRotationMaps)
$rotationString = ($rotationMaps | ForEach-Object { "gametype deathrun map {0}" -f $_.MapName }) -join " "
$bootMap = $bootMapEntry.MapName
$fastDlEnabled = -not $LanMode -and -not [string]::IsNullOrWhiteSpace($FastDlBaseUrl)

$cfgLines = New-Object "System.Collections.Generic.List[string]"
$cfgLines.Add(('set sv_hostname "{0}"' -f (Escape-CvarValue $ServerName)))
$cfgLines.Add(('set rcon_password "{0}"' -f (Escape-CvarValue $RconPassword)))
$cfgLines.Add('set g_gametype "deathrun"')
$cfgLines.Add('set sv_maxclients "18"')
$cfgLines.Add('set g_password ""')
$cfgLines.Add('set sv_privateClients "0"')
$cfgLines.Add('set sv_privatePassword ""')
$cfgLines.Add('set sv_pure "0"')
$cfgLines.Add('set sv_allowDownload "1"')
$cfgLines.Add(('set sv_wwwDownload "{0}"' -f ($(if ($fastDlEnabled) { "1" } else { "0" }))))
$cfgLines.Add('set sv_wwwDlDisconnected "0"')
$cfgLines.Add(('set sv_wwwBaseURL "{0}"' -f (Escape-CvarValue $FastDlBaseUrl)))
$cfgLines.Add('set sv_punkbuster "0"')
$cfgLines.Add('set sv_voice "1"')
$cfgLines.Add('set g_allowvote "1"')
$cfgLines.Add('set scr_team_fftype "0"')
$cfgLines.Add('set scr_teambalance "0"')
$cfgLines.Add('set scr_hardcore "0"')
$cfgLines.Add('set scr_player_forcerespawn "0"')
$cfgLines.Add('set scr_deathrun_timelimit "5"')
$cfgLines.Add('set scr_deathrun_scorelimit "10"')
$cfgLines.Add('set scr_deathrun_roundlimit "0"')
$cfgLines.Add('set scr_deathrun_numlives "1"')
$cfgLines.Add('set sv_timeout "180"')
$cfgLines.Add('set sv_reconnectlimit "3"')
$cfgLines.Add('set sv_floodprotect "4"')
$cfgLines.Add('set logfile "2"')
$cfgLines.Add('set sv_mapRotationCurrent ""')
$cfgLines.Add(('set sv_mapRotation "{0}"' -f $rotationString))
$modCfgPath = Join-Path $PSScriptRoot 'mod.cfg'
if (Test-Path $modCfgPath) {
    $cfgLines.Add('exec mod.cfg')
}
$deathrunCfgPath = Join-Path $PSScriptRoot 'deathrun.cfg'
if (Test-Path $deathrunCfgPath) {
    $cfgLines.Add('exec deathrun.cfg')
}
$cfgLines.Add('exec ngx_admin.cfg')
$cfgLines.Add('set sv_mapRotationCurrent ""')
$cfgLines.Add(('set sv_mapRotation "{0}"' -f $rotationString))
$cfgLines.Add(('map "{0}"' -f $bootMap))

[IO.File]::WriteAllLines($runtimeCfgPath, [string[]]$cfgLines, [Text.Encoding]::ASCII)
[IO.File]::WriteAllLines($rotationListPath, ($rotationMaps | ForEach-Object { $_.MapName }), [Text.Encoding]::ASCII)
[IO.File]::WriteAllLines($rotationAllListPath, ($playableMaps | ForEach-Object { $_.MapName }), [Text.Encoding]::ASCII)

$publicConnectIp = Get-DetectedConnectIp -Kind Public
$localConnectIp = Get-DetectedConnectIp -Kind Local
$publicConnectPort = $(if ($AdvertisedPublicPort -gt 0) { $AdvertisedPublicPort } else { $GamePort })

$connectInfoLines = New-Object "System.Collections.Generic.List[string]"
$connectInfoLines.Add(("Generated: {0}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss")))
$connectInfoLines.Add(("Server name: {0}" -f $ServerName))
$connectInfoLines.Add(("Server executable: {0}" -f (Split-Path -Path $gameExe -Leaf)))
$connectInfoLines.Add(("Game port: {0}" -f $GamePort))
$connectInfoLines.Add(("FastDL: {0}" -f $(if ([string]::IsNullOrWhiteSpace($FastDlBaseUrl)) { "(disabled)" } else { $FastDlBaseUrl })))

if ($publicConnectIp) {
    $connectInfoLines.Add(("Internet connect: /connect {0}:{1}" -f $publicConnectIp, $publicConnectPort))
}
else {
    $connectInfoLines.Add("Internet connect: (public IP not detected)")
}

if ($localConnectIp) {
    $connectInfoLines.Add(("LAN connect: /connect {0}:{1}" -f $localConnectIp, $GamePort))
}

$connectInfoLines.Add("Same PC note: from this machine, prefer the LAN/local address instead of the public IP.")

[IO.File]::WriteAllLines($connectInfoPath, [string[]]$connectInfoLines, [Text.Encoding]::ASCII)

Write-Host ("Runtime cfg written to {0}" -f $runtimeCfgPath)
Write-Host ("Connect info written to {0}" -f $connectInfoPath)
Write-Host ("Installed maps: {0}" -f $installedMaps.Count)
Write-Host ("Admin menu maps this launch: {0}" -f $adminMenuMaps.Count)
Write-Host ("Playable maps this launch: {0}" -f $playableMaps.Count)
if ($validatedMapsUsed) {
    Write-Host ("Validated map list: {0}" -f $ValidatedMapsPath)
}
Write-Host ("Rotation size this launch: {0}" -f $rotationMaps.Count)
Write-Host ("Boot map this launch: {0}" -f $bootMap)
Write-Host ("Rotation mode: {0}" -f $RotationMode)

if ($publicConnectIp) {
    Write-Host ("Internet connect: /connect {0}:{1}" -f $publicConnectIp, $publicConnectPort)
}
else {
    Write-Warning "Public connect IP could not be detected automatically."
}

if ($localConnectIp) {
    Write-Host ("LAN connect: /connect {0}:{1}" -f $localConnectIp, $GamePort)
}

if ($RotationMode -eq "Chunked" -and $playableMaps.Count -gt $MaxRotationMaps) {
    Write-Host ("Rotation chunk start index: {0}" -f $rotationStartIndex)
    Write-Host ("Rotation cursor saved for next launch: {0}" -f $rotationNextIndex)
}

if ($incompleteMaps.Count -gt 0) {
    Write-Warning ("Incomplete maps skipped: {0}" -f (($incompleteMaps | ForEach-Object { $_.FolderName }) -join ", "))
}

if ($playableMaps.Count -gt $MaxRotationMaps) {
    if ($RotationMode -eq "Random") {
        Write-Host "A random subset is rotated per launch to keep CoD4's map rotation string manageable."
    }
    else {
        Write-Host "A deterministic chunk of the full map catalog is rotated this launch."
        Write-Host "Each new launch advances the chunk so the whole catalog is surfaced over time."
    }

    Write-Host "Use the server console command: map <mapname> if you want to force a specific validated map."
    Write-Host "Admin chat commands remain available; allowed admin players now get P rebound to say !adminmenu on connect."
    Write-Host "You can also launch lancer-admin-ui.bat to pick any validated map from a local admin page."
}

Write-Host ("In-game admin config: {0}" -f $ngxAdminConfigPath)

$arguments = @(
    "+set", "developer_script", "1",
    "+set", "developer", "1",
    "+set", "dedicated", "2",
    "+set", "fs_game", "mods/ngx_deathrun",
    "+set", "net_port", "$GamePort",
    "+set", "r_xassetnum", $xassetNum,
    "+exec", "server_runtime.cfg"
)

Write-Host ("Launch args: {0}" -f ($arguments -join " "))
Write-Host ("Server executable: {0}" -f $gameExe)

if ($DryRun) {
    return
}

$qconsolePath = Join-Path $GameRoot "main\qconsole.log"
$modConsolePath = Join-Path $PSScriptRoot "console_mp.log"
$process = Start-Process -FilePath $gameExe -WorkingDirectory $GameRoot -ArgumentList $arguments -PassThru

Write-Host ("Server process started with PID {0}" -f $process.Id)

$portDeadline = (Get-Date).AddSeconds(10)
$portBound = $false
$statusReady = $false

while ((Get-Date) -lt $portDeadline) {
    if ($process.HasExited) {
        break
    }

    if (Test-UdpPortBound -Port $GamePort) {
        $portBound = $true
        break
    }

    Start-Sleep -Milliseconds 500
}

if ($process.HasExited) {
    Write-Warning "The dedicated server exited during startup."

    $launchLog = Get-LogTail -Paths @($qconsolePath, $modConsolePath)
    if ($launchLog.Count -gt 0) {
        Write-Host ""
        Write-Host "Recent startup log output:"
        $launchLog | ForEach-Object { Write-Host $_ }
    }

    throw "The dedicated server crashed during startup."
}

if ($portBound) {
    $statusDeadline = (Get-Date).AddSeconds(40)

    while ((Get-Date) -lt $statusDeadline) {
        if ($process.HasExited) {
            break
        }

        if (Test-ServerStatusQuery -Port $GamePort) {
            $statusReady = $true
            break
        }

        Start-Sleep -Seconds 2
    }
}

if ($statusReady) {
    Write-Host ("Server status probe succeeded on UDP {0}. The dedicated server is ready for /connect." -f $GamePort)
}
elseif (-not $portBound) {
    Write-Warning ("The dedicated server window is still running, but UDP {0} did not appear during the startup probe yet." -f $GamePort)
    Write-Warning ("If /connect still times out, check the dedicated console window or {0}" -f $qconsolePath)
}
else {
    Write-Warning ("UDP {0} opened, but the server did not answer getstatus before the readiness timeout." -f $GamePort)
    Write-Warning ("If /connect still times out, wait a little longer and inspect the dedicated console window for a map-specific crash.")
}
