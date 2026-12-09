<#
.SYNOPSIS
    Prüft, dass jede Unit mit Logik eigene DUnitX-Tests hat und jede Testunit läuft (#415).

.DESCRIPTION
    1. Jede Unit unter Packages/Atlas.Text, Packages/Atlas.WinBase, Packages/Atlas.Common/Source,
       Packages/Atlas.Windows/Source, Packages/Atlas.IDE.*/Source/Core und
       Application/Source muss in einer Datei unter Tests/ vorkommen (in uses
       oder als Name ihrer Testunit "<Unit>.Tests"). Ausnahmen stehen unten mit
       Grund: dünne Adapter auf Betriebssystem, Netz oder Prozess, reine
       Verträge und erzeugte Units, die Update-ConfigDoc prüft.
    2. Jede Testunit Tests/**/*.Tests.pas muss in ihrem Testprojekt stehen,
       sonst läuft sie nie: Tests/Atlas.Tests.dpr, die Units unter Tests/Plugin
       in Tests/Atlas.Plugin.Tests.dpr (#3536); in dem jeweils anderen Projekt
       darf sie nicht stehen.
    3. Eine Ausnahme, die inzwischen Tests hat, ist zu streichen.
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
    5. Testkategorie je Modul (#1455): Jede Testklasse einer Testunit,
       deren Unit zu einem Modul gehört, trägt [Category('<Package>')], z. B.
       [Category('Atlas.IDE.Debugger')]; damit laufen die Tests eines Moduls
       allein (--include:Atlas.IDE.Debugger). Das Package der Unit "<Unit>"
       steht in ihrem Namen (<Package>.*, #3093). Tests des Kerns und von
       Atlas.IDE.Base tragen keine Modulkategorie.
    6. Keine Unit mit ToolsAPI (oder DesignIntf, DockForm, …) im Abschluss von
       Tests/Atlas.Tests.dpr (#3536): Diese Units gibt es nur in designide.dcp, das
       Testprojekt läuft ohne Laufzeit-Packages. Sie gehören mit ihren Tests
       in Tests/Atlas.Plugin.Tests.dpr (Laufzeit-Packages rtl;vcl;designide, sonst
       gilt Rule 4 gleich); dessen dproj muss designide als Laufzeit-Package nennen.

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

$SourceDirs = @(
    'Packages/Atlas.Text',
    'Packages/Atlas.WinBase',
    'Packages/Atlas.Common/Source',
    'Packages/Atlas.Windows/Source',
    'Packages/Atlas.Plugin/Source',
    'Application/Source'
)
# Alle Plugin-Packages (Base und Module, #1456): Packages/Atlas.IDE.*/Source.
$PluginSources = @(Get-ChildItem -Path (Join-Path $Root 'Packages') -Directory -Filter 'Atlas.IDE.*' |
    ForEach-Object { "Packages/$($_.Name)/Source" } | Where-Object { Test-Path (Join-Path $Root $_) })
$SourceDirs += @($PluginSources | ForEach-Object { "$_/Core" })

# Unit → Grund. Nur, was sich ohne Betriebssystem, Netz oder IDE nicht sinnvoll prüfen lässt.
$Exempt = @{
    'Atlas.Windows.Pascal.SystemColors'                = 'GetSysColor des laufenden Systems'
    'Atlas.Windows.Diagnostics.Adapters.DebugOutputSink' = 'schreibt nur über OutputDebugString'
    'Atlas.Windows.Diagnostics.ProcessInfo'             = 'liest Angaben des eigenen Prozesses vom System'
    'Atlas.Windows.Diagnostics.DebugOutput'             = 'Hülle um OutputDebugString'
    'Atlas.Windows.Process.ParentWatcher'               = 'wartet auf das Ende des Elternprozesses'
    'Atlas.Windows.Console.StdStreams'                  = 'Handles der Konsole (stdin/stdout)'
    'Atlas.Plugin.Files.Providers.FolderWatcher'          = 'Ordnerbeobachtung des Systems (ReadDirectoryChangesW)'
    'Atlas.Plugin.Results.CallDiagramTemplate' = 'erzeugt; Update-ArchitectureMap.ps1 prüft sie gegen Aufrufdiagramm.html'
    'Atlas.Plugin.Updates.Providers.HttpSource'         = 'HTTP-Zugriff; die Auswertung testet Atlas.Plugin.Updates.Check'
    'Atlas.IDE.Tracker.Issues.Providers.CiHttp'                      = 'HTTP-Zugriff; die Anbieter testen Atlas.Core.Ci.Providers.*'
    'Atlas.Plugin.Credentials.Providers.Windows'          = 'Anmeldeinformationsverwaltung von Windows'
    'Atlas.IDE.Assistants.Ai.Providers.Http'             = 'HTTP-Zugriff; die Anbieter testen Atlas.Core.AiProviders.*'
    'Atlas.IDE.Build.Tasks.Providers.Process'                 = 'Prozessstart mit Pipe und Job-Objekt; die Befehlszeile testet Atlas.IDE.Build.Tasks.Commands'
    'Atlas.IDE.Tracker.Issues.Providers.Shell'                = 'ShellExecute; die Aufrufer prüfen Adressen und Dateien selbst'
    'Shell.Application'                                 = 'Einstieg des Servers (Prozessstart, Konsole)'
    'Atlas.Windows.Updates.Adapters.Registry'           = 'Registry des Benutzers; die Planung testet Atlas.Common.Updates.KnownPackages'
    'Atlas.Windows.Updates.Adapters.Files'              = 'Dateisystem; Tausch und Rückfall testet Atlas.Common.Updates.FileSwap'
    'Atlas.Windows.Updates.Adapters.Processes'          = 'Prozess- und Modulliste des Systems, Strg+C'
    'Atlas.Windows.Updates.Adapters.Network'            = 'HTTP-Zugriff; die Auswertung testet Atlas.Common.Updates.Prepare'
    'Atlas.Windows.Updates.Adapters.Archive'            = 'Hülle um System.Zip; sichere Einträge testet Atlas.Common.Updates.Archive'
    'Atlas.Windows.Updates.Adapters.Builder'            = 'startet MSBuild der Delphi-Installation'
    'Shell.Update'                                      = 'Einstieg von AtlasUpdate.exe (Befehlszeile, Konsole)'
    'Shell.Update.System'                               = 'setzt nur die Windows-Adapter zusammen'
    'Shell.Monitor'                                     = 'Einstieg von AtlasMonitor.exe (eine Instanz, Fenster); Logik testet Atlas.Common.Monitor.*'
    'Monitor.Hosting.MainForm'                            = 'VCL-Fenster und Symbol im Infobereich; Regeln und Texte testet Atlas.Common.Monitor.*'
    'Monitor.Hosting.CheckOptions'                        = 'VCL-Spalte Optionen des Reiters Prüfen; Befehle und Stand testet Atlas.Common.Monitor.*'
    'Monitor.Hosting.CheckPage'                           = 'VCL-Reiter Prüfen; Aufrufe, Läufe und Ergebnisse testet Atlas.Common.Monitor.*'
    'Monitor.Hosting.AssistantsPage'                      = 'VCL-Reiter KI-Assistenten; Sitzungen, Zeilen und Texte testet Atlas.Common.Monitor.Assistants'
    'Monitor.Hosting.ReportPage'                          = 'VCL-Reiter Bericht mit eingebettetem Browser (WebView2), ohne eigene Logik'
    'Atlas.Windows.Monitor.System'                      = 'Prozesse, Registry (Autostart) und ShellExecute des Systems'
    'Atlas.Windows.Monitor.ChildProcess'                = 'Kindprozess mit CreateProcess und Job-Objekt des Systems'
    'Update.Install'                              = 'Dialog auf der Konsole; Ablauf testet Atlas.Common.Updates.Apply'
    'Atlas.Windows.Profiling.Adapters.Sampler'          = 'hält Threads eines fremden Prozesses an (SuspendThread, StackWalk64); Zusammenfassen und Auflösen testet Atlas.Common.Profiling.Sampling'
}

$testFiles = Get-ChildItem -Path (Join-Path $Root 'Tests') -Recurse -File -Filter '*.pas'
$testText = ($testFiles | ForEach-Object { [IO.File]::ReadAllText($_.FullName) }) -join "`n"
# Alle vollständigen Bezeichner der Tests einmal einsammeln: Eine Unit gilt als genannt, wenn ein ganzer Bezeichner
# (Folge aus Wortzeichen und Punkten) "<Unit>" oder "<Unit>.Tests" lautet. Ein Suchlauf je Unit über den ganzen Text
# dauerte Minuten.
$testNames = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
foreach ($match in [regex]::Matches($testText, '[\w.]+')) { [void]$testNames.Add($match.Value) }
$dpr = [IO.File]::ReadAllText((Join-Path $Root 'Tests/Atlas.Tests.dpr'))
$pluginDpr = [IO.File]::ReadAllText((Join-Path $Root 'Tests/Atlas.Plugin.Tests.dpr'))
$problems = @()
# Tests/Plugin gehört dem zweiten Testprojekt (#3536).
$pluginTestDir = [IO.Path]::GetFullPath((Join-Path $Root 'Tests/Plugin')) + [IO.Path]::DirectorySeparatorChar
function Test-IsPluginTest($File) { $File.FullName.StartsWith($pluginTestDir, [StringComparison]::OrdinalIgnoreCase) }

foreach ($dir in $SourceDirs) {
    $path = Join-Path $Root $dir
    if (-not (Test-Path $path)) { continue }
    foreach ($file in Get-ChildItem -Path $path -Recurse -File -Filter '*.pas') {
        $unit = $file.BaseName
        $tested = $testNames.Contains($unit) -or $testNames.Contains("$unit.Tests")
        $relative = [IO.Path]::GetRelativePath($Root, $file.FullName)
        # Regelkatalog je Sprache und seine Teile je Gruppe: Update-RuleCatalog.ps1 erzeugt und prüft sie, die Tests von
        # Rules.Catalog lesen sie über Rules.Catalog.Data.
        if ($unit -match '^Rules\.Catalog\.Data\.[\w.]+$') { continue }
        if ($Exempt.ContainsKey($unit)) {
            if ($tested) { $problems += "${relative}: hat jetzt Tests, Ausnahme streichen" }
        } elseif (-not $tested) {
            $problems += "${relative}: keine Testunit nennt $unit"
        }
    }
}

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

# Testkategorie je Modul (#1455).
# Das Package einer Unit steht in ihrem Namen (<Package>.*, #3093); Modul-Packages sind die Ordner
# Packages/Atlas.IDE.*, längster Name zuerst.
$domainFolders = @(Get-ChildItem -Path (Join-Path $Root 'Packages') -Directory -Filter 'Atlas.IDE.*' |
    ForEach-Object { $_.Name } | Sort-Object Length -Descending)
if ($domainFolders.Count -gt 0) {
    foreach ($file in $testFiles | Where-Object { $_.Name -like '*.Tests.pas' }) {
        $unit = $file.BaseName.Substring(0, $file.BaseName.Length - '.Tests'.Length)
        $text = [IO.File]::ReadAllText($file.FullName)
        $relative = [IO.Path]::GetRelativePath($Root, $file.FullName)
        $package = $domainFolders | Where-Object { $unit.StartsWith("$_.", [StringComparison]::OrdinalIgnoreCase) } |
            Select-Object -First 1
        if ($package -eq 'Atlas.IDE.Base') { $package = $null }
        foreach ($m in [regex]::Matches($text, '(?m)^[ \t]*\[TestFixture[^\]\r\n]*\]\s*((?:\[[^\]\r\n]*\]\s*)*)(\w+)\s*=\s*class\b')) {
            $attributes = $m.Groups[1].Value
            $class = $m.Groups[2].Value
            $categories = @([regex]::Matches($attributes, "Category\('(Atlas\.IDE\.\w+)'\)") | ForEach-Object { $_.Groups[1].Value })
            if ($package -and $categories -notcontains $package) {
                $problems += "${relative}: $class ohne [Category('$package')] (Testkategorie je Modul, #1455)"
            }
            foreach ($category in $categories) {
                if ($category -ne $package) {
                    $expected = if ($package) { $package } else { 'Kern, ohne Modulkategorie' }
                    $problems += "${relative}: $class trägt [Category('$category')], gehört aber zu $expected"
                }
            }
        }
    }
}

if ($problems.Count -gt 0) {
    Write-Host 'Fehlende Tests (#415):' -ForegroundColor Red
    $problems | Sort-Object | ForEach-Object { Write-Host "  $_" }
    exit 1
}

Write-Host 'Jede Unit mit Logik hat Tests, jede Testunit läuft.' -ForegroundColor Green
exit 0
