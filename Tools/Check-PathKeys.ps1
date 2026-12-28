<#
.SYNOPSIS
    Prüft, dass Dateipfade nur über TPathKeys bzw. TProjectPaths verglichen und zu Schlüsseln werden.

.DESCRIPTION
    Dieselbe Datei kommt mit verschiedener Schreibweise an: groß und klein, mit "/" und "\", mit und ohne Trenner am
    Ende. Faltet jede Unit den Pfad selbst (LowerCase, AnsiUpperCase, SameText, SameFileName), finden sich Einträge
    zweier Stellen nicht mehr, sobald eine davon anders faltet; UpperCase und SameText lassen außerdem Umlaute stehen
    (#4378). Schlüssel und Vergleich kommen deshalb aus Atlas.Text.PathKeys (TPathKeys.KeyOf, Same, IsInside), mit
    aufgelöstem "." und ".." aus Atlas.Common.Projects.Paths (TProjectPaths.KeyOf, Same).

    Gemeldet werden in Packages/*/Source und Application/Source:
    - LowerCase, UpperCase, AnsiLowerCase, AnsiUpperCase, .ToLower und .ToUpper eines Pfads,
    - SameText und AnsiSameText, wenn eine Seite ein Pfad ist und die andere kein fester Text und keine Konstante,
    - SameFileName, AnsiCompareFileName, AnsiLowerCaseFileName und AnsiUpperCaseFileName immer,
    - TPathKeys.Same(Copy(…), …): Der Schlüssel lässt Leerraum und Trenner am Ende weg, „C:\Projekt Alt“ läge damit
      unter „C:\Projekt\“. Ob eine Datei in einem Ordner liegt, sagt TPathKeys.IsInside.
    Ein Pfad ist ein Name, der auf FileName, FilePath, Folder, Directory, ProjectFile, MainFile, MainSource, FormFile,
    UnitFile oder TraceFile endet, dazu AFile, FFile, mFile und deren Mehrzahl; beim Falten auch …Path.
    Nicht gemeldet wird CompareText: Es ordnet nur Listen.

    Andere Namen (ASource, AProject, AKey) erkennt die Prüfung nicht; sie ersetzt das Lesen im Review nicht.

    Stellen, die mit Absicht selbst falten (Einstellungspfade, Ausdrücke im Syntaxbaum, gespeicherte Kennungen), stehen
    mit Anzahl und Grund in Tools/PathKeys.baseline.json. Mehr Stellen als dort sind ein Verstoß, weniger ebenfalls:
    Dann die Zahl im selben Pull Request senken (-Update). Einen neuen Eintrag trägt man mit Grund von Hand ein.

    Exit-Code 0: keine Verstöße, 1: mindestens ein Verstoß.

.EXAMPLE
    pwsh Tools/Check-PathKeys.ps1
.EXAMPLE
    pwsh Tools/Check-PathKeys.ps1 -SelfTest
    Prüft die Erkennung und die Bestandsliste an absichtlichen Verstößen.
.EXAMPLE
    pwsh Tools/Check-PathKeys.ps1 -Update
    Senkt die Zahlen der Bestandsliste auf den heutigen Stand; erhöht nie.
#>
[CmdletBinding()]
param(
    [string] $Root = (Split-Path -Parent $PSScriptRoot),
    [switch] $Update,
    [switch] $SelfTest
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Die Units, die falten dürfen.
$Owners = @('Atlas.Text.PathKeys')

# Bezeichner, auch hinter einem Objekt oder mit Index: AFileName, mItem.FileName, mFiles[mIndex].
$Prefix = '(?:\w+(?:\[[^\[\]]*\])?\.)*'
$FileNames = '(?!c[A-Z])(?:\w*(?:FileName|FilePath|Folder|Directory|ProjectFile|MainFile|MainSource|FormFile|UnitFile|TraceFile)|[AFm]Files?)'
$FilePattern = "$Prefix$FileNames(?:\[[^\[\]]*\])?"
$FoldPattern = "$Prefix(?:$FileNames|(?!c[A-Z])\w*Path)(?:\[[^\[\]]*\])?"

$Calls = @(
    "(?<fold>\b(?i:(?:Ansi)?(?:Upper|Lower)Case)\(\s*$FoldPattern\s*\))"
    "(?<fold>(?<![\w.])$FoldPattern\.(?i:To(?:Upper|Lower))\b)"
    '(?<file>\b(?i:SameFileName|AnsiCompareFileName|AnsiLowerCaseFileName|AnsiUpperCaseFileName)\()'
    '(?<part>\b(?i:TPathKeys|TProjectPaths)\.Same\(\s*Copy\()'
    '(?<same>\b(?i:(?:Ansi)?SameText)\()'
) -join '|'
$CallPattern = [regex]::new($Calls, 'Compiled')
$WholeFile = [regex]::new("^$FilePattern$", 'Compiled')
$Fixed = [regex]::new("^(?:'.*'|(?:\w+\.)*c[A-Z]\w*)$", 'Compiled, Singleline')
$Noise = [regex]::new("(?s)\{.*?\}|\(\*.*?\*\)|//[^\r\n]*|'(?:[^'\r\n]|'')*'", 'Compiled')

function Remove-PascalNoise([string] $Text) {
    # Kommentare werden zu Leerzeichen, der Inhalt von Strings zu "x"; Zeilenumbrüche und Positionen bleiben.
    return $Noise.Replace($Text, [System.Text.RegularExpressions.MatchEvaluator] {
            param($m)
            if ($m.Value[0] -eq "'") { return "'" + ('x' * ($m.Length - 2)) + "'" }
            return [regex]::Replace($m.Value, '[^\r\n]', ' ')
        })
}

function Get-Arguments([string] $Text, [int] $Start) {
    # Argumente eines Aufrufs ab der Stelle hinter der öffnenden Klammer.
    $parts = [System.Collections.Generic.List[string]]::new()
    $depth = 0
    $from = $Start
    for ($i = $Start; $i -lt $Text.Length; $i++) {
        $char = $Text[$i]
        if ($char -eq '(' -or $char -eq '[') { $depth++ }
        elseif ($depth -gt 0 -and ($char -eq ')' -or $char -eq ']')) { $depth-- }
        elseif ($depth -eq 0 -and ($char -eq ',' -or $char -eq ')')) {
            $parts.Add($Text.Substring($from, $i - $from).Trim())
            $from = $i + 1
            if ($char -eq ')') { break }
        }
        elseif ($char -eq ';') { break }
    }
    return , $parts.ToArray()
}

function Find-Folding([string] $Source) {
    # Zeilen (ab 1), in denen ein Pfad selbst gefaltet oder verglichen wird.
    if (-not $CallPattern.IsMatch($Source)) { return @() }
    $text = Remove-PascalNoise $Source
    $lines = @()
    foreach ($match in $CallPattern.Matches($text)) {
        if ($match.Groups['same'].Success) {
            $arguments = Get-Arguments $text ($match.Index + $match.Length)
            if ($arguments.Count -ne 2) { continue }
            if ($Fixed.IsMatch($arguments[0]) -or $Fixed.IsMatch($arguments[1])) { continue }
            if (-not ($WholeFile.IsMatch($arguments[0]) -or $WholeFile.IsMatch($arguments[1]))) { continue }
        }
        $lines += $text.Substring(0, $match.Index).Split("`n").Count
    }
    return $lines
}

function Get-Findings([string] $Base) {
    # Unit → Zeilen, nach Units geordnet.
    $findings = [ordered]@{}
    $folders = @(Get-ChildItem -Path (Join-Path $Base 'Packages') -Directory -ErrorAction SilentlyContinue |
            ForEach-Object { Join-Path $_.FullName 'Source' }) + (Join-Path $Base 'Application/Source')
    $files = $folders | Where-Object { Test-Path $_ } |
        ForEach-Object { Get-ChildItem -Path $_ -Recurse -File -Filter '*.pas' } | Sort-Object -Property BaseName
    foreach ($file in $files) {
        if ($file.BaseName -in $Owners) { continue }
        $lines = @(Find-Folding ([IO.File]::ReadAllText($file.FullName)))
        if ($lines.Count -gt 0) {
            $findings[$file.BaseName] = @{
                Path = [IO.Path]::GetRelativePath($Base, $file.FullName).Replace('\', '/'); Lines = $lines
            }
        }
    }
    return $findings
}

function Compare-Baseline($Findings, $Baseline) {
    # Verstöße als Text.
    $violations = @()
    foreach ($unit in $Findings.Keys) {
        $found = $Findings[$unit]
        $known = if ($Baseline.Contains($unit)) { [int] $Baseline[$unit].count } else { 0 }
        if ($found.Lines.Count -gt $known) {
            $where = if ($known -gt 0) { " ($($found.Lines.Count) statt $known in der Bestandsliste)" } else { '' }
            foreach ($line in $found.Lines) {
                $violations += "$($found.Path):${line}: Pfad selbst gefaltet oder nur teilweise verglichen; TPathKeys.KeyOf, Same oder IsInside verwenden$where"
            }
        }
    }
    foreach ($unit in $Baseline.Keys) {
        $now = if ($Findings.Contains($unit)) { $Findings[$unit].Lines.Count } else { 0 }
        if ($now -lt [int] $Baseline[$unit].count) {
            $violations += "${unit}: nur noch $now statt $($Baseline[$unit].count) Stellen; Bestandsliste senken (pwsh Tools/Check-PathKeys.ps1 -Update)"
        }
        if ([string]::IsNullOrWhiteSpace([string] $Baseline[$unit].reason)) {
            $violations += "${unit}: in der Bestandsliste fehlt der Grund"
        }
    }
    return , $violations
}

function Assert-Equal([string] $Name, $Expected, $Actual) {
    if ("$Expected" -cne "$Actual") {
        Write-Host "Selbsttest '$Name': erwartet '$Expected', erhalten '$Actual'" -ForegroundColor Red
        $script:Failed = $true
    }
}

if ($SelfTest) {
    $Failed = $false
    $cases = @(
        @('Falten', 1, 'mKey := LowerCase(AFileName);'),
        @('Falten mit Umlauten', 1, 'mKey := AnsiUpperCase(mItem.FileName);'),
        @('Falten eines …Path', 1, 'mKey := UpperCase(APath);'),
        @('Falten mit Index', 1, 'mKey := LowerCase(mFiles[mIndex]);'),
        @('String-Helfer', 1, 'mKey := AFileName.ToLower + #0;'),
        @('Vergleich', 1, 'if SameText(AFileName, mOther) then'),
        @('Vergleich, Pfad rechts', 1, 'if SameText(TLspUris.ToPath(AStep.Uri), AFileName) then'),
        @('Vergleich über zwei Zeilen', 1, "if SameText(ASymbol.FileName,`r`n  FScope.FileName) then"),
        @('SameFileName', 1, 'if SameFileName(mNext, mCurrent) then'),
        @('Zwei Stellen', 2, "A := LowerCase(AFolder);`r`nB := LowerCase(ADirectory);"),
        @('Gemeinsame Funktion', 0, 'if TPathKeys.Same(AFileName, mOther) then'),
        @('Anfang eines Pfads', 1, 'if TPathKeys.Same(Copy(mPath, 1, Length(mRoot)), mRoot) then'),
        @('Liegt im Ordner', 0, 'if TPathKeys.IsInside(mPath, mRoot) then'),
        @('Endung', 0, 'mExt := LowerCase(ExtractFileExt(AFileName));'),
        @('Fester Text', 0, "if SameText(AFileName, 'atlas.json') then"),
        @('Konstante', 0, 'if SameText(AFileName, cProfileFile) then'),
        @('Konstante mit Klasse', 0, 'if SameText(mFolder, TIndexCacheDirectory.cLibraryFolder) then'),
        @('Sortieren', 0, 'Result := CompareText(A.FileName, B.FileName);'),
        @('Kein Pfad', 0, 'if SameText(AName, mItem.Name) then'),
        @('Kommentar', 0, '// früher LowerCase(AFileName)'),
        @('Doku', 0, '/// <summary>Wie SameText(AFileName, …).</summary>'),
        @('Text', 0, "Say('LowerCase(AFileName)');")
    )
    foreach ($case in $cases) {
        Assert-Equal $case[0] $case[1] @(Find-Folding $case[2]).Count
    }
    Assert-Equal 'Zeile' '3' (@(Find-Folding "unit A;`r`n`r`nX := LowerCase(AFileName);") -join ',')

    # Ganze Prüfung an einem kleinen Baum: neuer Verstoß, gewachsener und geschrumpfter Bestand, fehlender Grund.
    $tree = Join-Path ([IO.Path]::GetTempPath()) "atlas-pathkeys-$([guid]::NewGuid().ToString('N'))"
    try {
        $source = Join-Path $tree 'Packages/Atlas.Probe/Source'
        New-Item -ItemType Directory -Path $source -Force | Out-Null
        [IO.File]::WriteAllText((Join-Path $source 'Probe.pas'), "X := LowerCase(AFileName);`r`nY := LowerCase(AFolder);")
        [IO.File]::WriteAllText((Join-Path $source 'Atlas.Text.PathKeys.pas'), 'X := AnsiUpperCase(APath);')
        $found = Get-Findings $tree
        Assert-Equal 'Nur die fremde Unit' 'Probe' ($found.Keys -join ',')
        Assert-Equal 'Neu' 2 (Compare-Baseline $found ([ordered]@{})).Count
        Assert-Equal 'Bekannt' 0 (Compare-Baseline $found ([ordered]@{ Probe = @{ count = 2; reason = 'Probe' } })).Count
        Assert-Equal 'Gewachsen' 2 (Compare-Baseline $found ([ordered]@{ Probe = @{ count = 1; reason = 'Probe' } })).Count
        Assert-Equal 'Geschrumpft' 1 (Compare-Baseline $found ([ordered]@{ Probe = @{ count = 3; reason = 'Probe' } })).Count
        Assert-Equal 'Unit entfallen' 1 (Compare-Baseline ([ordered]@{}) ([ordered]@{ Weg = @{ count = 1; reason = 'Probe' } })).Count
        Assert-Equal 'Ohne Grund' 1 (Compare-Baseline $found ([ordered]@{ Probe = @{ count = 2; reason = '' } })).Count
    }
    finally {
        Remove-Item -Path $tree -Recurse -Force -ErrorAction SilentlyContinue
    }
    if ($Failed) { exit 1 }
    Write-Host 'Selbsttest der Pfadschlüssel bestanden.' -ForegroundColor Green
    exit 0
}

$BaselineFile = Join-Path $Root 'Tools/PathKeys.baseline.json'
$baseline = [ordered]@{}
if (Test-Path $BaselineFile) {
    $baseline = Get-Content -Path $BaselineFile -Raw -Encoding utf8 | ConvertFrom-Json -AsHashtable
}
$findings = Get-Findings $Root

if ($Update) {
    $lowered = [ordered]@{}
    foreach ($unit in $baseline.Keys) {
        $now = if ($findings.Contains($unit)) { $findings[$unit].Lines.Count } else { 0 }
        if ($now -gt 0) {
            $lowered[$unit] = [ordered]@{
                count = [Math]::Min($now, [int] $baseline[$unit].count); reason = $baseline[$unit].reason
            }
        }
    }
    [IO.File]::WriteAllText($BaselineFile, (($lowered | ConvertTo-Json) -replace "`r`n", "`n") + "`n")
    $baseline = $lowered
}

$violations = Compare-Baseline $findings $baseline
if ($violations.Count -gt 0) {
    Write-Host 'Dateipfade ohne gemeinsamen Schlüssel:' -ForegroundColor Red
    $violations | ForEach-Object { Write-Host "  $_" }
    exit 1
}

$total = ($baseline.Values | ForEach-Object { [int] $_.count } | Measure-Object -Sum).Sum
Write-Host "Dateipfade nur über TPathKeys verglichen ($([int] $total) Stellen mit Grund in der Bestandsliste)." -ForegroundColor Green
exit 0
