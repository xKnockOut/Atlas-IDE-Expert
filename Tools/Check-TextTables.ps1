<#
.SYNOPSIS
    Prüft, dass zweisprachige Texttabellen zur Übersetzungsprüfung angemeldet und ihre Texte vollständig sind.

.DESCRIPTION
    Texte stehen neben dem Code als Tabelle mit De und En. Die Tests prüfen alle angemeldeten Tabellen auf fehlende
    Texte und abweichende Platzhalter; eine nicht angemeldete Tabelle sehen sie nicht, und ein fehlendes %s fällt erst
    beim Benutzer als Ausnahme von Format auf (#4340).

    Gemeldet werden in Packages/*/Source und Application/Source:
    - eine Tabelle "array[…] of TAtlasText" ohne TAtlasTextTables.Add('<Unit>', <Tabelle>) in derselben Unit,
    - eine Tabelle "array[…] of TAtlasUiText" ohne TAtlasTextLanguage.AddTable('<Unit>', <Tabelle>),
    - eine solche Tabelle innerhalb einer Routine: Der initialization-Teil erreicht sie nicht, sie gehört auf die
      Ebene der Unit,
    - ein Paar (De: '…'; En: '…') mit leerem Text oder verschiedenen Platzhaltern, auch außerhalb von Tabellen und in
      Typen ohne Anmeldung (TBilingualText in Atlas.Text, das die Registry von Atlas.Common nicht kennen darf).

    Die Platzhalter vergleicht das Skript wie TBilingualText.Placeholders: %1:s und die Reihenfolge ohne Nummer zählen
    gleich. Texte, die nicht aus festen Zeichenketten bestehen, prüfen nur die Tests.

    Exit-Code 0: keine Verstöße, 1: mindestens ein Verstoß.

.EXAMPLE
    pwsh Tools/Check-TextTables.ps1
.EXAMPLE
    pwsh Tools/Check-TextTables.ps1 -SelfTest
    Prüft die Erkennung an absichtlichen Verstößen.
#>
[CmdletBinding()]
param(
    [string] $Root = (Split-Path -Parent $PSScriptRoot),
    [switch] $SelfTest
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Texttyp und der Aufruf, der eine Tabelle dieses Typs anmeldet.
$Registries = @{
    'TAtlasText'   = 'TAtlasTextTables.Add'
    'TAtlasUiText' = 'TAtlasTextLanguage.AddTable'
}

$Comment = [regex]::new("(?s)'(?:[^'\r\n]|'')*'|\{.*?\}|\(\*.*?\*\)|//[^\r\n]*", 'Compiled')
$Table = [regex]::new('(?im)^(?<indent>[ \t]*)(?:const[ \t]+)?(?<name>\w+)\s*:\s*array\s*\[[^\]]*\]\s*of\s+' +
    '(?:\w+\.)*(?<type>TAtlasText|TAtlasUiText)\s*=\s*\(', 'Compiled')
$Literal = "(?:'(?:[^'\r\n]|'')*'|#\`$?[0-9A-Fa-f]+|sLineBreak|[\s+])+"
$Pair = [regex]::new("(?i)\(\s*De\s*:(?<de>$Literal);\s*En\s*:(?<en>$Literal)\)", 'Compiled')
$Placeholder = [regex]::new('%(?:%|(?:(?<index>\d+):)?[-.\d]*(?<kind>[A-Za-z]))', 'Compiled')
# Kopf einer Routine, deren Rumpf folgt; im implementation-Teil beginnt damit der Bereich lokaler Konstanten.
$Routine = [regex]::new('(?im)^(?:class\s+)?(?:procedure|function|constructor|destructor|operator)\b|^(?:begin|end)\b',
    'Compiled')

function Remove-Comments([string] $Text) {
    # Kommentare werden zu Leerzeichen; Strings, Zeilenumbrüche und Positionen bleiben.
    return $Comment.Replace($Text, [System.Text.RegularExpressions.MatchEvaluator] {
            param($m)
            if ($m.Value[0] -eq "'") { return $m.Value }
            return [regex]::Replace($m.Value, '[^\r\n]', ' ')
        })
}

function Get-Line([string] $Text, [int] $Index) {
    return $Text.Substring(0, $Index).Split("`n").Count
}

function Get-Value([string] $Expression) {
    # Inhalt der festen Zeichenketten; Zeichencodes zählen für Platzhalter und Leere nicht.
    $value = ''
    foreach ($match in [regex]::Matches($Expression, "'((?:[^'\r\n]|'')*)'")) {
        $value += $match.Groups[1].Value.Replace("''", "'")
    }
    return $value
}

function Get-Placeholders([string] $Text) {
    $next = 0
    $found = foreach ($match in $Placeholder.Matches($Text)) {
        if ($match.Value -eq '%%') { continue }
        if ($match.Groups['index'].Success) { $next = [int] $match.Groups['index'].Value }
        "${next}:$($match.Groups['kind'].Value.ToLowerInvariant())"
        $next++
    }
    return (@($found) | Sort-Object -Unique) -join ' '
}

function Test-InRoutine([string] $Text, [int] $Index) {
    # Der letzte Kopf vor der Tabelle entscheidet: Nach "end" ist die Routine zu Ende, nach einem Kopf nicht.
    $start = [regex]::Match($Text, '(?im)^implementation\b')
    if (-not $start.Success -or $Index -lt $start.Index) { return $false }
    $last = $null
    foreach ($match in $Routine.Matches($Text, $start.Index)) {
        if ($match.Index -ge $Index) { break }
        $last = $match.Value
    }
    return $null -ne $last -and $last -notmatch '^(?i:end)$'
}

function Find-Problems([string] $Source) {
    # Verstöße einer Unit als "Zeile: Meldung".
    if ($Source -notmatch '\bDe\s*:') { return @() }
    $text = Remove-Comments $Source
    foreach ($match in $Table.Matches($text)) {
        $name = $match.Groups['name'].Value
        $line = Get-Line $text $match.Groups['name'].Index
        if (Test-InRoutine $text $match.Index) {
            "${line}: $name steht in einer Routine; auf die Ebene der Unit ziehen und anmelden"
            continue
        }
        $call = $Registries[$match.Groups['type'].Value]
        if ($text -notmatch ('(?i)\b' + [regex]::Escape($call) + "\(\s*'[^']*'\s*,\s*(?:\w+\.)*$name\s*\)")) {
            "${line}: $name ist nicht angemeldet; im initialization-Teil $call('<Unit>', $name) ergänzen"
        }
    }
    foreach ($match in $Pair.Matches($text)) {
        $german = Get-Value $match.Groups['de'].Value
        $english = Get-Value $match.Groups['en'].Value
        if ($german.Trim() -eq '' -or $english.Trim() -eq '') {
            if ($german.Trim() -ne $english.Trim()) {
                "$(Get-Line $text $match.Index): Text fehlt in einer Sprache (De '$german', En '$english')"
            }
        }
        elseif ((Get-Placeholders $german) -cne (Get-Placeholders $english)) {
            "$(Get-Line $text $match.Index): Platzhalter weichen ab (De '$german', En '$english')"
        }
    }
}

function Invoke-SelfTest {
    $server = "const`n  cTexts: array[TId] of TAtlasText = (`n    (De: 'Datei %s'; En: 'File %s'));`n"
    $add = "initialization`n  TAtlasTextTables.Add('U', cTexts);`n"
    $plugin = $server.Replace('TAtlasText ', 'TAtlasUiText ')
    $cases = @(
        @{ Name = 'angemeldet'; Text = "implementation`n$server$add"; Count = 0 }
        @{ Name = 'nicht angemeldet'; Text = "implementation`n$server"; Count = 1 }
        @{ Name = 'nur im Kommentar angemeldet'; Text = "implementation`n$server// TAtlasTextTables.Add('U', cTexts);"; Count = 1 }
        @{ Name = 'andere Tabelle angemeldet'; Text = "implementation`n$server$($add.Replace('cTexts', 'cOther'))"; Count = 1 }
        @{ Name = 'Plugin-Tabelle beim Server angemeldet'; Text = "implementation`n$plugin$add"; Count = 1 }
        @{ Name = 'Plugin-Tabelle angemeldet'
            Text = "implementation`n$plugin$($add.Replace('TAtlasTextTables.Add', 'TAtlasTextLanguage.AddTable'))"; Count = 0
        }
        @{ Name = 'in einer Routine'; Text = "implementation`nfunction A: string;`n${server}begin`nend;`n$add"; Count = 1 }
        @{ Name = 'hinter einer Routine'; Text = "implementation`nfunction A: string;`nbegin`nend;`n$server$add"; Count = 0 }
        @{ Name = 'Tabelle im Kommentar'; Text = "implementation`n{ $server }"; Count = 0 }
        @{ Name = 'Platzhalter fehlt'; Text = "(De: '%s und %d'; En: '%s')"; Count = 1 }
        @{ Name = 'Platzhalter vertauscht'; Text = "(De: '%s und %d'; En: '%d and %s')"; Count = 1 }
        @{ Name = 'Platzhalter mit Nummer'; Text = "(De: '%s in %d'; En: '%1:d: %0:s')"; Count = 0 }
        @{ Name = 'Prozentzeichen'; Text = "(De: '100 %% von %s'; En: '100%% of %s')"; Count = 0 }
        @{ Name = 'Text über mehrere Zeilen'; Text = "(De: 'a ' +`n  '%s'; // Hinweis`n En: 'b ' +`n  'c')"; Count = 1 }
        @{ Name = 'Text fehlt'; Text = "(De: 'Datei'; En: '')"; Count = 1 }
    )
    $failed = 0
    foreach ($case in $cases) {
        $found = @(Find-Problems $case.Text)
        if ($found.Count -ne $case.Count) {
            Write-Host "  $($case.Name): $($found.Count) statt $($case.Count) Verstöße: $($found -join ' | ')"
            $failed++
        }
    }
    if ($failed -gt 0) {
        Write-Host "Selbsttest: $failed von $($cases.Count) Fällen falsch erkannt." -ForegroundColor Red
        exit 1
    }
    Write-Host "Selbsttest: $($cases.Count) Fälle richtig erkannt." -ForegroundColor Green
    exit 0
}

if ($SelfTest) { Invoke-SelfTest }

$dirs = @(Get-ChildItem -Path (Join-Path $Root 'Packages') -Directory |
    ForEach-Object { Join-Path $_.FullName 'Source' }) + (Join-Path $Root 'Application/Source')
$violations = @()
foreach ($dir in $dirs) {
    if (-not (Test-Path $dir)) { continue }
    foreach ($file in Get-ChildItem -Path $dir -Recurse -File -Filter '*.pas') {
        $relative = [IO.Path]::GetRelativePath($Root, $file.FullName)
        foreach ($problem in Find-Problems ([IO.File]::ReadAllText($file.FullName))) {
            $violations += "${relative}:$problem"
        }
    }
}

if ($violations.Count -gt 0) {
    Write-Host 'Zweisprachige Texte ohne Anmeldung oder unvollständig:' -ForegroundColor Red
    $violations | ForEach-Object { Write-Host "  $_" }
    exit 1
}

Write-Host 'Texttabellen angemeldet, Texte in beiden Sprachen vollständig.' -ForegroundColor Green
exit 0
