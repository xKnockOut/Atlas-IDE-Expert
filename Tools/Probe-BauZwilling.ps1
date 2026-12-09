<#
.SYNOPSIS
    Machbarkeitsprobe zum Bau-Zwilling (#2303): Messwerte für beide Wege auf dem Entwicklungsrechner.

.DESCRIPTION
    Der Bau-Zwilling baut die Projektgruppe im Hintergrund, ohne die eigene IDE zu blockieren. Zwei Wege:
      1. Kommandozeilen-Compiler (Professional und höher): MSBuild bzw. dcc in einem eigenen Prozess mit
         niedriger Priorität.
      2. Zweite IDE im eigenen Registry-Profil (Starter, Community) wie Tools/Build-Ide.ps1.
    Die Probe beantwortet die offenen Fragen des Issues mit Zahlen, bevor Atlas etwas umsetzt, das nicht trägt:
      - Edition: Gibt es bin\dcc32.exe/dcc64.exe, und lehnt der Compiler die Kommandozeile ab (Lizenztext)?
      - Weg 1: Dauer der Gruppe im eigenen Prozess (BelowNormal), Spitzenspeicher des Prozesses, Ausgabeordner
        getrennt vom Build in der IDE (eigene Ausgabe- und DCU-Ordner unter -Work).
      - Weg 2 (-SecondIde): Speicher einer zweiten bds.exe neben der laufenden, Dauer bis das erste Projekt
        gebaut ist, ob eine zweite Instanz im eigenen Profil überhaupt startet (Lizenzprüfung, Dialoge).
    Das Ergebnis steht als Markdown in -Report (Vorgabe: %TEMP%\atlas-bau-zwilling-probe.md) und auf der Konsole.
    Die Probe verändert keine Quelltexte und nichts in der laufenden IDE; gebaut wird in -Work.

.PARAMETER Group
    .groupproj der Gruppe (z. B. Atlas.groupproj).
.PARAMETER BdsRoot
    Wurzel der Installation ($(BDS)), Vorgabe: aus der Registry (HKCU\Software\Embarcadero\BDS\<Version>\RootDir).
.PARAMETER Platform
    Win32 oder Win64 (Vorgabe Win64).
.PARAMETER Configuration
    Debug oder Release (Vorgabe Debug).
.PARAMETER Work
    Arbeitsordner für Ausgabe- und DCU-Ordner der Probe (Vorgabe %TEMP%\atlas-bau-zwilling-work).
.PARAMETER SecondIde
    Zusätzlich Weg 2 messen (startet eine zweite IDE über Tools/Build-Ide.ps1; vorher -Setup dort ausführen).
.PARAMETER Report
    Ausgabedatei des Berichts.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Group,
    [string]$BdsRoot = '',
    [ValidateSet('Win32', 'Win64')][string]$Platform = 'Win64',
    [string]$Configuration = 'Debug',
    [string]$Work = (Join-Path $env:TEMP 'atlas-bau-zwilling-work'),
    [switch]$SecondIde,
    [string]$Report = (Join-Path $env:TEMP 'atlas-bau-zwilling-probe.md')
)

$ErrorActionPreference = 'Stop'
$lines = New-Object System.Collections.Generic.List[string]
function Add-Line([string]$Text) { $lines.Add($Text); Write-Host $Text }

function Find-BdsRoot {
    foreach ($key in Get-ChildItem 'HKCU:\Software\Embarcadero\BDS' -ErrorAction SilentlyContinue | Sort-Object Name -Descending) {
        $root = (Get-ItemProperty -Path $key.PSPath -Name RootDir -ErrorAction SilentlyContinue).RootDir
        if ($root -and (Test-Path (Join-Path $root 'bin'))) { return $root.TrimEnd('\') }
    }
    return ''
}

function Test-CommandLineCompiler([string]$Root, [string]$PlatformName) {
    $name = if ($PlatformName -eq 'Win64') { 'dcc64.exe' } else { 'dcc32.exe' }
    $path = Join-Path $Root "bin\$name"
    if (-not (Test-Path $path)) { return @{ Edition = 'Missing'; Path = $path; Note = 'Datei fehlt' } }
    # Ohne Argumente meldet die Starter/Community Edition den Lizenztext statt der Hilfe.
    $out = (& $path 2>&1 | Out-String)
    if ($out -match 'does not support command line compiling') {
        return @{ Edition = 'NoCommandLine'; Path = $path; Note = 'Lizenztext der Starter/Community Edition' }
    }
    return @{ Edition = 'CommandLine'; Path = $path; Note = 'dcc meldet die Hilfe' }
}

function Get-GroupProjects([string]$GroupFile) {
    [xml]$xml = Get-Content -LiteralPath $GroupFile -Raw
    $dir = Split-Path -Parent (Resolve-Path -LiteralPath $GroupFile)
    $result = @()
    foreach ($item in $xml.GetElementsByTagName('Projects')) {
        $include = $item.GetAttribute('Include')
        if ($include -like '*.dproj') { $result += (Join-Path $dir $include) }
    }
    return $result
}

function Invoke-LowPriorityBuild([string]$Root, [string]$Project, [string]$OutputRoot) {
    $name = [IO.Path]::GetFileNameWithoutExtension($Project)
    $exe = Join-Path $OutputRoot "$name\exe"
    $dcu = Join-Path $OutputRoot "$name\dcu"
    New-Item -ItemType Directory -Force -Path $exe, $dcu | Out-Null
    $rsvars = Join-Path $Root 'bin\rsvars.bat'
    $msbuildArgs = "/t:Build /p:Config=$Configuration /p:Platform=$Platform /p:DCC_ExeOutput=`"$exe`" " +
        "/p:DCC_DcuOutput=`"$dcu`" /p:DCC_BplOutput=`"$exe`" /p:DCC_DcpOutput=`"$dcu`" /nologo /v:q `"$Project`""
    $info = New-Object System.Diagnostics.ProcessStartInfo
    $info.FileName = 'cmd.exe'
    $info.Arguments = "/c `"call `"$rsvars`" && msbuild $msbuildArgs`""
    $info.UseShellExecute = $false
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $watch = [Diagnostics.Stopwatch]::StartNew()
    $process = [Diagnostics.Process]::Start($info)
    $process.PriorityClass = 'BelowNormal'
    $peak = 0L
    while (-not $process.HasExited) {
        try { $process.Refresh(); if ($process.PeakWorkingSet64 -gt $peak) { $peak = $process.PeakWorkingSet64 } } catch { }
        Start-Sleep -Milliseconds 500
    }
    $text = $process.StandardOutput.ReadToEnd() + $process.StandardError.ReadToEnd()
    $watch.Stop()
    $errors = ([regex]::Matches($text, ':\s+error\s')).Count
    return @{ Project = $name; Seconds = [math]::Round($watch.Elapsed.TotalSeconds, 1); ExitCode = $process.ExitCode;
        Errors = $errors; PeakMb = [math]::Round($peak / 1MB); Output = $text }
}

if (-not (Test-Path -LiteralPath $Group)) { throw "Gruppe nicht gefunden: $Group" }
if ($BdsRoot -eq '') { $BdsRoot = Find-BdsRoot }
if ($BdsRoot -eq '') { throw 'Keine Delphi-Installation gefunden; -BdsRoot angeben.' }

Add-Line "# Bau-Zwilling: Machbarkeitsprobe ($(Get-Date -Format 'yyyy-MM-dd HH:mm'))"
Add-Line ''
Add-Line "- Gruppe: $Group"
Add-Line "- Installation: $BdsRoot"
Add-Line "- Ziel: $Platform/$Configuration"

$edition = Test-CommandLineCompiler $BdsRoot $Platform
Add-Line ''
Add-Line "## Edition"
Add-Line "- Ergebnis: **$($edition.Edition)** ($($edition.Note); $($edition.Path))"

$projects = Get-GroupProjects $Group
Add-Line "- Projekte der Gruppe: $($projects.Count)"

Add-Line ''
Add-Line '## Weg 1: Kommandozeile im eigenen Prozess (BelowNormal)'
if ($edition.Edition -ne 'CommandLine') {
    Add-Line '- übersprungen: kein nutzbarer Kommandozeilen-Compiler'
} else {
    New-Item -ItemType Directory -Force -Path $Work | Out-Null
    Add-Line '| Projekt | Dauer (s) | Fehler | Spitzenspeicher (MB) | Exit |'
    Add-Line '|---|---|---|---|---|'
    $total = 0.0
    foreach ($project in $projects) {
        $run = Invoke-LowPriorityBuild $BdsRoot $project $Work
        $total += $run.Seconds
        Add-Line "| $($run.Project) | $($run.Seconds) | $($run.Errors) | $($run.PeakMb) | $($run.ExitCode) |"
        if ($run.ExitCode -ne 0) { Add-Line ''; Add-Line "Erste Fehlerzeilen von $($run.Project):"; ($run.Output -split "`n" | Select-String 'error' | Select-Object -First 5) | ForEach-Object { Add-Line "    $_" } }
    }
    Add-Line ''
    Add-Line "- Summe: $([math]::Round($total, 1)) s. Die eigene IDE während des Laufs bedienen und notieren, ob sie spürbar langsamer ist."
}

Add-Line ''
Add-Line '## Weg 2: zweite IDE im eigenen Profil'
if (-not $SecondIde) {
    Add-Line '- nicht gemessen (-SecondIde angeben; vorher Tools/Build-Ide.ps1 -Setup <Bpl-Ordner> ausführen)'
} else {
    $before = @(Get-Process bds -ErrorAction SilentlyContinue)
    $beforeMb = [math]::Round((($before | Measure-Object WorkingSet64 -Sum).Sum) / 1MB)
    Add-Line "- laufende bds.exe vorher: $($before.Count), zusammen $beforeMb MB"
    $watch = [Diagnostics.Stopwatch]::StartNew()
    $script = Join-Path $PSScriptRoot 'Build-Ide.ps1'
    $peakMb = 0
    $job = Start-Job { param($Script, $Group, $Platform) & pwsh -NoProfile -File $Script -Project $Group -Platform $Platform -Mode make -Json } -ArgumentList $script, $Group, $Platform
    while ($job.State -eq 'Running') {
        $now = @(Get-Process bds -ErrorAction SilentlyContinue)
        $mb = [math]::Round((($now | Measure-Object WorkingSet64 -Sum).Sum) / 1MB)
        if ($mb -gt $peakMb) { $peakMb = $mb }
        Start-Sleep -Seconds 2
    }
    $watch.Stop()
    $answer = Receive-Job $job
    Remove-Job $job
    Add-Line "- Dauer der Gruppe (zweite IDE, Make): $([math]::Round($watch.Elapsed.TotalSeconds, 1)) s"
    Add-Line "- Speicher aller bds.exe zusammen (Spitze): $peakMb MB, Mehrbedarf gegenüber vorher: $($peakMb - $beforeMb) MB"
    Add-Line "- Antwort des Build-Eingangs (gekürzt): $((($answer | Out-String).Trim() -split "`n" | Select-Object -First 5) -join ' ')"
    Add-Line '- Zu notieren: Startete die zweite Instanz ohne Lizenzdialog? Blieb die eigene IDE bedienbar?'
}

Add-Line ''
Add-Line '## Noch von Hand zu beantworten'
Add-Line '- Starter/Community: Lässt die Lizenz zwei IDE-Instanzen gleichzeitig zu? (Weg 2)'
Add-Line '- Sind Design-Packages des Projekts in der zweiten IDE geladen, während sie gebaut werden? (#534)'
Add-Line '- Weg 1 baut die .dproj von der Platte: weichen ungespeicherte Projektoptionen der IDE ab?'

Set-Content -LiteralPath $Report -Value $lines -Encoding UTF8
Write-Host "Bericht: $Report"
