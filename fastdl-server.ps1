param(
    [string]$Root = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path,
    [int]$Port = 8000
)

$ErrorActionPreference = "Stop"
$resolvedRoot = [IO.Path]::GetFullPath((Resolve-Path $Root).Path)
$listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Any, $Port)
$listener.Server.NoDelay = $true
$listener.Start()

function Write-AsciiLine {
    param(
        [System.IO.StreamWriter]$Writer,
        [string]$Text
    )

    $Writer.Write($Text + "`r`n")
}

function Send-TextResponse {
    param(
        [System.IO.Stream]$Stream,
        [int]$StatusCode,
        [string]$StatusText,
        [string]$Body
    )

    $bytes = [Text.Encoding]::UTF8.GetBytes($Body)
    $writer = [System.IO.StreamWriter]::new($Stream, [Text.Encoding]::ASCII, 8192, $true)

    Write-AsciiLine -Writer $writer -Text ("HTTP/1.1 {0} {1}" -f $StatusCode, $StatusText)
    Write-AsciiLine -Writer $writer -Text "Content-Type: text/plain; charset=utf-8"
    Write-AsciiLine -Writer $writer -Text ("Content-Length: {0}" -f $bytes.Length)
    Write-AsciiLine -Writer $writer -Text "Connection: close"
    Write-AsciiLine -Writer $writer -Text ""
    $writer.Flush()
    $Stream.Write($bytes, 0, $bytes.Length)
    $Stream.Flush()
}

Write-Host ("FastDL serving {0} on http://0.0.0.0:{1}/" -f $resolvedRoot, $Port)
Write-Host "Leave this window open while your friends download maps."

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
        $rawPath = ($parts[1] -split "\?")[0]

        if ($method -notin @("GET", "HEAD")) {
            Send-TextResponse -Stream $stream -StatusCode 405 -StatusText "Method Not Allowed" -Body "GET and HEAD only"
            continue
        }

        $relativePath = [Uri]::UnescapeDataString($rawPath.TrimStart("/").Replace("/", "\"))

        if ([string]::IsNullOrWhiteSpace($relativePath)) {
            Send-TextResponse -Stream $stream -StatusCode 404 -StatusText "Not Found" -Body "Missing path"
            continue
        }

        $candidatePath = [IO.Path]::GetFullPath((Join-Path $resolvedRoot $relativePath))

        if (-not $candidatePath.StartsWith($resolvedRoot, [StringComparison]::OrdinalIgnoreCase)) {
            Send-TextResponse -Stream $stream -StatusCode 403 -StatusText "Forbidden" -Body "Path rejected"
            continue
        }

        if (-not (Test-Path -LiteralPath $candidatePath -PathType Leaf)) {
            Send-TextResponse -Stream $stream -StatusCode 404 -StatusText "Not Found" -Body "File not found"
            continue
        }

        $fileInfo = Get-Item -LiteralPath $candidatePath
        $writer = [System.IO.StreamWriter]::new($stream, [Text.Encoding]::ASCII, 8192, $true)
        Write-AsciiLine -Writer $writer -Text "HTTP/1.1 200 OK"
        Write-AsciiLine -Writer $writer -Text "Content-Type: application/octet-stream"
        Write-AsciiLine -Writer $writer -Text ("Content-Length: {0}" -f $fileInfo.Length)
        Write-AsciiLine -Writer $writer -Text "Connection: close"
        Write-AsciiLine -Writer $writer -Text ""
        $writer.Flush()

        if ($method -eq "GET") {
            $fileStream = [System.IO.File]::OpenRead($candidatePath)
            try {
                $fileStream.CopyTo($stream)
                $stream.Flush()
            }
            finally {
                $fileStream.Dispose()
            }
        }

        Write-Host ("[{0}] {1}" -f (Get-Date -Format "HH:mm:ss"), $relativePath)
    }
    catch {
        Write-Warning $_.Exception.Message
    }
    finally {
        $client.Close()
    }
}
