<#
.SYNOPSIS
    Berechnet die Fehlalarmquote je Regel aus den Bewertungen (#152).

.DESCRIPTION
    Liest Tests/Referenzprojekt/bewertungen.csv (Spalten Regel-ID, Datei,
    Zeile, Bewertung, Datum; Bewertung "richtig" oder "falsch") und gibt je
    Regel die Anzahl richtiger und falscher Treffer sowie die Fehlalarmquote
    aus. Dieselbe Rechnung steckt in TGoldenCorpus.Rates.

    Die Bewertungsdatei eines Korpuslaufs (AtlasServer --run-corpus, #3857,
    bewertungen.csv neben der Korpusliste) hat dieselben Spalten; ihre Stichprobe
    steht dort als "offen", bis sie bewertet ist. Offene Zeilen zählen nicht zur
    Quote und stehen in der Spalte Offen. Trenner ist Komma oder Semikolon (so
    speichert Excel mit deutschem Gebietsschema), erkannt an der Kopfzeile.

    Exit-Code 0: in Ordnung. 1: ungültige Bewertung in der Datei.

.EXAMPLE
    pwsh Tools/Get-RuleQuality.ps1
    pwsh Tools/Get-RuleQuality.ps1 -Path andere.csv
    pwsh Tools/Get-RuleQuality.ps1 -Path korpus/bewertungen.csv
#>
[CmdletBinding()]
param(
    [string] $Path = (Join-Path (Split-Path -Parent $PSScriptRoot) 'Tests/Referenzprojekt/bewertungen.csv')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$header = [string] (Get-Content -Path $Path -Encoding utf8 -TotalCount 1)
$delimiter = if ($header.Contains(';')) { ';' } else { ',' }
$rows = @(Import-Csv -Path $Path -Encoding utf8 -Delimiter $delimiter)
$invalid = @($rows | Where-Object { $_.Bewertung -notin @('richtig', 'falsch', 'offen') })
if ($invalid.Count -gt 0) {
    foreach ($row in $invalid) {
        Write-Error "Ungültige Bewertung '$($row.Bewertung)' für $($row.'Regel-ID') in $($row.Datei):$($row.Zeile)" -ErrorAction Continue
    }
    exit 1
}

if ($rows.Count -eq 0) {
    Write-Host 'Noch keine Bewertungen.'
    exit 0
}

$rows | Group-Object -Property 'Regel-ID' | Sort-Object Name | ForEach-Object {
    $correct = @($_.Group | Where-Object Bewertung -eq 'richtig').Count
    $wrong = @($_.Group | Where-Object Bewertung -eq 'falsch').Count
    $open = @($_.Group | Where-Object Bewertung -eq 'offen').Count
    $rate = '-'
    if ($correct + $wrong -gt 0) {
        $rate = '{0:P1}' -f ($wrong / ($correct + $wrong))
    }
    [pscustomobject]@{
        Regel = $_.Name
        Richtig = $correct
        Falsch = $wrong
        Offen = $open
        Fehlalarmquote = $rate
    }
} | Format-Table -AutoSize | Out-String -Width 200
