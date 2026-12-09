<#
.SYNOPSIS
    Spielt einen Szenariensatz des Selbsttests in einer eigenen RAD-Studio-Instanz ab (#3638), ohne Bedienung.

.DESCRIPTION
    Startet bds.exe im Registry-Profil der Bau-IDE (Tools/Build-Ide.ps1 -Setup richtet es ein, das Modul
    Atlas.IDE.SelfTest gehört zum Testprofil) mit der Umgebungsvariable ATLAS_SELFTEST=<Satz>. Das Modul wartet, bis die
    IDE ein Hauptfenster hat, öffnet das Demoprojekt des ersten Szenarios, spielt den Satz ab, schreibt den Bericht nach
    %LOCALAPPDATA%\Atlas\selftest\<Zeitstempel>.json und beendet die IDE regulär. Hängt sie, hält das Modul den Lauf
    nach -LimitMinutes an; dieses Skript beendet die Instanz spätestens drei Minuten danach hart.
    Während des Laufs gehören Tastatur und Vordergrund der IDE: Tasten der Szenarien kommen als echte Eingabe an.
    Die IDE des Benutzers wird nie angesprochen (anderes Profil).

    Ausgabe: eine Zeile je fehlgeschlagenem oder ungültigem Szenario und die Zählung; mit -Json der Bericht selbst.
    Rückgabewert: 0 alles bestanden, 1 Szenarien fehlgeschlagen oder ungültig, 2 kein Bericht (IDE nicht gestartet,
    Modul fehlt, Zeit überschritten).

.PARAMETER Set
    Kennung des Satzes (Schlüssel "set" der Szenariodatei).
.PARAMETER Profile
    Registry-Profil der Bau-IDE (bds -r); Vorgabe AtlasBuild.
.PARAMETER Version
    BDS-Version, Vorgabe 37.0 (Delphi 13).
.PARAMETER LimitMinutes
    Zeitgrenze des Laufs im Modul (ATLAS_SELFTEST_LIMIT); Vorgabe 30.
.PARAMETER DelaySeconds
    Wartezeit nach dem Hauptfenster der IDE (ATLAS_SELFTEST_DELAY); Vorgabe 10.
.PARAMETER ScenarioFolder
    Ordner der Szenariodateien (ATLAS_SELFTEST_FOLDER); leer = das Modul sucht Tests\Ide\Scenarios neben der
    Projektgruppe.
.PARAMETER Json
    Den Bericht als JSON auf stdout geben statt der Zusammenfassung.
#>
param(
    [Parameter(Mandatory = $true)] [string] $Set,
    [string] $Profile = 'AtlasBuild',
    [string] $Version = '37.0',
    [int] $LimitMinutes = 30,
    [int] $DelaySeconds = 10,
    [string] $ScenarioFolder = '',
    [switch] $Json
)

$ErrorActionPreference = 'Stop'
$reportFolder = Join-Path $env:LOCALAPPDATA 'Atlas\selftest'
$graceMinutes = 3

function Get-BdsExe {
    $root = (Get-ItemProperty "HKCU:\Software\Embarcadero\BDS\$Version" -Name RootDir -ErrorAction SilentlyContinue).RootDir
    if (-not $root) {
        $root = (Get-ItemProperty "HKLM:\SOFTWARE\WOW6432Node\Embarcadero\BDS\$Version" -Name RootDir).RootDir
    }
    $exe = Join-Path $root 'bin\bds.exe'
    if (-not (Test-Path $exe)) { throw "bds.exe fehlt: $exe" }
    return $exe
}

$started = Get-Date
$info = New-Object System.Diagnostics.ProcessStartInfo
$info.FileName = Get-BdsExe
$info.Arguments = "-r $Profile"
$info.UseShellExecute = $false
$info.EnvironmentVariables['ATLAS_SELFTEST'] = $Set
$info.EnvironmentVariables['ATLAS_SELFTEST_LIMIT'] = [string] $LimitMinutes
$info.EnvironmentVariables['ATLAS_SELFTEST_DELAY'] = [string] $DelaySeconds
if ($ScenarioFolder -ne '') { $info.EnvironmentVariables['ATLAS_SELFTEST_FOLDER'] = $ScenarioFolder }

$process = [System.Diagnostics.Process]::Start($info)
$waitMs = ($LimitMinutes + $graceMinutes) * 60 * 1000
if (-not $process.WaitForExit($waitMs)) {
    Write-Warning "Die IDE endete nicht innerhalb von $($LimitMinutes + $graceMinutes) Minuten und wird beendet."
    $process.Kill()
    $process.WaitForExit()
}

$report = $null
if (Test-Path $reportFolder) {
    $report = Get-ChildItem $reportFolder -Filter '*.json' |
        Where-Object { $_.LastWriteTime -ge $started.AddSeconds(-5) } |
        Sort-Object LastWriteTime | Select-Object -Last 1
}
if (-not $report) {
    Write-Error "Kein Bericht in ${reportFolder}: Läuft das Modul Atlas.IDE.SelfTest im Profil $Profile (Tools/Build-Ide.ps1 -Setup)?"
    exit 2
}

$text = Get-Content -Raw -Encoding UTF8 $report.FullName
if ($Json) {
    Write-Output $text
} else {
    $data = $text | ConvertFrom-Json
    foreach ($case in $data.scenarios) {
        if ($case.outcome -in 'failed', 'invalid') {
            $reason = ''
            if ($case.failure) { $reason = $case.failure.message }
            Write-Host ("{0,-8} {1}  {2}" -f $case.outcome, $case.id, $reason)
        }
    }
    $summary = $data.summary
    Write-Host ("Satz {0}: {1} bestanden, {2} fehlgeschlagen, {3} ungültig, {4} von Hand, {5} nicht gelaufen ({6} ms) · {7}" -f `
        $data.set, $summary.passed, $summary.failed, $summary.invalid, $summary.manual, $summary.notRun, $data.durationMs, $report.FullName)
}

$summary = ($text | ConvertFrom-Json).summary
if (($summary.failed + $summary.invalid) -gt 0) { exit 1 }
exit 0
