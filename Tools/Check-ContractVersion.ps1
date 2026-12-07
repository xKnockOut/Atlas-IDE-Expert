<#
.SYNOPSIS
    Prüft, dass die Vertragsversion von Base das Release nennt, das gerade entsteht.

.DESCRIPTION
    cAtlasCoreContractVersion (Atlas.IDE.Base.Foundation.Modules) schützt Module vor einem Base aus einem anderen
    Stand (Modulregel 7). Base und Module werden immer gemeinsam gebaut und ausgeliefert; die Nummer leitet sich
    deshalb aus der Atlas-Version ab: Major * 10000 + Minor * 100 + Patch (2.4.0 = 20400, 2.3.5 = 20305).
    Jedes Release trägt so eine eigene Nummer, auch wenn Hauptzweig und Wartungszweige parallel Base ändern;
    früher zählte eine laufende Nummer auf beiden Zweigen hoch, und dieselbe Nummer bezeichnete zwei
    verschiedene Stände von Base (2.4 stand auf 38 wie v2.3.2). Parallele Pull Requests setzen denselben Wert.

    Geprüft wird:
    - Die Nummer ist im Schema (mindestens 10000; Minor und Patch bleiben unter 100).
    - Sie ist nicht kleiner als die Version in TAtlasVersion.cVersion (Atlas.Text.Product.Version). Mit
      Tools/Set-Version.ps1 setzt das Release beide gleich.
    - Hat sich unter Packages/Atlas.IDE.Base/Source seit dem neuesten Release-Tag (v*) im Stand etwas
      geändert, nennt sie ein Release nach diesem Tag. Sonst ist sie auf das kommende Release zu setzen
      (Hauptzweig: nächstes Minor-Release, Wartungszweig Release/vX.Y.Z: X.Y.Z).
      Ist der neueste Tag eine Vorabversion (v2.4.0-rc.1), genügt ihre Nummer: Das Release entsteht noch.
    - Mit -Base <Ref> (Ziel des Pull Requests): Nennt das Ziel schon ein Release nach dem Tag, darf der Pull
      Request sie nicht ändern.

    Braucht die Release-Tags (git fetch --tags) und den Stand des Tags.

.EXAMPLE
    pwsh Tools/Check-ContractVersion.ps1 -Base origin/main-merging
#>
[CmdletBinding()]
param(
    [string] $Root = (Split-Path -Parent $PSScriptRoot),
    [string] $Base = ''
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$RelPath = 'Packages/Atlas.IDE.Base/Source/Foundation/Atlas.IDE.Base.Foundation.Modules.pas'
# Frühere Orte der Unit: Ziel-Branches vor dem Umzug lesen sie dort.
$OlderPaths = @('Packages/Atlas.IDE.Base/Source/Core/Modules/Atlas.Core.Modules.Contract.pas')
$VersionPath = 'Packages/Atlas.Text/Source/Product/Atlas.Text.Product.Version.pas'
$Pattern = 'cAtlasCoreContractVersion\s*=\s*(\d+)\s*;'

function Get-ContractVersion([string] $Text, [string] $Where) {
    $Match = [regex]::Match($Text, $Pattern)
    if (-not $Match.Success) { throw "cAtlasCoreContractVersion nicht gefunden ($Where)" }
    return [int]$Match.Groups[1].Value
}

function Get-VersionAt([string] $Ref) {
    foreach ($path in @($RelPath) + $OlderPaths) {
        $Text = (& git -C $Root show "${Ref}:$path" 2>$null) -join "`n"
        if ($LASTEXITCODE -eq 0) { return Get-ContractVersion $Text $Ref }
    }
    throw "$RelPath im Stand $Ref nicht lesbar (auch nicht unter $($OlderPaths -join ', '))"
}

function ConvertTo-ContractNumber([string] $SemVer) {
    # 2.4.0-rc.1 -> 20400; Vorabversionen tragen die Nummer ihres Releases.
    $mMatch = [regex]::Match($SemVer, '^v?(\d+)\.(\d+)\.(\d+)')
    if (-not $mMatch.Success) { throw "'$SemVer' ist keine Version" }
    return [int]$mMatch.Groups[1].Value * 10000 + [int]$mMatch.Groups[2].Value * 100 + [int]$mMatch.Groups[3].Value
}

function Format-ContractNumber([int] $Number) {
    return '{0}.{1}.{2}' -f [math]::Floor($Number / 10000), ([math]::Floor($Number / 100) % 100), ($Number % 100)
}

# versionsort.suffix: Vorabversionen (v2.2.0-rc.2) vor dem Release (v2.2.0) einordnen; ohne die Einstellung sortiert
# Git sie dahinter, und nach dem Release galt weiter der Stand des letzten Vorab-Tags.
$Tag = @(& git -C $Root -c versionsort.suffix=- tag --list 'v[0-9]*' --merged HEAD --sort=-version:refname) | Select-Object -First 1
if (-not $Tag) {
    Write-Host 'FEHLER: kein Release-Tag v* gefunden; git fetch --tags ausführen (in der CI: fetch-depth 0)'
    exit 1
}

$Problems = [System.Collections.Generic.List[string]]::new()
$Head = Get-ContractVersion ([IO.File]::ReadAllText((Join-Path $Root $RelPath))) 'Arbeitskopie'
$VersionText = [IO.File]::ReadAllText((Join-Path $Root $VersionPath))
$VersionMatch = [regex]::Match($VersionText, "cVersion\s*=\s*'([^']+)'")
if (-not $VersionMatch.Success) { throw "cVersion nicht gefunden ($VersionPath)" }
$Product = ConvertTo-ContractNumber $VersionMatch.Groups[1].Value
$Released = ConvertTo-ContractNumber $Tag

if ($Head -lt 10000) {
    $Problems.Add("Vertragsversion $Head folgt nicht dem Schema Major * 10000 + Minor * 100 + Patch (2.4.0 = 20400)")
}
elseif ($Head -lt $Product) {
    $Problems.Add("Vertragsversion $Head ($(Format-ContractNumber $Head)) liegt unter der Version $($VersionMatch.Groups[1].Value); auf $Product setzen")
}

& git -C $Root diff --quiet $Tag -- 'Packages/Atlas.IDE.Base/Source'
$BaseChanged = $LASTEXITCODE -ne 0
# Vorab-Tag (v2.4.0-rc.1): Er trägt schon die Nummer des Releases, das noch entsteht; Änderungen an Base bis zum
# Release bleiben bei dieser Nummer (2.4.0-rc.1 und 2.4.0 = 20400). Erst nach dem stabilen Tag ist das nächste
# Release zu nennen.
$Prerelease = $Tag.Contains('-')
if ($BaseChanged -and ($Head -lt $Released -or ($Head -eq $Released -and -not $Prerelease))) {
    $Problems.Add("Base hat sich seit $Tag geändert, die Vertragsversion $Head nennt kein späteres Release; auf das kommende Release setzen (z. B. $($Released - $Released % 100 + 100) für das nächste Minor-Release, $($Released + 1) auf einem Wartungszweig)")
}

if ($Base) {
    $Target = Get-VersionAt $Base
    if ($Head -ne $Target -and $Target -gt $Released -and $Target -ge 10000) {
        $Problems.Add("Vertragsversion nennt im Ziel schon das kommende Release ($Target in $Base); nicht ändern (hier $Head)")
    }
}

if ($Problems.Count -gt 0) {
    $Problems | ForEach-Object { Write-Host "FEHLER: $_" }
    exit 1
}
Write-Host "Vertragsversion in Ordnung: $Head ($(Format-ContractNumber $Head); Release ${Tag})."
exit 0
