param(
    [switch]$Apply
)

$root = Join-Path $PSScriptRoot "maps\\mp"

$regexRules = @(
    @{
        Name = "level.activ origin combo"
        Pattern = 'isDefined\(\s*level\.activ\s*\)\s*&&\s*isDefined\(\s*level\.activ\.origin\s*\)'
        Replacement = 'maps\mp\_activator_guard::hasOrigin(level.activ)'
    }
    @{
        Name = "self.level.activ origin combo"
        Pattern = 'isDefined\(\s*self\.level\.activ\s*\)\s*&&\s*isDefined\(\s*self\.level\.activ\.origin\s*\)'
        Replacement = 'maps\mp\_activator_guard::hasOrigin(self.level.activ)'
    }
    @{
        Name = "level.activ alive combo"
        Pattern = 'isDefined\(\s*level\.activ\s*\)\s*&&\s*isAlive\(\s*level\.activ\s*\)'
        Replacement = 'maps\mp\_activator_guard::isUsable(level.activ)'
    }
    @{
        Name = "self.level.activ alive combo"
        Pattern = 'isDefined\(\s*self\.level\.activ\s*\)\s*&&\s*isAlive\(\s*self\.level\.activ\s*\)'
        Replacement = 'maps\mp\_activator_guard::isUsable(self.level.activ)'
    }
    @{
        Name = "level.activ origin field"
        Pattern = 'isDefined\(\s*level\.activ\.origin\s*\)'
        Replacement = 'maps\mp\_activator_guard::hasOrigin(level.activ)'
    }
    @{
        Name = "self.level.activ origin field"
        Pattern = 'isDefined\(\s*self\.level\.activ\.origin\s*\)'
        Replacement = 'maps\mp\_activator_guard::hasOrigin(self.level.activ)'
    }
    @{
        Name = "level.activ alive check"
        Pattern = '(?<![A-Za-z0-9_\\])isAlive\(\s*level\.activ\s*\)'
        Replacement = 'maps\mp\_activator_guard::isUsable(level.activ)'
    }
    @{
        Name = "self.level.activ alive check"
        Pattern = '(?<![A-Za-z0-9_\\])isAlive\(\s*self\.level\.activ\s*\)'
        Replacement = 'maps\mp\_activator_guard::isUsable(self.level.activ)'
    }
    @{
        Name = "level.activ defined check"
        Pattern = '(?<![A-Za-z0-9_\\])isDefined\(\s*level\.activ\s*\)'
        Replacement = 'maps\mp\_activator_guard::isPresent(level.activ)'
    }
    @{
        Name = "self.level.activ defined check"
        Pattern = '(?<![A-Za-z0-9_\\])isDefined\(\s*self\.level\.activ\s*\)'
        Replacement = 'maps\mp\_activator_guard::isPresent(self.level.activ)'
    }
    @{
        Name = "present level.activ origin use"
        Pattern = 'maps\\mp\\_activator_guard::isPresent\(level\.activ\)(?=[^\r\n]*level\.activ\.origin)'
        Replacement = 'maps\mp\_activator_guard::hasOrigin(level.activ)'
    }
    @{
        Name = "present self.level.activ origin use"
        Pattern = 'maps\\mp\\_activator_guard::isPresent\(self\.level\.activ\)(?=[^\r\n]*self\.level\.activ\.origin)'
        Replacement = 'maps\mp\_activator_guard::hasOrigin(self.level.activ)'
    }
    @{
        Name = "bare spawn player callback guard"
        Pattern = '^(\s*)self\.level\.activ \[\[level\.onSpawnPlayer\]\]\(\);$'
        Replacement = '$1if (maps\mp\_activator_guard::isPresent(self.level.activ)) self.level.activ [[level.onSpawnPlayer]]();'
    }
    @{
        Name = "dedupe spawn player callback guard"
        Pattern = '^(\s*)if \(maps\\mp\\_activator_guard::isPresent\(self\.level\.activ\)\)\s*if \(maps\\mp\\_activator_guard::isPresent\(self\.level\.activ\)\)\s*self\.level\.activ \[\[level\.onSpawnPlayer\]\]\(\);$'
        Replacement = '$1if (maps\mp\_activator_guard::isPresent(self.level.activ)) self.level.activ [[level.onSpawnPlayer]]();'
    }
)

$literalRules = @(
    @{
        Name = "activator team compare"
        Match = 'if( level.activ.pers["team"] == "allies" )'
        Replacement = 'if( maps\mp\_activator_guard::hasTeam(level.activ) && level.activ.pers["team"] == "allies" )'
    }
    @{
        Name = "melee button guard"
        Match = 'if( level.activ meleebuttonpressed() ) level.activ thread moveonangle( angle );'
        Replacement = 'if( maps\mp\_activator_guard::isUsable(level.activ) && level.activ meleebuttonpressed() ) level.activ thread moveonangle( angle );'
    }
    @{
        Name = "attack button guard"
        Match = 'if( level.activ attackbuttonpressed() && level.activ.isturretsafe )'
        Replacement = 'if( maps\mp\_activator_guard::isUsable(level.activ) && level.activ attackbuttonpressed() && level.activ.isturretsafe )'
    }
    @{
        Name = "frag button guard"
        Match = 'if( level.activ fragbuttonpressed() )'
        Replacement = 'if( maps\mp\_activator_guard::isUsable(level.activ) && level.activ fragbuttonpressed() )'
    }
    @{
        Name = "offhand button guard"
        Match = 'if( level.activ SecondaryOffhandButtonPressed() )'
        Replacement = 'if( maps\mp\_activator_guard::isUsable(level.activ) && level.activ SecondaryOffhandButtonPressed() )'
    }
    @{
        Name = "give loadout guard"
        Match = 'if (maps\mp\_activator_guard::isPresent(level.activ)) self.level.activ maps\mp\gametypes\_class::giveLoadout(self.level.activ.pers["team"], self.level.activ.class);'
        Replacement = 'if (maps\mp\_activator_guard::hasLoadout(self.level.activ)) self.level.activ maps\mp\gametypes\_class::giveLoadout(self.level.activ.pers["team"], self.level.activ.class);'
    }
)

$stats = [ordered]@{
    FilesScanned = 0
    FilesModified = 0
}

foreach ($rule in ($regexRules + $literalRules))
{
    $stats[$rule.Name] = 0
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

$files = & rg -l 'level\.activ|self\.level\.activ' $root 2>$null |
    Where-Object { $_ -and $_ -notmatch '_activator_guard\.gsc$' } |
    ForEach-Object { Get-Item $_ } |
    Sort-Object FullName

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
            foreach ($rule in $regexRules)
            {
                $matches = [System.Text.RegularExpressions.Regex]::Matches($newLine, $rule.Pattern)
                if ($matches.Count -gt 0)
                {
                    $newLine = [System.Text.RegularExpressions.Regex]::Replace($newLine, $rule.Pattern, $rule.Replacement)
                    $stats[$rule.Name] += $matches.Count
                }
            }

            foreach ($rule in $literalRules)
            {
                $count = ([regex]::Matches($newLine, [regex]::Escape($rule.Match))).Count
                if ($count -gt 0)
                {
                    $newLine = $newLine.Replace($rule.Match, $rule.Replacement)
                    $stats[$rule.Name] += $count
                }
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
