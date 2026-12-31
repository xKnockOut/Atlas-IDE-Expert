<#
.SYNOPSIS
    Erzeugt alle erzeugten Dateien neu (Regelkatalog, Konfigurationsdoku, Schema-Units, Suchindex der Doku,
    Unit-Listen der Testprojekte).

.DESCRIPTION
    Ruft Tools/Update-RuleCatalog.ps1, dann Tools/Update-ConfigDoc.ps1 auf (die Reihenfolge zählt: der Suchindex der
    Doku liest die Regelzahlen, die der Regelkatalog in docs/features schreibt), danach Tools/Update-TestProjects.ps1
    für die Unit-Listen der Testprojekte (#4385; zuletzt, damit sie auch neu erzeugte Units findet), und prüft zum
    Schluss Katalog und Doku mit -Check. Die CI ruft das in Pull Requests nach Prepare/** vor Bau und Prüfungen auf; der
    Workflow erzeugte-dateien.yml schreibt das Ergebnis nach jedem Merge zurück (docs/Zusammenfuehren.md).
#>
$ErrorActionPreference = 'Stop'
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
& (Join-Path $Here 'Update-RuleCatalog.ps1')
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& (Join-Path $Here 'Update-ConfigDoc.ps1')
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& (Join-Path $Here 'Update-TestProjects.ps1')
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& (Join-Path $Here 'Update-RuleCatalog.ps1') -Check
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& (Join-Path $Here 'Update-ConfigDoc.ps1') -Check
exit $LASTEXITCODE
