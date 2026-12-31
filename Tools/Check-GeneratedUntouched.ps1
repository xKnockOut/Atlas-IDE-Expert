<#
.SYNOPSIS
    Prüft, dass ein Pull Request erzeugte Dateien nicht ändert (Pull Requests nach Prepare/**).

.DESCRIPTION
    Parallele Pull Requests kollidierten bei fast jedem Merge an erzeugten Dateien (Mcp.Internals.DocsIndexData,
    Rules.Internals.Catalog.Data*, *SchemaData, Einstellungs- und Regeldoku). Darum erzeugt sie auf Prepare/** die CI
    (Tools/Update-Generated.ps1) und schreibt sie nach jedem Merge zurück (Workflow erzeugte-dateien.yml);
    ein Pull Request ändert sie nicht. Lokal vor dem Test neu erzeugen, vor dem Commit zurücksetzen:
    git checkout <Ziel> -- (pwsh Tools/Check-GeneratedUntouched.ps1 -ListFiles)

    Reine erzeugte Dateien müssen gegenüber -Base unverändert sein. Gemischte Dateien (README.md, README_DE.md
    und die Seiten Code-Analyse/Code-analysis: von Hand gepflegt, nur die Regelzahlen sind erzeugt) dürfen sich
    ändern, aber nicht nur in den Ziffern der Zeilen mit einem Text aus numbersIn („check rules“, „Prüfregeln“).
    Beide Listen stehen in Tools/CI/generated-files.json, dieselbe Regel wendet check_ci an.
    Ausnahme für Abgleiche mit main-merging: Label „erzeugte-dateien-ok“ am Pull Request (die CI setzt
    ALLOW_GENERATED=1).

    Exit-Code 0: unverändert, 1: erzeugte Dateien geändert, 2: Vergleichsstand fehlt.

.PARAMETER Base
    Vergleichsstand (Ziel des Pull Requests).
.PARAMETER ListFiles
    Nur die Pfade der erzeugten Dateien ausgeben (ohne die gemischten).
#>
param([string] $Base = '', [switch] $ListFiles)
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Set-Location $Root

# Liste der erzeugten Dateien: Tools/CI/generated-files.json (dieselbe Quelle wie get_generated_files, #3855).
$Table = Get-Content -Raw -Encoding utf8 (Join-Path $Root 'Tools/CI/generated-files.json') | ConvertFrom-Json
$Pure = @(& git ls-files -- @($Table.files | ForEach-Object { $_.path }))

if ($ListFiles) { $Pure; exit 0 }
if (-not $Base) { Write-Error '-Base fehlt'; exit 2 }
if ($env:ALLOW_GENERATED -eq '1') { Write-Host 'Erzeugte Dateien: Ausnahme (Label erzeugte-dateien-ok).'; exit 0 }

# Ohne den Stand liefern git diff und git show nichts, und alles gälte als unverändert.
& git rev-parse --verify --quiet "$Base^{commit}" *> $null
if ($LASTEXITCODE -ne 0) {
    Write-Host "::error::Vergleichsstand '$Base' fehlt (git fetch origin <Branch>)."
    exit 2
}

$Problems = [System.Collections.Generic.List[string]]::new()
$Changed = @(& git diff --name-only $Base HEAD -- $Pure)
foreach ($File in $Changed) { $Problems.Add($File) }

function Normalize([string] $Text, [string] $Pattern) {
    $Lines = foreach ($Line in ($Text -split '\r?\n')) {
        if ($Line -match $Pattern) { [regex]::Replace($Line, '\d+', '#') } else { $Line }
    }
    $Lines -join "`n"
}
foreach ($Entry in $Table.mixed) {
    $File = $Entry.path
    $Pattern = ($Entry.numbersIn | ForEach-Object { [regex]::Escape($_) }) -join '|'
    & git diff --quiet $Base HEAD -- $File
    if ($LASTEXITCODE -eq 0) { continue }
    # git show liefert Zeilen ohne den letzten Umbruch; ohne Kürzen wären die Fassungen immer verschieden.
    $Old = ((& git show "${Base}:$File") -join "`n").TrimEnd()
    $New = (Get-Content -Raw -Encoding utf8 $File).TrimEnd()
    if ((Normalize $Old $Pattern) -cne (Normalize $New $Pattern)) { continue }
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
