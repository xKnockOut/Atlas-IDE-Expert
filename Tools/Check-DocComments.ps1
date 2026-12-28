<#
.SYNOPSIS
    Findet doppelte XML-Doku-Kommentare und Kennungen aus Code-Reviews.

.DESCRIPTION
    Sucht in Packages/, Application/ und Setup/ jeden zusammenhängenden Block aus
    "///"-Zeilen, der mehr als ein <summary> enthält. Solche Blöcke entstehen, wenn
    beim Einfügen einer Deklaration der Kommentar der Nachbarin verrutscht: Die IDE
    zeigt dann nur einen der Texte, der andere hängt an der falschen Deklaration.

    Im Kopf einer Unit darf <remarks> nicht mit der Zusammenfassung beginnen (#4374), weder wörtlich noch mit
    Doppelpunkt fortgesetzt noch als Satz, der nur deren Wörter enthält: Wer die Unit öffnet, liest sonst zweimal
    dasselbe. <remarks> nennt nur, was <summary> nicht sagt, oder entfällt.

    Außerdem lehnt es Befundkennungen aus Code-Reviews ab ("Code-Review X-nnn" oder nur "(X-nnn)", X ein Großbuchstabe, nnn drei Ziffern) in Quelltext,
    Tests, Skripten, Workflows und Doku. Die Berichte liegen nicht im Repository, eine Kennung führt den Leser
    also ins Leere. Der Kommentar soll den Grund selbst nennen.

    Ebenso lehnt es in Kommentaren der Delphi-Quellen (Packages/, Application/, Setup/, Tests/) Verweise auf
    Quellen ab, die nicht im Repository liegen: Mockups, Entwurfsrunden ("Runde 25"), datierte Diagnosen,
    Rückmeldungen und Entscheidungen ("Diagnoselog 15.10.2026") und Chronik alter Namen ("bis #918 hieß").
    An ihre Stelle gehört die Messung oder der Grund (docs/Architektur.md, Abschnitt "Kommentare").

    Nennt die Doku eine Methode oder Eigenschaft in Packages/ oder Application/ als Testnaht ("(für Tests)",
    "(Tests)", "Nur für Tests"), verlangt es das Attribut [TestSeam] (Atlas.Text.TestSeam) davor.

    Dasselbe gilt in allen diesen Dateien für nummerierte Unterlagen außerhalb des Repositorys: Entscheidungen
    (vierstellige Nummer hinter "ADR"), Befunde des ersten Reviews ("ARG-" mit Nummer) und Abschnitte des
    Rollenkonzepts (#4372). Ausgenommen sind docs/changelog und docs/Release-Notizen, sie halten den Stand von damals fest.

    Exit-Code 0: keine Verstöße, 1: mindestens ein Verstoß.

.EXAMPLE
    pwsh Tools/Check-DocComments.ps1

.EXAMPLE
    pwsh Tools/Check-DocComments.ps1 -SelfTest
#>
[CmdletBinding()]
param(
    [string] $Root = (Split-Path -Parent $PSScriptRoot),
    # Prüft die Erkennung der Review-Kennungen an kleinen Beispielen (CI).
    [switch] $SelfTest
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$SourceDirs = @('Packages', 'Application', 'Setup')
$problems = @()

# Kennung eines Review-Befunds: Kategoriebuchstabe, Bindestrich, drei Ziffern. Erkannt wird sie nach
# "Code-Review" oder "Befund" (auch über einen Zeilenumbruch im Kommentar) oder allein in Klammern, auch
# mehrere mit "/" oder "," getrennt, oder als letzter Eintrag einer Klammer nach Komma. Die Beispiele im Selbsttest sind zusammengesetzt, sonst fände sich das
# Skript selbst.
$ReviewIdDirs = @('Packages', 'Application', 'Setup', 'Tests', 'Tools', 'Editors', 'schemas', 'docs',
    'changelog.d', '.github')
$ReviewIdFiles = @('README.md', 'README_DE.md', 'atlas.json')
$ReviewIdTypes = @('*.pas', '*.dpr', '*.dpk', '*.inc', '*.pp', '*.dfm', '*.ps1', '*.py', '*.sh', '*.mjs', '*.yml',
    '*.md', '*.json', '*.txt')
$ReviewId = '[A-Z]-\d{3}'
$ReviewIdRegex = [regex]::new(
    "(?i:code-?(?:\s|//|\#|\*)*review|befund)[\s:(]{1,4}$ReviewId\b|\(\s*$ReviewId(?:\s*[/,]\s*$ReviewId)*\s*\)|[,;]\s*$ReviewId\s*\)",
    'Compiled')

# Verweis auf eine Quelle außerhalb des Repositorys in einem Kommentar (nur der Teil ab "//").
$SourceRefDirs = @('Packages', 'Application', 'Setup', 'Tests')
$SourceRefRegex = [regex]::new(
    '\bMockups?\b|\bRunde \d+\b|\b(?:Diagnoselog|Diagnose-Log|Rückmeldung|FP-Prüfung|dcc-Lauf|Diagnose|Meldung|' +
    'Entscheidung|Startzeit)(?: vom)? \d{1,2}\.\d{1,2}\.20\d\d|\bbis #\d+ hieß', 'Compiled')

# Unterlage, die nicht im Repository liegt: Entscheidung mit vierstelliger Nummer, Befund des ersten Reviews,
# Abschnitt des Rollenkonzepts. Die Schreibweise mit Bindestrich und die ohne führende Nullen bleiben erlaubt: So
# erklären Quelltext und Doku, welche Verweise eine Begründung haben darf (#1123).
$MissingSourceRegex = [regex]::new('\bADR(?:\s|//+|\#)+\d{4}\b|\bARG-\d+|\bKonzept(?:\s|//+|\#)+\d\.\d', 'Compiled')
# Verlauf: beschreibt den Stand von damals und bleibt unverändert.
$HistoryRegex = [regex]::new('^docs[\\/](?:changelog|Release-Notizen)[\\/]', 'Compiled')

function Test-SourceRef([string] $Line) {
    $Index = $Line.IndexOf('//')
    if ($Index -lt 0) { return $false }
    return $SourceRefRegex.IsMatch($Line.Substring($Index))
}

function Find-Lines([regex] $Pattern, [string] $Text) {
    $Lines = New-Object 'System.Collections.Generic.List[int]'
    foreach ($Match in $Pattern.Matches($Text)) {
        $Lines.Add($Text.Substring(0, $Match.Index).Split("`n").Count)
    }
    return , $Lines.ToArray()
}

# Doku, die ein Mitglied als Testnaht ausweist. "auch für Tests" und "(in Tests)" zählen nicht: Dort nutzt
# Produktivcode das Mitglied ebenso.
$TestSeamRegex = [regex]::new(
    '\((?:nur )?für Tests(?: sichtbar| ohne Dialog)?\)|\(Tests\)|\bNur für Tests\b|[,;] für Tests(?: ersetzbar)?[.;]',
    'Compiled')
$MemberRegex = [regex]::new('^\s{4,}(?:class )?(?:property|procedure|function|constructor)\b', 'Compiled')

# $Doc: Text des ///-Blocks, $Next: die Zeile danach (Attribut oder Deklaration).
function Test-MissingTestSeam([string] $Doc, [string] $Next) {
    return $MemberRegex.IsMatch($Next) -and $TestSeamRegex.IsMatch($Doc)
}

function Find-ReviewIds([string] $Text) { return , (Find-Lines $ReviewIdRegex $Text) }

# Unit-Kopf: Wiederholt <remarks> am Anfang die Zusammenfassung? Verglichen wird ohne Issue-Nummern und Umbrüche.
$HeadRegex = [regex]::new('^(?:unit|program|library|package) ', 'Compiled, Multiline')
$SummaryRegex = [regex]::new('<summary>(.*?)</summary>', 'Compiled, Singleline')
$RemarksRegex = [regex]::new('<remarks>(.*?)</remarks>', 'Compiled, Singleline')
$IssueRegex = [regex]::new('\s*\((?:#\d+(?:\s*(?:,|und|bis|–|/)\s*)?)+\)', 'Compiled')
# Satzende: Punkt vor Leerraum und Großbuchstabe oder am Ende, nicht hinter einer Abkürzung oder Zahl.
$SentenceRegex = [regex]::new('(?<!\b(?:z\. B|z|d|bzw|usw|ggf|ca|Nr))(?<!\d)\.(?=\s+[^a-zäöü\s]|$)', 'Compiled')
$FillWords = [Collections.Generic.HashSet[string]]::new([string[]] ('der die das des dem den ein eine einer eines ' +
    'einem einen und oder mit von vom zu zum zur im in an am auf aus für bei als auch samt sowie je wie ist sind ' +
    'wird werden es sie er dazu davon').Split(' '))

function Get-FlatComment([string] $Text) {
    return (($Text -replace '\r?\n[ \t]*///', ' ') -replace '\s+', ' ').Trim()
}

function Get-ContentWords([string] $Text) {
    $Words = [Collections.Generic.HashSet[string]]::new()
    foreach ($Match in [regex]::Matches($Text, '[\w.]*\w')) {
        $Word = $Match.Value.ToLowerInvariant()
        if (-not $FillWords.Contains($Word)) { [void] $Words.Add($Word) }
    }
    return , $Words
}

function Test-RepeatedSummary([string] $Text) {
    # Gleicher Satz, derselbe Satz mit Doppelpunkt fortgesetzt oder ein Satz nur aus Wörtern der Zusammenfassung.
    $Unit = $HeadRegex.Match($Text)
    if (-not $Unit.Success) { return $false }
    $Head = $Text.Substring(0, $Unit.Index)
    $Summary = $SummaryRegex.Match($Head)
    $Remarks = $RemarksRegex.Match($Head)
    if (-not $Summary.Success -or -not $Remarks.Success) { return $false }
    $Plain = $IssueRegex.Replace((Get-FlatComment $Summary.Groups[1].Value), '').TrimEnd('.', ':', ' ')
    $Body = Get-FlatComment $Remarks.Groups[1].Value
    if ($IssueRegex.Replace($Body, '').StartsWith("${Plain}:", 'Ordinal')) { return $true }
    $End = $SentenceRegex.Match($Body)
    $First = if ($End.Success) { $Body.Substring(0, $End.Index) } else { $Body }
    return (Get-ContentWords $IssueRegex.Replace($First, '')).IsSubsetOf((Get-ContentWords $Plain))
}

function Find-MissingSources([string] $Text) { return , (Find-Lines $MissingSourceRegex $Text) }

if ($SelfTest) {
    $Id = 'T' + '-103'
    $Pair = 'R' + '-101/D' + '-104'
    $Hits = @(
        "// Vor FreeLibrary (Code-Review $Id).",
        "// Vor FreeLibrary (Code-`r`n// Review $Id).",
        "/// <summary>Code-Review ${Id}: Text</summary>",
        "# Gegenstück ($Pair); weiter",
        "- name: Selbstprüfung (Befund $Id)",
        "/// (Antwort des Plugins, $Id): Text"
    )
    $Misses = @(
        "// Führe ein Code-Review der Unit durch.",
        "Result := 'UTF-8';",
        "// Siehe #1233 und ISO-8601.",
        "// Werte (1-100) und (A-Z)"
    )
    $Failed = @()
    foreach ($Sample in $Hits) { if ((Find-ReviewIds $Sample).Count -eq 0) { $Failed += "nicht erkannt: $Sample" } }
    foreach ($Sample in $Misses) { if ((Find-ReviewIds $Sample).Count -gt 0) { $Failed += "falsch erkannt: $Sample" } }
    $Mock = 'Mockup'
    $RefHits = @(
        "// Wie im $Mock`: Die aktive Zeile ist hinterlegt.",
        "// Menü (${Mock} Runde 25 Z6)",
        "  // Langsam (Diagnoselog 15.10.2026: 3 s).",
        "/// <summary>Rückmeldung vom 01.11.2026: zählt nicht.</summary>",
        "// bis #918 hieß die Regel anders"
    )
    $RefMisses = @(
        "Assert.AreEqual('Stand vom 15.10.2026', Text); // Beispiel",
        "procedure TextsFollow${Mock};",
        "// Notiz vom 15.10.2026 als Titel des Tooltips",
        "// Runden auf zwei Stellen"
    )
    foreach ($Sample in $RefHits) { if (-not (Test-SourceRef $Sample)) { $Failed += "nicht erkannt: $Sample" } }
    foreach ($Sample in $RefMisses) { if (Test-SourceRef $Sample) { $Failed += "falsch erkannt: $Sample" } }
    $Adr = 'ADR'
    $Finding = 'ARG'
    $Concept = 'Konzept'
    $MissingHits = @(
        "/// keine Antwort mehr ($Adr 0017, Regel 3).",
        "/// nichts mehr das Modul ($Adr`r`n/// 0017).",
        "/// Schließlogik (#414, $Finding-009) ohne IDE",
        "Optionen aus $Finding-046: Listenbreite",
        "// Host-Rolle im Package ($Concept 8.1).",
        "mErrors.append('$Adr 0002 geändert')"
    )
    $MissingMisses = @(
        "/// Verweise einer Begründung: $Adr-0007, $Adr 7 und ${Adr}7",
        "// Das $Concept 2026 steht in docs/Architektur.md.",
        "const cARGB = 100;"
    )
    foreach ($Sample in $MissingHits) {
        if ((Find-MissingSources $Sample).Count -eq 0) { $Failed += "nicht erkannt: $Sample" }
    }
    foreach ($Sample in $MissingMisses) {
        if ((Find-MissingSources $Sample).Count -gt 0) { $Failed += "falsch erkannt: $Sample" }
    }
    $RepeatHits = @(
        "/// <summary>Reiter der Farben.</summary>`n/// <remarks>Reiter der Farben (#12). Mehr dazu.</remarks>`nunit A;",
        "/// <summary>Wortgrenzen in einer`r`n/// Zeile.</summary>`r`n/// <remarks>`r`n/// Wortgrenzen in`r`n/// einer Zeile: Anfang.</remarks>`r`nunit A;",
        "/// <summary>Dateien der Platte (#7): Lesen und Schreiben.</summary>`n/// <remarks>Dateien auf der Platte. Weiter.</remarks>`nunit A;"
    )
    $RepeatMisses = @(
        "/// <summary>Reiter der Farben.</summary>`n/// <remarks>Reiter der Farben je Thema. Mehr dazu.</remarks>`nunit A;",
        "/// <summary>Reiter der Farben.</summary>`nunit A;`n/// <summary>Farben.</summary>`n/// <remarks>Farben.</remarks>",
        "/// <summary>Farben, z. B. Rot.</summary>`n/// <remarks>Farben, z. B. Blau. Mehr.</remarks>`nunit A;"
    )
    foreach ($Sample in $RepeatHits) {
        if (-not (Test-RepeatedSummary $Sample)) { $Failed += "nicht erkannt: $Sample" }
    }
    foreach ($Sample in $RepeatMisses) {
        if (Test-RepeatedSummary $Sample) { $Failed += "falsch erkannt: $Sample" }
    }
    $Member = '    function Rows: Integer;'
    $SeamHits = @('Zeilen (für Tests).', 'Wartet, bis nichts mehr läuft (Tests).', 'Nur für Tests: Zähler ersetzen.',
        'Größe der Karte, für Tests.')
    $SeamMisses = @('Klick wie mit der Maus (auch für Tests).', 'Text der Zeile (für Tests und Bildschirmleser).',
        'Ohne Zuweisung (in Tests) sofort.')
    foreach ($Sample in $SeamHits) {
        if (-not (Test-MissingTestSeam $Sample $Member)) { $Failed += "nicht erkannt: $Sample" }
        if (Test-MissingTestSeam $Sample '    [TestSeam]') { $Failed += "trotz Attribut gemeldet: $Sample" }
    }
    foreach ($Sample in $SeamMisses) {
        if (Test-MissingTestSeam $Sample $Member) { $Failed += "falsch erkannt: $Sample" }
    }
    if ($Failed.Count -gt 0) {
        Write-Host 'Selbsttest der Review-Kennungen, Quellenverweise, Wiederholungen und Testnähte fehlgeschlagen:' -ForegroundColor Red
        $Failed | ForEach-Object { Write-Host "  $_" }
        exit 1
    }
    Write-Host 'Selbsttest der Review-Kennungen, Quellenverweise, Wiederholungen und Testnähte bestanden.' -ForegroundColor Green
    exit 0
}

$ReviewIdPaths = @()
foreach ($dir in $ReviewIdDirs) {
    $path = Join-Path $Root $dir
    if (Test-Path $path) {
        $ReviewIdPaths += Get-ChildItem -Path $path -Recurse -File -Include $ReviewIdTypes |
            Where-Object { $_.FullName -notmatch '[\\/](Output|__pycache__)[\\/]' }
    }
}
foreach ($name in $ReviewIdFiles) {
    $path = Join-Path $Root $name
    if (Test-Path $path) { $ReviewIdPaths += Get-Item $path }
}
foreach ($file in $ReviewIdPaths) {
    $relative = [IO.Path]::GetRelativePath($Root, $file.FullName)
    $text = [IO.File]::ReadAllText($file.FullName)
    foreach ($line in (Find-ReviewIds $text)) {
        $problems += "${relative}:${line}: Kennung aus einem Code-Review (den Grund selbst nennen)"
    }
    if ($HistoryRegex.IsMatch($relative)) { continue }
    foreach ($line in (Find-MissingSources $text)) {
        $problems += "${relative}:${line}: Verweis auf eine Unterlage, die nicht im Repository liegt" +
            ' (Issue, Abschnitt in docs/Architektur.md oder den Grund nennen)'
    }
}

foreach ($dir in $SourceRefDirs) {
    $path = Join-Path $Root $dir
    if (-not (Test-Path $path)) { continue }
    foreach ($file in Get-ChildItem -Path $path -Recurse -File -Include '*.pas', '*.dpr', '*.dpk', '*.inc' |
            Where-Object { $_.FullName -notmatch '[\\/]Output[\\/]' }) {
        $relative = [IO.Path]::GetRelativePath($Root, $file.FullName)
        $lines = [IO.File]::ReadAllLines($file.FullName)
        for ($i = 0; $i -lt $lines.Count; $i++) {
            if (Test-SourceRef $lines[$i]) {
                $problems += "${relative}:$($i + 1): Verweis auf eine Quelle außerhalb des Repositorys" +
                    ' (Grund oder Messung nennen)'
            }
        }
    }
}

foreach ($dir in $SourceDirs) {
    $path = Join-Path $Root $dir
    if (-not (Test-Path $path)) { continue }

    foreach ($file in Get-ChildItem -Path $path -Recurse -File -Include '*.pas', '*.dpr', '*.dpk', '*.inc') {
        $relative = [IO.Path]::GetRelativePath($Root, $file.FullName)
        $lines = [IO.File]::ReadAllLines($file.FullName)
        if (Test-RepeatedSummary ($lines -join "`n")) {
            $problems += "${relative}:1: <remarks> des Unit-Kopfs beginnt mit der Zusammenfassung (nur sagen, was sie nicht sagt)"
        }
        $i = 0
        while ($i -lt $lines.Count) {
            if ($lines[$i].TrimStart().StartsWith('///')) {
                $start = $i
                while (($i + 1 -lt $lines.Count) -and $lines[$i + 1].TrimStart().StartsWith('///')) { $i++ }
                $count = ([regex]::Matches(($lines[$start..$i] -join ' '), '<summary>')).Count
                if ($count -gt 1) {
                    $problems += "${relative}:$($start + 1): $count <summary> hintereinander"
                }
                if (($i + 1 -lt $lines.Count) -and
                    (Test-MissingTestSeam (($lines[$start..$i] -replace '^\s*///\s?', '') -join ' ') $lines[$i + 1])) {
                    $problems += "${relative}:$($i + 2): Testnaht ohne [TestSeam] (Atlas.Text.TestSeam)"
                }
            }
            $i++
        }
    }
}

if ($problems.Count -gt 0) {
    Write-Host 'Doppelte XML-Doku-Kommentare (der Text gehört vermutlich zu einer anderen Deklaration),' `
        'Kennungen aus Code-Reviews, Verweise auf Quellen außerhalb des Repositorys oder Testnähte ohne Attribut:' -ForegroundColor Red
    $problems | ForEach-Object { Write-Host "  $_" }
    exit 1
}

Write-Host ('Keine doppelten XML-Doku-Kommentare, keine Review-Kennungen, Quellenverweise, wiederholten ' +
    'Zusammenfassungen und Testnähte ohne Attribut.') `
    -ForegroundColor Green
exit 0
