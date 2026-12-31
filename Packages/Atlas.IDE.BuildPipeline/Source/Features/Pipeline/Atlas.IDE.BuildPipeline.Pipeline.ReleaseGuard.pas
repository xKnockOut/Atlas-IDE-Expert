/// <summary>Release-Build-Wächter: prüft vor einem Release-Build typische Fehlgriffe in den Projektoptionen, ohne VCL
/// und Open Tools API.</summary>
/// <remarks>
/// Release-Build-Wächter (#533), ohne VCL und Open Tools API: Vor einem Build in einer Release-Konfiguration prüft
/// Atlas typische Fehlgriffe in den Projektoptionen und meldet sie im Meldungsfenster; mit build.gate = block (#529)
/// bricht ein Verstoß den Build ab. Die Optionen liest die IDE-Schicht aus der laufenden IDE (#396), nicht aus der
/// .dproj auf der Platte; hier liegen nur Entscheidung und Prüfungen, testbar mit gefälschten Optionen.
///
/// - Release gilt: Konfiguration „Release“ oder in build.releaseConfigs gelistet (Groß-/Kleinschreibung egal). Geprüft
///   wird vor make und build, auch für Aufträge (KI-Assistenten #261, Schnellaktion „Öffnen und bauen“ #764), nie bei
///   der Hintergrundprüfung (#548), Syntaxprüfung, Clean oder Code Insight.
/// - Prüfungen (build.releaseChecks), je an/aus, die Compileroptionen mit Sollwert; fehlt eine Option, gilt die Vorgabe
///   des Compilers ($D+, $C+, $W-, $R-, $Q-):
///     debugDefine     Symbol DEBUG in den bedingten Symbolen (DCC_Define)
///     debugInfo       Debug-Informationen (DCC_DebugInformation) und, mit
///                     Sollwert aus, „Mit Debug-Informationen linken“
///                     (DCC_DebugInfoInExe)
///     stackFrames     Stack-Frames (DCC_GenerateStackFrames)
///     assertions      Assertions (DCC_AssertionsAtRuntime)
///     rangeChecks     Bereichsprüfung (DCC_RangeChecking)
///     overflowChecks  Überlaufprüfung (DCC_IntegerOverflowCheck)
///     optimization    Optimierung (DCC_Optimize), Sollwert an (#2301)
///     debugDcus       „Debug-DCUs verwenden“ (DCC_DebugDCUs), Sollwert aus
///     runtimePackages „Mit Laufzeit-Packages linken“ (UsePackages): Sollwert
///                     asDebug (Vorgabe) meldet jeden Unterschied zur
///                     Konfiguration Debug, off und on gelten fest
///     memoryLeaks     ReportMemoryLeaksOnShutdown := True im Projektquelltext
///                     außerhalb von {$IFDEF DEBUG} bzw. {$IF DEFINED(DEBUG)}
///                     (Klammern siehe Atlas.IDE.BuildPipeline.Pipeline.Internals.ReleaseSource)
///     debugUnits      Units nur zum Entwickeln in der uses der .dpr außerhalb
///                     von {$IFDEF DEBUG}: die Masken von build.releaseDebugUnits
///                     (Vorgabe TestInsight.*) und FastMM4, wenn FullDebugMode in
///                     DCC_Define steht (#2301)
///     versionInfo     keine Versionsinformationen oder dieselbe Version wie
///                     beim letzten erfolgreichen Release-Build derselben
///                     Konfiguration und Plattform (nicht mit automatisch
///                     erhöhter Build-Nummer)
///     versionMatches  Version der Projektoptionen gleich der Version aus
///                     build.releaseVersionSource (Konstante oder Tag, #2642);
///                     verglichen werden die Stellen, die beide haben. Ohne
///                     Quelle oder aufgelöste Version keine Prüfung.
///     outputFolder    Ausgabeordner (DCC_ExeOutput, $(Platform) und $(Config)
///                     eingesetzt) gleich dem der Konfiguration Debug
///     dpiAware        Anwendung mit Manifest, deren DPI-Modus nicht Per-Monitor
///                     v2 ist (AppDPIAwarenessMode bei der Vorlage der IDE, sonst
///                     der Text des eigenen Manifests); Packages und Programme
///                     ohne Manifest nicht (#2642)
///     mapFile         DCC_MapFile unter „detailliert“ (Sollwert detailed) bzw.
///                     „Publics“ (Sollwert publics): Absturzberichte und
///                     resolve_address brauchen die Namen (#2642)
///     buildEvents     Pre-Build-, Pre-Link- und Post-Build-Ereignis: absolute
///                     Pfade außerhalb des Projekts, ungeprüfte Dateibefehle,
///                     nur in Release oder nur in Debug (#3950, Regel
///                     release-build-events; Atlas.IDE.BuildPipeline.Pipeline.
///                     ReleaseBuildEvents)
///   Packages prüft der Wächter ohne memoryLeaks, debugUnits, runtimePackages und outputFolder.
/// - Textform von build.releaseChecks: durch Komma getrennt „name“ (an), „-name“ (aus), mit Sollwert „name=off“ bzw.
///   „name=on“ (auch „-name=on“). Fehlende Namen gelten mit ihrer Vorgabe (alle an, Sollwerte aus); unbekannte
///   entfallen. Normalized schreibt alle in fester Reihenfolge.
/// - Bewusst übergehen (wie #529): Ein zweiter Build desselben Projekts mit denselben Verstößen binnen cOverrideMs
///   läuft trotz block; die Meldung sagt das.
/// - Regel-IDs (gemeinsam mit dem Prüfregel-Framework #41, soweit sinnvoll): release-debug-define, release-debug-info,
///   … (cRuleIds).
/// - Die Version jedes erfolgreichen Release-Builds merkt sich die IDE-Schicht in der Projekt-Zusammenfassung (#592,
///   Abschnitt "release").
/// - Stufe je Branch (#2634): build.gate kommt in den Einstellungen als ermittelte Stufe des Branchs der Arbeitskopie
///   (Level, Atlas.Plugin.Build.GateBranches), dieselbe wie bei der Prüfung vor dem Compile.
/// - Einmal übersteuern (#2639, Atlas.IDE.BuildPipeline.Pipeline.GateOverride): wie bei der Prüfung vor dem Compile.
///   Mit build.gateOverride entfällt das stille Übergehen; ein blockierter Build des Benutzers stellt die Frage über
///   OnBlocked, sobald die IDE den Abbruch gemeldet hat. Aufträge ohne Benutzer werden blockiert, ohne dass gefragt
///   wird. Eine Erlaubnis (Grants) lässt den nächsten Build des Projekts als Overridden laufen.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.ReleaseGuard;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.Plugin.Build.GateBranches,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Internals.ReleaseBuildEvents,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.GateOverride;

type
  /// <summary>Einstellungen des Wächters, aus den Plugin-Einstellungen zusammengesetzt.</summary>
  TAtlasReleaseSettings = record
    /// <summary>build.releaseGuard: aus = keine Prüfung, kein Befehl.</summary>
    Enabled: Boolean;
    Gate: TAtlasBuildGate;
    /// <summary>Woher die Stufe kommt: build.gate oder die Zuordnung nach Branch (#2634).</summary>
    Level: TAtlasGateLevel;
    /// <summary>build.releaseConfigs: Konfigurationen, die zusätzlich zu „Release“ als Release gelten.</summary>
    Configurations: TArray<string>;
    Checks: TAtlasReleaseChecks;
    /// <summary>build.releaseDebugUnits (#2301): Masken der Units nur zum Entwickeln.</summary>
    DebugUnits: TArray<string>;
    /// <summary>build.gateOverride (#2639): Ein blockierter Build wird nach dem Abbruch zur Frage, das stille
    /// Übergehen entfällt.</summary>
    OverrideOffered: Boolean;
    /// <summary>Einstellungen aus build.releaseGuard (AEnabled), build.gate, den Release-Konfigurationen und den
    /// Prüfungen (Texte der Einstellungen); Debug-Units und Stufe nach Vorgabe.</summary>
    class function Create(AEnabled: Boolean; const AGate, AConfigurations, AChecks: string): TAtlasReleaseSettings;
      static;
    /// <summary>Dieselben Einstellungen mit den Masken aus build.releaseDebugUnits (#2301).</summary>
    function WithDebugUnits(const AText: string): TAtlasReleaseSettings;
    /// <summary>Dieselben Einstellungen mit der Stufe ALevel (Branch-Zuordnung).</summary>
    function WithLevel(const ALevel: TAtlasGateLevel): TAtlasReleaseSettings;
    /// <summary>Dieselben Einstellungen mit build.gateOverride = AOffered.</summary>
    function WithOverride(AOffered: Boolean): TAtlasReleaseSettings;
    /// <summary>Gilt AConfiguration als Release?</summary>
    function IsRelease(const AConfiguration: string): Boolean;
  end;

  TAtlasReleaseGuard = class
  public const
    /// <summary>Zweiter Build mit denselben Verstößen in dieser Zeit läuft trotz block (wie #529).</summary>
    cOverrideMs = 10000;
    cRuleIds: array[TAtlasReleaseCheck] of string = ('release-debug-define', 'release-debug-info',
      'release-stack-frames', 'release-assertions', 'release-range-checks', 'release-overflow-checks',
      'release-optimization', 'release-debug-dcus', 'release-runtime-packages', 'release-memory-leaks',
      'release-debug-units', 'release-version-info', 'release-version-matches', 'release-output-folder',
      'release-dpi-aware', 'release-map-file', 'release-sbom', cReleaseBuildEventsRule);
    /// <summary>Name der Option in den Projektoptionen je Verstoß (für Meldung und Protokoll).</summary>
    cOptionNames: array[TAtlasReleaseIssue] of string = ('DCC_Define', 'DCC_DebugInformation', 'DCC_DebugInfoInExe',
      'DCC_GenerateStackFrames', 'DCC_AssertionsAtRuntime', 'DCC_RangeChecking', 'DCC_IntegerOverflowCheck',
      'DCC_Optimize', 'DCC_DebugDCUs', 'UsePackages', 'ReportMemoryLeaksOnShutdown', 'uses', 'VerInfo_IncludeVerInfo',
      'VerInfo_Keys', 'VerInfo_Keys', 'DCC_ExeOutput', 'AppDPIAwarenessMode', 'DCC_MapFile', 'build.sbom',
      'BuildEvents', 'BuildEvents', 'BuildEvents');
    /// <summary>DPI-Modus, der als bewusst gilt, und der Name der Vorlage der IDE für das Manifest (#2642).</summary>
    cPerMonitorV2 = 'PerMonitorV2';
    cDefaultManifest = 'default_app.manifest';
    /// <summary>Stufen von DCC_MapFile, die der Sollwert verlangt (#2642): Publics bzw. detailliert.</summary>
    cMapLevelPublics = 2;
    cMapLevelDetailed = 3;
    /// <summary>Symbol in DCC_Define, das FastMM4 zur Entwickler-Unit macht (debugUnits).</summary>
    cFullDebugMode = 'FullDebugMode';
    cFastMM = 'FastMM4';
  public
    /// <summary>Prüft der Wächter diesen Lauf? Eingeschaltet, Release, make oder build, keine Hintergrundprüfung.
    /// </summary>
    class function Applies(const ASettings: TAtlasReleaseSettings; const AProject: TAtlasCompileProject): Boolean;
      static;
    /// <summary>Wert einer Schalter-Option: true/1/2 = an, false/0 = aus, sonst ADefault.</summary>
    class function IsOn(const AValue: string; ADefault: Boolean): Boolean; static;
    /// <summary>Version aus FileVersion in VerInfo_Keys, sonst aus Major.Minor.Release.Build (Vorgabe 1.0.0.0);
    /// '' ohne Versionsinformationen.</summary>
    class function VersionOf(const AOptions: TAtlasReleaseOptions): string; static;
    /// <summary>Ausgabeordner mit eingesetztem $(Platform) und $(Config), ohne „.\“ vorn und „\“ hinten; '' =
    /// Projektordner (".").</summary>
    class function ResolveFolder(const AFolder, AConfiguration, APlatform: string): string; static;
    /// <summary>Zeile (ab 1) des ersten ReportMemoryLeaksOnShutdown := True außerhalb von {$IFDEF DEBUG}; 0 =
    /// keine. Kommentare und Strings zählen nicht.</summary>
    class function LeakReportLine(const ASource: string): Integer; static;
    /// <summary>Passt die Unit AName auf die Maske AMask (* = beliebig viele Zeichen, Groß-/Kleinschreibung egal)?
    /// </summary>
    class function UnitMatches(const AName, AMask: string): Boolean; static;
    /// <summary>DPI-Modus aus dem Text eines Manifests (#2642): der erste Wert von dpiAwareness ("PerMonitorV2,
    /// PerMonitor" = PerMonitorV2), sonst der Inhalt von dpiAware ("true/pm"); '' ohne beide.</summary>
    class function DpiOfManifest(const AManifest: string): string; static;
    /// <summary>Stufe von DCC_MapFile (0 bis 3); nicht gesetzt oder unbekannt = 0.</summary>
    class function MapLevel(const AValue: string): Integer; static;
    /// <summary>Alle Verstöße der eingeschalteten Prüfungen.</summary>
    class function Evaluate(const ASettings: TAtlasReleaseSettings;
      const AOptions: TAtlasReleaseOptions): TAtlasReleaseFindings; static;
    /// <summary>Die Verstöße aus AFindings, die mit build.gate = block den Build abbrechen: alle außer dem Hinweis,
    /// dass OSV.dev nicht antwortete (#3616). Ein Ausfall des Dienstes sagt nichts über das Release.</summary>
    class function Blocking(const AFindings: TAtlasReleaseFindings): TAtlasReleaseFindings; static;
    /// <summary>Schlüssel für „bewusst übergehen“: Projekt, Konfiguration, Plattform und Verstöße.</summary>
    class function FindingsKey(const AOptions: TAtlasReleaseOptions;
      const AFindings: TAtlasReleaseFindings): string; static;
  end;

  /// <summary>Einstellungen für AProject: Die Stufe hängt vom Branch seiner Arbeitskopie ab (#2634).</summary>
  TAtlasReleaseSettingsFunc = reference to function(const AProject: TAtlasCompileProject): TAtlasReleaseSettings;
  /// <summary>Schritt des Wächters für die Schrittübersicht (#2302); ARan = False: ein Teilnehmer davor hat
  /// abgebrochen, der Wächter lief nicht.</summary>
  TAtlasReleaseStepFunc = reference to function(const AInfo: TAtlasReleaseRunInfo; const ALevel: TAtlasGateLevel;
    ARan: Boolean): TAtlasBuildStep;
  /// <summary>Optionen des Projekts aus der IDE; False, wenn das Projekt nicht lesbar ist (dann keine Prüfung).
  /// </summary>
  TAtlasReleaseReadFunc = reference to function(const AProject: TAtlasCompileProject;
    out AOptions: TAtlasReleaseOptions): Boolean;
  /// <summary>Meldet das Ergebnis (Meldungsfenster, Projekt-Zusammenfassung); liefert bei Blocked den Grund für
  /// den Abbruch. ALevel = geltende Stufe und ihre Herkunft (Branch), AAsking = Atlas fragt nach dem Abbruch (#2639),
  /// die Meldung nennt dann nicht das Übergehen binnen 10 s.</summary>
  TAtlasReleaseReportFunc = reference to function(const AOptions: TAtlasReleaseOptions;
    const AFindings: TAtlasReleaseFindings; AOutcome: TAtlasReleaseOutcome; const ALevel: TAtlasGateLevel;
    AAsking: Boolean): string;
  /// <summary>Erfolgreicher Release-Build mit AVersion (Grundlage von „unveränderte Version“).</summary>
  TAtlasReleaseRememberProc = reference to procedure(const AOptions: TAtlasReleaseOptions; const AVersion: string);

  /// <summary>Teilnehmer an den Compile-Ereignissen (#527): prüft vor dem Build und merkt nach dem Erfolg die
  /// Version.</summary>
  TAtlasReleaseGuardParticipant = class(TAtlasCompileParticipant)
  private type
    TPending = record
      Options: TAtlasReleaseOptions;
      Version: string;
    end;
  private
    FSettings: TAtlasReleaseSettingsFunc;
    FRead: TAtlasReleaseReadFunc;
    FReport: TAtlasReleaseReportFunc;
    FRemember: TAtlasReleaseRememberProc;
    FClock: TAtlasClockFunc;
    FStep: TAtlasReleaseStepFunc;
    /// <summary>Ergebnis des letzten Laufs und ob er den Wächter betraf (#2302).</summary>
    FInfo: TAtlasReleaseRunInfo;
    FInfoApplies: Boolean;
    FInfoLevel: TAtlasGateLevel;
    FPending: TList<TPending>;
    FBlockedKey: string;
    FBlockedAt: Int64;
    /// <summary>Einmal übersteuern (#2639): Erlaubnisse (nicht im Besitz), Empfänger und vorgemerkte Frage.</summary>
    FGrants: TAtlasGateOverrideGrants;
    FOnBlocked: TAtlasGateOverrideAskProc;
    FTicket: TAtlasGateOverrideTicket;
    /// <summary>Jetzt in Millisekunden nach der Uhr des Teilnehmers (in Tests ersetzbar).</summary>
    function Now_: Int64;
    /// <summary>Index des vorgemerkten Builds zum Projekt AFileName; -1 ohne.</summary>
    function PendingIndex(const AFileName: string): Integer;
    function OutcomeOf(const AProject: TAtlasCompileProject; const ASettings: TAtlasReleaseSettings;
      const AOptions: TAtlasReleaseOptions; const AFindings: TAtlasReleaseFindings): TAtlasReleaseOutcome;
    /// <summary>Vorgemerkten Build zum Projekt AFileName verwerfen, falls es einen gibt.</summary>
    procedure DropPending(const AFileName: string);
    /// <summary>Build mit den Optionen AOptions vormerken, damit nach dem Erfolg die Version gemerkt wird; ohne Version
    /// nichts.</summary>
    procedure AddPending(const AOptions: TAtlasReleaseOptions);
  public
    /// <summary>AClock nil = Uhr des Systems (ms).</summary>
    constructor Create(const ASettings: TAtlasReleaseSettingsFunc; const ARead: TAtlasReleaseReadFunc;
      const AReport: TAtlasReleaseReportFunc; const ARemember: TAtlasReleaseRememberProc;
      const AClock: TAtlasClockFunc);
    destructor Destroy; override;
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean; override;
    procedure CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string); override;
    procedure ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean; ADurationMs: Int64);
      override;
    function StepReport(const AProject: TAtlasCompileProject; ARan: Boolean; out AStep: TAtlasBuildStep): Boolean;
      override;
    /// <summary>Wer den Schritt der Schrittübersicht baut (Texte, Hosting); ohne ihn meldet der Wächter keinen.
    /// </summary>
    property OnStep: TAtlasReleaseStepFunc read FStep write FStep;
    /// <summary>Erlaubnisse zum einmaligen Übersteuern (#2639); gehören dem Aufrufer. Ohne sie gibt es keine.
    /// </summary>
    property Grants: TAtlasGateOverrideGrants read FGrants write FGrants;
    /// <summary>Wer die Frage „Build blockiert“ stellt, sobald die IDE den Abbruch gemeldet hat (#2639); ohne ihn
    /// bleibt es beim Abbruch.</summary>
    property OnBlocked: TAtlasGateOverrideAskProc read FOnBlocked write FOnBlocked;
  end;

implementation

uses
  System.StrUtils,
  System.Math,
  Atlas.Text.PathKeys,
  Atlas.Text.Wildcards,
  Atlas.Plugin.Projects.Version,
  Atlas.IDE.BuildPipeline.Pipeline.Internals.ReleaseSource;

const
  cCurrentFolder = '.\';

{ TAtlasReleaseSettings }

class function TAtlasReleaseSettings.Create(AEnabled: Boolean; const AGate, AConfigurations,
  AChecks: string): TAtlasReleaseSettings;
begin
  Result.Enabled := AEnabled;
  Result.Gate := TAtlasBuildPipelineSettings.GateOf(AGate);
  Result.Configurations := TAtlasBuildPipelineSettings.ConfigurationList(AConfigurations);
  Result.Checks := TAtlasReleaseChecks.Parse(AChecks);
  Result.DebugUnits := TAtlasBuildPipelineSettings.DebugUnitList(TAtlasBuildPipelineSettings.cDefaultDebugUnits);
  Result.Level := TAtlasGateBranches.Resolve(nil, '', Result.Gate);
end;

function TAtlasReleaseSettings.WithDebugUnits(const AText: string): TAtlasReleaseSettings;
begin
  Result := Self;
  Result.DebugUnits := TAtlasBuildPipelineSettings.DebugUnitList(AText);
end;

function TAtlasReleaseSettings.WithLevel(const ALevel: TAtlasGateLevel): TAtlasReleaseSettings;
begin
  Result := Self;
  Result.Gate := ALevel.Gate;
  Result.Level := ALevel;
end;

function TAtlasReleaseSettings.WithOverride(AOffered: Boolean): TAtlasReleaseSettings;
begin
  Result := Self;
  Result.OverrideOffered := AOffered;
end;

function TAtlasReleaseSettings.IsRelease(const AConfiguration: string): Boolean;
var
  mName: string;
begin
  Result := SameText(Trim(AConfiguration), TAtlasBuildPipelineSettings.cReleaseConfiguration);
  if Result or (Trim(AConfiguration) = '') then
  begin
    Exit;
  end;
  for mName in Configurations do
  begin
    if SameText(mName, Trim(AConfiguration)) then
    begin
      Exit(True);
    end;
  end;
end;

{ TAtlasReleaseGuard }

class function TAtlasReleaseGuard.Applies(const ASettings: TAtlasReleaseSettings;
  const AProject: TAtlasCompileProject): Boolean;
begin
  Result := ASettings.Enabled and not AProject.Background and (AProject.FileName <> '') and
    ((AProject.Kind = TAtlasCompileKind.Make) or (AProject.Kind = TAtlasCompileKind.Build)) and
    ASettings.IsRelease(AProject.Configuration);
end;

class function TAtlasReleaseGuard.IsOn(const AValue: string; ADefault: Boolean): Boolean;
begin
  Result := TAtlasProjectVersion.IsOn(AValue, ADefault);
end;

class function TAtlasReleaseGuard.VersionOf(const AOptions: TAtlasReleaseOptions): string;
begin
  Result := TAtlasProjectVersion.FromOptions(AOptions.IncludeVersionInfo, AOptions.VersionKeys, AOptions.MajorVersion,
    AOptions.MinorVersion, AOptions.ReleaseVersion, AOptions.BuildVersion);
end;

class function TAtlasReleaseGuard.ResolveFolder(const AFolder, AConfiguration, APlatform: string): string;
begin
  Result := Trim(AFolder);
  Result := StringReplace(Result, '$(Platform)', APlatform, [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '$(Config)', AConfiguration, [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '/', '\', [rfReplaceAll]);
  while Result.StartsWith(cCurrentFolder) do
  begin
    Result := Copy(Result, Length(cCurrentFolder) + 1, MaxInt);
  end;
  while (Length(Result) > 1) and Result.EndsWith('\') do
  begin
    Result := Copy(Result, 1, Length(Result) - 1);
  end;
  if (Result = '') or (Result = '.') then
  begin
    Result := '.';
  end;
end;

class function TAtlasReleaseGuard.LeakReportLine(const ASource: string): Integer;
begin
  Result := TAtlasReleaseSource.LeakReportLine(ASource);
end;

class function TAtlasReleaseGuard.UnitMatches(const AName, AMask: string): Boolean;
begin
  Result := TTextWildcards.Match(AMask, AName, True);
end;

/// <summary>Name des Elements, das bei AOpen ("&lt;") beginnt, ohne Namensraum-Präfix ("ms:dpiAware" = "dpiAware");
/// "/x" bei einem schließenden Tag.</summary>
function TagNameAt(const AXml: string; AOpen: Integer): string;
var
  mEnd: Integer;
begin
  mEnd := AOpen + 1;
  while (mEnd <= Length(AXml)) and not CharInSet(AXml[mEnd], [' ', '>', '/', #9, #10, #13]) do
  begin
    Inc(mEnd);
  end;
  Result := Copy(AXml, AOpen + 1, mEnd - AOpen - 1);
  if (Result = '') and (mEnd <= Length(AXml)) and (AXml[mEnd] = '/') then
  begin
    Result := '/';
  end;
  Result := Copy(Result, Pos(':', Result) + 1, MaxInt);
end;

/// <summary>Inhalt des ersten Elements AName (Groß-/Kleinschreibung egal, Namensraum-Präfix erlaubt) bis zum
/// nächsten Tag, getrimmt; '' ohne Element oder bei einem leeren.</summary>
function ElementText(const AXml, AName: string): string;
var
  mOpen, mClose, mNext: Integer;
begin
  Result := '';
  mOpen := Pos('<', AXml);
  while mOpen > 0 do
  begin
    mClose := PosEx('>', AXml, mOpen);
    if (mClose > 0) and SameText(TagNameAt(AXml, mOpen), AName) and (AXml[mClose - 1] <> '/') then
    begin
      mNext := PosEx('<', AXml, mClose);
      if mNext = 0 then
      begin
        mNext := Length(AXml) + 1;
      end;
      Exit(Trim(Copy(AXml, mClose + 1, mNext - mClose - 1)));
    end;
    mOpen := PosEx('<', AXml, mOpen + 1);
  end;
end;

class function TAtlasReleaseGuard.DpiOfManifest(const AManifest: string): string;
begin
  Result := ElementText(AManifest, 'dpiAwareness');
  if Result = '' then
  begin
    Result := ElementText(AManifest, 'dpiAware');
  end
  else
  begin
    // Die Werte stehen in der Reihenfolge des Rückfalls: der erste gilt.
    Result := Trim(Result.Split([','])[0]);
  end;
end;

class function TAtlasReleaseGuard.MapLevel(const AValue: string): Integer;
const
  cMaxLevel = 3;
begin
  Result := EnsureRange(StrToIntDef(Trim(AValue), 0), 0, cMaxLevel);
end;

function Finding(AIssue: TAtlasReleaseIssue; ACheck: TAtlasReleaseCheck; const AValue: string;
  AExpected: Boolean): TAtlasReleaseFinding;
begin
  Result := Default(TAtlasReleaseFinding);
  Result.Issue := AIssue;
  Result.Rule := TAtlasReleaseGuard.cRuleIds[ACheck];
  Result.Value := AValue;
  Result.Expected := AExpected;
end;

type
  /// <summary>Lauf der Prüfungen für die Optionen eines Projekts; sammelt die Verstöße in der Reihenfolge der
  /// Prüfungen.</summary>
  TReleaseEvaluation = record
  private
    FSettings: TAtlasReleaseSettings;
    FOptions: TAtlasReleaseOptions;
    FFindings: TAtlasReleaseFindings;
    function Enabled(ACheck: TAtlasReleaseCheck): Boolean;
    function Expected(ACheck: TAtlasReleaseCheck): Boolean;
    /// <summary>Sind die Optionen eines Programms mit Quelltext da (kein Package, .dpr gelesen)?</summary>
    function HasProgramSource: Boolean;
    function HasDefine(const ASymbol: string): Boolean;
    /// <summary>Wert des Verstoßes für eine Unit der uses; '' = in Ordnung.</summary>
    function DevelopmentUnit(const AName: string): string;
    procedure Add(const AFinding: TAtlasReleaseFinding);
    procedure Option(AIssue: TAtlasReleaseIssue; ACheck: TAtlasReleaseCheck; const AValue: string;
      ACompilerDefault: Boolean);
    procedure CheckDefines;
    procedure CheckDebugInfo;
    procedure CheckPackages;
    procedure CheckUnits;
    procedure CheckLeaks;
    procedure CheckVersion;
    procedure CheckVersionMatches;
    procedure CheckOutput;
    procedure CheckDpi;
    procedure CheckMapFile;
    procedure CheckSbom;
    procedure CheckBuildEvents;
    /// <summary>DPI-Modus des Programms; False, wenn es nichts zu prüfen gibt (kein Manifest, Package, eigenes
    /// Manifest nicht lesbar).</summary>
    function DpiMode(out AMode: string): Boolean;
  public
    class function Run(const ASettings: TAtlasReleaseSettings;
      const AOptions: TAtlasReleaseOptions): TAtlasReleaseFindings; static;
  end;

{ TReleaseEvaluation }

function TReleaseEvaluation.Enabled(ACheck: TAtlasReleaseCheck): Boolean;
begin
  Result := FSettings.Checks.Items[ACheck].Enabled;
end;

function TReleaseEvaluation.Expected(ACheck: TAtlasReleaseCheck): Boolean;
begin
  Result := FSettings.Checks.Items[ACheck].Expected;
end;

function TReleaseEvaluation.HasProgramSource: Boolean;
begin
  Result := not FOptions.IsPackage and (FOptions.Source <> '');
end;

function TReleaseEvaluation.HasDefine(const ASymbol: string): Boolean;
var
  mDefine: string;
begin
  Result := False;
  for mDefine in FOptions.Defines do
  begin
    Result := Result or SameText(Trim(mDefine), ASymbol);
  end;
end;

function TReleaseEvaluation.DevelopmentUnit(const AName: string): string;
var
  mMask: string;
begin
  Result := '';
  for mMask in FSettings.DebugUnits do
  begin
    if TAtlasReleaseGuard.UnitMatches(AName, mMask) then
    begin
      Result := AName;
    end;
  end;
  if (Result = '') and SameText(AName, TAtlasReleaseGuard.cFastMM) and HasDefine(TAtlasReleaseGuard.cFullDebugMode) then
  begin
    Result := AName + ' (' + TAtlasReleaseGuard.cFullDebugMode + ')';
  end;
end;

procedure TReleaseEvaluation.Add(const AFinding: TAtlasReleaseFinding);
begin
  FFindings := FFindings + [AFinding];
end;

procedure TReleaseEvaluation.Option(AIssue: TAtlasReleaseIssue; ACheck: TAtlasReleaseCheck; const AValue: string;
  ACompilerDefault: Boolean);
begin
  if Enabled(ACheck) and (TAtlasReleaseGuard.IsOn(AValue, ACompilerDefault) <> Expected(ACheck)) then
  begin
    Add(Finding(AIssue, ACheck, AValue, Expected(ACheck)));
  end;
end;

procedure TReleaseEvaluation.CheckDefines;
begin
  if Enabled(TAtlasReleaseCheck.DebugDefine) and HasDefine('DEBUG') then
  begin
    Add(Finding(TAtlasReleaseIssue.DebugDefine, TAtlasReleaseCheck.DebugDefine, 'DEBUG', False));
  end;
end;

procedure TReleaseEvaluation.CheckDebugInfo;
begin
  Option(TAtlasReleaseIssue.DebugInfo, TAtlasReleaseCheck.DebugInfo, FOptions.DebugInformation, True);
  // „Mit Debug-Informationen linken“ zählt nur, wenn keine Debug-Informationen gewollt sind.
  if Enabled(TAtlasReleaseCheck.DebugInfo) and not Expected(TAtlasReleaseCheck.DebugInfo) and
    TAtlasReleaseGuard.IsOn(FOptions.DebugInfoInExe, False) then
  begin
    Add(Finding(TAtlasReleaseIssue.DebugInfoInExe, TAtlasReleaseCheck.DebugInfo, FOptions.DebugInfoInExe, False));
  end;
end;

procedure TReleaseEvaluation.CheckPackages;
var
  mFollows: Boolean;
  mExpected: Boolean;
  mItem: TAtlasReleaseFinding;
begin
  if not Enabled(TAtlasReleaseCheck.RuntimePackages) or FOptions.IsPackage then
  begin
    Exit;
  end;
  mFollows := FSettings.Checks.Items[TAtlasReleaseCheck.RuntimePackages].FollowsDebug;
  if mFollows and (not FOptions.HasDebugConfiguration or
    SameText(FOptions.Configuration, TAtlasReleaseOptions.cDebugConfiguration)) then
  begin
    Exit;
  end;
  mExpected := Expected(TAtlasReleaseCheck.RuntimePackages);
  if mFollows then
  begin
    mExpected := TAtlasReleaseGuard.IsOn(FOptions.DebugRuntimePackages, False);
  end;
  if TAtlasReleaseGuard.IsOn(FOptions.RuntimePackages, False) <> mExpected then
  begin
    mItem := Finding(TAtlasReleaseIssue.RuntimePackages, TAtlasReleaseCheck.RuntimePackages,
      FOptions.RuntimePackages, mExpected);
    mItem.FollowsDebug := mFollows;
    Add(mItem);
  end;
end;

procedure TReleaseEvaluation.CheckUnits;
var
  mUse: TAtlasReleaseUnitUse;
  mItem: TAtlasReleaseFinding;
  mValue: string;
begin
  if not Enabled(TAtlasReleaseCheck.DebugUnits) or not HasProgramSource then
  begin
    Exit;
  end;
  for mUse in TAtlasReleaseSource.UsedUnits(FOptions.Source) do
  begin
    mValue := DevelopmentUnit(mUse.Name);
    if (mValue = '') or mUse.Guarded then
    begin
      Continue;
    end;
    mItem := Finding(TAtlasReleaseIssue.DebugUnit, TAtlasReleaseCheck.DebugUnits, mValue, False);
    mItem.FileName := FOptions.SourceFile;
    mItem.Line := mUse.Line;
    Add(mItem);
  end;
end;

procedure TReleaseEvaluation.CheckLeaks;
const
  cLeakReport = 'ReportMemoryLeaksOnShutdown := True';
var
  mLine: Integer;
  mItem: TAtlasReleaseFinding;
begin
  if not Enabled(TAtlasReleaseCheck.MemoryLeaks) or not HasProgramSource then
  begin
    Exit;
  end;
  mLine := TAtlasReleaseGuard.LeakReportLine(FOptions.Source);
  if mLine > 0 then
  begin
    mItem := Finding(TAtlasReleaseIssue.MemoryLeaks, TAtlasReleaseCheck.MemoryLeaks, cLeakReport, False);
    mItem.FileName := FOptions.SourceFile;
    mItem.Line := mLine;
    Add(mItem);
  end;
end;

procedure TReleaseEvaluation.CheckVersion;
var
  mVersion: string;
begin
  if not Enabled(TAtlasReleaseCheck.VersionInfo) then
  begin
    Exit;
  end;
  mVersion := TAtlasReleaseGuard.VersionOf(FOptions);
  if (mVersion = '') or (mVersion = '0.0.0.0') then
  begin
    Add(Finding(TAtlasReleaseIssue.VersionMissing, TAtlasReleaseCheck.VersionInfo, mVersion, False));
  end
  else if (FOptions.LastVersion <> '') and SameText(mVersion, FOptions.LastVersion) and
    not TAtlasReleaseGuard.IsOn(FOptions.AutoIncrementVersion, False) then
  begin
    Add(Finding(TAtlasReleaseIssue.VersionUnchanged, TAtlasReleaseCheck.VersionInfo, mVersion, False));
  end;
end;

procedure TReleaseEvaluation.CheckVersionMatches;
var
  mVersion: string;
  mItem: TAtlasReleaseFinding;
begin
  if not Enabled(TAtlasReleaseCheck.VersionMatches) or (FOptions.ExpectedVersion = '') then
  begin
    Exit;
  end;
  mVersion := TAtlasReleaseGuard.VersionOf(FOptions);
  // Ohne Versionsinformationen meldet versionInfo.
  if (mVersion = '') or TAtlasProjectVersion.SameVersion(mVersion, FOptions.ExpectedVersion) then
  begin
    Exit;
  end;
  mItem := Finding(TAtlasReleaseIssue.VersionMismatch, TAtlasReleaseCheck.VersionMatches, mVersion, False);
  mItem.Detail := FOptions.ExpectedVersion;
  mItem.Origin := FOptions.ExpectedVersionOrigin;
  Add(mItem);
end;

function TReleaseEvaluation.DpiMode(out AMode: string): Boolean;
var
  mManifest: string;
begin
  AMode := '';
  mManifest := Trim(FOptions.ManifestFile);
  Result := not FOptions.IsPackage and (mManifest <> '') and not SameText(mManifest, 'none') and
    not SameText(mManifest, '(none)');
  if not Result then
  begin
    Exit;
  end;
  if ContainsText(mManifest, TAtlasReleaseGuard.cDefaultManifest) then
  begin
    // Die IDE setzt den Modus beim Bauen in die Vorlage.
    AMode := Trim(FOptions.DpiMode);
  end
  else if FOptions.ManifestText <> '' then
  begin
    AMode := TAtlasReleaseGuard.DpiOfManifest(FOptions.ManifestText);
  end
  else
  begin
    // Eigenes Manifest nicht lesbar: nichts zu sagen.
    Result := False;
  end;
end;

procedure TReleaseEvaluation.CheckDpi;
var
  mMode: string;
  mItem: TAtlasReleaseFinding;
begin
  if not Enabled(TAtlasReleaseCheck.DpiAware) or not DpiMode(mMode) or
    SameText(mMode, TAtlasReleaseGuard.cPerMonitorV2) then
  begin
    Exit;
  end;
  if mMode = '' then
  begin
    mMode := 'none';
  end;
  mItem := Finding(TAtlasReleaseIssue.DpiUnaware, TAtlasReleaseCheck.DpiAware, mMode, True);
  if not ContainsText(FOptions.ManifestFile, TAtlasReleaseGuard.cDefaultManifest) then
  begin
    mItem.Detail := Trim(FOptions.ManifestFile);
  end;
  Add(mItem);
end;

procedure TReleaseEvaluation.CheckMapFile;
var
  mLevel, mRequired: Integer;
  mItem: TAtlasReleaseFinding;
begin
  if not Enabled(TAtlasReleaseCheck.MapFile) then
  begin
    Exit;
  end;
  mLevel := TAtlasReleaseGuard.MapLevel(FOptions.MapFile);
  mRequired := TAtlasReleaseGuard.cMapLevelPublics;
  if Expected(TAtlasReleaseCheck.MapFile) then
  begin
    mRequired := TAtlasReleaseGuard.cMapLevelDetailed;
  end;
  if mLevel < mRequired then
  begin
    mItem := Finding(TAtlasReleaseIssue.MapFile, TAtlasReleaseCheck.MapFile, IntToStr(mLevel),
      Expected(TAtlasReleaseCheck.MapFile));
    mItem.Detail := IntToStr(mRequired);
    Add(mItem);
  end;
end;

procedure TReleaseEvaluation.CheckSbom;
var
  mProblem: TAtlasReleaseSbomProblem;
  mItem: TAtlasReleaseFinding;
begin
  if not Enabled(TAtlasReleaseCheck.Sbom) then
  begin
    Exit;
  end;
  for mProblem in FOptions.SbomProblems do
  begin
    mItem := Finding(TAtlasReleaseIssue.Sbom, TAtlasReleaseCheck.Sbom, mProblem.Component, False);
    mItem.SbomKind := mProblem.Kind;
    mItem.Origin := mProblem.License;
    mItem.Detail := mProblem.Pattern;
    if mProblem.Detail <> '' then
    begin
      mItem.Detail := mProblem.Detail;
    end;
    mItem.FileName := mProblem.FileName;
    mItem.Line := mProblem.Line;
    Add(mItem);
  end;
end;

procedure TReleaseEvaluation.CheckBuildEvents;
var
  mItem: TAtlasReleaseFinding;
begin
  if not Enabled(TAtlasReleaseCheck.BuildEvents) then
  begin
    Exit;
  end;
  for mItem in TAtlasReleaseBuildEvents.Findings(FOptions) do
  begin
    Add(mItem);
  end;
end;

procedure TReleaseEvaluation.CheckOutput;
var
  mOutput: string;
begin
  if not Enabled(TAtlasReleaseCheck.OutputFolder) or FOptions.IsPackage or not FOptions.HasDebugConfiguration or
    SameText(FOptions.Configuration, TAtlasReleaseOptions.cDebugConfiguration) then
  begin
    Exit;
  end;
  mOutput := TAtlasReleaseGuard.ResolveFolder(FOptions.OutputFolder, FOptions.Configuration, FOptions.Platform);
  if SameText(mOutput, TAtlasReleaseGuard.ResolveFolder(FOptions.DebugOutputFolder,
    TAtlasReleaseOptions.cDebugConfiguration, FOptions.Platform)) then
  begin
    Add(Finding(TAtlasReleaseIssue.OutputFolder, TAtlasReleaseCheck.OutputFolder, mOutput, False));
  end;
end;

class function TReleaseEvaluation.Run(const ASettings: TAtlasReleaseSettings;
  const AOptions: TAtlasReleaseOptions): TAtlasReleaseFindings;
var
  mRun: TReleaseEvaluation;
begin
  mRun.FSettings := ASettings;
  mRun.FOptions := AOptions;
  mRun.FFindings := nil;
  mRun.CheckDefines;
  mRun.CheckDebugInfo;
  mRun.Option(TAtlasReleaseIssue.StackFrames, TAtlasReleaseCheck.StackFrames, AOptions.StackFrames, False);
  mRun.Option(TAtlasReleaseIssue.Assertions, TAtlasReleaseCheck.Assertions, AOptions.Assertions, True);
  mRun.Option(TAtlasReleaseIssue.RangeChecks, TAtlasReleaseCheck.RangeChecks, AOptions.RangeChecks, False);
  mRun.Option(TAtlasReleaseIssue.OverflowChecks, TAtlasReleaseCheck.OverflowChecks, AOptions.OverflowChecks, False);
  mRun.Option(TAtlasReleaseIssue.Optimization, TAtlasReleaseCheck.Optimization, AOptions.Optimization, True);
  mRun.Option(TAtlasReleaseIssue.DebugDcus, TAtlasReleaseCheck.DebugDcus, AOptions.DebugDcus, False);
  mRun.CheckPackages;
  mRun.CheckLeaks;
  mRun.CheckUnits;
  mRun.CheckVersion;
  mRun.CheckVersionMatches;
  mRun.CheckOutput;
  mRun.CheckDpi;
  mRun.CheckMapFile;
  mRun.CheckSbom;
  mRun.CheckBuildEvents;
  Result := mRun.FFindings;
end;

{ TAtlasReleaseGuard }

class function TAtlasReleaseGuard.Evaluate(const ASettings: TAtlasReleaseSettings;
  const AOptions: TAtlasReleaseOptions): TAtlasReleaseFindings;
begin
  Result := TReleaseEvaluation.Run(ASettings, AOptions);
end;

class function TAtlasReleaseGuard.Blocking(const AFindings: TAtlasReleaseFindings): TAtlasReleaseFindings;
var
  mItem: TAtlasReleaseFinding;
begin
  Result := nil;
  for mItem in AFindings do
  begin
    if (mItem.Issue <> TAtlasReleaseIssue.Sbom) or
      not (mItem.SbomKind in [TAtlasReleaseSbomKind.VulnerabilitiesUnchecked, TAtlasReleaseSbomKind.NotChecked]) then
    begin
      Result := Result + [mItem];
    end;
  end;
end;

class function TAtlasReleaseGuard.FindingsKey(const AOptions: TAtlasReleaseOptions;
  const AFindings: TAtlasReleaseFindings): string;
var
  mItem: TAtlasReleaseFinding;
begin
  Result := TPathKeys.KeyOf(AOptions.Project) + '|' + UpperCase(AOptions.Configuration) + '|' +
    UpperCase(AOptions.Platform);
  for mItem in AFindings do
  begin
    Result := Result + '|' + cOptionNames[mItem.Issue] + '=' + mItem.Value;
  end;
end;

{ TAtlasReleaseGuardParticipant }

constructor TAtlasReleaseGuardParticipant.Create(const ASettings: TAtlasReleaseSettingsFunc;
  const ARead: TAtlasReleaseReadFunc; const AReport: TAtlasReleaseReportFunc;
  const ARemember: TAtlasReleaseRememberProc; const AClock: TAtlasClockFunc);
begin
  inherited Create;
  FSettings := ASettings;
  FRead := ARead;
  FReport := AReport;
  FRemember := ARemember;
  FClock := AClock;
  FPending := TList<TPending>.Create;
end;

destructor TAtlasReleaseGuardParticipant.Destroy;
begin
  FPending.Free;
  inherited;
end;

function TAtlasReleaseGuardParticipant.CancelCompile(const AProject: TAtlasCompileProject;
  out AReason: string): Boolean;
var
  mSettings: TAtlasReleaseSettings;
  mOptions: TAtlasReleaseOptions;
  mFindings: TAtlasReleaseFindings;
  mOutcome: TAtlasReleaseOutcome;
  mReason: string;
begin
  AReason := '';
  Result := False;
  FInfo := Default(TAtlasReleaseRunInfo);
  mSettings := FSettings(AProject);
  FInfoLevel := mSettings.Level;
  FInfoApplies := TAtlasReleaseGuard.Applies(mSettings, AProject);
  if not FInfoApplies or not FRead(AProject, mOptions) then
  begin
    Exit;
  end;
  if mOptions.Project = '' then
  begin
    mOptions.Project := AProject.FileName;
  end;
  mFindings := TAtlasReleaseGuard.Evaluate(mSettings, mOptions);
  mOutcome := OutcomeOf(AProject, mSettings, mOptions, mFindings);
  FInfo.Outcome := mOutcome;
  FInfo.Findings := mFindings;
  mReason := FReport(mOptions, mFindings, mOutcome, mSettings.Level,
    TAtlasGateOverride.Offered(mSettings.OverrideOffered, AProject));
  DropPending(mOptions.Project);
  if mOutcome = TAtlasReleaseOutcome.Blocked then
  begin
    if TAtlasGateOverride.Offered(mSettings.OverrideOffered, AProject) then
    begin
      FTicket.Put(TAtlasGateOverride.Ask(TAtlasGateOverrideSource.Release, AProject, Length(mFindings),
        TAtlasGateOverride.KindsOfRelease(mFindings)));
    end;
    AReason := mReason;
    Exit(True);
  end;
  AddPending(mOptions);
end;

procedure TAtlasReleaseGuardParticipant.CompileCancelled(const AProject: TAtlasCompileProject;
  const AReason: string);
begin
  // Abgebrochen (von uns oder einem anderen Teilnehmer): eine Erlaubnis zum einmaligen Übersteuern gilt nicht mehr.
  if FGrants <> nil then
  begin
    FGrants.Revoke(AProject.FileName);
  end;
  // Erst jetzt fragen: Die IDE hat den Abbruch hinter sich, im Compile-Ereignis darf kein Dialog stehen.
  FTicket.Deliver(AProject, FOnBlocked);
end;

function TAtlasReleaseGuardParticipant.StepReport(const AProject: TAtlasCompileProject; ARan: Boolean;
  out AStep: TAtlasBuildStep): Boolean;
var
  mSettings: TAtlasReleaseSettings;
begin
  AStep := Default(TAtlasBuildStep);
  Result := False;
  if not Assigned(FStep) then
  begin
    Exit;
  end;
  if ARan then
  begin
    Result := FInfoApplies;
    if Result then
    begin
      AStep := FStep(FInfo, FInfoLevel, True);
    end;
    Exit;
  end;
  mSettings := FSettings(AProject);
  Result := TAtlasReleaseGuard.Applies(mSettings, AProject);
  if Result then
  begin
    AStep := FStep(Default(TAtlasReleaseRunInfo), mSettings.Level, False);
  end;
end;

procedure TAtlasReleaseGuardParticipant.ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
  ADurationMs: Int64);
var
  mIndex: Integer;
  mPending: TPending;
begin
  // Der Build ist zu Ende: Eine Erlaubnis zum einmaligen Übersteuern galt nur für ihn.
  if FGrants <> nil then
  begin
    FGrants.Revoke(AProject.FileName);
  end;
  mIndex := PendingIndex(AProject.FileName);
  if mIndex < 0 then
  begin
    Exit;
  end;
  mPending := FPending[mIndex];
  FPending.Delete(mIndex);
  if ASucceeded and Assigned(FRemember) then
  begin
    FRemember(mPending.Options, mPending.Version);
  end;
end;

function TAtlasReleaseGuardParticipant.Now_: Int64;
begin
  Result := TAtlasClocks.Millis(FClock);
end;

function TAtlasReleaseGuardParticipant.PendingIndex(const AFileName: string): Integer;
begin
  for Result := 0 to FPending.Count - 1 do
  begin
    if TPathKeys.Same(FPending[Result].Options.Project, AFileName) then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

/// <summary>Ausgang der Prüfung. Mit build.gate = block lässt eine Erlaubnis den Build durch (#2639); ohne
/// build.gateOverride lässt derselbe Befund kurz nach dem Abbruch den zweiten Versuch durch (bewusst übergangen). Nur
/// TAtlasReleaseGuard.Blocking bricht ab; der Rest wird gemeldet.</summary>
function TAtlasReleaseGuardParticipant.OutcomeOf(const AProject: TAtlasCompileProject;
  const ASettings: TAtlasReleaseSettings; const AOptions: TAtlasReleaseOptions;
  const AFindings: TAtlasReleaseFindings): TAtlasReleaseOutcome;
var
  mBlocking: TAtlasReleaseFindings;
  mKey: string;
begin
  if Length(AFindings) = 0 then
  begin
    Exit(TAtlasReleaseOutcome.Passed);
  end;
  mBlocking := TAtlasReleaseGuard.Blocking(AFindings);
  if (ASettings.Gate <> TAtlasBuildGate.Block) or (Length(mBlocking) = 0) then
  begin
    Exit(TAtlasReleaseOutcome.Reported);
  end;
  if (FGrants <> nil) and FGrants.Active(AProject.FileName) then
  begin
    Exit(TAtlasReleaseOutcome.Overridden);
  end;
  Result := TAtlasReleaseOutcome.Blocked;
  if ASettings.OverrideOffered then
  begin
    Exit;
  end;
  mKey := TAtlasReleaseGuard.FindingsKey(AOptions, mBlocking);
  if (mKey = FBlockedKey) and (Now_ - FBlockedAt <= TAtlasReleaseGuard.cOverrideMs) then
  begin
    Result := TAtlasReleaseOutcome.Overridden;
    FBlockedKey := '';
  end
  else
  begin
    FBlockedKey := mKey;
    FBlockedAt := Now_;
  end;
end;

procedure TAtlasReleaseGuardParticipant.DropPending(const AFileName: string);
var
  mIndex: Integer;
begin
  mIndex := PendingIndex(AFileName);
  if mIndex >= 0 then
  begin
    FPending.Delete(mIndex);
  end;
end;

procedure TAtlasReleaseGuardParticipant.AddPending(const AOptions: TAtlasReleaseOptions);
var
  mPending: TPending;
begin
  mPending.Options := AOptions;
  mPending.Version := TAtlasReleaseGuard.VersionOf(AOptions);
  if mPending.Version <> '' then
  begin
    FPending.Add(mPending);
  end;
end;

end.
