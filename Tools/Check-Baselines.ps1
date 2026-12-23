<#
.SYNOPSIS
    Prüft die Baselines der Selbstprüfung: keine toten Einträge, und sie wachsen nicht.

.DESCRIPTION
    Für jede eingecheckte atlas-baseline.json unter Packages/ und im Wurzelordner (dort nur
    die Metrikregeln für Atlas.Common, Atlas.Windows, Application und Tests) und jede
    atlas-baseline-ci.json (Index-Regeln über Application und Atlas.Common,
    Tools/Linux/Check-IndexRules.sh):
    1. Jeder Eintrag zeigt auf eine vorhandene Datei (Pfad relativ zum Ordner der
       Baseline). Eine verschobene oder gelöschte Datei hinterlässt sonst Ballast,
       und ihre Treffer erscheinen am neuen Ort unbemerkt als neu.
    2. Die Zahl der Einträge je Regel, summiert über alle Packages, steigt gegenüber
       -BaseRef nicht. Neue Treffer gehören behoben, nicht in die Baseline. Summiert
       wird, damit eine Unit samt ihren Einträgen in ein anderes Package umziehen
       kann. Einzige Ausnahme ist metric-class-size: Je Zeile „Größere Klasse: <Name> –
       <Grund>“ im Pull Request (-LargerClasses) darf die Summe um einen Eintrag steigen;
       der Lauf nennt Name und Grund als Warnung. Gedacht für eine Korrektur an einer
       vollen Klasse, die nicht zugleich ein Umbau sein soll; geteilt wird danach, und die
       Einträge dürfen wie jeder andere nur schrumpfen. Nicht mitgezählt wird ein Package, dessen atlas.json sich gegenüber
       -BaseRef geändert hat oder dort fehlt (anderes Profil, andere Regeln): Dann ist
       seine Baseline neu gemessen, und die Änderung steht im Diff.
       Für atlas-baseline-ci.json gilt die atlas.json im Wurzelordner. Jeder ihrer Einträge
       braucht eine Begründung in reason.
    3. Die Baseline wortgleicher Rümpfe (atlas-duplicates.json im Wurzelordner) wächst
       gegenüber -BaseRef nicht, solange minLines gleich bleibt: weder in der Summe der
       Fassungen noch in einer einzelnen Gruppe. Je Gruppe gilt als Befund:
       - eine Gruppe, die -BaseRef nicht kennt (weder ihren Fingerabdruck noch eine ihrer
         Fassungen), also eine neue Kopie;
       - eine Gruppe mit mehr Fassungen als ihre Gruppe unter -BaseRef.
       Wiedererkannt wird eine Gruppe am Fingerabdruck, sonst an einer gemeinsamen Fassung
       (Datei:Routine); so zählt ein Rumpf, der in beiden Kopien gleich geändert wurde, nicht
       als neu. Ohne den Vergleich je Gruppe kämen neue Kopien durch, sobald im selben Stand
       mehr alte entfernt werden.
       Neue Kopien gehören in eine gemeinsame Routine, nicht in die Baseline. Gibt es einen
       Grund, sie zu behalten, steht er im Pull Request in einer Zeile „Neue Kopien: …“; die
       CI reicht den Text als -DuplicatesReason weiter, und die Befunde je Gruppe werden zu
       Warnungen. Die Summe bleibt auch dann eine Grenze.
       Strukturgleiche Gruppen (#3922, --check-duplicates=structure, Fingerabdruck mit „s“ am
       Anfang) prüft das Skript getrennt davon genauso, solange minTokens gleich bleibt (fehlt
       es, gilt 0); eine Fassung zählt so nur mit Gruppen ihrer Art.

    Fehlt -BaseRef im Repository (flacher Klon), bricht das Skript mit einer Meldung
    ab; in CI vorher den Zielbranch holen.

    Exit-Code 0: alles in Ordnung, 1: mindestens ein Verstoß.

.PARAMETER DuplicatesReason
    Begründung für neue oder gewachsene Gruppen in atlas-duplicates.json (Text nach
    „Neue Kopien:“ im Pull Request). Leer: Diese Befunde sind Fehler.

.PARAMETER LargerClasses
    Zeilen „Größere Klasse: <Name> – <Grund>“ des Pull Requests, eine je Klasse (mit oder ohne
    das Präfix). Zeilen ohne Namen oder Grund und doppelte Namen zählen nicht.

.PARAMETER SelfTest
    Prüft den Vergleich je Gruppe und die Ausnahme für größere Klassen an festen Beispielen.

.EXAMPLE
    pwsh Tools/Check-Baselines.ps1 -BaseRef origin/main-merging
#>
[CmdletBinding()]
param(
    [string] $BaseRef = 'origin/main',
    [string] $Root = (Split-Path -Parent $PSScriptRoot),
    [string] $DuplicatesReason = '',
    [string[]] $LargerClasses = @(),
    [switch] $SelfTest
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-DuplicateGroupText($Group) {
    $mMembers = @($Group.members)
    $mFirst = ''
    if ($mMembers.Count -gt 0) { $mFirst = ($mMembers[0] -split ':')[-1] }
    return "$mFirst ($($mMembers.Count) Fassungen, $([int]$Group.lines) Zeilen, $($Group.hash))"
}

# Strukturgleiche Gruppen (#3922): Fingerabdruck mit "s" am Anfang, eigene Mindestgröße minTokens.
function Get-DuplicatePart($Baseline, [bool] $Structure) {
    $mGroups = @(@($Baseline.groups) | Where-Object { ([string]$_.hash).StartsWith('s') -eq $Structure })
    return [pscustomobject]@{ groups = $mGroups }
}

function Get-MinTokens($Baseline) {
    if ($Baseline.PSObject.Properties.Name -contains 'minTokens') { return [int]$Baseline.minTokens }
    return 0
}

function Get-MemberCount($Baseline) {
    return [int](@($Baseline.groups) | ForEach-Object { @($_.members).Count } | Measure-Object -Sum).Sum
}

# Befunde zu zwei Ständen von atlas-duplicates.json, je Art getrennt: wortgleiche Gruppen bei gleichem
# minLines, strukturgleiche bei gleichem minTokens. Sums: gewachsene Summen der Fassungen, Groups: Befunde je
# Gruppe (Compare-DuplicateGroups).
function Get-DuplicateFindings($Base, $Now) {
    $mSums = [System.Collections.Generic.List[string]]::new()
    $mGroups = [System.Collections.Generic.List[string]]::new()
    foreach ($mStructure in @($false, $true)) {
        $mKind = 'wortgleiche'
        $mSame = [int]$Now.minLines -eq [int]$Base.minLines
        if ($mStructure) {
            $mKind = 'strukturgleiche'
            $mSame = (Get-MinTokens $Now) -eq (Get-MinTokens $Base)
        }
        if (-not $mSame) { continue }
        $mPartBase = Get-DuplicatePart $Base $mStructure
        $mPartNow = Get-DuplicatePart $Now $mStructure
        $mCountBase = Get-MemberCount $mPartBase
        $mCountNow = Get-MemberCount $mPartNow
        if ($mCountNow -gt $mCountBase) { $mSums.Add("$mKind Kopien wachsen von $mCountBase auf $mCountNow Fassungen") }
        foreach ($mFinding in (Compare-DuplicateGroups $mPartBase $mPartNow)) { $mGroups.Add($mFinding) }
    }
    return [pscustomobject]@{ Sums = $mSums; Groups = $mGroups }
}

# Vergleicht die Gruppen zweier Stände von atlas-duplicates.json und liefert je neue oder
# gewachsene Gruppe eine Zeile. Wiedererkannt wird eine Gruppe am Fingerabdruck, sonst an einer
# Fassung, die sie mit einer Gruppe des alten Stands teilt (Rumpf in beiden Kopien gleich geändert).
function Compare-DuplicateGroups($Base, $Now) {
    $mByHash = @{}
    $mByMember = @{}
    foreach ($mGroup in @($Base.groups)) {
        $mCount = @($mGroup.members).Count
        $mByHash[[string]$mGroup.hash] = $mCount
        foreach ($mMember in @($mGroup.members)) {
            $mByMember[[string]$mMember] = [Math]::Max([int]$mByMember[[string]$mMember], $mCount)
        }
    }
    $mFindings = [System.Collections.Generic.List[string]]::new()
    foreach ($mGroup in @($Now.groups)) {
        $mCount = @($mGroup.members).Count
        $mKnown = -1
        if ($mByHash.ContainsKey([string]$mGroup.hash)) { $mKnown = [int]$mByHash[[string]$mGroup.hash] }
        foreach ($mMember in @($mGroup.members)) {
            if ($mByMember.ContainsKey([string]$mMember)) { $mKnown = [Math]::Max($mKnown, [int]$mByMember[[string]$mMember]) }
        }
        if ($mKnown -lt 0) {
            $mFindings.Add("neue Gruppe $(Get-DuplicateGroupText $mGroup): $(@($mGroup.members) -join ', ')")
        } elseif ($mCount -gt $mKnown) {
            $mFindings.Add("Gruppe $(Get-DuplicateGroupText $mGroup) hatte $mKnown Fassungen")
        }
    }
    return , $mFindings
}

$cClassSizeRule = 'metric-class-size'

# Gültige Zeilen „Größere Klasse: <Name> – <Grund>“ als Name -> Grund; je Name zählt eine Zeile.
function Get-LargerClasses([string[]] $Lines) {
    $mResult = [ordered]@{}
    foreach ($mLine in @($Lines)) {
        if ($null -eq $mLine) { continue }
        $mText = $mLine.Trim() -replace '^Größere Klasse:\s*', ''
        if ($mText -match '^([A-Za-z_][\w.]*)\s+[–-]\s+(\S.*)$' -and -not $mResult.Contains($Matches[1])) {
            $mResult[$Matches[1]] = $Matches[2].Trim()
        }
    }
    return $mResult
}

# Vergleicht die Summen je Regel; liefert Fehler und Warnungen. Für metric-class-size erlaubt jede
# begründete Klasse einen Eintrag mehr.
function Compare-RuleCounts($Before, $After, [string[]] $Larger) {
    $mResult = [pscustomobject]@{ Problems = [System.Collections.Generic.List[string]]::new()
        Warnings = [System.Collections.Generic.List[string]]::new() }
    $mClasses = Get-LargerClasses $Larger
    foreach ($mRule in ($After.Keys | Sort-Object)) {
        $mBefore = [int]$Before[$mRule]
        $mAfter = [int]$After[$mRule]
        if ($mAfter -le $mBefore) { continue }
        $mAllowed = 0
        if ($mRule -eq $cClassSizeRule) { $mAllowed = $mClasses.Count }
        if ($mAfter -gt $mBefore + $mAllowed) {
            $mHint = 'neue Treffer beheben statt in die Baseline aufnehmen'
            if ($mRule -eq $cClassSizeRule) {
                $mHint = "Klasse teilen oder je Klasse im Pull Request mit 'Größere Klasse: <Name> – <Grund>' begründen " +
                    "($($mClasses.Count) begründet)"
            }
            $mResult.Problems.Add("Regel $mRule wächst in den Baselines von $mBefore auf $mAfter; $mHint")
        } else {
            $mNamed = @($mClasses.Keys | ForEach-Object { "$_ – $($mClasses[$_])" }) -join '; '
            $mResult.Warnings.Add("Regel $mRule wächst in den Baselines um $($mAfter - $mBefore), begründet: $mNamed")
        }
    }
    return $mResult
}

function Invoke-ClassSizeSelfTest {
    $mBefore = @{ 'metric-class-size' = 0; 'magic-number' = 3 }
    $mOne = @{ 'metric-class-size' = 1; 'magic-number' = 3 }
    $mTwo = @{ 'metric-class-size' = 2; 'magic-number' = 3 }
    $mLine = 'Größere Klasse: TAtlasStructureFrame – Korrektur vor dem Release, Teilung folgt'
    $mCases = @(
        @{ Name = 'neuer Eintrag ohne Zeile'; After = $mOne; Lines = @(); Problems = 1; Warnings = 0 },
        @{ Name = 'neuer Eintrag mit Zeile'; After = $mOne; Lines = @($mLine); Problems = 0; Warnings = 1 },
        @{ Name = 'zwei neue Einträge, eine Zeile'; After = $mTwo; Lines = @($mLine); Problems = 1; Warnings = 0 },
        @{ Name = 'zwei Zeilen für dieselbe Klasse'; After = $mTwo; Lines = @($mLine, $mLine); Problems = 1; Warnings = 0 },
        @{ Name = 'Zeile ohne Grund'; After = $mOne; Lines = @('Größere Klasse: TAtlasStructureFrame'); Problems = 1; Warnings = 0 },
        @{ Name = 'Zeile gilt nicht für andere Regeln'; After = @{ 'metric-class-size' = 0; 'magic-number' = 4 }
            Lines = @($mLine); Problems = 1; Warnings = 0 },
        @{ Name = 'unverändert mit Zeile'; After = $mBefore; Lines = @($mLine); Problems = 0; Warnings = 0 })
    $mFailed = 0
    foreach ($mCase in $mCases) {
        $mFound = Compare-RuleCounts $mBefore $mCase.After $mCase.Lines
        if ($mFound.Problems.Count -ne $mCase.Problems -or $mFound.Warnings.Count -ne $mCase.Warnings) {
            Write-Host ("::error::Selbsttest '$($mCase.Name)': $($mFound.Problems.Count) Fehler und " +
                "$($mFound.Warnings.Count) Warnungen statt $($mCase.Problems) und $($mCase.Warnings)")
            $mFailed++
        }
    }
    Write-Host "Selbsttest: $($mCases.Count) Fälle zu größeren Klassen geprüft."
    return $mFailed
}

# Strukturgleiche Gruppen (#3922): getrennt von den wortgleichen, nur bei gleichem minTokens verglichen.
function Invoke-StructureSelfTest {
    $mShape = [pscustomobject]@{ hash = 'sa1'; lines = 9; members = @('A.pas:Lies', 'B.pas:Lade') }
    $mGrown = [pscustomobject]@{ hash = 'sa1'; lines = 9; members = @('A.pas:Lies', 'B.pas:Lade', 'C.pas:Hole') }
    $mWord = [pscustomobject]@{ hash = 'a1'; lines = 6; members = @('A.pas:Lies', 'D.pas:Lies') }
    $mCases = @(
        @{ Name = 'erste strukturgleiche Einträge'; Base = @{ minLines = 6; groups = @() }
            Now = @{ minLines = 6; minTokens = 50; groups = @($mShape) }; Sums = 0; Groups = 0 },
        @{ Name = 'strukturgleiche Gruppe wächst'; Base = @{ minLines = 6; minTokens = 50; groups = @($mShape) }
            Now = @{ minLines = 6; minTokens = 50; groups = @($mGrown) }; Sums = 1; Groups = 1 },
        @{ Name = 'anderes minTokens'; Base = @{ minLines = 6; minTokens = 50; groups = @($mShape) }
            Now = @{ minLines = 6; minTokens = 40; groups = @($mGrown) }; Sums = 0; Groups = 0 },
        @{ Name = 'wortgleiche Gruppe mit Fassung einer strukturgleichen'
            Base = @{ minLines = 6; minTokens = 50; groups = @($mShape) }
            Now = @{ minLines = 6; minTokens = 50; groups = @($mShape, $mWord) }; Sums = 1; Groups = 1 })
    $mFailed = 0
    foreach ($mCase in $mCases) {
        $mFound = Get-DuplicateFindings ([pscustomobject]$mCase.Base) ([pscustomobject]$mCase.Now)
        if ($mFound.Sums.Count -ne $mCase.Sums -or $mFound.Groups.Count -ne $mCase.Groups) {
            Write-Host ("::error::Selbsttest '$($mCase.Name)': $($mFound.Sums.Count) Summen und " +
                "$($mFound.Groups.Count) Gruppen statt $($mCase.Sums) und $($mCase.Groups)")
            $mFailed++
        }
    }
    Write-Host "Selbsttest: $($mCases.Count) Fälle zu strukturgleichen Gruppen geprüft."
    return $mFailed
}

function Invoke-SelfTest {
    $mBase = [pscustomobject]@{ minLines = 6; groups = @(
            [pscustomobject]@{ hash = 'a1'; lines = 6; members = @('A.pas:TA.Show', 'B.pas:TB.Show') },
            [pscustomobject]@{ hash = 'b2'; lines = 8; members = @('C.pas:Eins', 'D.pas:Eins', 'E.pas:Eins') }) }
    $mCases = @(
        @{ Name = 'unverändert'; Groups = $mBase.groups; Expected = 0 },
        @{ Name = 'Gruppe entfernt'; Groups = @($mBase.groups[0]); Expected = 0 },
        @{ Name = 'Datei umbenannt, gleicher Fingerabdruck'
            Groups = @([pscustomobject]@{ hash = 'a1'; lines = 6; members = @('A2.pas:TA.Show', 'B.pas:TB.Show') }); Expected = 0 },
        @{ Name = 'Rumpf in beiden Kopien gleich geändert'
            Groups = @([pscustomobject]@{ hash = 'c3'; lines = 7; members = @('A.pas:TA.Show', 'B.pas:TB.Show') }); Expected = 0 },
        @{ Name = 'Gruppe wächst'
            Groups = @([pscustomobject]@{ hash = 'a1'; lines = 6; members = @('A.pas:TA.Show', 'B.pas:TB.Show', 'F.pas:TF.Show') }); Expected = 1 },
        @{ Name = 'neue Gruppe, Summe sinkt'
            Groups = @([pscustomobject]@{ hash = 'd4'; lines = 9; members = @('G.pas:Neu', 'H.pas:Neu') }); Expected = 1 })
    $mFailed = Invoke-ClassSizeSelfTest
    $mFailed += Invoke-StructureSelfTest
    foreach ($mCase in $mCases) {
        $mNow = [pscustomobject]@{ minLines = 6; groups = @($mCase.Groups) }
        $mFound = (Compare-DuplicateGroups $mBase $mNow).Count
        if ($mFound -ne $mCase.Expected) {
            Write-Host "::error::Selbsttest '$($mCase.Name)': $mFound Befunde statt $($mCase.Expected)"
            $mFailed++
        }
    }
    if ($mFailed -gt 0) { exit 1 }
    Write-Host "Selbsttest: $($mCases.Count) Fälle zum Vergleich je Gruppe bestanden."
    exit 0
}

if ($SelfTest) { Invoke-SelfTest }

function Get-RuleCounts($Json) {
    $mCounts = @{}
    foreach ($mEntry in @($Json.findings)) {
        $mCount = 1
        if ($mEntry.PSObject.Properties['count']) { $mCount = [int]$mEntry.count }
        $mCounts[$mEntry.rule] = [int]$mCounts[$mEntry.rule] + $mCount
    }
    return $mCounts
}

# Konfiguration, mit der eine Baseline gemessen ist: atlas.json im selben Ordner; die Index-Regeln über Application
# und Atlas.Common (atlas-baseline-ci.json) laufen mit der im Wurzelordner.
function Get-BaselineConfig([string] $RelativePath) {
    $mParent = (Split-Path -Parent $RelativePath).Replace('\', '/')
    if (-not $mParent -or (Split-Path -Leaf $RelativePath) -eq 'atlas-baseline-ci.json') { return 'atlas.json' }
    return "$mParent/atlas.json"
}

function Test-Reason($Entry) {
    return $Entry.PSObject.Properties.Name -contains 'reason' -and -not [string]::IsNullOrWhiteSpace($Entry.reason)
}

function Get-BaseText([string] $RelativePath) {
    $mText = & git -C $Root show "${BaseRef}:$RelativePath" 2>$null
    if ($LASTEXITCODE -ne 0) { return $null }
    return ($mText -join "`n")
}

& git -C $Root rev-parse --verify --quiet "$BaseRef^{commit}" *> $null
if ($LASTEXITCODE -ne 0) {
    Write-Host "::error::Vergleichsstand '$BaseRef' fehlt (git fetch origin <Branch>)."
    exit 1
}

$Problems = [System.Collections.Generic.List[string]]::new()
# Dateien mit Einträgen zu metric-class-size: Eine begründete Klasse muss in einer davon deklariert sein.
$ClassSizeFiles = [System.Collections.Generic.HashSet[string]]::new()
$Before = @{}
$After = @{}
$Patterns = @('atlas-baseline.json', 'Packages/*atlas-baseline.json', 'Packages/*atlas-baseline-ci.json',
    'Application/*atlas-baseline-ci.json')
$Baselines = @(@(& git -C $Root ls-files -- $Patterns) +
    @(& git -C $Root ls-tree -r --name-only $BaseRef -- Packages Application |
        Where-Object { $_ -like 'Packages/*atlas-baseline.json' -or $_ -like '*atlas-baseline-ci.json' }) +
    @(& git -C $Root ls-tree --name-only $BaseRef -- 'atlas-baseline.json') |
    Sort-Object -Unique)
foreach ($mRelative in $Baselines) {
    $mFile = Join-Path $Root $mRelative
    $mJson = $null
    if (Test-Path -LiteralPath $mFile) {
        $mJson = Get-Content -LiteralPath $mFile -Raw -Encoding utf8 | ConvertFrom-Json
        $mFolder = Split-Path -Parent $mFile
        $mDead = @{}
        foreach ($mEntry in @($mJson.findings)) {
            if (-not (Test-Path -LiteralPath (Join-Path $mFolder $mEntry.path))) { $mDead[$mEntry.path] = [int]$mDead[$mEntry.path] + 1 }
            elseif ($mEntry.rule -eq $cClassSizeRule) { $ClassSizeFiles.Add((Join-Path $mFolder $mEntry.path)) | Out-Null }
        }
        foreach ($mPath in ($mDead.Keys | Sort-Object)) {
            $Problems.Add("${mRelative}: $($mDead[$mPath]) Einträge für fehlende Datei $mPath")
        }
        if ($mRelative -like '*atlas-baseline-ci.json') {
            foreach ($mEntry in @($mJson.findings | Where-Object { -not (Test-Reason $_) })) {
                $Problems.Add("${mRelative}: $($mEntry.rule) in $($mEntry.path) ohne reason; Treffer beheben oder begründen")
            }
        }
    }

    $mConfig = Get-BaselineConfig $mRelative
    $mConfigPath = Join-Path $Root $mConfig
    $mConfigBase = Get-BaseText $mConfig
    if ($null -eq $mConfigBase -or -not (Test-Path -LiteralPath $mConfigPath)) { continue }
    $mConfigNow = (Get-Content -LiteralPath $mConfigPath -Raw -Encoding utf8) -replace "`r`n", "`n"
    if ($mConfigBase.TrimEnd() -cne $mConfigNow.TrimEnd()) { continue }

    $mBaseText = Get-BaseText $mRelative
    if ($null -ne $mBaseText) {
        $mCounts = Get-RuleCounts ($mBaseText | ConvertFrom-Json)
        foreach ($mRule in $mCounts.Keys) { $Before[$mRule] = [int]$Before[$mRule] + $mCounts[$mRule] }
    }
    if ($null -ne $mJson) {
        $mCounts = Get-RuleCounts $mJson
        foreach ($mRule in $mCounts.Keys) { $After[$mRule] = [int]$After[$mRule] + $mCounts[$mRule] }
    }
}
$DuplicatesName = 'atlas-duplicates.json'
$DuplicatesFile = Join-Path $Root $DuplicatesName
$DuplicatesBase = Get-BaseText $DuplicatesName
if ((Test-Path -LiteralPath $DuplicatesFile) -and $null -ne $DuplicatesBase) {
    $mNow = Get-Content -LiteralPath $DuplicatesFile -Raw -Encoding utf8 | ConvertFrom-Json
    $mBase = $DuplicatesBase | ConvertFrom-Json
    $mFound = Get-DuplicateFindings $mBase $mNow
    foreach ($mSum in $mFound.Sums) {
        $Problems.Add("${DuplicatesName}: $mSum; Kopien zusammenlegen statt in die Baseline aufnehmen")
    }
    foreach ($mFinding in $mFound.Groups) {
        if ($DuplicatesReason.Trim()) {
            Write-Host "::warning::${DuplicatesName}: $mFinding (begründet: $($DuplicatesReason.Trim()))"
        } else {
            $Problems.Add("${DuplicatesName}: $mFinding; Kopien zusammenlegen oder im Pull Request mit 'Neue Kopien: …' begründen")
        }
    }
}
$Named = Get-LargerClasses $LargerClasses
$Declared = @($Named.Keys | Where-Object {
        $mPattern = '(?im)^\s*' + [regex]::Escape($_) + '\s*=\s*class\b'
        @($ClassSizeFiles | Where-Object { [IO.File]::ReadAllText($_) -match $mPattern }).Count -gt 0
    })
if ([int]$After[$cClassSizeRule] -gt [int]$Before[$cClassSizeRule]) {
    foreach ($mName in @($Named.Keys | Where-Object { $_ -notin $Declared })) {
        $Problems.Add("Größere Klasse ${mName}: keine Datei mit einem Eintrag zu $cClassSizeRule deklariert sie")
    }
}
$RuleCounts = Compare-RuleCounts $Before $After @($Declared | ForEach-Object { "$_ – $($Named[$_])" })
$RuleCounts.Warnings | ForEach-Object { Write-Host "::warning::$_" }
$RuleCounts.Problems | ForEach-Object { $Problems.Add($_) }

if ($Problems.Count -gt 0) {
    $Problems | ForEach-Object { Write-Host "::error::$_" }
    exit 1
}
Write-Host "$($Baselines.Count) Baselines geprüft: keine toten Einträge, keine Regel und keine Kopie wächst unbegründet gegenüber $BaseRef."
exit 0
