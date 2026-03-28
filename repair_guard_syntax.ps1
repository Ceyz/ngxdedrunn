param(
    [switch]$Apply
)

$root = Join-Path $PSScriptRoot "maps\\mp"

$stats = [ordered]@{
    FilesScanned = 0
    FilesModified = 0
    OrphanedIfGuardsFixed = 0
}

function Test-CommentLine {
    param(
        [string]$Line,
        [ref]$InBlockComment
    )

    $trimmed = $Line.Trim()

    if ($InBlockComment.Value)
    {
        if ($trimmed -match '\*/')
        {
            $InBlockComment.Value = $false
        }

        return $true
    }

    if ($trimmed.StartsWith("/*"))
    {
        if ($trimmed -notmatch '\*/')
        {
            $InBlockComment.Value = $true
        }

        return $true
    }

    return $trimmed.StartsWith("//") -or $trimmed.StartsWith("*")
}

$files = Get-ChildItem -Path $root -Recurse -Filter *.gsc | Sort-Object FullName

foreach ($file in $files)
{
    $stats.FilesScanned++
    $lines = [System.IO.File]::ReadAllLines($file.FullName)
    $updatedLines = New-Object System.Collections.Generic.List[string]
    $fileModified = $false
    $inBlockComment = $false

    foreach ($line in $lines)
    {
        $newLine = $line

        if (-not (Test-CommentLine -Line $line -InBlockComment ([ref]$inBlockComment)))
        {
            $trimmed = $line.Trim()

            if ($trimmed -match '^\(isDefined\(.+\);\s*$')
            {
                $indent = $line.Substring(0, $line.Length - $line.TrimStart().Length)
                $newLine = $indent + "if " + $trimmed
                $stats.OrphanedIfGuardsFixed++
            }
        }

        if ($newLine -cne $line)
        {
            $fileModified = $true
        }

        $updatedLines.Add($newLine)
    }

    if ($fileModified)
    {
        $stats.FilesModified++
        if ($Apply)
        {
            [System.IO.File]::WriteAllLines($file.FullName, $updatedLines)
        }
    }
}

$stats.GetEnumerator() | ForEach-Object {
    "{0}: {1}" -f $_.Key, $_.Value
}

if (-not $Apply)
{
    "Dry run only. Re-run with -Apply to write changes."
}
