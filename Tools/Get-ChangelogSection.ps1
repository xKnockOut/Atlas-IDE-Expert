<#
.SYNOPSIS
    Gibt den Abschnitt einer Version aus CHANGELOG.md aus (für die Release-Notizen, #83); ältere Hauptversionen
    aus docs/changelog/CHANGELOG-<Hauptversion>.x.md.

.EXAMPLE
    pwsh Tools/Get-ChangelogSection.ps1 -Version 0.2.0
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $Version,
    [string] $Root = (Split-Path -Parent $PSScriptRoot)
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Ältere Hauptversionen stehen in docs/changelog/CHANGELOG-<Hauptversion>.x.md (docs/Release.md, „Changelog je
# Hauptversion“); die laufende in CHANGELOG.md.
function Get-Section([string] $APath) {
    if (-not (Test-Path $APath)) { return '' }
    $mInside = $false
    $mResult = foreach ($mLine in (Get-Content $APath)) {
        if ($mLine -match '^## \[') {
            if ($mInside) { break }
            $mInside = $mLine -match "^## \[$([regex]::Escape($Version))\]"
            continue
        }
        # Markierungen für whatsnew.json (#756, Update-WhatsNew.ps1) gehören nicht in die Release-Notizen.
        if ($mInside) { $mLine -replace '\s*<!--\s*whatsnew\b.*?-->', '' }
    }
    return ($mResult -join "`n").Trim()
}

$Section = Get-Section (Join-Path $Root 'CHANGELOG.md')
if (-not $Section -and $Version -match '^(\d+)\.') {
    $Section = Get-Section (Join-Path $Root "docs/changelog/CHANGELOG-$($Matches[1]).x.md")
}
$Section
