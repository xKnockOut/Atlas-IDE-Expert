<#
.SYNOPSIS
    Machbarkeitsprobe für #2996: Was liefert der Delphi-Compiler an XML über die Deklarationen einer Unit?

.DESCRIPTION
    --index-verify (#2996) soll den Symbolindex mit einer unabhängigen Quelle vergleichen. Ob dcc eine solche Quelle
    anbietet, ist offen: Die Seite "Compiler XML Output Global Declarations" des DocWiki beschreibt den C++-Compiler,
    für Delphi gibt es die dokumentierte Option --doc (XML-Dokumentation aus den ///-Kommentaren) und die nicht
    dokumentierte Option --symbol-report. Dieses Skript probiert die Kandidaten aus und schreibt einen Bericht, aus
    dem sich entscheiden lässt, ob und wie TIndexVerification die Ausgabe lesen kann.

    Es erzeugt in Output/CompilerXml/<Option>/Projekt ein kleines Konsolenprogramm ProbeApp, das die Beispielunit
    ProbeSamples (Konstante, Aufzählung, Methodenreferenz, Record mit varianten Feldern, Sichtbarkeiten, Überladungen,
    Hinweise deprecated/platform/experimental an Klasse und Methode, Generics, Helfer, inaktive bedingte Zweige) und
    einige RTL-Units einbindet, und übersetzt es je Kandidat. Danach vergleicht es die Dateien vor und nach dem Lauf,
    nimmt jede neue XML-Datei mit und fasst sie zusammen: Wurzel, Elementnamen und Attribute mit Häufigkeit, dazu je
    Merkmal der Beispielunit, ob und wie die Ausgabe es nennt. Ergebnis: Output/CompilerXml/bericht.md. Den Bericht
    (und bei Bedarf die XML-Dateien daneben) bitte an den Thread von #2996 geben.

    Übersetzt wird wie in Tools/Build-Compilermeldungen.ps1: ohne -Dcc über die Bau-IDE (Tools/Build-Ide.ps1, eigenes
    Registry-Profil -IdeProfile), das geht auch mit der Community Edition; mit -Dcc über dcc32.exe/dcc64.exe der mit
    -BdsVersion gewählten Delphi-Version (nicht in Starter und Community). Als Zusatzschalter reicht die IDE --doc
    nicht weiter; dafür setzt das Skript DCC_OutputXMLDocumentation. Ob die IDE --symbol-report als Zusatzschalter
    (DCC_AdditionalSwitches) durchreicht, zeigt der Bericht; sonst hilft -Dcc.

    Die RTL-Units übersetzt dcc nur neu, wenn ihre Quellen im Suchpfad stehen. Mit -WithRtlSource nimmt das Skript
    $(BDS)\source\rtl\sys, \common und \win dazu (dauert einige Minuten); ohne läuft die Probe in Sekunden und zeigt
    nur die Beispielunit. Die Ausgabe der Beispielunit reicht für die Frage "was enthält das Format"; die RTL ist
    für den ersten Lauf von --index-verify gedacht.

    -AnalyzeOnly wertet vorhandene XML-Dateien eines Ordners aus, ohne Compiler und ohne Windows (zum Prüfen des
    Berichts und zum erneuten Auswerten gesammelter Dateien).

    Exit-Code 0: Bericht geschrieben (auch wenn kein Kandidat XML erzeugt hat; das ist ein Ergebnis). 3: Aufruf- oder
    Umgebungsfehler.

.EXAMPLE
    pwsh Tools/Probe-CompilerXml.ps1
    pwsh Tools/Probe-CompilerXml.ps1 -Dcc -Platform Win64 -WithRtlSource
    pwsh Tools/Probe-CompilerXml.ps1 -BdsVersion 23.0 -OutDir Output\CompilerXml12
    pwsh Tools/Probe-CompilerXml.ps1 -AnalyzeOnly C:\Temp\xml
#>
[CmdletBinding()]
param(
    [string] $Root = (Split-Path -Parent $PSScriptRoot),
    # Delphi-Version als BDS-Nummer: 37.0 = Delphi 13, 23.0 = Delphi 12.
    [string] $BdsVersion = '37.0',
    [ValidateSet('Win32', 'Win64')] [string] $Platform = 'Win32',
    # Ohne IDE mit dcc32.exe/dcc64.exe übersetzen (nicht in Starter und Community).
    [switch] $Dcc,
    # Registry-Profil der Bau-IDE (bds -r <Profil>) für Tools/Build-Ide.ps1; leer = dessen Vorgabe AtlasBuild.
    [string] $IdeProfile = '',
    # Kandidaten für die XML-Ausgabe; --xml steht in #2996 (DocWiki, C++-Compiler) und soll gegengeprüft werden.
    [string[]] $Options = @('--symbol-report', '--doc', '--xml'),
    # Zusätzliche RTL-Quellen (sys, common, win) in den Suchpfad: dcc übersetzt dann die RTL-Units neu.
    [switch] $WithRtlSource,
    # Ordner für Bericht und Dateien; leer = Output/CompilerXml unter -Root.
    [string] $OutDir = '',
    # Nur die XML-Dateien dieses Ordners auswerten (kein Compiler).
    [string] $AnalyzeOnly = ''
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# "pwsh -File" übergibt 'a','b' als einen String "a,b".
$Options = @($Options | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
if (-not $OutDir) { $OutDir = Join-Path $Root 'Output/CompilerXml' }
$OutDir = [System.IO.Path]::GetFullPath($OutDir)
# Ausgabe von dcc32/dcc64 der Community Edition, die nicht auf der Kommandozeile übersetzt (Exit-Code 0).
$DccUnsupportedPattern = 'does not support command line compiling'
# Größe, ab der eine XML-Datei nur noch mit dem Datenstrom gelesen wird (keine Fundstellen im Text).
$MaxTextBytes = 200MB
$SnippetLength = 220

# Beispielunit: jedes Merkmal, das der Index richtig tragen muss (#2991, #846, #2996).
$SamplesSource = @'
unit ProbeSamples;

interface

uses
  System.SysUtils;

const
  cProbeConst = 42;
  cProbeText = 'Probe';

type
  TProbeKind = (pkOne, pkTwo, pkThree);
  TProbeKinds = set of TProbeKind;
  TProbeFunc = reference to function(const AValue: Integer): string;

  // Record mit varianten Feldern (#846)
  TProbeVariant = record
    Common: Integer;
    case Tag: Byte of
      0: (AsInteger: Integer);
      1: (AsDouble: Double);
  end;

  // Sichtbarkeiten, Überladungen und Hinweise an Methoden (#2991: der Hinweis einer Methode darf nicht an der Klasse
  // landen)
  TProbeBase = class
  strict private
    FHidden: Integer;
  protected
    FProtected: string;
  public
    procedure Plain;
    procedure Over(AValue: Integer); overload;
    procedure Over(const AValue: string); overload;
    procedure Over(AValue: Integer; const AFormat: TFormatSettings); overload;
    procedure Old; deprecated 'Use NewWay instead';
    procedure Gone; platform;
    procedure Beta; experimental;
    procedure NewWay;
{$IFDEF PROBE_NEVER_DEFINED}
    procedure OnlyInactive;
{$ENDIF}
{$IFDEF MSWINDOWS}
    procedure OnlyWindows;
{$ENDIF}
    property Value: Integer read FHidden write FHidden;
  end;

  // Hinweis an der Klasse selbst
  TProbeOld = class(TProbeBase)
  end deprecated 'Use TProbeBase';

  TProbeBox<T> = class
  public
    function Get: T;
  end;

  TProbeHelper = class helper for TProbeBase
    procedure FromHelper;
  end;

function ProbeFree(const AValue: string): Integer; overload;
function ProbeFree(AValue: Integer): Integer; overload;

implementation

procedure TProbeBase.Plain;
begin
end;

procedure TProbeBase.Over(AValue: Integer);
begin
end;

procedure TProbeBase.Over(const AValue: string);
begin
end;

procedure TProbeBase.Over(AValue: Integer; const AFormat: TFormatSettings);
begin
end;

procedure TProbeBase.Old;
begin
end;

procedure TProbeBase.Gone;
begin
end;

procedure TProbeBase.Beta;
begin
end;

procedure TProbeBase.NewWay;
begin
end;

{$IFDEF MSWINDOWS}
procedure TProbeBase.OnlyWindows;
begin
end;
{$ENDIF}

function TProbeBox<T>.Get: T;
begin
  Result := Default(T);
end;

procedure TProbeHelper.FromHelper;
begin
end;

function ProbeFree(const AValue: string): Integer;
begin
  Result := Length(AValue);
end;

function ProbeFree(AValue: Integer): Integer;
begin
  Result := AValue;
end;

end.
'@

# Merkmal -> Suchtext (ein Name aus der Beispielunit) und was der Leser prüfen soll.
$Features = @(
    @{ Name = 'Konstante'; Search = 'cProbeConst'; Look = 'Art, Wert' }
    @{ Name = 'Aufzählungswert'; Search = 'pkTwo'; Look = 'Art, Wert' }
    @{ Name = 'Methodenreferenz'; Search = 'TProbeFunc'; Look = 'Art, Signatur' }
    @{ Name = 'Variantes Feld (case-Zweig)'; Search = 'AsDouble'; Look = 'vorhanden, Typ' }
    @{ Name = 'Privates Feld (strict private)'; Search = 'FHidden'; Look = 'Sichtbarkeit' }
    @{ Name = 'Geschütztes Feld'; Search = 'FProtected'; Look = 'Sichtbarkeit' }
    @{ Name = 'Überladung (Over, dreimal)'; Search = 'Over'; Look = 'drei Einträge, Parametertypen' }
    @{ Name = 'Parametertyp aus anderer Unit'; Search = 'TFormatSettings'; Look = 'Typname, const' }
    @{ Name = 'Freie Routine überladen'; Search = 'ProbeFree'; Look = 'zwei Einträge' }
    @{ Name = 'Hinweis deprecated an Methode mit Text'; Search = 'Old'; Look = 'Text "Use NewWay instead"' }
    @{ Name = 'Hinweis platform an Methode'; Search = 'Gone'; Look = 'Hinweis platform' }
    @{ Name = 'Hinweis experimental an Methode'; Search = 'Beta'; Look = 'Hinweis experimental' }
    @{ Name = 'Hinweis deprecated an Klasse mit Text'; Search = 'TProbeOld'; Look = 'Text "Use TProbeBase"' }
    @{ Name = 'Klasse ohne Hinweis (#2991)'; Search = 'TProbeBase'; Look = 'kein deprecated an der Klasse' }
    @{ Name = 'Generische Klasse'; Search = 'TProbeBox'; Look = 'Typparameter T' }
    @{ Name = 'Klassenhelfer'; Search = 'TProbeHelper'; Look = 'Art, erweiterter Typ' }
    @{ Name = 'Methode im aktiven Zweig ($IFDEF MSWINDOWS)'; Search = 'OnlyWindows'; Look = 'vorhanden' }
    @{ Name = 'Methode im inaktiven Zweig'; Search = 'OnlyInactive'; Look = 'fehlt erwartungsgemäß' }
)

function Write-Step([string] $Text) {
    Write-Host "== $Text"
}

function Write-Utf8Bom([string] $Path, [string] $Text) {
    $crlf = ($Text -replace "`r?`n", "`r`n")
    [System.IO.File]::WriteAllText($Path, $crlf, [System.Text.UTF8Encoding]::new($true))
}

function Get-BdsRoot {
    (Get-ItemProperty -Path "HKCU:\Software\Embarcadero\BDS\$BdsVersion" -Name RootDir).RootDir
}

# Kurzname einer Option als Ordnername: "--symbol-report" -> "symbol-report".
function Get-OptionSlug([string] $Option) {
    $slug = ($Option -replace '^-+', '') -replace '[^\w.-]', '_'
    if (-not $slug) { 'ohne' } else { $slug }
}

# Alle Dateien unter den Ordnern mit Größe und Zeitstempel, als Vergleichsstand vor und nach dem Lauf.
function Get-Snapshot([string[]] $Dirs) {
    $map = @{}
    foreach ($dir in $Dirs) {
        if (-not (Test-Path $dir)) { continue }
        foreach ($file in Get-ChildItem -Path $dir -Recurse -File -ErrorAction SilentlyContinue) {
            $map[$file.FullName] = "$($file.Length)/$($file.LastWriteTimeUtc.Ticks)"
        }
    }
    $map
}

function Get-NewFiles($Before, $After) {
    @($After.Keys | Where-Object { -not $Before.ContainsKey($_) -or $Before[$_] -ne $After[$_] } | Sort-Object)
}

function New-ProbeProject([string] $Dir, [string] $Option, [string[]] $SearchPaths) {
    New-Item -ItemType Directory -Force -Path $Dir | Out-Null
    Write-Utf8Bom (Join-Path $Dir 'ProbeSamples.pas') $SamplesSource
    Write-Utf8Bom (Join-Path $Dir 'ProbeApp.dpr') @"
program ProbeApp;

{`$APPTYPE CONSOLE}

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Rtti,
  Winapi.Windows,
  ProbeSamples in 'ProbeSamples.pas';

begin
  WriteLn(cProbeConst);
end.
"@
    # --doc entspricht in der IDE "XML-Dokumentation erzeugen"; als Zusatzschalter reicht sie es nicht weiter.
    $xmlDoc = $(if ($Option -eq '--doc') { 'true' } else { 'false' })
    $switches = $(if ($Option -eq '--doc') { '' } else { $Option })
    $searchPath = ($SearchPaths + @('$(DCC_UnitSearchPath)')) -join ';'
    $guid = [guid]::NewGuid().ToString('B').ToUpperInvariant()
    $dproj = Join-Path $Dir 'ProbeApp.dproj'
    Write-Utf8Bom $dproj @"
<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
    <PropertyGroup>
        <ProjectGuid>$guid</ProjectGuid>
        <MainSource>ProbeApp.dpr</MainSource>
        <ProjectVersion>20.3</ProjectVersion>
        <FrameworkType>None</FrameworkType>
        <AppType>Console</AppType>
        <Base>True</Base>
        <Config Condition="'`$(Config)'==''">Base</Config>
        <Platform Condition="'`$(Platform)'==''">$Platform</Platform>
        <TargetedPlatforms>3</TargetedPlatforms>
        <ProjectName Condition="'`$(ProjectName)'==''">ProbeApp</ProjectName>
    </PropertyGroup>
    <PropertyGroup Condition="'`$(Config)'=='Base' or '`$(Base)'!=''">
        <Base>true</Base>
    </PropertyGroup>
    <PropertyGroup Condition="'`$(Base)'!=''">
        <DCC_Namespace>System;Winapi;`$(DCC_Namespace)</DCC_Namespace>
        <DCC_UnitSearchPath>$searchPath</DCC_UnitSearchPath>
        <DCC_DcuOutput>.\Dcu\`$(Platform)</DCC_DcuOutput>
        <DCC_ExeOutput>.\Bin\`$(Platform)</DCC_ExeOutput>
        <DCC_AdditionalSwitches>$switches</DCC_AdditionalSwitches>
        <DCC_OutputXMLDocumentation>$xmlDoc</DCC_OutputXMLDocumentation>
        <SanitizedProjectName>ProbeApp</SanitizedProjectName>
    </PropertyGroup>
    <ItemGroup>
        <DelphiCompile Include="`$(MainSource)">
            <MainSource>MainSource</MainSource>
        </DelphiCompile>
        <BuildConfiguration Include="Base">
            <Key>Base</Key>
        </BuildConfiguration>
    </ItemGroup>
    <ProjectExtensions>
        <Borland.Personality>Delphi.Personality.12</Borland.Personality>
        <Borland.ProjectType>Application</Borland.ProjectType>
        <BorlandProject>
            <Delphi.Personality>
                <Source>
                    <Source Name="MainSource">ProbeApp.dpr</Source>
                </Source>
            </Delphi.Personality>
            <Platforms>
                <Platform value="Win32">True</Platform>
                <Platform value="Win64">True</Platform>
            </Platforms>
        </BorlandProject>
        <ProjectFileVersion>12</ProjectFileVersion>
    </ProjectExtensions>
    <Import Project="`$(BDS)\Bin\CodeGear.Delphi.Targets" Condition="Exists('`$(BDS)\Bin\CodeGear.Delphi.Targets')"/>
</Project>
"@
    $dproj
}

# Übersetzt über Tools/Build-Ide.ps1 (Bau-IDE); liefert die Meldungen und die rohe Ausgabe.
function Invoke-IdeBuild([string] $Dproj) {
    $arguments = @{ Project = $Dproj; Platform = $Platform; Mode = 'build'; Version = $BdsVersion; Json = $true }
    if ($IdeProfile) { $arguments['Profile'] = $IdeProfile }
    $script = Join-Path $PSScriptRoot 'Build-Ide.ps1'
    $output = & { Set-StrictMode -Off; & $script @arguments } *>&1 | Out-String
    $ok = $false
    $start = $output.IndexOf('{')
    if ($start -ge 0) {
        try {
            $result = $output.Substring($start) | ConvertFrom-Json
            # Build-Ide.ps1 meldet das Ergebnis als ok (Delphi 13); success gilt für ältere Fassungen
            if ($result.PSObject.Properties['ok']) { $ok = [bool] $result.ok }
            elseif ($result.PSObject.Properties['success']) { $ok = [bool] $result.success }
        } catch {
            $ok = $false
        }
    }
    [pscustomobject]@{ Ok = $ok; Lines = @($output -split "`r?`n" | Where-Object { $_.Trim() }) }
}

# Übersetzt mit dcc32.exe/dcc64.exe der gewählten Delphi-Version.
function Invoke-DccBuild([string] $Dir, [string] $Option, [string[]] $SearchPaths) {
    $exe = Join-Path (Get-BdsRoot) $(if ($Platform -eq 'Win64') { 'bin\dcc64.exe' } else { 'bin\dcc32.exe' })
    if (-not (Test-Path $exe)) { throw "Nicht gefunden: $exe (Kommandozeilen-Compiler fehlen, etwa in Starter und Community)" }
    $dcu = Join-Path $Dir "Dcu\$Platform"
    $bin = Join-Path $Dir "Bin\$Platform"
    New-Item -ItemType Directory -Force -Path $dcu, $bin | Out-Null
    $arguments = @('-B', '-Q', '-NSSystem;Winapi', "-U$Dir;$($SearchPaths -join ';')", "-I$Dir", "-NU$dcu", "-E$bin", "-LE$bin", "-LN$dcu", $Option, 'ProbeApp.dpr')
    Push-Location $Dir
    try {
        $output = @(& $exe @arguments 2>&1 | ForEach-Object { "$_" })
        $code = $LASTEXITCODE
    } finally {
        Pop-Location
    }
    if (($output -join ' ') -match $DccUnsupportedPattern) {
        throw "$exe übersetzt nicht auf der Kommandozeile (Community Edition): ohne -Dcc über die Bau-IDE versuchen"
    }
    [pscustomobject]@{ Ok = ($code -eq 0); Lines = @($output | Where-Object { $_.Trim() }) }
}

# Das XML einer Datei: Wurzel, Elementnamen mit Häufigkeit, Attributnamen je Element. Liest mit dem Datenstrom.
function Get-XmlSummary([string] $Path) {
    $summary = [ordered]@{ Valid = $true; Error = ''; Root = ''; Elements = @{}; Attributes = @{}; Count = 0 }
    $settings = [System.Xml.XmlReaderSettings]::new()
    $settings.DtdProcessing = [System.Xml.DtdProcessing]::Ignore
    $settings.XmlResolver = $null
    $settings.CheckCharacters = $false
    $reader = [System.Xml.XmlReader]::Create($Path, $settings)
    try {
        while ($reader.Read()) {
            if ($reader.NodeType -ne [System.Xml.XmlNodeType]::Element) { continue }
            $name = $reader.LocalName
            if (-not $summary.Root) { $summary.Root = $name }
            $summary.Count++
            $summary.Elements[$name] = 1 + $(if ($summary.Elements.ContainsKey($name)) { $summary.Elements[$name] } else { 0 })
            if ($reader.HasAttributes) {
                if (-not $summary.Attributes.ContainsKey($name)) { $summary.Attributes[$name] = @{} }
                while ($reader.MoveToNextAttribute()) {
                    $attribute = $reader.LocalName
                    $names = $summary.Attributes[$name]
                    $names[$attribute] = 1 + $(if ($names.ContainsKey($attribute)) { $names[$attribute] } else { 0 })
                }
                $reader.MoveToElement() | Out-Null
            }
        }
    } catch {
        $summary.Valid = $false
        $summary.Error = $_.Exception.Message
    } finally {
        $reader.Dispose()
    }
    [pscustomobject]$summary
}

# Fundstellen eines Namens im Text: Anzahl und der erste Ausschnitt (Starttag mit dem Namen und was folgt).
function Find-Feature([string] $Text, [string] $Search) {
    $matches2 = [regex]::Matches($Text, "\b$([regex]::Escape($Search))\b")
    if ($matches2.Count -eq 0) { return [pscustomobject]@{ Count = 0; Snippet = '' } }
    $at = $matches2[0].Index
    # Zurück bis zum Anfang des Tags, in dem der Name steht.
    $start = $Text.LastIndexOf('<', $at)
    if ($start -lt 0) { $start = [Math]::Max(0, $at - 40) }
    $length = [Math]::Min($SnippetLength, $Text.Length - $start)
    $snippet = ($Text.Substring($start, $length) -replace '\s+', ' ').Trim()
    [pscustomobject]@{ Count = $matches2.Count; Snippet = $snippet }
}

function Format-Counts($Table, [int] $Top) {
    @($Table.GetEnumerator() | Sort-Object -Property @{ Expression = { $_.Value }; Descending = $true }, Name |
        Select-Object -First $Top | ForEach-Object { "$($_.Name) ($($_.Value))" }) -join ', '
}

function Format-Cell([string] $Text) {
    ($Text -replace '\|', '\|' -replace '\r?\n', ' ')
}

# Bericht über eine Menge XML-Dateien (eine Option oder ein Ordner).
function Write-XmlReport($Lines, [string[]] $Files) {
    foreach ($file in $Files) {
        $size = (Get-Item $file).Length
        $Lines.Add("#### $([System.IO.Path]::GetFileName($file)) ($([Math]::Round($size / 1KB, 1)) KB)")
        $Lines.Add('')
        $summary = Get-XmlSummary $file
        if (-not $summary.Valid) {
            $Lines.Add("Kein lesbares XML: $(Format-Cell $summary.Error)")
            $Lines.Add('')
            continue
        }
        $Lines.Add("- Wurzelelement: ``$($summary.Root)``, $($summary.Count) Elemente")
        $Lines.Add("- Elemente (Häufigkeit): $(Format-Counts $summary.Elements 40)")
        foreach ($element in ($summary.Attributes.Keys | Sort-Object)) {
            $Lines.Add("- Attribute von ``$element``: $(Format-Counts $summary.Attributes[$element] 20)")
        }
        $Lines.Add('')
        if ($size -gt $MaxTextBytes) {
            $Lines.Add('Zu groß für die Suche nach Merkmalen; nur die Übersicht oben.')
            $Lines.Add('')
            continue
        }
        $text = [System.IO.File]::ReadAllText($file)
        $Lines.Add('| Merkmal der Beispielunit | Fundstellen | zu prüfen | erster Ausschnitt |')
        $Lines.Add('|---|---|---|---|')
        foreach ($feature in $Features) {
            $found = Find-Feature $text $feature.Search
            $snippet = $(if ($found.Count -gt 0) { '`' + (Format-Cell $found.Snippet) + '`' } else { '–' })
            $Lines.Add("| $($feature.Name) | $($found.Count) | $($feature.Look) | $snippet |")
        }
        $Lines.Add('')
    }
}

function Write-Report($Sections, [string] $Mode) {
    $lines = [System.Collections.Generic.List[string]]::new()
    $lines.Add('# Machbarkeitsprobe Compiler-XML (#2996)')
    $lines.Add('')
    $lines.Add("- Datum: $(Get-Date -Format 'yyyy-MM-dd HH:mm')")
    $lines.Add("- Modus: $Mode")
    if ($Mode -ne 'AnalyzeOnly') {
        $lines.Add("- Delphi: BDS $BdsVersion, Plattform $Platform$(if ($WithRtlSource) { ', mit RTL-Quellen' })")
    }
    $lines.Add('')
    foreach ($section in $Sections) {
        $lines.Add("## $($section.Title)")
        $lines.Add('')
        foreach ($line in $section.Header) { $lines.Add($line) }
        $lines.Add('')
        Write-XmlReport $lines $section.Files
    }
    $report = Join-Path $OutDir 'bericht.md'
    New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
    [System.IO.File]::WriteAllText($report, ($lines -join "`r`n") + "`r`n", [System.Text.UTF8Encoding]::new($true))
    Write-Step "Bericht: $report"
}

$sections = @()
if ($AnalyzeOnly) {
    $xmlFiles = @(Get-ChildItem -Path $AnalyzeOnly -Recurse -File -Filter *.xml | ForEach-Object { $_.FullName })
    if ($xmlFiles.Count -eq 0) {
        Write-Error "Keine XML-Dateien unter $AnalyzeOnly" -ErrorAction Continue
        exit 3
    }
    $sections += [pscustomobject]@{ Title = $AnalyzeOnly; Header = @("$($xmlFiles.Count) XML-Dateien."); Files = $xmlFiles }
    Write-Report $sections 'AnalyzeOnly'
    exit 0
}

$searchPaths = @()
if ($WithRtlSource) {
    $bdsRoot = Get-BdsRoot
    foreach ($sub in @('source\rtl\sys', 'source\rtl\common', 'source\rtl\win')) {
        $path = Join-Path $bdsRoot $sub
        if (-not (Test-Path $path)) {
            Write-Error "Nicht gefunden: $path (RTL-Quellen, nur in Professional und höher)" -ErrorAction Continue
            exit 3
        }
        $searchPaths += $path
    }
}

$mode = $(if ($Dcc) { 'dcc' } else { 'Bau-IDE' })
foreach ($option in $Options) {
    $slug = Get-OptionSlug $option
    $dir = Join-Path $OutDir "$slug/Projekt"
    $collect = Join-Path $OutDir "$slug/xml"
    Write-Step "Kandidat $option ($mode)"
    $dproj = New-ProbeProject $dir $option $searchPaths
    $before = Get-Snapshot @($dir)
    try {
        $build = $(if ($Dcc) { Invoke-DccBuild $dir $option $searchPaths } else { Invoke-IdeBuild $dproj })
    } catch {
        Write-Error $_.Exception.Message -ErrorAction Continue
        exit 3
    }
    $newFiles = Get-NewFiles $before (Get-Snapshot @($dir))
    $xmlFiles = @()
    New-Item -ItemType Directory -Force -Path $collect | Out-Null
    foreach ($file in $newFiles | Where-Object { $_ -match '\.xml$' }) {
        $target = Join-Path $collect ([System.IO.Path]::GetFileName($file))
        Copy-Item -Path $file -Destination $target -Force
        $xmlFiles += $target
    }
    $header = @("- Übersetzt: $(if ($build.Ok) { 'ja' } else { 'nein (Fehler)' })",
        "- Neue oder geänderte Dateien: $(if ($newFiles.Count) { ($newFiles | ForEach-Object { '``' + (Split-Path -Leaf $_) + '``' }) -join ', ' } else { 'keine' })",
        "- XML-Dateien: $($xmlFiles.Count) (kopiert nach ``$collect``)", '', 'Meldungen des Compilers (Ausschnitt):', '', '```text')
    $header += @($build.Lines | Select-Object -First 25)
    $header += '```'
    $sections += [pscustomobject]@{ Title = "Kandidat $option"; Header = $header; Files = $xmlFiles }
}
Write-Report $sections $mode
exit 0
