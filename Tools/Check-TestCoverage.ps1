<#
.SYNOPSIS
    Prüft, dass jede Unit mit Logik eigene DUnitX-Tests hat und jede Testunit läuft (#415).

.DESCRIPTION
    Schritt 1 (jede Unit mit Logik hat eine Testunit, Ausnahmen mit Grund) und Schritt 3 (überflüssige Ausnahme) prüft
    die Regel unit-without-test (#2748, Quellen und Ausnahmen in atlas.json); sie meldet auch Testunits, die in keinem
    Testprogramm stehen. Hier bleiben:
    2. Jede Testunit Tests/**/*.Tests.pas muss in ihrem Testprojekt stehen,
       sonst läuft sie nie: Tests/Atlas.Tests.dpr, die Units unter Tests/Plugin
       in Tests/Atlas.Plugin.Tests.dpr (#3536); in dem jeweils anderen Projekt
       darf sie nicht stehen.
    4. Jede Unit des Repositorys, die ein Testprojekt erreicht (aus einer
       Testunit oder einer Unit in der dpr des Projekts, auch über weitere
       Units hinweg), muss in der dpr dieses Projekts stehen, sonst meldet Delphi
       F2613; das gilt für Tests/Atlas.Tests.dpr und Tests/Atlas.Plugin.Tests.dpr.
       Ausgenommen sind nur die Packages, deren Dcu-Ordner im
       DCC_UnitSearchPath der dproj des Projekts steht (Atlas.Text,
       Atlas.Common, …), und Atlas.Linux (unter Windows nicht übersetzt). Das
       gilt für Plugin-Units (Packages/Atlas.IDE.*/Source) ebenso wie für
       Server-Units (Application/Source): Eine Server-Unit, die eine neue
       Server-Unit einbindet, zieht diese ins Testprojekt (#2309).
    Die Testkategorie je Modul (#1455) prüft die Regel dunitx-category-required (#2747, Tabelle in
    atlas.json), nicht mehr dieses Skript.
    6. Keine Unit mit ToolsAPI (oder DesignIntf, DockForm, …) im Abschluss von
       Tests/Atlas.Tests.dpr (#3536): Diese Units gibt es nur in designide.dcp, das
       Testprojekt läuft ohne Laufzeit-Packages. Sie gehören mit ihren Tests
       in Tests/Atlas.Plugin.Tests.dpr (Laufzeit-Packages rtl;vcl;designide, sonst
       gilt Rule 4 gleich); dessen dproj muss designide als Laufzeit-Package nennen.
    7. Jede öffentliche Prozedur einer Fixture trägt [Test], [TestCase], [Setup], [TearDown], … oder wird in der Unit
       aufgerufen (#3990). Ohne [Test] übersetzt der Test, läuft aber nie, und niemand merkt es. Eine Hilfsmethode, die
       nur andere Units aufrufen, gehört in eine Klasse ohne [TestFixture].

    IDE- und UI-Units (Packages/Atlas.IDE.*/Source/IDE, .../UI) brauchen die
    laufende IDE bzw. ein Fenster; ihre Logik gehört in den Kern (Core) und wird
    dort getestet.

    Exit-Code 0: alles in Ordnung, 1: mindestens ein Verstoß.

.EXAMPLE
    pwsh Tools/Check-TestCoverage.ps1
#>
[CmdletBinding()]
param(
    [string] $Root = (Split-Path -Parent $PSScriptRoot)
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$testFiles = Get-ChildItem -Path (Join-Path $Root 'Tests') -Recurse -File -Filter '*.pas'
$dpr = [IO.File]::ReadAllText((Join-Path $Root 'Tests/Atlas.Tests.dpr'))
$pluginDpr = [IO.File]::ReadAllText((Join-Path $Root 'Tests/Atlas.Plugin.Tests.dpr'))
$problems = @()
# Tests/Plugin gehört dem zweiten Testprojekt (#3536).
$pluginTestDir = [IO.Path]::GetFullPath((Join-Path $Root 'Tests/Plugin')) + [IO.Path]::DirectorySeparatorChar
function Test-IsPluginTest($File) { $File.FullName.StartsWith($pluginTestDir, [StringComparison]::OrdinalIgnoreCase) }

foreach ($file in $testFiles | Where-Object { $_.Name -like '*.Tests.pas' }) {
    $unit = $file.BaseName
    $relative = [IO.Path]::GetRelativePath($Root, $file.FullName)
    $pattern = '(?m)^\s*' + [regex]::Escape($unit) + '\s+in\s'
    $inMain = [regex]::IsMatch($dpr, $pattern, 'IgnoreCase')
    $inPlugin = [regex]::IsMatch($pluginDpr, $pattern, 'IgnoreCase')
    if (Test-IsPluginTest $file) {
        if (-not $inPlugin) { $problems += "${relative}: fehlt in Tests/Atlas.Plugin.Tests.dpr" }
        if ($inMain) { $problems += "${relative}: steht in Tests/Atlas.Tests.dpr, gehört aber nach Tests/Atlas.Plugin.Tests.dpr (#3536)" }
    } else {
        if (-not $inMain) { $problems += "${relative}: fehlt in Tests/Atlas.Tests.dpr" }
        if ($inPlugin) { $problems += "${relative}: steht in Tests/Atlas.Plugin.Tests.dpr, gehört aber nach Tests/Atlas.Tests.dpr (#3536)" }
    }
}

function Get-UsedUnits([string] $Text) {
    # Zeichenketten zuerst (in einem Zug, damit „//“ oder „{“ darin kein Kommentar beginnt): Beispiele im Regelkatalog
    # nennen „uses ToolsAPI“ in Texten.
    $plain = [regex]::Replace($Text, "(?s)'(?:[^'\r\n]|'')*'|\{.*?\}|\(\*.*?\*\)|//[^\n]*", ' ')
    $units = @()
    foreach ($clause in [regex]::Matches($plain, '(?is)\buses\b(.*?);')) {
        foreach ($name in $clause.Groups[1].Value -split ',') {
            $unit = ($name.Trim() -split '\s+')[0]
            if ($unit) { $units += $unit }
        }
    }
    return $units
}

# Units, die Delphi im Testprojekt nur über die dpr findet (#2309): alle Quellen unter Packages/*/Source und
# Application/Source außer den Packages, deren Dcu-Ordner im Suchpfad des Testprojekts steht, und Atlas.Linux.
# Je Testprojekt (Atlas.Tests, Atlas.Plugin.Tests, #3536) der Abschluss: was es aus der dpr und seinen Testunits
# über uses erreicht, muss in seiner dpr stehen. Liefert die erreichten Units (Schlüssel klein) und trägt Verstöße ein.
function Get-TestProjectClosure([string] $Name, [string] $DprText, [string] $DprojFile, $Files) {
    $dprojText = [IO.File]::ReadAllText((Join-Path $Root $DprojFile))
    $onSearchPath = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($path in [regex]::Matches($dprojText, '<DCC_UnitSearchPath>([^<]*)</DCC_UnitSearchPath>')) {
        foreach ($entry in $path.Groups[1].Value -split ';') {
            if ($entry -match '\\Dcu\\([\w.]+)\\?$') { [void]$onSearchPath.Add($Matches[1]) }
        }
    }
    $listedDirs = @(Get-ChildItem -Path (Join-Path $Root 'Packages') -Directory |
        Where-Object { -not $onSearchPath.Contains($_.Name) -and $_.Name -ne 'Atlas.Linux' } |
        ForEach-Object { Join-Path $_.FullName 'Source' }) + @(Join-Path $Root 'Application/Source')
    $listedFiles = @{}
    foreach ($file in $listedDirs | Where-Object { Test-Path $_ } | ForEach-Object { Get-ChildItem -Path $_ -Recurse -File -Filter '*.pas' }) {
        $listedFiles[$file.BaseName.ToLowerInvariant()] = $file
    }
    $inDpr = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($m in [regex]::Matches($DprText, "(?m)^\s*([\w.]+)\s+in\s+'")) { [void]$inDpr.Add($m.Groups[1].Value) }
    $needed = @{}
    $queue = [System.Collections.Generic.Queue[string]]::new()
    foreach ($unit in $inDpr) {
        $key = $unit.ToLowerInvariant()
        if ($listedFiles.ContainsKey($key) -and -not $needed.ContainsKey($key)) {
            $needed[$key] = "Tests/$Name.dpr"
            $queue.Enqueue($key)
        }
    }
    foreach ($file in $Files) {
        foreach ($unit in Get-UsedUnits ([IO.File]::ReadAllText($file.FullName))) {
            $key = $unit.ToLowerInvariant()
            if ($listedFiles.ContainsKey($key) -and -not $needed.ContainsKey($key)) {
                $needed[$key] = [IO.Path]::GetRelativePath($Root, $file.FullName)
                $queue.Enqueue($key)
            }
        }
    }
    while ($queue.Count -gt 0) {
        $key = $queue.Dequeue()
        foreach ($unit in Get-UsedUnits ([IO.File]::ReadAllText($listedFiles[$key].FullName))) {
            $used = $unit.ToLowerInvariant()
            if ($listedFiles.ContainsKey($used) -and -not $needed.ContainsKey($used)) {
                $needed[$used] = $listedFiles[$key].BaseName
                $queue.Enqueue($used)
            }
        }
    }
    foreach ($key in $needed.Keys) {
        $unit = $listedFiles[$key].BaseName
        if (-not $inDpr.Contains($unit)) {
            $script:problems += "${unit}: eingebunden von $($needed[$key]), fehlt in Tests/$Name.dpr (wie F2613)"
        }
    }
    return @{ Needed = $needed; Listed = $listedFiles; Dproj = $dprojText }
}

$mainFiles = @($testFiles | Where-Object { -not (Test-IsPluginTest $_) })
$main = Get-TestProjectClosure 'Atlas.Tests' $dpr 'Tests/Atlas.Tests.dproj' $mainFiles
# Das zweite Projekt: die Units unter Tests/Plugin und die Hilfsunits, die seine dpr nennt (Tests/Support/…).
$pluginNames = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
foreach ($m in [regex]::Matches($pluginDpr, "(?m)^\s*([\w.]+)\s+in\s+'")) { [void]$pluginNames.Add($m.Groups[1].Value) }
$pluginFiles = @($testFiles | Where-Object { (Test-IsPluginTest $_) -or $pluginNames.Contains($_.BaseName) })
$plugin = Get-TestProjectClosure 'Atlas.Plugin.Tests' $pluginDpr 'Tests/Atlas.Plugin.Tests.dproj' $pluginFiles

# Nur designide kennt ToolsAPI (#3536): Das Testprojekt ohne Laufzeit-Packages darf keine Unit erreichen, die sie
# einbindet; das Projekt mit ihnen muss designide als Laufzeit-Package nennen.
$designideUnits = @('ToolsAPI', 'DesignIntf', 'DesignEditors', 'DockForm', 'PaletteAPI')
foreach ($key in $main.Needed.Keys) {
    $file = $main.Listed[$key]
    foreach ($unit in Get-UsedUnits ([IO.File]::ReadAllText($file.FullName))) {
        if ($designideUnits -contains $unit -or $unit -like 'ToolsAPI.*') {
            $problems += "$([IO.Path]::GetRelativePath($Root, $file.FullName)): bindet $unit ein (nur in designide.dcp) und gehört in Tests/Atlas.Plugin.Tests.dpr, nicht in den Abschluss von Tests/Atlas.Tests.dpr (#3536)"
        }
    }
}
if (-not [regex]::IsMatch($plugin.Dproj, '<DCC_UsePackage>[^<]*\bdesignide\b[^<]*</DCC_UsePackage>')) {
    $problems += 'Tests/Atlas.Plugin.Tests.dproj: DCC_UsePackage nennt designide nicht (Laufzeit-Packages rtl;vcl;designide, #3536)'
}

# Testmethoden, die nie laufen (#3990): öffentliche Prozedur einer Fixture ohne Testattribut, die in der Unit niemand
# aufruft (Hilfsmethoden der Tests rufen die Tests selbst auf). Ein anderes Attribut wie [Category] allein zählt nicht.
$declaration = '(?i)' + (@(
    '(?<attribute>\[[^\]]*\])'
    '(?<type>\w+)\s*=\s*(?:packed\s+)?(?:class|record|object|interface)\b(?!\s+of\b)(?<forward>\s*(?:\([^)]*\))?\s*;)?'
    '\b(?<visibility>private|protected|public|published)\b'
    '\b(?<end>end)\b'
    '\bprocedure\s+(?<method>\w+)\s*(?:\([^)]*\))?\s*;(?<fixed>\s*(?:override|virtual)\b)?'
) -join '|')

function Get-SilentTests([string] $Text) {
    # Kommentare und Texte weg: Ein Name in der Beschreibung ist kein Aufruf.
    $plain = [regex]::Replace($Text, "(?s)'(?:[^'\r\n]|'')*'|\{.*?\}|\(\*.*?\*\)|//[^\n]*", ' ')
    if ($plain -notmatch 'TestFixture') { return }
    $interface = [regex]::Split($plain, '(?im)^implementation\b')[0]
    # Offene Typen, innen zuletzt: Ein Record in einer Fixture beendet sie nicht.
    $types = [Collections.Generic.Stack[object]]::new()
    $fixture = $false
    $marked = $false
    foreach ($match in [regex]::Matches($interface, $declaration)) {
        if ($match.Groups['attribute'].Success) {
            if ($match.Value -match '\bTestFixture\b') { $fixture = $true }
            if ($match.Value -match '\b(Test|\w*TestCase\w*|Setup\w*|TearDown\w*)\b') { $marked = $true }
            continue
        }
        if ($match.Groups['type'].Success) {
            $class = $match.Groups['type'].Value
            if (-not $match.Groups['forward'].Success) {
                $registered = $fixture -or $plain -match "RegisterTestFixture\s*\(\s*$class\b"
                $types.Push(@{ Name = $class; Fixture = $registered; Public = $true })
            }
            $fixture = $false
        } elseif ($match.Groups['visibility'].Success) {
            if ($types.Count -gt 0) { $types.Peek().Public = $match.Value -in 'public', 'published' }
        } elseif ($match.Groups['end'].Success) {
            if ($types.Count -gt 0) { [void]$types.Pop() }
        } elseif ($types.Count -gt 0 -and $types.Peek().Fixture -and $types.Peek().Public -and -not $marked -and
            -not $match.Groups['fixed'].Success) {
            $name = $match.Groups['method'].Value
            $all = [regex]::Matches($plain, "\b$name\b", 'IgnoreCase').Count
            $declared = [regex]::Matches($plain, "\bprocedure\s+(?:[\w.]+\.)?$name\b", 'IgnoreCase').Count
            if ($all -eq $declared) { "$($types.Peek().Name).$name" }
        }
        $marked = $false
    }
}

foreach ($file in $testFiles) {
    $relative = [IO.Path]::GetRelativePath($Root, $file.FullName)
    foreach ($method in Get-SilentTests ([IO.File]::ReadAllText($file.FullName))) {
        $problems += "${relative}: $method hat kein [Test] und läuft nie (#3990)"
    }
}

if ($problems.Count -gt 0) {
    Write-Host 'Fehlende Tests (#415):' -ForegroundColor Red
    $problems | Sort-Object | ForEach-Object { Write-Host "  $_" }
    exit 1
}

Write-Host ('Jede Testunit liegt im richtigen Testprojekt, die Testprojekte sind vollständig und jeder Test läuft ' +
    '(Units mit Logik prüft unit-without-test).') -ForegroundColor Green
exit 0
