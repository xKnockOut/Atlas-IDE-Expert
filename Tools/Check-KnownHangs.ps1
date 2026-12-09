<#
.SYNOPSIS
    Prüft Setup/known-hangs.json, die bekannten Ursachen von Hängern für die Auswertung des Diagnosepakets (#3636).

.DESCRIPTION
    Prüft dasselbe wie der Leser (Atlas.Text.HangReport.Known), damit ein Release keine Datei mitbringt, die die
    Auswertung später verwirft, und dazu die Schreibweise der Schlüssel:
    - Format 1, höchstens 500 Einträge, nur die bekannten Schlüssel.
    - id: Kleinbuchstaben, Ziffern und Bindestriche (nicht am Anfang), eindeutig.
    - origin: atlas (Vorgabe), ide oder environment.
    - Mindestens eines von activity, routines (Liste nicht leerer Namen) und module.
    - issue: ganze Zahl über 0; fixedIn: gültige Version, nur bei origin atlas.
    - title, titleEn, explanation und explanationEn je vorhanden und höchstens 2000 Zeichen lang.

    Exit-Code 0: in Ordnung, 1: Fehler.

.EXAMPLE
    pwsh Tools/Check-KnownHangs.ps1
#>
[CmdletBinding()]
param(
    [string] $Root = (Split-Path -Parent $PSScriptRoot)
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$File = Join-Path $Root 'Setup/known-hangs.json'
$Errors = [System.Collections.Generic.List[string]]::new()
$MaxEntries = 500
$MaxText = 2000
$FileKeys = @('format', 'hangs')
$EntryKeys = @('id', 'origin', 'activity', 'routines', 'module', 'issue', 'fixedIn', 'title', 'titleEn',
    'explanation', 'explanationEn')
$Identifier = '(?:0|[1-9]\d*|\d*[A-Za-z-][0-9A-Za-z-]*)'
# Wie TUpdateVersions.IsValidVersion (cSemVerPattern).
$SemVer = "^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(-$Identifier(\.$Identifier)*)?(\+[0-9A-Za-z-]+(\.[0-9A-Za-z-]+)*)?`$"

function Text($Entry, [string] $Name) {
    if (-not $Entry.ContainsKey($Name) -or $Entry[$Name] -isnot [string]) { return '' }
    return $Entry[$Name].Trim()
}

function CheckTexts($Entry, [string] $Where) {
    foreach ($Name in 'title', 'titleEn', 'explanation', 'explanationEn') {
        $Value = Text $Entry $Name
        if ($Value -eq '') {
            $Errors.Add("${Where}: $Name fehlt")
        } elseif ($Value.Length -gt $MaxText) {
            $Errors.Add("${Where}: $Name ist länger als $MaxText Zeichen")
        }
    }
}

function CheckLocation($Entry, [string] $Where) {
    $Routines = $null
    if ($Entry.ContainsKey('routines')) {
        $Routines = @($Entry['routines'])
        $Bad = @($Routines | Where-Object { $_ -isnot [string] -or $_.Trim() -eq '' })
        if ($Entry['routines'] -isnot [System.Collections.IList] -or $Bad.Count -gt 0) {
            $Errors.Add("${Where}: routines muss eine Liste nicht leerer Namen sein")
        }
    }
    $HasRoutines = $null -ne $Routines -and $Routines.Count -gt 0
    if ((Text $Entry 'activity') -eq '' -and (Text $Entry 'module') -eq '' -and -not $HasRoutines) {
        $Errors.Add("${Where}: activity, routines oder module ist nötig")
    }
}

function CheckReferences($Entry, [string] $Where, [string] $Origin) {
    if ($Entry.ContainsKey('issue')) {
        $Issue = $Entry['issue']
        if (($Issue -isnot [int] -and $Issue -isnot [long]) -or $Issue -le 0 -or $Issue -gt [int]::MaxValue) {
            $Errors.Add("${Where}: issue muss eine Zahl über 0 sein")
        }
    }
    if ($Entry.ContainsKey('fixedIn')) {
        $Version = Text $Entry 'fixedIn'
        if ($Version -notmatch $SemVer) {
            $Errors.Add("${Where}: fixedIn muss eine Version sein")
        } elseif ($Origin -ne 'atlas') {
            $Errors.Add("${Where}: fixedIn passt nur zu origin atlas")
        }
    }
}

function CheckEntry($Entry, [int] $Index, $Seen) {
    $Where = "hangs[$Index]"
    if ($Entry -isnot [System.Collections.IDictionary]) {
        $Errors.Add("${Where}: muss ein Objekt sein")
        return
    }
    foreach ($Key in $Entry.Keys) {
        if ($Key -cnotin $EntryKeys) { $Errors.Add("${Where}: unbekannter Schlüssel $Key") }
    }
    $Id = Text $Entry 'id'
    if ($Id -cnotmatch '^[a-z0-9][a-z0-9-]*$') {
        $Errors.Add("${Where}: id muss aus Kleinbuchstaben, Ziffern und Bindestrichen bestehen")
    } elseif ($Seen.ContainsKey($Id)) {
        $Errors.Add("${Where}: id $Id doppelt")
    }
    $Seen[$Id] = $true
    if ($Id -ne '') { $Where = "$Where ($Id)" }
    $Origin = (Text $Entry 'origin').ToLowerInvariant()
    if ($Origin -eq '') { $Origin = 'atlas' }
    if ($Origin -notin 'atlas', 'ide', 'environment') {
        $Errors.Add("${Where}: origin muss atlas, ide oder environment sein")
    }
    CheckLocation $Entry $Where
    CheckReferences $Entry $Where $Origin
    CheckTexts $Entry $Where
}

if (-not (Test-Path $File)) {
    Write-Host "Fehler: $File fehlt"
    exit 1
}
try {
    $Json = Get-Content -Raw -Encoding utf8 $File | ConvertFrom-Json -AsHashtable
} catch {
    Write-Host "Fehler: known-hangs.json ist kein gültiges JSON ($($_.Exception.Message))"
    exit 1
}
if ($Json -isnot [System.Collections.IDictionary]) {
    Write-Host 'Fehler: known-hangs.json muss ein Objekt sein'
    exit 1
}
foreach ($Key in $Json.Keys) {
    if ($Key -cnotin $FileKeys) { $Errors.Add("unbekannter Schlüssel $Key") }
}
$Format = $Json['format']
if (($Format -isnot [int] -and $Format -isnot [long]) -or $Format -ne 1) {
    $Errors.Add('format muss 1 sein')
}
$Hangs = @()
if ($Json.ContainsKey('hangs') -and $Json['hangs'] -is [System.Collections.IList]) {
    $Hangs = @($Json['hangs'])
} else {
    $Errors.Add('hangs muss eine Liste sein')
}
if ($Hangs.Count -gt $MaxEntries) { $Errors.Add("mehr als $MaxEntries Einträge") }
$Seen = @{}
for ($Index = 0; $Index -lt $Hangs.Count; $Index++) {
    CheckEntry $Hangs[$Index] $Index $Seen
}

if ($Errors.Count -gt 0) {
    $Errors | ForEach-Object { Write-Host "Fehler: $_" }
    exit 1
}
Write-Host "known-hangs.json: $($Hangs.Count) bekannte Ursachen in Ordnung."
