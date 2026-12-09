<#
.SYNOPSIS
    Prüft, dass ein Pull Request erzeugte Dateien nicht ändert (Pull Requests nach Prepare/**).

.DESCRIPTION
    Parallele Pull Requests kollidierten bei fast jedem Merge an erzeugten Dateien (Mcp.DocsIndexData,
    Rules.Catalog.Data*, *SchemaData, Einstellungs- und Regeldoku). Darum erzeugt sie auf Prepare/** die CI
    (Tools/Update-Generated.ps1) und schreibt sie nach jedem Merge zurück (Workflow erzeugte-dateien.yml);
    ein Pull Request ändert sie nicht. Lokal vor dem Test neu erzeugen, vor dem Commit zurücksetzen:
    git checkout <Ziel> -- (pwsh Tools/Check-GeneratedUntouched.ps1 -ListFiles)

    Reine erzeugte Dateien müssen gegenüber -Base unverändert sein. In README.md, README_DE.md und den
    Seiten Code-Analyse/Code-analysis (von Hand gepflegt, nur die Regelzahlen sind erzeugt) zählen Änderungen
    in Zeilen mit „check rules“ oder „Prüfregeln“ nicht als Unterschied, wenn nur Ziffern abweichen.
    Ausnahme für Abgleiche mit main-merging: Label „erzeugte-dateien-ok“ am Pull Request (die CI setzt
    ALLOW_GENERATED=1).

.PARAMETER Base
    Vergleichsstand (Ziel des Pull Requests).
.PARAMETER ListFiles
    Nur die Pfade der erzeugten Dateien ausgeben (ohne die gemischten).
#>
param([string] $Base = '', [switch] $ListFiles)
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Set-Location $Root

$Pure = @(& git ls-files -- 'Application/Source/Features/Mcp/Mcp.DocsIndexData.pas' 'Application/Source/Features/Rules/Rules.Catalog.Data*.pas' `
    'Packages/Atlas.Plugin/Source/Settings/Atlas.Plugin.Settings.SchemaData.pas' `
    'Packages/Atlas.Plugin/Source/Settings/Atlas.Plugin.Settings.PluginSchemaData.pas' `
    'Packages/Atlas.Plugin/Source/Settings/Atlas.Plugin.Settings.ProfileData.pas' `
    'Packages/Atlas.Common/Source/Configuration/Internals/Atlas.Common.Configuration.Internals.ScopeData.pas' `
    'docs/Konfiguration.md' 'docs/en/Configuration.md' 'docs/Einstellungen.md' 'docs/en/Settings.md' 'docs/Regeln.md' 'docs/en/Rules.md')
$Mixed = @('README.md', 'README_DE.md', 'docs/features/en/Code-analysis.md', 'docs/features/de/Code-Analyse.md')

if ($ListFiles) { $Pure; exit 0 }
if (-not $Base) { Write-Error '-Base fehlt'; exit 2 }
if ($env:ALLOW_GENERATED -eq '1') { Write-Host 'Erzeugte Dateien: Ausnahme (Label erzeugte-dateien-ok).'; exit 0 }

$Problems = [System.Collections.Generic.List[string]]::new()
$Changed = @(& git diff --name-only $Base HEAD -- $Pure)
foreach ($File in $Changed) { $Problems.Add($File) }

function Normalize([string] $Text) {
    $Lines = foreach ($Line in ($Text -split '\r?\n')) {
        if ($Line -match 'check rules|Prüfregeln') { [regex]::Replace($Line, '\d+', '#') } else { $Line }
    }
    $Lines -join "`n"
}
foreach ($File in $Mixed) {
    & git diff --quiet $Base HEAD -- $File
    if ($LASTEXITCODE -eq 0) { continue }
    $Old = (& git show "${Base}:$File") -join "`n"
    $New = Get-Content -Raw -Encoding utf8 $File
    if ((Normalize $Old) -cne (Normalize $New)) { continue }
    $Problems.Add("$File (nur Regelzahlen)")
}
if ($Problems.Count -gt 0) {
    Write-Host 'Der Pull Request ändert erzeugte Dateien; auf Prepare/** erzeugt sie die CI und schreibt sie nach dem Merge zurück:'
    foreach ($P in $Problems) { Write-Host "  $P" }
    Write-Host 'Zurücksetzen: git checkout <Ziel> -- <Dateien>   (Liste: pwsh Tools/Check-GeneratedUntouched.ps1 -ListFiles)'
    Write-Host 'Abgleich mit main-merging: Label erzeugte-dateien-ok setzen. Siehe docs/Zusammenfuehren.md.'
    exit 1
}
Write-Host 'Erzeugte Dateien unverändert.'
exit 0
