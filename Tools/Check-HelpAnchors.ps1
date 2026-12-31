<#
.SYNOPSIS
    Prüft die Sprungziele der F1-Hilfe (#1886) und der Links in der Doku.

.DESCRIPTION
    F1 im Modul Hilfe springt auf Seiten der Doku mit festen Ankern. Damit
    kein F1 ins Leere führt, gilt:

    - Jedes Atlas-Dockfenster (GetIdentifier in Packages/Atlas.IDE.*/Source,
      bei TAtlasFrameDock.Create die Konstante cIdentifier) steht in der
      Tabelle cWindows von Atlas.IDE.Help.Topics.Internals.Links.
    - Jede Zeile von cWindows hat ihre Seite unter docs/features/de bzw.
      docs/features/en, jede außer der Optionsseite dort den Anker
      window-<kennung in Kleinbuchstaben>.
    - Jeder Schlüssel aus schemas/atlas-plugin.schema.json (außer x-state)
      hat in docs/Einstellungen.md und docs/en/Settings.md den Anker
      setting-<Schlüssel>.

    Die Anker der Regeln schreibt Update-RuleCatalog; dessen Prüfung läuft
    eigens.

    Außerdem führt kein Link mit Anker in README und docs/ ins Leere: Den
    Anker gibt es auf der Zielseite als Überschrift (Schreibweise von GitHub)
    oder als <a id>.

    Exit-Code 0: keine Verstöße, 1: mindestens ein Verstoß.

.EXAMPLE
    pwsh Tools/Check-HelpAnchors.ps1

.EXAMPLE
    pwsh Tools/Check-HelpAnchors.ps1 -SelfTest
#>
[CmdletBinding()]
param(
    [string] $Root = (Split-Path -Parent $PSScriptRoot),
    [switch] $SelfTest
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$Errors = [System.Collections.Generic.List[string]]::new()
$LinksUnit = Join-Path $Root 'Packages/Atlas.IDE.Help/Source/Features/Topics/Internals/Atlas.IDE.Help.Topics.Internals.Links.pas'
$OptionsWindow = 'AtlasOptions'

function Get-Anchors([string] $Path) {
    $set = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
    if (Test-Path $Path) {
        foreach ($m in [regex]::Matches((Get-Content -Raw -Encoding UTF8 $Path), '<a id="([^"]+)"')) {
            [void] $set.Add($m.Groups[1].Value)
        }
    }
    return , $set
}

function Get-WindowIds([string] $Text) {
    # Kennungen der Dockfenster einer Unit: fester Text in GetIdentifier oder die Konstante für TAtlasFrameDock.
    [regex]::Matches($Text, "(?s)\.GetIdentifier:\s*string;\s*begin\s*Result\s*:=\s*'([^']+)'") |
        ForEach-Object { $_.Groups[1].Value }
    if ($Text -match 'TAtlasFrameDock\.Create\(\s*(?:cIdentifier|''([^'']+)'')') {
        if ($Matches.ContainsKey(1)) { $Matches[1] }
        elseif ($Text -match "\bcIdentifier\s*=\s*'([^']+)'") { $Matches[1] }
        else { '(cIdentifier ohne festen Text)' }
    }
}

function Get-Prose([string] $Text) {
    # Markdown ohne Codeblöcke: Dort stehen weder Überschriften noch Links.
    [regex]::Replace($Text, '(?ms)^[ \t]*(```+|~~~+).*?^[ \t]*\1[ \t]*\r?$', '')
}

function Get-PageAnchors([string] $Text) {
    # Alle Anker einer Seite: <a id> und Überschriften in der Schreibweise von GitHub (Wiederholungen mit -1, -2 …).
    $set = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
    foreach ($m in [regex]::Matches($Text, '<a (?:id|name)="([^"]+)"')) { [void] $set.Add($m.Groups[1].Value) }
    foreach ($m in [regex]::Matches((Get-Prose $Text), '(?m)^#{1,6}[ \t]+(.+?)[ \t]*#*\r?$')) {
        $title = [regex]::Replace($m.Groups[1].Value, '!?\[([^\]]*)\]\([^)]*\)|<[^>]+>', '$1')
        $slug = [regex]::Replace($title.Trim().ToLowerInvariant(), '[^\p{L}\p{M}\p{N}\p{Pc} -]', '').Replace(' ', '-')
        $anchor = $slug
        for ($n = 1; -not $set.Add($anchor); $n++) { $anchor = "$slug-$n" }
    }
    return , $set
}

function Get-DeadLinks([string] $Folder) {
    # Links mit Anker in README und docs/, deren Seite oder Anker fehlt.
    $files = @(Get-ChildItem -Path $Folder -File -Filter 'README*.md')
    $files += @(Get-ChildItem -Path (Join-Path $Folder 'docs') -File -Recurse -Filter '*.md')
    $pages = @{}
    foreach ($file in $files) {
        $prose = [regex]::Replace((Get-Prose ([IO.File]::ReadAllText($file.FullName))), '`[^`\r\n]*`', '')
        foreach ($m in [regex]::Matches($prose, '\]\(([^)\s#]*)#([^)\s]+)\)')) {
            if ($m.Groups[1].Value -match '^[a-z]+:') { continue }
            $page = $file.FullName
            if ($m.Groups[1].Length -gt 0) {
                $page = [IO.Path]::GetFullPath((Join-Path $file.DirectoryName ([Uri]::UnescapeDataString($m.Groups[1].Value))))
            }
            if (-not $pages.ContainsKey($page)) {
                $pages[$page] = if (Test-Path -PathType Leaf $page) { Get-PageAnchors ([IO.File]::ReadAllText($page)) }
            }
            $anchor = [Uri]::UnescapeDataString($m.Groups[2].Value)
            if (($null -eq $pages[$page]) -or -not $pages[$page].Contains($anchor)) {
                $name = [IO.Path]::GetRelativePath($Folder, $file.FullName).Replace('\', '/')
                "${name}: Ziel $($m.Groups[1].Value)#$anchor fehlt"
            }
        }
    }
}

function Test-Samples {
    # Selbsttest: Kennungen beider Schreibweisen, lebende und tote Links in einem Ordner mit zwei Seiten.
    $ids = @(Get-WindowIds "function TA.GetIdentifier: string;`nbegin`n  Result := 'AtlasA';") +
        @(Get-WindowIds "  cIdentifier = 'AtlasB';`n  FDock := TAtlasFrameDock.Create(cIdentifier,") +
        @(Get-WindowIds "  FDock := TAtlasFrameDock.Create('AtlasC',") + @(Get-WindowIds "  cIdentifier = 'KeinFenster';")
    if (($ids -join '|') -cne 'AtlasA|AtlasB|AtlasC') {
        Write-Host "FEHLER: Kennungen der Dockfenster: $($ids -join '|')"
        return $false
    }
    $folder = Join-Path ([IO.Path]::GetTempPath()) ('atlas-anchors-' + [Guid]::NewGuid().ToString('N'))
    try {
        New-Item -ItemType Directory -Force (Join-Path $folder 'docs') | Out-Null
        [IO.File]::WriteAllText((Join-Path $folder 'README.md'), (@('# Start', '[a](#start) [b](docs/Seite.md#änderungen-teilen-2589-vcssplit-neu)',
            '[c](docs/Seite.md#fest) [d](docs/Seite.md#doppelt-1) [e](https://example.org/x#y) `[f](#code)`',
            '```', '[g](#block)', '```', '[h](#weg) [i](docs/Seite.md#im-block) [j](docs/Fehlt.md#start)') -join "`n"))
        [IO.File]::WriteAllText((Join-Path $folder 'docs/Seite.md'), (@('### Änderungen teilen (#2589, `vcs.split`) *(neu)*',
            '<a id="fest"></a>', '## Doppelt', '## Doppelt', '```text', '# Im Block', '```') -join "`r`n"))
        $got = @(Get-DeadLinks $folder) -join '|'
    } finally {
        Remove-Item -Recurse -Force $folder
    }
    $expected = 'README.md: Ziel #weg fehlt|README.md: Ziel docs/Seite.md#im-block fehlt|README.md: Ziel docs/Fehlt.md#start fehlt'
    if ($got -cne $expected) {
        Write-Host "FEHLER: tote Links: [$got] statt [$expected]"
        return $false
    }
    return $true
}

# Der Selbsttest dauert Millisekunden und läuft deshalb vor jeder Prüfung mit.
if (-not (Test-Samples)) { exit 1 }
if ($SelfTest) {
    Write-Host 'Selbsttest der Sprungziele bestanden.' -ForegroundColor Green
    exit 0
}

# Tabelle cWindows: (Id: 'X'; German: 'Datei'; English: 'File')
$Windows = @{}
foreach ($m in [regex]::Matches((Get-Content -Raw -Encoding UTF8 $LinksUnit),
        "\(Id:\s*(?:'([^']+)'|TAtlasHelpLinks\.cOptionsWindow);\s*German:\s*'([^']+)';\s*English:\s*'([^']+)'\)")) {
    $id = $m.Groups[1].Value
    if (-not $m.Groups[1].Success) { $id = $OptionsWindow }
    $Windows[$id] = @($m.Groups[2].Value, $m.Groups[3].Value)
}
if ($Windows.Count -eq 0) {
    $Errors.Add("Tabelle cWindows in $LinksUnit nicht gefunden")
}

# Alle Dockfenster des Plugins
$Sources = Get-ChildItem -Path (Join-Path $Root 'Packages') -Directory -Filter 'Atlas.IDE.*' |
    Where-Object { Test-Path (Join-Path $_.FullName 'Source') } |
    ForEach-Object { Get-ChildItem -Path (Join-Path $_.FullName 'Source') -Recurse -Filter '*.pas' }
foreach ($file in $Sources) {
    foreach ($id in @(Get-WindowIds ([IO.File]::ReadAllText($file.FullName)))) {
        if (-not $Windows.ContainsKey($id)) {
            $Errors.Add("$($file.Name): Dockfenster '$id' fehlt in cWindows (Atlas.IDE.Help.Topics.Internals.Links)")
        }
    }
}

# Seiten und Anker der Fenster
foreach ($id in $Windows.Keys) {
    $anchor = 'window-' + $id.ToLowerInvariant()
    foreach ($page in @("docs/features/de/$($Windows[$id][0]).md", "docs/features/en/$($Windows[$id][1]).md")) {
        $path = Join-Path $Root $page
        if (-not (Test-Path $path)) {
            $Errors.Add("${id}: Seite $page fehlt")
        }
        elseif (($id -ne $OptionsWindow) -and -not (Get-Anchors $path).Contains($anchor)) {
            $Errors.Add("${id}: Anker $anchor fehlt in $page")
        }
    }
}

# Anker der Einstellungen
$Schema = Get-Content -Raw -Encoding UTF8 (Join-Path $Root 'schemas/atlas-plugin.schema.json') | ConvertFrom-Json -AsHashtable
$Keys = @($Schema['properties'].Values | Where-Object { $_.ContainsKey('x-key') -and -not $_.ContainsKey('x-state') } |
    ForEach-Object { $_['x-key'] })
if ($Keys.Count -eq 0) {
    $Errors.Add('Keine Schlüssel mit x-key im Schema gefunden')
}
foreach ($page in @('docs/Einstellungen.md', 'docs/en/Settings.md')) {
    $anchors = Get-Anchors (Join-Path $Root $page)
    foreach ($key in $Keys) {
        if (-not $anchors.Contains("setting-$key")) {
            $Errors.Add("Einstellung ${key}: Anker setting-$key fehlt in $page")
        }
    }
}

# Links mit Anker in der Doku
foreach ($link in @(Get-DeadLinks $Root)) { $Errors.Add($link) }

if ($Errors.Count -gt 0) {
    foreach ($e in $Errors) { Write-Error -ErrorAction Continue $e }
    exit 1
}
Write-Information -InformationAction Continue "Sprungziele der F1-Hilfe: $($Windows.Count) Fenster, $($Keys.Count) Einstellungen in Ordnung, keine toten Anker in der Doku."
exit 0
