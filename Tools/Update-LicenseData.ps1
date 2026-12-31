<#
.SYNOPSIS
    Erzeugt die Lizenzdaten der Stückliste (#3614): die SPDX-Listen und die Fingerabdrücke der Lizenztexte.

.DESCRIPTION
    Zwei Units entstehen, beide nicht von Hand zu ändern:
    - Atlas.Common.Licenses.Internals.SpdxIds: Kennungen der SPDX-Lizenzliste und der Lizenzausnahmen (für
      Atlas.Common.Licenses.SpdxExpression). Quelle: licenses.json und exceptions.json aus
      https://github.com/spdx/license-list-data (Ordner json), mit -ListFolder aus einem Ordner, sonst heruntergeladen.
    - Atlas.Common.Licenses.Internals.TextSamples: Fingerabdrücke der Lizenztexte aus Tests/Data/Licenses/<Kennung>.txt (für
      Atlas.Common.Licenses.TextMatch). Gleiche Zerlegung und gleicher Hash wie dort; Atlas.Common.Licenses.Tests
      rechnet die Tabelle aus denselben Texten nach und schlägt bei einer Abweichung fehl.

    Der Fingerabdruck eines Textes: alle Wörter kleingeschrieben (a-z und 0-9, alles andere trennt; Zeilen, die mit
    "Copyright" beginnen und eine Jahreszahl, (c), © oder < enthalten, entfallen), je 5 aufeinanderfolgende Wörter
    ein FNV-1a-Hash (32 Bit); davon höchstens 48 gleichmäßig verteilte Stichproben (bei Texten unter 300 Wörtern
    alle) und die Zahl der Wörter.

    Mit -Check wird nichts geschrieben; Exit-Code 1, wenn die Fingerabdrücke veraltet sind (die SPDX-Listen ändern
    sich ohne Zutun von Atlas und werden nur bei Bedarf neu erzeugt).

.EXAMPLE
    pwsh Tools/Update-LicenseData.ps1 -ListFolder C:\Temp\license-list-data\json
    pwsh Tools/Update-LicenseData.ps1 -Check
#>
[CmdletBinding()]
param(
    [string]$ListFolder = '',
    [switch]$Check
)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$unitFolder = Join-Path $root 'Packages/Atlas.Common/Source/Licenses/Internals'
$textFolder = Join-Path $root 'Tests/Data/Licenses'
$listUrl = 'https://raw.githubusercontent.com/spdx/license-list-data/main/json/'
$shingleWords = 5
$maxSamples = 48
$completeBelow = 300

function ConvertTo-Words([string]$Text) {
    $words = [System.Collections.Generic.List[string]]::new()
    foreach ($line in $Text.Split("`n")) {
        $trim = $line.Trim()
        $low = [System.Text.StringBuilder]::new()
        foreach ($char in $trim.ToCharArray()) {
            if ($char -ge 'A' -and $char -le 'Z') { [void]$low.Append([char]([int]$char + 32)) } else { [void]$low.Append($char) }
        }
        $lower = $low.ToString()
        if ($lower.StartsWith('copyright') -and ($lower -match '[0-9]' -or $lower.Contains('(c)') -or $lower.Contains([string][char]0xA9) -or $lower.Contains('<'))) {
            continue
        }
        $word = [System.Text.StringBuilder]::new()
        foreach ($char in $lower.ToCharArray()) {
            if (($char -ge 'a' -and $char -le 'z') -or ($char -ge '0' -and $char -le '9')) {
                [void]$word.Append($char)
            } elseif ($word.Length -gt 0) {
                $words.Add($word.ToString())
                [void]$word.Clear()
            }
        }
        if ($word.Length -gt 0) { $words.Add($word.ToString()) }
    }
    return , $words.ToArray()
}

function Get-Hash([string]$Text) {
    [uint64]$hash = 2166136261
    foreach ($byte in [System.Text.Encoding]::ASCII.GetBytes($Text)) {
        $hash = (($hash -bxor $byte) * 16777619) -band [uint64]4294967295
    }
    return [uint32]$hash
}

function Get-Fingerprint([string]$Text) {
    $words = ConvertTo-Words $Text
    $count = $words.Length - $shingleWords + 1
    $hashes = [uint32[]]::new([Math]::Max($count, 0))
    for ($i = 0; $i -lt $count; $i++) {
        $hashes[$i] = Get-Hash ($words[$i..($i + $shingleWords - 1)] -join ' ')
    }
    $samples = $maxSamples
    if ($words.Length -lt $completeBelow -or $count -lt $samples) { $samples = $count }
    $picked = [System.Collections.Generic.List[uint32]]::new()
    for ($i = 0; $i -lt $samples; $i++) {
        if ($samples -eq $count) { $picked.Add($hashes[$i]) }
        else { $picked.Add($hashes[[int][Math]::Floor((2 * $i + 1) * $count / (2 * $samples))]) }
    }
    return [pscustomobject]@{ Words = $words.Length; Samples = $picked.ToArray() }
}

function Write-Unit([string]$Path, [string]$Text) {
    $bytes = [System.Text.UTF8Encoding]::new($true).GetPreamble() + [System.Text.Encoding]::UTF8.GetBytes($Text.Replace("`r`n", "`n").Replace("`n", "`r`n"))
    if ($Check) {
        if (-not (Test-Path $Path) -or -not [System.Linq.Enumerable]::SequenceEqual([byte[]][System.IO.File]::ReadAllBytes($Path), [byte[]]$bytes)) {
            Write-Host "Veraltet: $Path"
            $script:stale = $true
        }
    } else {
        [System.IO.File]::WriteAllBytes($Path, $bytes)
        Write-Host "Geschrieben: $Path"
    }
}

function Format-Lines([string[]]$Items, [string]$Indent, [int]$PerLine, [string]$Last) {
    $lines = [System.Collections.Generic.List[string]]::new()
    for ($i = 0; $i -lt $Items.Length; $i += $PerLine) {
        $end = [Math]::Min($i + $PerLine, $Items.Length) - 1
        $line = $Indent + ($Items[$i..$end] -join ', ')
        if ($end -lt $Items.Length - 1) { $line += ',' } else { $line += $Last }
        $lines.Add($line)
    }
    return $lines -join "`n"
}

$script:stale = $false

# Fingerabdrücke
$licenses = Get-ChildItem -Path $textFolder -Filter '*.txt' | Sort-Object { $_.BaseName.ToLowerInvariant() }
$flat = [System.Collections.Generic.List[string]]::new()
$entries = [System.Collections.Generic.List[string]]::new()
foreach ($file in $licenses) {
    $fingerprint = Get-Fingerprint ([System.IO.File]::ReadAllText($file.FullName, [System.Text.Encoding]::UTF8))
    $entries.Add("    (Id: '$($file.BaseName)'; Words: $($fingerprint.Words); First: $($flat.Count); Count: $($fingerprint.Samples.Length))")
    foreach ($sample in $fingerprint.Samples) { $flat.Add('$' + $sample.ToString('X8')) }
}
$data = @"
/// <summary>Fingerabdrücke der bekannten Lizenztexte für Atlas.Common.Licenses.TextMatch (#3614), erzeugt von
/// Tools/Update-LicenseData.ps1.</summary>
/// <remarks>
/// Erzeugt von Tools/Update-LicenseData.ps1 aus Tests/Data/Licenses (#3614); nicht von Hand ändern.
/// Fingerabdrücke der Lizenztexte für Atlas.Common.Licenses.TextMatch: Zahl der Wörter und Stichproben-Hashes (5 Wörter
/// je Hash, FNV-1a), die Stichproben aller Lizenzen hintereinander in cLicenseSamples.</remarks>
unit Atlas.Common.Licenses.Internals.TextSamples;

interface

type
  TLicenseSample = record
    Id: string;
    Words: Integer;
    First: Integer;
    Count: Integer;
  end;

const
  cLicenseEntries: array[0..$($licenses.Count - 1)] of TLicenseSample = (
$($entries -join ",`n")
  );

  cLicenseSamples: array[0..$($flat.Count - 1)] of Cardinal = (
$(Format-Lines $flat.ToArray() '    ' 8 '')
  );

implementation

end.
"@
Write-Unit (Join-Path $unitFolder 'Atlas.Common.Licenses.Internals.TextSamples.pas') $data

# SPDX-Listen
if (-not $Check) {
    if ($ListFolder -ne '') {
        $licenseList = Get-Content -Raw -Path (Join-Path $ListFolder 'licenses.json') | ConvertFrom-Json
        $exceptionList = Get-Content -Raw -Path (Join-Path $ListFolder 'exceptions.json') | ConvertFrom-Json
    } else {
        $licenseList = Invoke-RestMethod -Uri ($listUrl + 'licenses.json')
        $exceptionList = Invoke-RestMethod -Uri ($listUrl + 'exceptions.json')
    }
    function Sort-Ids([string[]]$Ids) {
        $keys = [string[]]($Ids | ForEach-Object { $_.ToLowerInvariant() })
        $copy = [string[]]$Ids.Clone()
        [Array]::Sort($keys, $copy, [System.StringComparer]::Ordinal)
        return $copy
    }
    $licenseIds = Sort-Ids ([string[]]($licenseList.licenses | ForEach-Object { $_.licenseId }))
    $exceptionIds = Sort-Ids ([string[]]($exceptionList.exceptions | ForEach-Object { $_.licenseExceptionId }))
    $quote = { param($id) "'" + $id + "'" }
    $releaseDate = ([datetime]$licenseList.releaseDate).ToString('yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture)
    $spdx = @"
/// <summary>Kennungen der SPDX-Lizenzliste und der Lizenzausnahmen (#3614), erzeugt von
/// Tools/Update-LicenseData.ps1.</summary>
/// <remarks>
/// Erzeugt von Tools/Update-LicenseData.ps1 (#3614); nicht von Hand ändern.
/// Kennungen der SPDX-Lizenzliste (https://spdx.org/licenses/, Daten: github.com/spdx/license-list-data, Stand
/// $releaseDate) und der Lizenzausnahmen, nach Kleinschreibung sortiert. Auch veraltete Kennungen
/// (GPL-2.0, GPL-2.0+) stehen drin: Sie sind gültig, nur nicht mehr empfohlen.</remarks>
unit Atlas.Common.Licenses.Internals.SpdxIds;

interface

const
  cSpdxLicenseIds: array[0..$($licenseIds.Length - 1)] of string = (
$(Format-Lines ($licenseIds | ForEach-Object { & $quote $_ }) '    ' 6 '')
  );

  cSpdxExceptionIds: array[0..$($exceptionIds.Length - 1)] of string = (
$(Format-Lines ($exceptionIds | ForEach-Object { & $quote $_ }) '    ' 6 '')
  );

implementation

end.
"@
    Write-Unit (Join-Path $unitFolder 'Atlas.Common.Licenses.Internals.SpdxIds.pas') $spdx
}

if ($Check -and $script:stale) { exit 1 }
