<#
.SYNOPSIS
    Schreibt die Unit-Listen der beiden Testprojekte aus dem Verzeichnisbaum (#4385).

.DESCRIPTION
    Tests/Atlas.Tests und Tests/Atlas.Plugin.Tests nennen jede Unit mit Pfad in der .dpr (uses … in '…') und in der
    .dproj (DCCReference). Beide Listen folgen aus dem Quelltext:
    - Atlas.Plugin.Tests: die Units unter Tests/Plugin (mit ToolsAPI, #3536),
    - Atlas.Tests: alle übrigen Units unter Tests (ohne die Beispiele für Compiler und Regeln, siehe $SampleFolders);
      Hilfsunits, die nur die Plugin-Tests brauchen, nicht,
    - dazu in beiden, was diese Units über uses erreichen, auch über weitere Units hinweg (sonst F2613). Units der
      Packages im Suchpfad des Projekts (Atlas.Text, Atlas.Common, …) findet Delphi ohne Eintrag.
    Sortiert nach dem Namen. Alles andere in den vier Dateien bleibt stehen: Units ohne Pfad am Anfang der
    uses-Klausel, Programmrumpf und Projektoptionen.

    Auf Prepare/** ruft die CI das Skript über Update-Generated.ps1 auf und schreibt die Dateien nach dem Merge
    zurück; Pull Requests ändern sie nicht (docs/Zusammenfuehren.md). Lokal nach neuen Units oder uses-Klauseln
    ausführen, vor dem Bau.

    Exit-Code 0: geschrieben bzw. aktuell, 1: mit -Check nicht aktuell, 2: Aufbau nicht erkannt oder Name doppelt.

.PARAMETER Check
    Nur prüfen, nichts schreiben.

.EXAMPLE
    pwsh Tools/Update-TestProjects.ps1
#>
[CmdletBinding()]
param(
    [switch] $Check,
    [string] $Root = (Split-Path -Parent $PSScriptRoot)
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'TestProjects.ps1')
$Root = [IO.Path]::GetFullPath($Root)
$TestFolder = Join-Path $Root 'Tests'
$PluginFolder = 'Tests/Plugin/'
# Beispielquellen für Compiler, Regeln und Selbsttest: gehören zu keinem Testprojekt.
$SampleFolders = 'Tests/Compilermeldungen/', 'Tests/DccFaelle/', 'Tests/Referenzprojekt/', 'Tests/Data/', 'Tests/Ide/'

function Stop-Update([string] $Message) {
    Write-Host "::error::$Message"
    exit 2
}

function Get-RelativePath([string] $Path) { [IO.Path]::GetRelativePath($Root, $Path).Replace('\', '/') }

# Name (klein) -> Datei für alle .pas unter $Folders; doppelte Namen brechen ab, weil Delphi nur eine davon fände.
function Get-UnitFiles($Folders) {
    $files = @{}
    foreach ($folder in $Folders | Where-Object { Test-Path $_ }) {
        foreach ($file in Get-ChildItem -Path $folder -Recurse -File -Filter '*.pas') {
            $relative = Get-RelativePath $file.FullName
            if ($SampleFolders | Where-Object { $relative.StartsWith($_, [StringComparison]::OrdinalIgnoreCase) }) { continue }
            $key = $file.BaseName.ToLowerInvariant()
            if ($files.ContainsKey($key)) {
                Stop-Update "Unit $($file.BaseName) gibt es zweimal: $(Get-RelativePath $files[$key].FullName) und $relative"
            }
            $files[$key] = $file
        }
    }
    return $files
}

# Name des Formulars aus der ersten Zeile der .dfm, '' ohne .dfm.
function Get-FormName($File) {
    $dfm = [IO.Path]::ChangeExtension($File.FullName, '.dfm')
    if (-not (Test-Path $dfm)) { return '' }
    $first = [IO.File]::ReadAllLines($dfm)[0]
    if ($first -notmatch '^\s*(?:object|inherited|inline)\s+(\w+)\s*:') { Stop-Update "$(Get-RelativePath $dfm): erste Zeile nennt kein Formular" }
    return $Matches[1]
}

# Inhalt der .dpr mit der neuen Liste. Die Liste reicht vom ersten Eintrag mit Pfad bis zum Ende der uses-Klausel.
function Get-NewProgram([string] $Text, [string] $Name, $Units) {
    $entry = "[ \t]*[\w.]+ in '[^'\r\n]+'(?: *\{[^}\r\n]*\})?"
    $list = [regex]::Match($Text, "(?m)^$entry[,;]")
    $end = if ($list.Success) { $Text.IndexOf(";", $list.Index) } else { -1 }
    if ($end -lt 0) { Stop-Update "Tests/$Name.dpr: keine uses-Klausel mit Pfaden gefunden" }
    foreach ($line in $Text.Substring($list.Index, $end + 1 - $list.Index) -split '\r?\n') {
        if ($line -notmatch "^$entry[,;]$") {
            Stop-Update "Tests/$Name.dpr: '$($line.Trim())' steht zwischen den Units mit Pfad; Units ohne Pfad gehören davor"
        }
    }
    $lines = foreach ($unit in $Units) {
        $form = if ($unit.Form) { " {$($unit.Form): TFrame}" } else { '' }
        "  $($unit.Name) in '$($unit.Path)'$form"
    }
    return $Text.Substring(0, $list.Index) + ($lines -join ",`r`n") + $Text.Substring($end)
}

# Inhalt der .dproj mit den neuen DCCReference-Einträgen anstelle der alten.
function Get-NewProject([string] $Text, [string] $Name, $Units) {
    $entry = '[ \t]*<DCCReference Include="[^"]*"(?:/>|>.*?</DCCReference>)\r?\n'
    $list = [regex]::Match($Text, "(?s)(?:$entry)+")
    if (-not $list.Success -or [regex]::Matches($Text, '<DCCReference ').Count -ne [regex]::Matches($list.Value, '<DCCReference ').Count) {
        Stop-Update "Tests/$Name.dproj: die DCCReference-Einträge stehen nicht an einer Stelle"
    }
    $lines = foreach ($unit in $Units) {
        if ($unit.Form) {
            "        <DCCReference Include=`"$($unit.Path)`">"
            "            <Form>$($unit.Form)</Form>"
            '            <FormType>dfm</FormType>'
            '            <DesignClass>TFrame</DesignClass>'
            '        </DCCReference>'
        } else {
            "        <DCCReference Include=`"$($unit.Path)`"/>"
        }
    }
    return $Text.Substring(0, $list.Index) + (($lines | ForEach-Object { "$_`r`n" }) -join '') + $Text.Substring($list.Index + $list.Length)
}

# Erreichte Units eines Projekts: Name (klein) -> Datei.
function Get-Reached([hashtable] $Files, $Sources) {
    $reached = @{}
    foreach ($file in $Sources) { $reached[$file.BaseName.ToLowerInvariant()] = '' }
    Add-ReachedUnits $reached $Files @() $Root
    return $reached
}

function Get-Units([hashtable] $Reached, [hashtable] $Files) {
    $names = [string[]]@($Reached.Keys | ForEach-Object { $Files[$_].BaseName })
    [Array]::Sort($names, [StringComparer]::OrdinalIgnoreCase)
    foreach ($name in $names) {
        $file = $Files[$name.ToLowerInvariant()]
        [pscustomobject]@{
            Name = $name
            Path = [IO.Path]::GetRelativePath($TestFolder, $file.FullName).Replace('/', '\')
            Form = Get-FormName $file
        }
    }
}

# Neue Inhalte erst alle bilden, dann schreiben: Ein Fehler lässt alle vier Dateien, wie sie sind.
$contents = [ordered]@{}
function Add-Project([string] $Name, $Units) {
    foreach ($kind in 'dpr', 'dproj') {
        $path = "Tests/$Name.$kind"
        $old = [IO.File]::ReadAllText((Join-Path $Root $path))
        $new = if ($kind -eq 'dpr') { Get-NewProgram $old $Name $Units } else { Get-NewProject $old $Name $Units }
        if ($old -cne $new) { $contents[$path] = @{ Old = $old; New = $new } }
    }
}

function Get-ProjectFiles([string] $Name) {
    $dproj = [IO.File]::ReadAllText((Join-Path $Root "Tests/$Name.dproj"))
    return Get-UnitFiles (@(Get-ListedPackageFolders $Root $dproj) + @('Application/Source', 'Setup', 'Tests' | ForEach-Object { Join-Path $Root $_ }))
}

$pluginFiles = Get-ProjectFiles 'Atlas.Plugin.Tests'
$mainFiles = Get-ProjectFiles 'Atlas.Tests'
$testUnits = @($mainFiles.Values | Where-Object { (Get-RelativePath $_.FullName).StartsWith('Tests/') })
$isPlugin = { (Get-RelativePath $_.FullName).StartsWith($PluginFolder, [StringComparison]::OrdinalIgnoreCase) }
$plugin = Get-Reached $pluginFiles @($testUnits | Where-Object $isPlugin)

# Eine Hilfsunit gehört nur dann allein zu den Plugin-Tests, wenn sie dort und von keiner anderen Testunit gebraucht wird.
$others = @($testUnits | Where-Object { -not ($_ | Where-Object $isPlugin) })
$shared = @($others | Where-Object { $_.Name -notlike '*.Tests.pas' -and $plugin.ContainsKey($_.BaseName.ToLowerInvariant()) })
$main = Get-Reached $mainFiles @($others | Where-Object { $shared -notcontains $_ })

Add-Project 'Atlas.Tests' @(Get-Units $main $mainFiles)
Add-Project 'Atlas.Plugin.Tests' @(Get-Units $plugin $pluginFiles)

if ($contents.Count -eq 0) {
    Write-Host 'Unit-Listen der Testprojekte sind aktuell.'
    exit 0
}
foreach ($path in $contents.Keys) {
    if ($Check) {
        Write-Host "${path}: nicht aktuell (pwsh Tools/Update-TestProjects.ps1)"
        Compare-Object ($contents[$path].Old -split '\r?\n') ($contents[$path].New -split '\r?\n') | Select-Object -First 20 |
            ForEach-Object { Write-Host "  $(if ($_.SideIndicator -eq '=>') { '+' } else { '-' }) $($_.InputObject.Trim())" }
    } else {
        [IO.File]::WriteAllText((Join-Path $Root $path), $contents[$path].New, [Text.UTF8Encoding]::new($true))
        Write-Host "$path geschrieben."
    }
}
exit ([int][bool]$Check)
