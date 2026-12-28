<#
.SYNOPSIS
    Prüft vor einer stabilen Version, dass seit dem letzten Kandidaten nur Korrekturen kamen.

.DESCRIPTION
    Regel aus docs/Release.md, Abschnitt „Kandidaten“: Nach dem letzten Kandidaten kommen nur noch
    Korrekturen; ein Umbau bedeutet einen neuen Kandidaten; ein Kandidat liegt mindestens drei
    Arbeitstage, besteht den Selbsttest in echter Größe (Satz scale) und hat keinen offenen
    Fehlerbericht, bevor die stabile Version daraus wird (#4383).

    Vergleichsstand ist der jüngste Vorab-Tag derselben Version (v<Version>-rc.N, v<Version>-beta.N),
    der in HEAD enthalten ist. Eine Patch-Version (x.y.z mit z > 0) ohne eigenen Kandidaten vergleicht
    gegen die vorige stabile Version derselben Reihe (v2.2.1 gegen v2.2.0), denn Patch-Versionen
    enthalten nur Korrekturen. Gezählt werden Units (*.pas) unter Packages/ und Application/:
    - jede neue Unit seit dem Vergleichsstand (Umbenennen zählt als neu);
    - mehr geänderte Units als -MaxChangedUnits;
    - ein Kandidat, der noch keine -MinCandidateWorkdays Arbeitstage liegt (je 24 Stunden, Samstag und
      Sonntag nach UTC zählen nicht);
    - ein Kandidat ohne bestandenen Selbsttest scale: Es zählt der jüngste Bericht unter
      %LOCALAPPDATA%\Atlas\selftest mit genau dieser Atlas-Version, der nach dem Tag entstand und in dem
      jedes Szenario lief, oder eine Zeile „Selbsttest scale: <Kandidat> bestanden“ in einem Commit seit dem
      Kandidaten. Der Release-Workflow hat keine IDE und kennt nur die Zeile; findet das Skript den Bericht,
      nennt es sie für den Commit-Text;
    - offene Issues mit dem Label bug, die nach dem Tag des Kandidaten entstanden (GitHub nicht erreichbar:
      Warnung);
    - kein Vergleichsstand (x.y.0 ohne Kandidat).

    Jeder dieser Punkte bricht ab, außer die Abweichung ist begründet: mit -Reason (Set-Version.ps1
    reicht den Wert durch und nennt die Zeile für den Commit-Text) oder mit -ReasonFromHistory über
    eine Zeile „Ohne neuen Kandidaten: <Grund>“ in einem Commit seit dem Vergleichsstand. So prüft
    der Release-Workflow das Tag. Mit Begründung werden die Befunde zu Warnungen.

    Versionen mit Suffix (Kandidaten selbst) prüft das Skript nicht. Ohne -Version gilt die Version im
    Quelltext (TAtlasVersion.cVersion); ist sie schon als Tag veröffentlicht, gibt es nichts zu prüfen.

    Exit-Code 0: in Ordnung oder begründet, 1: Verstoß.

.PARAMETER Reason
    Begründung, warum die stabile Version ohne neuen Kandidaten kommt.

.PARAMETER ReasonFromHistory
    Begründung aus den Commit-Texten seit dem Vergleichsstand lesen (Zeile „Ohne neuen Kandidaten: …“).

.PARAMETER ReportFolder
    Ordner mit den Berichten des Selbsttests der IDE; ohne ihn zählt nur die Zeile im Commit-Text.

.PARAMETER GitHubRepo
    owner/repo, dessen Fehlerberichte zählen; '' lässt die Prüfung aus. Token aus GH_TOKEN bzw. GITHUB_TOKEN.

.PARAMETER SelfTest
    Prüft die Regel an einem Wegwerf-Repository mit Tags und Commits.

.EXAMPLE
    pwsh Tools/Check-ReleaseCandidate.ps1 -Version 2.3.0
    pwsh Tools/Check-ReleaseCandidate.ps1 -Version 2.3.0 -Reason 'Umbenennen eines Bezeichners in 40 Units'
#>
[CmdletBinding()]
param(
    [string] $Version = '',
    [string] $Reason = '',
    [switch] $ReasonFromHistory,
    [string] $Root = (Split-Path -Parent $PSScriptRoot),
    [int] $MaxChangedUnits = 25,
    [int] $MinCandidateWorkdays = 3,
    [string] $ReportFolder = $(if ($env:LOCALAPPDATA) { Join-Path $env:LOCALAPPDATA 'Atlas/selftest' } else { '' }),
    [string] $GitHubRepo = 'xKnockOut/Atlas-IDE-Expert',
    [switch] $SelfTest
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$cReasonPrefix = 'Ohne neuen Kandidaten:'
$cSelfTestSet = 'scale'
$cUnitPaths = @(':(glob)Packages/**/*.pas', ':(glob)Application/**/*.pas')

function Invoke-Git([string] $Repo, [string[]] $Arguments) {
    $mOutput = @(& git -C $Repo @Arguments 2>$null)
    if ($LASTEXITCODE -ne 0) { throw "git $($Arguments -join ' ') ist gescheitert" }
    return , $mOutput
}

# Jüngster Vorab-Tag der Version in HEAD, sonst bei einer Patch-Version die vorige stabile Version der Reihe.
function Get-ComparisonTag([string] $Repo, [string] $Version) {
    $mCandidates = Invoke-Git $Repo @('tag', '--list', "v$Version-*", '--merged', 'HEAD', '--sort=-v:refname')
    if ($mCandidates.Count -gt 0) { return [pscustomobject]@{ Tag = $mCandidates[0]; IsCandidate = $true } }
    $mParts = $Version.Split('.')
    if ([int]$mParts[2] -eq 0) { return $null }
    $mSeries = "v$($mParts[0]).$($mParts[1])."
    $mSeriesTags = Invoke-Git $Repo @('tag', '--list', "$mSeries*", '--merged', 'HEAD', '--sort=-v:refname')
    $mStable = @($mSeriesTags | Where-Object { $_ -match '^v\d+\.\d+\.\d+$' -and $_ -ne "v$Version" })
    if ($mStable.Count -eq 0) { return $null }
    return [pscustomobject]@{ Tag = $mStable[0]; IsCandidate = $false }
}

# Volle Arbeitstage (je 24 Stunden, ohne Samstag und Sonntag nach UTC) zwischen zwei Zeitpunkten.
function Get-WorkdaysBetween([datetime] $From, [datetime] $To) {
    $mHours = 0.0
    $mStart = $From.ToUniversalTime()
    $mEnd = $To.ToUniversalTime()
    while ($mStart -lt $mEnd) {
        $mNext = $mStart.Date.AddDays(1)
        if ($mNext -gt $mEnd) { $mNext = $mEnd }
        if ($mStart.DayOfWeek -notin 'Saturday', 'Sunday') { $mHours += ($mNext - $mStart).TotalHours }
        $mStart = $mNext
    }
    return $mHours / 24
}

function Get-TagTime([string] $Repo, [string] $Tag) {
    $mCreated = [int64](Invoke-Git $Repo @('for-each-ref', '--format=%(creatordate:unix)', "refs/tags/$Tag"))[0]
    return [DateTimeOffset]::FromUnixTimeSeconds($mCreated).UtcDateTime
}

# Die Zeile für den Commit-Text, an der der Release-Workflow den bestandenen Selbsttest erkennt.
function Get-SelfTestLine([string] $Candidate) { return "Selbsttest ${cSelfTestSet}: $Candidate bestanden" }

# Jüngster Bericht des Satzes scale mit genau dieser Atlas-Version nach dem Tag; $null ohne.
function Get-SelfTestReport([string] $Folder, [string] $Candidate, [datetime] $TagTime) {
    if (-not $Folder -or -not (Test-Path -LiteralPath $Folder)) { return $null }
    $mFiles = Get-ChildItem -LiteralPath $Folder -Filter '*.json' -File |
        Where-Object { $_.LastWriteTimeUtc -gt $TagTime } | Sort-Object LastWriteTimeUtc -Descending
    foreach ($mFile in $mFiles) {
        try {
            $mData = [IO.File]::ReadAllText($mFile.FullName) | ConvertFrom-Json
            if ($mData.set -eq $cSelfTestSet -and $mData.atlasVersion -eq $Candidate) {
                $mSummary = $mData.summary
                return [pscustomobject]@{
                    File = $mFile.Name
                    Passed = [int]$mSummary.passed
                    Bad = [int]$mSummary.failed + [int]$mSummary.invalid + [int]$mSummary.notRun
                }
            }
        }
        catch { Write-Verbose "$($mFile.Name) ist kein Bericht des Selbsttests: $_" }
    }
    return $null
}

# Befund zum Selbsttest in echter Größe; '' bei bestandenem.
function Get-SelfTestProblem([string] $Repo, [string] $Tag, [datetime] $TagTime, [string] $Folder, $Result) {
    $mCandidate = $Tag.TrimStart('v')
    $mReport = Get-SelfTestReport $Folder $mCandidate $TagTime
    if ($null -ne $mReport) {
        if ($mReport.Bad -gt 0 -or $mReport.Passed -eq 0) {
            return "Selbsttest $cSelfTestSet mit $mCandidate nicht bestanden ($($mReport.File): " +
                "$($mReport.Passed) bestanden, $($mReport.Bad) gescheitert, ungültig oder nicht gelaufen)"
        }
        $Result.SelfTestLine = Get-SelfTestLine $mCandidate
        return ''
    }
    $mLine = Get-SelfTestLine $mCandidate
    foreach ($mText in (Invoke-Git $Repo @('log', '--format=%B', "$Tag..HEAD"))) {
        if ($mText.Trim() -eq $mLine) { return '' }
    }
    return "Selbsttest $cSelfTestSet mit $mCandidate fehlt (pwsh Tools/Invoke-IdeSelfTest.ps1 -Set $cSelfTestSet " +
        "-LimitMinutes 60, danach die Zeile '$mLine' in den Commit-Text)"
}

# Offene Fehlerberichte, die nach $Since entstanden; wirft, wenn GitHub nicht antwortet.
function Get-OpenBugs([string] $GitHub, [datetime] $Since) {
    $mHeaders = @{ Accept = 'application/vnd.github+json'; 'User-Agent' = 'Check-ReleaseCandidate' }
    $mToken = $env:GH_TOKEN
    if (-not $mToken) { $mToken = $env:GITHUB_TOKEN }
    if ($mToken) { $mHeaders.Authorization = "Bearer $mToken" }
    $mUri = "https://api.github.com/repos/$GitHub/issues?state=open&labels=bug&sort=created&direction=desc&per_page=100"
    $mIssues = Invoke-RestMethod -Uri $mUri -Headers $mHeaders -TimeoutSec 30
    return , @($mIssues | ForEach-Object { $_ } | Where-Object { Test-IsNewBug $_ $Since } |
        ForEach-Object { "#$($_.number)" })
}

# Ist der Eintrag der Issue-Liste ein Issue (kein Pull Request), das nach $Since entstand?
function Test-IsNewBug($Issue, [datetime] $Since) {
    if ($Issue.PSObject.Properties['pull_request']) { return $false }
    $mCreated = $Issue.created_at
    if ($mCreated -is [string]) { $mCreated = [DateTimeOffset]::Parse($mCreated, [cultureinfo]::InvariantCulture).UtcDateTime }
    return $mCreated.ToUniversalTime() -gt $Since
}

# Ist die Abfrage an GitHub selbst ausgefallen (kein Netz, 5xx, Ratengrenze)? Alles andere, etwa ein abgelaufenes
# Token (401) oder ein Fehler in diesem Skript, ist ein Befund: Sonst ginge die Prüfung still verloren.
function Test-IsOutage([Exception] $Failure) {
    $mResponse = $Failure.PSObject.Properties['Response']
    if ($null -ne $mResponse -and $null -ne $mResponse.Value) {
        return Test-IsOutageStatus ([int]$mResponse.Value.StatusCode) $Failure.Message
    }
    return $Failure -is [Net.Http.HttpRequestException] -or $Failure -is [Net.WebException] -or
        $Failure -is [OperationCanceledException] -or $Failure -is [TimeoutException]
}

function Test-IsOutageStatus([int] $Status, [string] $Message) {
    return $Status -ge 500 -or $Status -eq 429 -or ($Status -eq 403 -and $Message -match 'rate limit')
}

function Get-HistoryReason([string] $Repo, [string] $Range) {
    $mText = Invoke-Git $Repo @('log', '--format=%B', $Range)
    foreach ($mLine in $mText) {
        if ($mLine -match ('^\s*' + [regex]::Escape($cReasonPrefix) + '\s*(\S.*?)\s*$')) { return $Matches[1] }
    }
    return ''
}

# Liefert die Befunde und den Vergleichsstand; wirft nichts bei Verstößen.
function Test-ReleaseCandidate([string] $Repo, [string] $Version, [int] $MaxChanged, [int] $MinWorkdays, [datetime] $Now,
    [string] $Reports) {
    $mResult = [pscustomobject]@{
        Base = ''; CandidateTime = $null; SelfTestLine = ''; HistoryReason = ''
        Problems = [System.Collections.Generic.List[string]]::new()
    }
    $mBase = Get-ComparisonTag $Repo $Version
    if ($null -eq $mBase) {
        $mResult.Problems.Add("Für $Version gibt es keinen Kandidaten; erst v$Version-rc.1 veröffentlichen")
        return $mResult
    }
    $mResult.Base = $mBase.Tag
    $mRange = "$($mBase.Tag)..HEAD"
    $mNew = Invoke-Git $Repo (@('diff', '--no-renames', '--diff-filter=A', '--name-only', $mRange, '--') + $cUnitPaths)
    $mChanged = Invoke-Git $Repo (@('diff', '--no-renames', '--name-only', $mRange, '--') + $cUnitPaths)
    if ($mNew.Count -gt 0) {
        $mList = @($mNew | Select-Object -First 5) -join ', '
        if ($mNew.Count -gt 5) { $mList += ', …' }
        $mResult.Problems.Add("$($mNew.Count) neue Units seit $($mBase.Tag) ($mList)")
    }
    if ($mChanged.Count -gt $MaxChanged) {
        $mResult.Problems.Add("$($mChanged.Count) geänderte Units seit $($mBase.Tag) (Grenze $MaxChanged)")
    }
    # Fristen und Selbsttest gelten für x.y.0; eine Patch-Version soll einen Fehler schnell beheben.
    if ($mBase.IsCandidate -and $Version -match '\.0$') {
        $mTagTime = Get-TagTime $Repo $mBase.Tag
        $mResult.CandidateTime = $mTagTime
        $mDays = Get-WorkdaysBetween $mTagTime $Now
        if ($mDays -lt $MinWorkdays) {
            $mResult.Problems.Add(("Kandidat $($mBase.Tag) liegt erst {0:0.0} Arbeitstage (mindestens $MinWorkdays)" -f $mDays))
        }
        $mSelfTest = Get-SelfTestProblem $Repo $mBase.Tag $mTagTime $Reports $mResult
        if ($mSelfTest) { $mResult.Problems.Add($mSelfTest) }
    }
    $mResult.HistoryReason = Get-HistoryReason $Repo $mRange
    return $mResult
}

function New-SelfTestRepo([string] $Path) {
    New-Item -ItemType Directory -Force (Join-Path $Path 'Packages/A/Source') | Out-Null
    Invoke-Git $Path @('init', '-q', '-b', 'main') | Out-Null
    Invoke-Git $Path @('config', 'user.email', 'selbsttest@example.invalid') | Out-Null
    Invoke-Git $Path @('config', 'user.name', 'Selbsttest') | Out-Null
    Invoke-Git $Path @('config', 'commit.gpgsign', 'false') | Out-Null
    Invoke-Git $Path @('config', 'tag.gpgsign', 'false') | Out-Null
    foreach ($mIndex in 1..30) { Set-Content -LiteralPath (Join-Path $Path "Packages/A/Source/U$mIndex.pas") -Value "unit U$mIndex;" }
    Invoke-Git $Path @('add', '-A') | Out-Null
    Invoke-Git $Path @('commit', '-q', '-m', 'Anfang') | Out-Null
}

function Add-SelfTestCommit([string] $Path, [string[]] $Files, [string] $Message) {
    foreach ($mFile in $Files) { Add-Content -LiteralPath (Join-Path $Path $mFile) -Value '// geändert' }
    Invoke-Git $Path @('add', '-A') | Out-Null
    Invoke-Git $Path @('commit', '-q', '-m', $Message) | Out-Null
}

$script:SelfTestRoot = ''
$script:SelfTestReports = ''
$script:SelfTestCases = 0
$script:SelfTestFailed = 0

function Assert-SelfTestCase([string] $Name, [string] $Version, [int] $Expected, [datetime] $Now, [string] $ExpectedReason = '') {
    $script:SelfTestCases++
    $mFound = Test-ReleaseCandidate $script:SelfTestRoot $Version 25 3 $Now $script:SelfTestReports
    if ($mFound.Problems.Count -ne $Expected -or $mFound.HistoryReason -ne $ExpectedReason) {
        Write-Host ("::error::Selbsttest '$Name': $($mFound.Problems.Count) Befunde statt $Expected, " +
            "Begründung '$($mFound.HistoryReason)' ($($mFound.Problems -join '; '))")
        $script:SelfTestFailed++
    }
}

function Assert-SelfTestValue([string] $Name, $Expected, $Actual) {
    $script:SelfTestCases++
    if ($Expected -ne $Actual) {
        Write-Host "::error::Selbsttest '$Name': '$Actual' statt '$Expected'"
        $script:SelfTestFailed++
    }
}

# Ein Bericht des Selbsttests im Ordner des Wegwerf-Repositorys; $AgeMinutes schiebt ihn in die Zukunft.
function New-SelfTestReport([string] $Set, [string] $Candidate, [int] $Failed, [int] $NotRun, [int] $AgeMinutes) {
    $mPath = Join-Path $script:SelfTestReports ([guid]::NewGuid().ToString('N') + '.json')
    $mSummary = @{ passed = 8; failed = $Failed; invalid = 0; manual = 1; notRun = $NotRun }
    @{ format = 1; set = $Set; atlasVersion = $Candidate; summary = $mSummary } | ConvertTo-Json |
        Set-Content -LiteralPath $mPath
    (Get-Item -LiteralPath $mPath).LastWriteTimeUtc = [datetime]::UtcNow.AddMinutes($AgeMinutes)
}

function Invoke-WorkdaySelfTest {
    $mFriday = [datetime]::new(2026, 12, 25, 12, 0, 0, [DateTimeKind]::Utc)
    Assert-SelfTestValue 'Freitag bis Montag ist ein Arbeitstag' 1.0 (Get-WorkdaysBetween $mFriday $mFriday.AddDays(3))
    Assert-SelfTestValue 'Freitag bis Mittwoch sind drei' 3.0 (Get-WorkdaysBetween $mFriday $mFriday.AddDays(5))
    Assert-SelfTestValue 'das Wochenende zählt nicht' 0.0 (Get-WorkdaysBetween $mFriday.AddDays(1) $mFriday.AddDays(1.5))
    Assert-SelfTestValue 'rückwärts nichts' 0.0 (Get-WorkdaysBetween $mFriday $mFriday.AddDays(-1))
    $mBug = [pscustomobject]@{ number = 1; created_at = '2026-12-25T13:00:00Z' }
    Assert-SelfTestValue 'Fehlerbericht nach dem Kandidaten' $true (Test-IsNewBug $mBug $mFriday)
    Assert-SelfTestValue 'Fehlerbericht davor' $false (Test-IsNewBug $mBug $mFriday.AddHours(2))
    $mPull = [pscustomobject]@{ number = 2; created_at = '2026-12-25T13:00:00Z'; pull_request = @{ url = 'x' } }
    Assert-SelfTestValue 'ein Pull Request ist kein Bericht' $false (Test-IsNewBug $mPull $mFriday)
    Assert-SelfTestValue 'GitHub gestört' $true (Test-IsOutageStatus 502 '')
    Assert-SelfTestValue 'Ratengrenze' $true (Test-IsOutageStatus 403 'API rate limit exceeded')
    Assert-SelfTestValue 'Token abgelaufen ist kein Ausfall' $false (Test-IsOutageStatus 401 'Bad credentials')
    Assert-SelfTestValue 'kein Netz' $true (Test-IsOutage ([Net.Http.HttpRequestException]::new('x')))
    Assert-SelfTestValue 'eigener Fehler ist kein Ausfall' $false (Test-IsOutage ([InvalidOperationException]::new('x')))
}

# Kandidat v1.0.0-rc.1 ohne weitere Änderung: Berichte in der Reihenfolge ihrer Zeit.
function Invoke-ReportSelfTest([datetime] $Later) {
    Assert-SelfTestCase 'ohne Selbsttest' '1.0.0' 1 $Later
    New-SelfTestReport 'scale' '1.0.0-rc.1' 0 0 -60
    Assert-SelfTestCase 'Bericht von vor dem Kandidaten' '1.0.0' 1 $Later
    New-SelfTestReport 'scale' '1.0.0-rc.9' 0 0 1
    New-SelfTestReport 'core' '1.0.0-rc.1' 0 0 2
    Set-Content -LiteralPath (Join-Path $script:SelfTestReports 'kaputt.json') -Value '{'
    Assert-SelfTestCase 'anderer Kandidat, anderer Satz, kaputte Datei' '1.0.0' 1 $Later
    New-SelfTestReport 'scale' '1.0.0-rc.1' 1 0 3
    Assert-SelfTestCase 'ein gescheitertes Szenario' '1.0.0' 1 $Later
    New-SelfTestReport 'scale' '1.0.0-rc.1' 0 2 4
    Assert-SelfTestCase 'nicht jedes Szenario gelaufen' '1.0.0' 1 $Later
    New-SelfTestReport 'scale' '1.0.0-rc.1' 0 0 5
    Assert-SelfTestCase 'der jüngste Bericht zählt' '1.0.0' 0 $Later
}

function Invoke-SelfTest {
    Invoke-WorkdaySelfTest
    $mRoot = Join-Path ([IO.Path]::GetTempPath()) ('atlas-kandidat-' + [guid]::NewGuid().ToString('N'))
    $script:SelfTestRoot = $mRoot
    $script:SelfTestReports = Join-Path $mRoot '.git/berichte'
    $mLater = (Get-Date).AddDays(7)
    try {
        New-SelfTestRepo $mRoot
        New-Item -ItemType Directory -Force $script:SelfTestReports | Out-Null
        Assert-SelfTestCase 'kein Kandidat' '1.0.0' 1 $mLater
        Invoke-Git $mRoot @('tag', 'v1.0.0-rc.1') | Out-Null
        Invoke-ReportSelfTest $mLater
        Assert-SelfTestCase 'Kandidat jünger als drei Arbeitstage' '1.0.0' 1 (Get-Date)
        Add-SelfTestCommit $mRoot @('Packages/A/Source/U1.pas') 'Korrektur'
        Assert-SelfTestCase 'eine Korrektur' '1.0.0' 0 $mLater
        Set-Content -LiteralPath (Join-Path $mRoot 'Packages/A/Source/Neu.pas') -Value 'unit Neu;'
        Add-SelfTestCommit $mRoot @() "Umbau`n`n$cReasonPrefix Neue Unit für den Fehler im Start"
        Assert-SelfTestCase 'neue Unit, begründet im Commit' '1.0.0' 1 $mLater 'Neue Unit für den Fehler im Start'
        Invoke-Git $mRoot @('tag', 'v1.0.0-rc.2') | Out-Null
        Assert-SelfTestCase 'neuer Kandidat braucht einen neuen Selbsttest' '1.0.0' 1 $mLater
        Add-SelfTestCommit $mRoot @(1..26 | ForEach-Object { "Packages/A/Source/U$_.pas" }) "Großer Umbau`n`n$(Get-SelfTestLine '1.0.0-rc.2')"
        Assert-SelfTestCase 'zu viele geänderte Units nach rc.2' '1.0.0' 1 $mLater
        Assert-SelfTestCase 'Kandidat einer anderen Version zählt nicht' '1.1.0' 1 $mLater
        Invoke-Git $mRoot @('tag', 'v1.0.0') | Out-Null
        Add-SelfTestCommit $mRoot @('Packages/A/Source/U2.pas') 'Korrektur nach 1.0.0'
        Assert-SelfTestCase 'Patch-Version gegen die vorige stabile Version' '1.0.1' 0 $mLater
        Invoke-Git $mRoot @('mv', 'Packages/A/Source/U3.pas', 'Packages/A/Source/U3Neu.pas') | Out-Null
        Add-SelfTestCommit $mRoot @() 'Umbenannt'
        Assert-SelfTestCase 'Umbenennen zählt als neue Unit' '1.0.1' 1 $mLater
    }
    finally {
        Remove-Item -LiteralPath $mRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
    if ($script:SelfTestFailed -gt 0) { exit 1 }
    Write-Host "Selbsttest: $($script:SelfTestCases) Fälle zur Regel der Kandidaten bestanden."
    exit 0
}

if ($SelfTest) { Invoke-SelfTest }

if (-not $Version) {
    $mUnit = Join-Path $Root 'Packages/Atlas.Text/Source/Product/Atlas.Text.Product.Version.pas'
    $mMatch = [regex]::Match([IO.File]::ReadAllText($mUnit), "cVersion\s*=\s*'([^']+)'")
    if ($mMatch.Success) { $Version = $mMatch.Groups[1].Value }
    $mTags = Invoke-Git $Root @('tag', '--list', "v$Version")
    if ($mTags.Count -gt 0) {
        Write-Host "Version $Version ist schon veröffentlicht (Tag v$Version); nichts zu prüfen."
        exit 0
    }
}
if ($Version -notmatch '^\d+\.\d+\.\d+(-[0-9A-Za-z.-]+)?$') {
    Write-Host "::error::'$Version' ist keine SemVer-Version"
    exit 1
}
if ($Version.Contains('-')) {
    Write-Host "Kandidat ${Version}: keine Prüfung gegen einen Vorgänger."
    exit 0
}

$Found = Test-ReleaseCandidate $Root $Version $MaxChangedUnits $MinCandidateWorkdays (Get-Date) $ReportFolder
if ($null -ne $Found.CandidateTime -and $GitHubRepo) {
    try {
        $Bugs = Get-OpenBugs $GitHubRepo $Found.CandidateTime
        if ($Bugs.Count -gt 0) {
            $Found.Problems.Add("$($Bugs.Count) offene Fehlerberichte seit $($Found.Base): $($Bugs -join ', ')")
        }
    }
    catch {
        # Die Antwort von GitHub („API rate limit exceeded“) steht in den ErrorDetails, nicht in der Ausnahme.
        $Outage = (Test-IsOutage $_.Exception) -or ("$($_.ErrorDetails)" -match 'rate limit')
        if ($Outage) {
            Write-Host "::warning::Fehlerberichte seit $($Found.Base) nicht geprüft, GitHub antwortet nicht: $_"
        }
        else { $Found.Problems.Add("Fehlerberichte seit $($Found.Base) nicht prüfbar (Token in GH_TOKEN gültig?): $_") }
    }
}
if ($Found.SelfTestLine) { Write-Host "In den Commit-Text der Version gehört die Zeile: $($Found.SelfTestLine)" }
$Why = $Reason.Trim()
if (-not $Why -and $ReasonFromHistory) { $Why = $Found.HistoryReason }
if ($Found.Problems.Count -eq 0) {
    Write-Host "Seit $($Found.Base) nur Korrekturen, alle Bedingungen erfüllt: $Version darf erscheinen."
    exit 0
}
if ($Why) {
    $Found.Problems | ForEach-Object { Write-Host "::warning::$_ (begründet: $Why)" }
    exit 0
}
$Found.Problems | ForEach-Object { Write-Host "::error::$_" }
Write-Host ("::error::$Version erfüllt die Bedingungen einer stabilen Version nicht (docs/Release.md). Nachholen, " +
    "neuen Kandidaten veröffentlichen oder begründen: -Reason bzw. eine Zeile '$cReasonPrefix <Grund>' im Commit-Text.")
exit 1
