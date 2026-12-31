<#
.SYNOPSIS
    Prüft, dass jede in der Architekturdoku genannte Unit im Quelltext steht (#4370).

.DESCRIPTION
    docs/Architektur.md und docs/architektur/*.md ordnen Features ihren Units zu. Wer eine Unit umbenennt oder
    verschiebt, lässt dort sonst einen Namen stehen, den niemand mehr findet. Geprüft wird jeder Name in Codeschrift,
    der wie eine Unit oder ein Namensraum aussieht:

    - Mit Punkt und bekanntem ersten Segment (Atlas, Lsp, Shell …): Es gibt eine Unit dieses Namens oder darunter.
      Angehängte Typen, Mitglieder und Dateiendungen zählen nicht mit; <Modul> und * stehen für ein Segment.
    - In einer Tabellenzeile darf ein Name weglassen, was die erste Spalte nennt: das Feature oder ein Stück davon bis
      zum Package ("Shell.Commits" neben "Atlas.IDE.VersionControl.CommitSplit"). Eine Unit, deren vollen Namen die
      erste Spalte nennt, darf mit ihrem Ende wiederholt werden.
      Darunter genügt das Ende des Namens ("Texts" für "Hosting.Texts"), so weit das Feature reicht.
    - In den Feature-Tabellen (Kopf "Feature | Units") gilt das in der Spalte Units auch für Namen ohne Punkt.
    - Mit "…" am Anfang endet mindestens ein Name auf den Rest.
    - In Codeblöcken zählen nur Namen, die mit "Atlas." beginnen.

    Aktionen der IDE heißen ebenfalls Atlas.<Name>; sie gelten, wenn der Quelltext sie als Zeichenkette enthält.

    Nicht geprüft: ob die genannte Unit zum Inhalt der Zeile passt, Typen hinter einem Unit-Namen und Namen ohne
    Punkt außerhalb der Spalte Units.

    Exit-Code 0: keine Verstöße, 1: mindestens ein Verstoß.

.EXAMPLE
    pwsh Tools/Check-DocUnitNames.ps1

.EXAMPLE
    pwsh Tools/Check-DocUnitNames.ps1 -SelfTest
#>
[CmdletBinding()]
param(
    [string] $Root = (Split-Path -Parent $PSScriptRoot),
    [switch] $SelfTest
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$Pascal = '[A-Z]\w*'
# Typ (TName, IName, EName), Mitglied oder Dateiendung hinter einem Unit-Namen.
$Member = '^(?:(?:[TIE][A-Z][a-z]|T[A-Z]{2})[\w*]*|[a-z]\w*)$'

function New-UnitIndex([string[]] $Units) {
    # Alle Unit-Namen samt ihren Namensräumen und die ersten Segmente.
    $spaces = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
    $roots = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
    foreach ($unit in $Units) {
        $end = $unit.IndexOf('.')
        [void] $roots.Add($(if ($end -lt 0) { $unit } else { $unit.Substring(0, $end) }))
        while ($end -ge 0) {
            [void] $spaces.Add($unit.Substring(0, $end))
            $end = $unit.IndexOf('.', $end + 1)
        }
        [void] $spaces.Add($unit)
    }
    return @{ Spaces = $spaces; Roots = $roots }
}

function Get-UnitPart([string] $Name) {
    # Name ohne angehängten Typ, Mitglied, Dateiendung und ".*" am Ende.
    $parts = $Name -split '\.'
    $count = 1
    while (($count -lt $parts.Count) -and ($parts[$count] -cnotmatch $Member)) { $count++ }
    while (($count -gt 1) -and ($parts[$count - 1] -eq '*')) { $count-- }
    return ($parts[0..($count - 1)] -join '.')
}

function Test-InNames([string] $Name, $Names) {
    # Name in der Menge; Platzhalter <X> und * stehen für ein Segment oder einen Teil davon.
    if ($Name -notmatch '[<*]') { return $Names.Contains($Name) }
    $pattern = '^' + ([regex]::Escape($Name) -replace '<\w+>', '[^.]+' -replace '\\\*', '[^.]*') + '$'
    foreach ($known in $Names) { if ($known -cmatch $pattern) { return $true } }
    return $false
}

function Get-RowBases([string] $Name) {
    # Was eine Tabellenzeile weglassen darf: der Name und seine Anfänge bis zum Package.
    $parts = $Name -split '\.'
    $least = if ($Name -clike 'Atlas.IDE.*') { 3 } elseif ($parts[0] -ceq 'Atlas') { 2 } else { 1 }
    for ($n = $parts.Count; $n -ge $least; $n--) { $parts[0..($n - 1)] -join '.' }
}

function Test-Below([string] $Feature, [string] $Name, $Names) {
    # Irgendwo unter dem Feature endet ein Name auf den gesuchten ("Texts" für "Issues.Hosting.Texts").
    foreach ($known in $Names) {
        if ($known.StartsWith($Feature, 'Ordinal') -and $known.EndsWith(".$Name", 'Ordinal')) { return $true }
    }
    return $false
}

function Get-UnknownNames([string] $Text, $Index, [scriptblock] $Literals) {
    # Namen ohne Gegenstück im Quelltext, je Fund "<Zeile> <Name>".
    $spaces = $Index.Spaces
    $dotted = '^[A-Z]\w*(?:\.[\w<>*]+)+$'
    $fence = $false
    $unitTable = $false
    $number = 0
    foreach ($line in ($Text -split '\r?\n')) {
        $number++
        if ($line -match '^\s*```') { $fence = -not $fence; continue }
        if ($fence) {
            foreach ($m in [regex]::Matches($line, '(?<![\w.])Atlas\.[\w.<>*]*[\w>*]')) {
                if (-not (Test-InNames (Get-UnitPart $m.Value) $spaces)) { "$number $($m.Value)" }
            }
            continue
        }
        $isRow = $line.StartsWith('|')
        if (-not $isRow) { $unitTable = $false }
        elseif ($line -match '^\| Feature \| Units \|') { $unitTable = $true; continue }
        $cells = @(if ($isRow) { $line.Substring(1) -split ' \| ' } else { $line })
        $bases = [System.Collections.Generic.List[string]]::new()
        $features = [System.Collections.Generic.List[string]]::new()
        for ($cell = 0; $cell -lt $cells.Count; $cell++) {
            # Die Spalten Feature und Units nennen nur Units, dort zählen auch Namen ohne Punkt.
            $short = $unitTable -and ($cell -le 1)
            foreach ($m in [regex]::Matches($cells[$cell], '`([^`]+)`')) {
                $name = $m.Groups[1].Value
                if ($name -cmatch '^…\.?([A-Z][\w.*]*)$') {
                    $tail = '.' + (Get-UnitPart $Matches[1])
                    $known = $false
                    foreach ($space in $spaces) { if ($space.EndsWith($tail, 'Ordinal')) { $known = $true; break } }
                    if (-not $known) { "$number $name" }
                    continue
                }
                if ($name -cnotmatch $dotted) {
                    if (-not $short -or ($name -cnotmatch "^$Pascal`$") -or ($name -cmatch $Member) -or ($name -clike 'IOTA*')) { continue }
                }
                # Abgekürzte Schicht des früheren Aufbaus, gleich ob mit oder ohne Package davor.
                if ($name -cmatch '^(?:UI|IDE)\.[A-Z]') { "$number $name"; continue }
                $unit = Get-UnitPart $name
                $known = (Test-InNames $unit $spaces)
                if ($known -and $isRow -and ($cell -eq 0)) {
                    $features.Add("$unit.")
                    foreach ($base in @(Get-RowBases $unit)) { if (-not $bases.Contains($base)) { $bases.Add($base) } }
                }
                foreach ($base in $bases) {
                    if ($known) { break }
                    $known = (Test-InNames "$base.$unit" $spaces) -or $base.EndsWith(".$unit", 'Ordinal')
                }
                foreach ($feature in $features) {
                    if ($known) { break }
                    $known = Test-Below $feature $unit $spaces
                }
                if ($known) { continue }
                if (-not $short -and -not $Index.Roots.Contains(($unit -split '\.')[0])) { continue }
                if (($name -clike 'Atlas.*') -and (Test-InNames ($name -replace '\.\*$', '.<X>') @(& $Literals))) { continue }
                "$number $name"
            }
        }
    }
}

function Test-Samples {
    # Selbsttest: je Regel ein gültiger Name und ein absichtlicher Verstoß.
    $units = 'Atlas.IDE.Tracker.Issues.Contract', 'Atlas.IDE.Tracker.Issues.Hosting.Window', 'Atlas.IDE.Tracker.Shell.Texts',
        'Atlas.Text.Lines', 'Lsp.Adapters.Hover', 'Shell.Application', 'Atlas.Tests'
    $actions = , 'Atlas.OpenIssue'
    $table = "| Feature | Units | Inhalt |`n|---|---|---|`n"
    $samples = @(
        @('`Atlas.Text.Lines`, `Atlas.Text`, `Atlas.Text.*` und `Lsp.Adapters.Hover`', ''),
        @('`Atlas.Text.Lines.TTextLines.Split`, `Atlas.Tests.dpr`, `Atlas.Text.Lines.TText*`', ''),
        @('`Atlas.IDE.<Modul>.Shell.Texts`, `Atlas.*.Lines`', ''),
        @('`Atlas.OpenIssue`, `System.SysUtils`, `Vcl.Forms`', ''),
        @('`…Issues.Contract`, `….Texts`', ''),
        @("Text`n`n``Atlas.UI.Outline`` und ``Shell.Texts``", '3 Atlas.UI.Outline|3 Shell.Texts'),
        @('`Atlas.Core.<Modul>.Texts`, `Atlas.CloseIssue`, `Atlas.Text.Zeilen.TTextLines`',
            '1 Atlas.Core.<Modul>.Texts|1 Atlas.CloseIssue|1 Atlas.Text.Zeilen.TTextLines'),
        @('`…Outline.Contract`', '1 …Outline.Contract'),
        @(($table + '| `Atlas.IDE.Tracker.Issues` | `Contract`, `Hosting.Window`, `Shell.Texts`, `IAtlasIssue` | `Shell.Texts` |'), ''),
        @(($table + '| `Atlas.IDE.Tracker.Issues.Contract` / `Hosting` | `Contract`, `Hosting.*` | |'), ''),
        @(($table + '| `Atlas.IDE.Tracker.Issues` | `Window`, `Frame`, `Lines` | `Shell.Titles` |'), '3 Frame|3 Lines|3 Shell.Titles'),
        @(($table + '| `Atlas.IDE.Tracker.Issues` | `IDE.Tracker.Issues` | `UI.Tracker.Window` |'),
            '3 IDE.Tracker.Issues|3 UI.Tracker.Window'),
        @('`Atlas.Text.Lines.TDUnitXClass`', ''),
        @(($table + '| `Atlas.UI.Tracker` | `Contract` | |'), '3 Atlas.UI.Tracker|3 Contract'),
        @("``````text`nAtlas.IDE.<Modul>/`nAtlas.UI.*  Fenster, Shell.Weg`n``````", '3 Atlas.UI.*')
    )
    $index = New-UnitIndex $units
    $ok = $true
    foreach ($sample in $samples) {
        $got = @(Get-UnknownNames $sample[0] $index { $actions }) -join '|'
        if ($got -cne $sample[1]) {
            Write-Host "FEHLER: [$got] statt [$($sample[1])] für: $($sample[0])"
            $ok = $false
        }
    }
    return $ok
}

# Der Selbsttest dauert Millisekunden und läuft deshalb vor jeder Prüfung mit.
if (-not (Test-Samples)) { exit 1 }
if ($SelfTest) {
    Write-Host 'Selbsttest der Unit-Namen in der Architekturdoku bestanden.' -ForegroundColor Green
    exit 0
}

$sources = @(foreach ($folder in 'Packages', 'Application', 'Setup/Vorlagen') {
        Get-ChildItem -Path (Join-Path $Root $folder) -Recurse -File -Include '*.pas', '*.dpr', '*.dpk'
    })
$programs = @(Get-ChildItem -Path (Join-Path $Root 'Tests') -File -Filter '*.dpr')
$index = New-UnitIndex @(($sources + $programs) | ForEach-Object { $_.BaseName })

# Zeichenketten 'Atlas.…' der Plugin-Quellen; gelesen erst, wenn ein Name sie braucht.
$script:Literals = $null
$readLiterals = {
    if ($null -eq $script:Literals) {
        $script:Literals = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
        foreach ($file in $sources) {
            foreach ($m in [regex]::Matches([IO.File]::ReadAllText($file.FullName), "'(Atlas\.[\w.]+)'")) {
                [void] $script:Literals.Add($m.Groups[1].Value)
            }
        }
    }
    $script:Literals
}

$pages = @(Get-Item (Join-Path $Root 'docs/Architektur.md'))
$pages += @(Get-ChildItem -Path (Join-Path $Root 'docs/architektur') -File -Filter '*.md')
$count = 0
foreach ($page in $pages) {
    $name = [IO.Path]::GetRelativePath($Root, $page.FullName).Replace('\', '/')
    foreach ($problem in @(Get-UnknownNames ([IO.File]::ReadAllText($page.FullName)) $index $readLiterals)) {
        $line, $unit = $problem -split ' ', 2
        Write-Host "${name}:${line}: keine Unit und kein Namensraum: $unit" -ForegroundColor Red
        $count++
    }
}
if ($count -gt 0) {
    Write-Host "$count Namen in der Architekturdoku passen nicht zum Quelltext: heutigen Namen eintragen" `
        'oder ausschreiben; ist keine Unit gemeint, ohne Codeschrift schreiben.'
    exit 1
}
Write-Host "Alle Unit-Namen in $($pages.Count) Seiten der Architekturdoku stehen im Quelltext." -ForegroundColor Green
exit 0
