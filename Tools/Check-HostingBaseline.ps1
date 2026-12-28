<#
.SYNOPSIS
    Hält fest, welche Hosting-Units kein Test einbindet und welche ihrer Routinen zu verzweigt sind; beide Listen
    dürfen nur kürzer werden.

.DESCRIPTION
    Hosting ist die Brücke zum Host (Fenster, Dialoge, Dockfenster) und die größte Rolle des Plugins. Logik im
    Fenster lässt sich nur mit Fenster prüfen; sie gehört in eine Unit ohne VCL (#4382). Der Bestand steht in zwei
    Listen, wie bei Tools/AdapterRoles.known.txt:
    1. Tools/HostingUntested.known.txt: Units mit der Rolle Hosting unter Packages/Atlas.IDE.*, die keine Unit
       unter Tests in einer uses-Klausel nennt. Eine neue Unit ohne Test ist ein Fehler, ein Eintrag, den es nicht
       mehr gibt oder der jetzt einen Test hat, auch: Zeile streichen.
    2. Tools/HostingComplexity.known.txt: Routinen dieser Units mit einer zyklomatischen Komplexität über -MaxComplexity,
       je Zeile Unit, Routine und Komplexität (bei Überladungen die höchste). Ein Fehler sind eine neue Routine
       darüber, eine gewachsene und ein Eintrag, der nicht mehr zutrifft. Geprüft wird das nur mit -Metrics, dem
       Bericht von
       AtlasServer --check . --no-index --profile metriken --metrics --format json --output <Datei>
    Mit -BaseRef dürfen beide Listen gegenüber diesem Stand nicht länger geworden sein. Eine umbenannte Unit oder
    Routine tauscht ihre Zeile, die Zahl bleibt.

    Beheben: die Entscheidungen des Fensters (was ist wählbar, was steht wo, was passiert beim Klick) in eine Unit
    ohne VCL ziehen und dort testen, oder einen Test schreiben, der das Fenster selbst anlegt.

    Exit-Code 0: in Ordnung, 1: mindestens ein Verstoß.

.PARAMETER Metrics
    Bericht von AtlasServer --metrics als JSON; ohne ihn bleibt die Liste der Routinen ungeprüft.

.PARAMETER BaseRef
    Vergleichsstand in git, gegen den die Listen nicht wachsen dürfen; '' lässt den Vergleich aus.

.PARAMETER Update
    Schreibt die Listen neu (die der Routinen nur mit -Metrics). Zum Kürzen; -BaseRef lehnt Zuwachs trotzdem ab.

.PARAMETER SelfTest
    Prüft die Regeln an einem Wegwerf-Ordner.

.EXAMPLE
    pwsh Tools/Check-HostingBaseline.ps1 -BaseRef origin/main
    pwsh Tools/Check-HostingBaseline.ps1 -Metrics Output/metrics.json -Update
#>
[CmdletBinding()]
param(
    [string] $Root = (Split-Path -Parent $PSScriptRoot),
    [string] $Metrics = '',
    [string] $BaseRef = '',
    [int] $MaxComplexity = 10,
    [switch] $Update,
    [switch] $SelfTest
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$cUntestedFile = 'Tools/HostingUntested.known.txt'
$cComplexityFile = 'Tools/HostingComplexity.known.txt'
$cHostingName = '(?i)^Atlas\.IDE\..+\.Hosting(\.|$)'
# Zeichenketten in einem Zug mit den Kommentaren, damit „//“ oder „{“ darin kein Kommentar beginnt.
$cNoise = [regex]::new("(?s)'(?:[^'\r\n]|'')*'|\{.*?\}|\(\*.*?\*\)|//[^\n]*", 'Compiled')
$cUses = [regex]::new('(?is)\buses\b(.*?);', 'Compiled')

function Get-HostingUnits([string] $Folder) {
    $mPackages = Get-ChildItem -Path (Join-Path $Folder 'Packages') -Directory -Filter 'Atlas.IDE.*'
    $mFiles = $mPackages | ForEach-Object { Get-ChildItem -Path $_.FullName -Recurse -File -Filter '*.pas' }
    return , @($mFiles | Where-Object { $_.BaseName -match $cHostingName } | ForEach-Object { $_.BaseName })
}

# Alle Units, die eine Unit unter Tests in einer uses-Klausel nennt.
function Get-UnitsUsedByTests([string] $Folder) {
    $mUsed = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($mFile in Get-ChildItem -Path (Join-Path $Folder 'Tests') -Recurse -File -Filter '*.pas') {
        $mPlain = $cNoise.Replace([IO.File]::ReadAllText($mFile.FullName), ' ')
        foreach ($mClause in $cUses.Matches($mPlain)) {
            foreach ($mName in $mClause.Groups[1].Value.Split(',')) { [void]$mUsed.Add(($mName.Trim() -split '\s+')[0]) }
        }
    }
    return , $mUsed
}

function Get-UntestedUnits([string] $Folder) {
    $mUsed = Get-UnitsUsedByTests $Folder
    return , @((Get-HostingUnits $Folder) | Where-Object { -not $mUsed.Contains($_) } | Sort-Object -Culture '')
}

# Routinen über der Grenze: „Unit Routine“ → höchste Komplexität.
function Get-ComplexRoutines([string] $ReportFile, [int] $Limit) {
    $mFound = [Collections.Generic.SortedDictionary[string, int]]::new([StringComparer]::OrdinalIgnoreCase)
    $mReport = [Text.Json.JsonDocument]::Parse([IO.File]::ReadAllText($ReportFile))
    foreach ($mFile in $mReport.RootElement.GetProperty('files').EnumerateArray()) {
        $mUnit = [IO.Path]::GetFileNameWithoutExtension($mFile.GetProperty('file').GetString())
        if ($mUnit -notmatch $cHostingName) { continue }
        foreach ($mMethod in $mFile.GetProperty('methods').EnumerateArray()) {
            $mValue = $mMethod.GetProperty('values').GetProperty('cyclomatic').GetInt32()
            $mKey = "$mUnit $($mMethod.GetProperty('name').GetString())"
            if ($mValue -gt $Limit -and (-not $mFound.ContainsKey($mKey) -or $mFound[$mKey] -lt $mValue)) {
                $mFound[$mKey] = $mValue
            }
        }
    }
    return , $mFound
}

function Get-ListEntries([string[]] $Lines) {
    return , @($Lines | Where-Object { $_.Trim() -and -not $_.StartsWith('#') } | ForEach-Object { $_.Trim() })
}

function Read-List([string] $Folder, [string] $Name) {
    $mPath = Join-Path $Folder $Name
    if (-not (Test-Path -LiteralPath $mPath)) { return , @() }
    return Get-ListEntries ([IO.File]::ReadAllLines($mPath))
}

function Write-List([string] $Folder, [string] $Name, [string] $What, [string[]] $Entries) {
    $mHeader = "# $What (#4382), geschrieben von`n" +
        "# pwsh Tools/Check-HostingBaseline.ps1 -Update. Die Liste darf nur kürzer werden.`n"
    $mText = $mHeader + ((@($Entries) | ForEach-Object { "$_`n" }) -join '')
    [IO.File]::WriteAllText((Join-Path $Folder $Name), $mText, [Text.UTF8Encoding]::new($false))
    Write-Host "${Name}: $(@($Entries).Count) Einträge geschrieben."
}

function Compare-Untested([string[]] $Known, [string[]] $Found) {
    $mKnown = [Collections.Generic.HashSet[string]]::new([string[]]@($Known), [StringComparer]::OrdinalIgnoreCase)
    $mFound = [Collections.Generic.HashSet[string]]::new([string[]]@($Found), [StringComparer]::OrdinalIgnoreCase)
    foreach ($mUnit in $Found) {
        if (-not $mKnown.Contains($mUnit)) { "${mUnit}: kein Test bindet diese Hosting-Unit ein" }
    }
    foreach ($mUnit in $Known) {
        if (-not $mFound.Contains($mUnit)) { "${cUntestedFile}: $mUnit hat jetzt einen Test oder fehlt; Zeile streichen" }
    }
}

function Compare-Complexity([string[]] $Known, $Found) {
    $mKnown = [Collections.Generic.Dictionary[string, int]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($mLine in $Known) {
        $mCut = $mLine.LastIndexOf(' ')
        $mKnown[$mLine.Substring(0, $mCut)] = [int]$mLine.Substring($mCut + 1)
    }
    foreach ($mKey in $Found.Keys) {
        if (-not $mKnown.ContainsKey($mKey)) {
            "${mKey}: zyklomatische Komplexität $($Found[$mKey]); Entscheidungen in eine Unit ohne VCL ziehen"
        }
        elseif ($Found[$mKey] -gt $mKnown[$mKey]) {
            "${mKey}: zyklomatische Komplexität von $($mKnown[$mKey]) auf $($Found[$mKey]) gewachsen"
        }
    }
    foreach ($mKey in $mKnown.Keys) {
        if (-not $Found.ContainsKey($mKey)) { "${cComplexityFile}: $mKey ist nicht mehr darüber oder fehlt; Zeile streichen" }
        elseif ($Found[$mKey] -lt $mKnown[$mKey]) {
            "${cComplexityFile}: $mKey hat nur noch $($Found[$mKey]) statt $($mKnown[$mKey]); Zahl senken"
        }
    }
}

# Länger als unter $Ref? Fehlt die Liste dort, ist sie neu und darf jede Länge haben.
function Compare-WithBase([string] $Folder, [string] $Ref, [string] $Name) {
    & git -C $Folder rev-parse --verify --quiet "$Ref^{commit}" *> $null
    if ($LASTEXITCODE -ne 0) { return "Vergleichsstand $Ref fehlt im Repository; vorher holen" }
    $mOld = @(& git -C $Folder show "${Ref}:$Name" 2>$null)
    if ($LASTEXITCODE -ne 0) { return }
    $mBefore = (Get-ListEntries $mOld).Count
    $mNow = (Read-List $Folder $Name).Count
    if ($mNow -gt $mBefore) { "${Name}: $mNow Einträge statt $mBefore unter $Ref; die Liste darf nur kürzer werden" }
}

$script:SelfTestFailed = 0
$script:SelfTestCases = 0

function Assert-Findings([string] $Name, [int] $Expected, [object[]] $Actual) {
    $script:SelfTestCases++
    # Ohne Befund kommt $null an, nicht eine leere Liste.
    $mActual = @($Actual | Where-Object { $null -ne $_ })
    if ($mActual.Count -ne $Expected) {
        Write-Host "::error::Selbsttest '$Name': $($mActual.Count) Befunde statt $Expected ($($mActual -join '; '))"
        $script:SelfTestFailed++
    }
}

function New-SelfTestFile([string] $Folder, [string] $Name, [string] $Text) {
    $mPath = Join-Path $Folder $Name
    New-Item -ItemType Directory -Force (Split-Path -Parent $mPath) | Out-Null
    [IO.File]::WriteAllText($mPath, $Text)
}

function Invoke-UntestedSelfTest([string] $Folder) {
    New-SelfTestFile $Folder 'Packages/Atlas.IDE.X/Source/Atlas.IDE.X.A.Hosting.Window.pas' 'unit A;'
    New-SelfTestFile $Folder 'Packages/Atlas.IDE.X/Source/Atlas.IDE.X.A.Hosting.Frame.pas' 'unit B;'
    New-SelfTestFile $Folder 'Packages/Atlas.IDE.X/Source/Atlas.IDE.X.A.Rows.pas' 'unit C;'
    New-SelfTestFile $Folder 'Tests/X.Tests.pas' "uses`n  // Atlas.IDE.X.A.Hosting.Window,`n  Atlas.IDE.X.A.Hosting.Frame;"
    $mFound = Get-UntestedUnits $Folder
    Assert-Findings 'nur Hosting ohne Test, ein Kommentar zählt nicht' 1 $mFound
    Assert-Findings 'neue Unit ohne Test' 1 (Compare-Untested @() $mFound)
    Assert-Findings 'bekannte Unit' 0 (Compare-Untested @('atlas.ide.x.a.hosting.window') $mFound)
    Assert-Findings 'Eintrag mit Test' 1 (Compare-Untested @('Atlas.IDE.X.A.Hosting.Frame', $mFound[0]) $mFound)
}

function Invoke-ComplexitySelfTest([string] $Folder) {
    $mMethods = '{"name":"T.Klick","values":{"cyclomatic":12}},{"name":"T.Klick","values":{"cyclomatic":14}},' +
        '{"name":"T.Kurz","values":{"cyclomatic":10}}'
    $mFiles = '{"file":"Packages/Atlas.IDE.X/Source/Atlas.IDE.X.A.Hosting.Window.pas","methods":[' + $mMethods + ']},' +
        '{"file":"Packages/Atlas.IDE.X/Source/Atlas.IDE.X.A.Rows.pas","methods":[' + $mMethods + ']}'
    New-SelfTestFile $Folder 'metrics.json' ('{"files":[' + $mFiles + ']}')
    $mFound = Get-ComplexRoutines (Join-Path $Folder 'metrics.json') 10
    $mKey = 'Atlas.IDE.X.A.Hosting.Window T.Klick'
    Assert-Findings 'eine Routine über der Grenze, nur Hosting' 1 @($mFound.Keys)
    Assert-Findings 'neue Routine' 1 (Compare-Complexity @() $mFound)
    Assert-Findings 'bekannte Routine, höchste Überladung' 0 (Compare-Complexity @("$mKey 14") $mFound)
    Assert-Findings 'gewachsen' 1 (Compare-Complexity @("$mKey 13") $mFound)
    Assert-Findings 'gesunken' 1 (Compare-Complexity @("$mKey 15") $mFound)
    Assert-Findings 'Eintrag trifft nicht mehr zu' 1 (Compare-Complexity @("$mKey 14", 'U T.Weg 11') $mFound)
}

function Invoke-BaseSelfTest([string] $Folder) {
    & git -C $Folder init -q -b main
    New-SelfTestFile $Folder $cUntestedFile "# Kopf`nA`nB`n"
    & git -C $Folder add -A
    & git -C $Folder -c user.name=x -c user.email=x@example.invalid -c commit.gpgsign=false commit -q -m Anfang
    Assert-Findings 'gleich lang' 0 @(Compare-WithBase $Folder 'main' $cUntestedFile)
    New-SelfTestFile $Folder $cUntestedFile "A`nC`n"
    Assert-Findings 'umbenannt' 0 @(Compare-WithBase $Folder 'main' $cUntestedFile)
    New-SelfTestFile $Folder $cUntestedFile "A`nB`nC`n"
    Assert-Findings 'länger' 1 @(Compare-WithBase $Folder 'main' $cUntestedFile)
    New-SelfTestFile $Folder $cComplexityFile "A T.X 11`n"
    Assert-Findings 'neue Liste' 0 @(Compare-WithBase $Folder 'main' $cComplexityFile)
    Assert-Findings 'Vergleichsstand fehlt' 1 @(Compare-WithBase $Folder 'gibtesnicht' $cUntestedFile)
}

function Invoke-SelfTest {
    $mFolder = Join-Path ([IO.Path]::GetTempPath()) ('atlas-hosting-' + [guid]::NewGuid().ToString('N'))
    try {
        Invoke-UntestedSelfTest $mFolder
        Invoke-ComplexitySelfTest $mFolder
        Invoke-BaseSelfTest $mFolder
    }
    finally { Remove-Item -LiteralPath $mFolder -Recurse -Force -ErrorAction SilentlyContinue }
    if ($script:SelfTestFailed -gt 0) { exit 1 }
    Write-Host "Selbsttest: $($script:SelfTestCases) Fälle zu den Bestandslisten der Rolle Hosting bestanden."
    exit 0
}

if ($SelfTest) { Invoke-SelfTest }

$Untested = Get-UntestedUnits $Root
$Complex = $null
if ($Metrics) { $Complex = Get-ComplexRoutines $Metrics $MaxComplexity }
if ($Update) {
    Write-List $Root $cUntestedFile 'Hosting-Units, die kein Test einbindet' $Untested
    if ($null -ne $Complex) {
        Write-List $Root $cComplexityFile "Hosting-Routinen mit zyklomatischer Komplexität über $MaxComplexity" @(
            $Complex.Keys | ForEach-Object { "$_ $($Complex[$_])" })
    }
}

$Problems = @(Compare-Untested (Read-List $Root $cUntestedFile) $Untested)
if ($null -ne $Complex) { $Problems += @(Compare-Complexity (Read-List $Root $cComplexityFile) $Complex) }
if ($BaseRef) {
    foreach ($List in @($cUntestedFile, $cComplexityFile)) { $Problems += @(Compare-WithBase $Root $BaseRef $List) }
}
if ($Problems.Count -gt 0) {
    $Problems | ForEach-Object { Write-Host "::error::$_" }
    Write-Host "$($Problems.Count) Verstöße gegen die Bestandslisten der Rolle Hosting (docs/Architektur.md, „Hosting schrumpfen lassen“)."
    exit 1
}
$Summary = "Hosting: $($Untested.Count) Units ohne Test"
if ($null -ne $Complex) { $Summary += ", $($Complex.Count) Routinen über Komplexität $MaxComplexity" }
Write-Host "$Summary (bekannter Bestand)."
exit 0
