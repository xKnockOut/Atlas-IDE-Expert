unit Atlas.IDE.BuildPipeline.Pipeline.ReleaseGuard;

// Release-Build-Wächter (#533), ohne VCL und Open Tools API: Vor einem Build
// in einer Release-Konfiguration prüft Atlas typische Fehlgriffe in den
// Projektoptionen und meldet sie im Meldungsfenster; mit build.gate = block
// (#529) bricht ein Verstoß den Build ab. Die Optionen liest die IDE-Schicht
// aus der laufenden IDE (#396), nicht aus der .dproj auf der Platte; hier
// liegen nur Entscheidung und Prüfungen, testbar mit gefälschten Optionen.
//
// - Release gilt: Konfiguration „Release“ oder in build.releaseConfigs
//   gelistet (Groß-/Kleinschreibung egal). Geprüft wird vor make und build,
//   auch für Aufträge (KI-Assistenten #261, Schnellaktion „Öffnen und bauen“
//   #764), nie bei der Hintergrundprüfung (#548), Syntaxprüfung, Clean oder
//   Code Insight.
// - Prüfungen (build.releaseChecks), je an/aus, die Compileroptionen mit
//   Sollwert; fehlt eine Option, gilt die Vorgabe des Compilers ($D+, $C+,
//   $W-, $R-, $Q-):
//     debugDefine     Symbol DEBUG in den bedingten Symbolen (DCC_Define)
//     debugInfo       Debug-Informationen (DCC_DebugInformation) und, mit
//                     Sollwert aus, „Mit Debug-Informationen linken“
//                     (DCC_DebugInfoInExe)
//     stackFrames     Stack-Frames (DCC_GenerateStackFrames)
//     assertions      Assertions (DCC_AssertionsAtRuntime)
//     rangeChecks     Bereichsprüfung (DCC_RangeChecking)
//     overflowChecks  Überlaufprüfung (DCC_IntegerOverflowCheck)
//     memoryLeaks     ReportMemoryLeaksOnShutdown := True im Projektquelltext
//                     außerhalb von {$IFDEF DEBUG} bzw. {$IF DEFINED(DEBUG)}
//     versionInfo     keine Versionsinformationen oder dieselbe Version wie
//                     beim letzten erfolgreichen Release-Build derselben
//                     Konfiguration und Plattform (nicht mit automatisch
//                     erhöhter Build-Nummer)
//     outputFolder    Ausgabeordner (DCC_ExeOutput, $(Platform) und $(Config)
//                     eingesetzt) gleich dem der Konfiguration Debug
//   Packages prüft der Wächter ohne memoryLeaks und outputFolder.
// - Textform von build.releaseChecks: durch Komma getrennt „name“ (an),
//   „-name“ (aus), mit Sollwert „name=off“ bzw. „name=on“ (auch „-name=on“).
//   Fehlende Namen gelten mit ihrer Vorgabe (alle an, Sollwerte aus);
//   unbekannte entfallen. Normalized schreibt alle in fester Reihenfolge.
// - Bewusst übergehen (wie #529): Ein zweiter Build desselben Projekts mit
//   denselben Verstößen binnen cOverrideMs läuft trotz block; die Meldung sagt
//   das.
// - Regel-IDs (gemeinsam mit dem Prüfregel-Framework #41, soweit sinnvoll):
//   release-debug-define, release-debug-info, … (cRuleIds).
// - Die Version jedes erfolgreichen Release-Builds merkt sich die IDE-Schicht
//   in der Projekt-Zusammenfassung (#592, Abschnitt "release").
// - Stufe je Branch (#2634): build.gate kommt in den Einstellungen als ermittelte Stufe des Branchs der
//   Arbeitskopie (Level, Atlas.Plugin.Build.GateBranches), dieselbe wie bei der Prüfung vor dem Compile.
// - Einmal übersteuern (#2639, Atlas.IDE.BuildPipeline.Pipeline.GateOverride): wie bei der Prüfung vor dem Compile.
//   Mit build.gateOverride entfällt das stille Übergehen; ein blockierter Build des Benutzers stellt die Frage
//   über OnBlocked, sobald die IDE den Abbruch gemeldet hat. Aufträge ohne Benutzer werden blockiert, ohne dass
//   gefragt wird. Eine Erlaubnis (Grants) lässt den nächsten Build des Projekts als Overridden laufen.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.Plugin.Build.GateBranches,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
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
    /// <summary>build.gateOverride (#2639): Ein blockierter Build wird nach dem Abbruch zur Frage, das stille
    /// Übergehen entfällt.</summary>
    OverrideOffered: Boolean;
    class function Create(AEnabled: Boolean; const AGate, AConfigurations, AChecks: string): TAtlasReleaseSettings;
      static;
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
      'release-memory-leaks', 'release-version-info', 'release-output-folder');
    /// <summary>Name der Option in den Projektoptionen je Verstoß (für Meldung und Protokoll).</summary>
    cOptionNames: array[TAtlasReleaseIssue] of string = ('DCC_Define', 'DCC_DebugInformation', 'DCC_DebugInfoInExe',
      'DCC_GenerateStackFrames', 'DCC_AssertionsAtRuntime', 'DCC_RangeChecking', 'DCC_IntegerOverflowCheck',
      'ReportMemoryLeaksOnShutdown', 'VerInfo_IncludeVerInfo', 'VerInfo_Keys', 'DCC_ExeOutput');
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
    /// <summary>Alle Verstöße der eingeschalteten Prüfungen.</summary>
    class function Evaluate(const ASettings: TAtlasReleaseSettings;
      const AOptions: TAtlasReleaseOptions): TAtlasReleaseFindings; static;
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
    function Now_: Int64;
    function PendingIndex(const AFileName: string): Integer;
    function OutcomeOf(const AProject: TAtlasCompileProject; const ASettings: TAtlasReleaseSettings;
      const AOptions: TAtlasReleaseOptions; const AFindings: TAtlasReleaseFindings): TAtlasReleaseOutcome;
    procedure DropPending(const AFileName: string);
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
  Atlas.Text.Chars,
  Atlas.Plugin.Projects.Version;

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
  Result.Level := TAtlasGateBranches.Resolve(nil, '', Result.Gate);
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

{$SCOPEDENUMS ON}
type
  /// <summary>Art eines bedingten Blocks für die Leck-Prüfung.</summary>
  TGuardKind = (Neutral, IfDebug, IfNotDebug);
  /// <summary>Direktiven, die einen bedingten Block öffnen, umschalten oder schließen; Other für alle anderen.
  /// </summary>
  TGuardDirective = (Other, IfDef, IfNDef, If_, IfOpt, ElseIf, Else_, EndIf, IfEnd);
{$SCOPEDENUMS OFF}

const
  cGuardDirectives: array[TGuardDirective] of string = ('', 'IFDEF', 'IFNDEF', 'IF', 'IFOPT', 'ELSEIF', 'ELSE',
    'ENDIF', 'IFEND');

type
  TGuardFrame = record
    Kind: TGuardKind;
    InElse: Boolean;
  end;

/// <summary>Direktive zum Namen AName (Großbuchstaben).</summary>
function GuardDirectiveOf(const AName: string): TGuardDirective;
var
  mDirective: TGuardDirective;
begin
  Result := TGuardDirective.Other;
  for mDirective := Low(TGuardDirective) to High(TGuardDirective) do
  begin
    if cGuardDirectives[mDirective] = AName then
    begin
      Result := mDirective;
    end;
  end;
end;

function DirectiveKind(const AExpression: string): TGuardKind;
var
  mText: string;
begin
  mText := UpperCase(StringReplace(StringReplace(AExpression, ' ', '', [rfReplaceAll]), #9, '', [rfReplaceAll]));
  if Pos('NOTDEFINED(DEBUG)', mText) > 0 then
  begin
    Result := TGuardKind.IfNotDebug;
  end
  else if Pos('DEFINED(DEBUG)', mText) > 0 then
  begin
    Result := TGuardKind.IfDebug;
  end
  else
  begin
    Result := TGuardKind.Neutral;
  end;
end;

function FrameGuarded(const AFrame: TGuardFrame): Boolean;
begin
  Result := ((AFrame.Kind = TGuardKind.IfDebug) and not AFrame.InElse) or
    ((AFrame.Kind = TGuardKind.IfNotDebug) and AFrame.InElse);
end;

/// <summary>Zeichen eines qualifizierten Bezeichners (System.ReportMemoryLeaksOnShutdown).</summary>
function IsQualifiedChar(AChar: Char): Boolean;
begin
  Result := TTextChars.IsIdentChar(AChar) or (AChar = '.');
end;

type
  /// <summary>Durchlauf durch den Projektquelltext für die Leck-Prüfung: Kommentare, Zeichenketten und
  /// bedingte Blöcke ({$IFDEF DEBUG} …) werden übersprungen und ihre Zeilen mitgezählt.</summary>
  TLeakScanner = record
  private
    FSource: string;
    FIndex: Integer;
    FLength: Integer;
    FLine: Integer;
    FFrames: TArray<TGuardFrame>;
    function Guarded: Boolean;
    function NextIs(AChar: Char): Boolean;
    procedure CountLines(AFrom, ATo: Integer);
    procedure PushFrame(AKind: TGuardKind);
    procedure HandleDirective(const AText: string);
    procedure SkipBlanks;
    procedure SkipLineComment;
    procedure SkipComment(const AClose: string; AOpenLength: Integer);
    procedure SkipString;
    function ReadQualified: string;
    function ScanWord: Integer;
    function Step: Integer;
  public
    /// <summary>Zeile der ersten ungeschützten Zuweisung True; 0 ohne.</summary>
    function Run(const ASource: string): Integer;
  end;

{ TLeakScanner }

function TLeakScanner.Guarded: Boolean;
var
  mItem: TGuardFrame;
begin
  Result := False;
  for mItem in FFrames do
  begin
    if FrameGuarded(mItem) then
    begin
      Exit(True);
    end;
  end;
end;

function TLeakScanner.NextIs(AChar: Char): Boolean;
begin
  Result := (FIndex < FLength) and (FSource[FIndex + 1] = AChar);
end;

procedure TLeakScanner.CountLines(AFrom, ATo: Integer);
var
  mPosition: Integer;
begin
  for mPosition := AFrom to ATo do
  begin
    if FSource[mPosition] = #10 then
    begin
      Inc(FLine);
    end;
  end;
end;

procedure TLeakScanner.PushFrame(AKind: TGuardKind);
var
  mFrame: TGuardFrame;
begin
  mFrame.InElse := False;
  mFrame.Kind := AKind;
  FFrames := FFrames + [mFrame];
end;

/// <summary>Art des Blocks zu {$IFDEF X}/{$IFNDEF X}: DEBUG schützt, alles andere ist neutral.</summary>
function DefineKind(const AArgument: string; ADebugKind: TGuardKind): TGuardKind;
begin
  if SameText(AArgument, 'DEBUG') then
  begin
    Result := ADebugKind;
  end
  else
  begin
    Result := TGuardKind.Neutral;
  end;
end;

procedure TLeakScanner.HandleDirective(const AText: string);
var
  mSpace: Integer;
  mDirective: TGuardDirective;
  mArgument: string;
begin
  mSpace := Pos(' ', AText + ' ');
  mDirective := GuardDirectiveOf(UpperCase(Copy(AText, 1, mSpace - 1)));
  mArgument := Trim(Copy(AText, mSpace + 1, MaxInt));
  // Umschalten und Schließen ohne offenen Block: nichts zu tun.
  if (mDirective in [TGuardDirective.ElseIf, TGuardDirective.Else_, TGuardDirective.EndIf, TGuardDirective.IfEnd])
    and (System.Length(FFrames) = 0) then
  begin
    Exit;
  end;
  case mDirective of
    TGuardDirective.IfDef:
      PushFrame(DefineKind(mArgument, TGuardKind.IfDebug));
    TGuardDirective.IfNDef:
      PushFrame(DefineKind(mArgument, TGuardKind.IfNotDebug));
    TGuardDirective.If_:
      PushFrame(DirectiveKind(mArgument));
    TGuardDirective.IfOpt:
      PushFrame(TGuardKind.Neutral);
    TGuardDirective.ElseIf:
      begin
        FFrames[High(FFrames)].Kind := DirectiveKind(mArgument);
        FFrames[High(FFrames)].InElse := False;
      end;
    TGuardDirective.Else_:
      FFrames[High(FFrames)].InElse := True;
    TGuardDirective.EndIf, TGuardDirective.IfEnd:
      SetLength(FFrames, System.Length(FFrames) - 1);
    TGuardDirective.Other:
      // Andere Direktiven ändern keinen bedingten Block.
      ;
  end;
end;

procedure TLeakScanner.SkipBlanks;
begin
  while (FIndex <= FLength) and CharInSet(FSource[FIndex], [' ', #9, #13, #10]) do
  begin
    if FSource[FIndex] = #10 then
    begin
      Inc(FLine);
    end;
    Inc(FIndex);
  end;
end;

procedure TLeakScanner.SkipLineComment;
begin
  while (FIndex <= FLength) and (FSource[FIndex] <> #10) do
  begin
    Inc(FIndex);
  end;
end;

/// <summary>Kommentar ab FIndex bis AClose; mit $ direkt nach der Öffnung eine Compileranweisung.</summary>
procedure TLeakScanner.SkipComment(const AClose: string; AOpenLength: Integer);
var
  mStart, mFound: Integer;
begin
  mStart := FIndex;
  mFound := Pos(AClose, FSource, FIndex + AOpenLength);
  if mFound = 0 then
  begin
    mFound := FLength;
  end;
  if (FIndex + AOpenLength <= FLength) and (FSource[FIndex + AOpenLength] = '$') then
  begin
    HandleDirective(Trim(Copy(FSource, FIndex + AOpenLength + 1, mFound - FIndex - AOpenLength - 1)));
  end;
  CountLines(mStart, mFound);
  FIndex := mFound + System.Length(AClose);
end;

procedure TLeakScanner.SkipString;
begin
  Inc(FIndex);
  while (FIndex <= FLength) and (FSource[FIndex] <> '''') and (FSource[FIndex] <> #10) do
  begin
    Inc(FIndex);
  end;
  // Das Zeilenende zählt die Hauptschleife.
  if (FIndex <= FLength) and (FSource[FIndex] = '''') then
  begin
    Inc(FIndex);
  end;
end;

function TLeakScanner.ReadQualified: string;
var
  mStart: Integer;
begin
  mStart := FIndex;
  while (FIndex <= FLength) and IsQualifiedChar(FSource[FIndex]) do
  begin
    Inc(FIndex);
  end;
  Result := Copy(FSource, mStart, FIndex - mStart);
end;

/// <summary>Bezeichner ab FIndex; bei ungeschütztem „ReportMemoryLeaksOnShutdown := True“ dessen Zeile,
/// sonst 0.</summary>
function TLeakScanner.ScanWord: Integer;
var
  mWord: string;
  mFoundLine: Integer;
begin
  Result := 0;
  mWord := UpperCase(ReadQualified);
  if (mWord <> 'REPORTMEMORYLEAKSONSHUTDOWN') and (mWord <> 'SYSTEM.REPORTMEMORYLEAKSONSHUTDOWN') then
  begin
    Exit;
  end;
  mFoundLine := FLine;
  SkipBlanks;
  if (FIndex < FLength) and (FSource[FIndex] = ':') and (FSource[FIndex + 1] = '=') then
  begin
    Inc(FIndex, 2);
    SkipBlanks;
    if SameText(ReadQualified, 'True') and not Guarded then
    begin
      Result := mFoundLine;
    end;
  end;
end;

/// <summary>Ein Schritt ab FIndex; liefert die Zeile der Fundstelle oder 0.</summary>
function TLeakScanner.Step: Integer;
begin
  Result := 0;
  if FSource[FIndex] = #10 then
  begin
    Inc(FLine);
    Inc(FIndex);
  end
  else if (FSource[FIndex] = '/') and NextIs('/') then
  begin
    SkipLineComment;
  end
  else if FSource[FIndex] = '{' then
  begin
    SkipComment('}', 1);
  end
  else if (FSource[FIndex] = '(') and NextIs('*') then
  begin
    SkipComment('*)', 2);
  end
  else if FSource[FIndex] = '''' then
  begin
    SkipString;
  end
  else if IsQualifiedChar(FSource[FIndex]) then
  begin
    Result := ScanWord;
  end
  else
  begin
    Inc(FIndex);
  end;
end;

function TLeakScanner.Run(const ASource: string): Integer;
begin
  Result := 0;
  FSource := ASource;
  FFrames := nil;
  FLength := System.Length(ASource);
  FLine := 1;
  FIndex := 1;
  while (Result = 0) and (FIndex <= FLength) do
  begin
    Result := Step;
  end;
end;

class function TAtlasReleaseGuard.LeakReportLine(const ASource: string): Integer;
var
  mScanner: TLeakScanner;
begin
  mScanner := Default(TLeakScanner);
  Result := mScanner.Run(ASource);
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

class function TAtlasReleaseGuard.Evaluate(const ASettings: TAtlasReleaseSettings;
  const AOptions: TAtlasReleaseOptions): TAtlasReleaseFindings;
var
  mFindings: TAtlasReleaseFindings;

  function Enabled(ACheck: TAtlasReleaseCheck): Boolean;
  begin
    Result := ASettings.Checks.Items[ACheck].Enabled;
  end;

  function Expected(ACheck: TAtlasReleaseCheck): Boolean;
  begin
    Result := ASettings.Checks.Items[ACheck].Expected;
  end;

  procedure Option(AIssue: TAtlasReleaseIssue; ACheck: TAtlasReleaseCheck; const AValue: string;
    ACompilerDefault: Boolean);
  begin
    if Enabled(ACheck) and (IsOn(AValue, ACompilerDefault) <> Expected(ACheck)) then
    begin
      mFindings := mFindings + [Finding(AIssue, ACheck, AValue, Expected(ACheck))];
    end;
  end;

  procedure CheckDefines;
  var
    mDefine: string;
  begin
    for mDefine in AOptions.Defines do
    begin
      if SameText(Trim(mDefine), 'DEBUG') then
      begin
        mFindings := mFindings + [Finding(TAtlasReleaseIssue.DebugDefine, TAtlasReleaseCheck.DebugDefine, 'DEBUG',
          False)];
        Break;
      end;
    end;
  end;

  procedure CheckLeaks;
  const
    cLeakReport = 'ReportMemoryLeaksOnShutdown := True';
  var
    mLine: Integer;
    mItem: TAtlasReleaseFinding;
  begin
    mLine := LeakReportLine(AOptions.Source);
    if mLine > 0 then
    begin
      mItem := Finding(TAtlasReleaseIssue.MemoryLeaks, TAtlasReleaseCheck.MemoryLeaks,
        cLeakReport, False);
      mItem.FileName := AOptions.SourceFile;
      mItem.Line := mLine;
      mFindings := mFindings + [mItem];
    end;
  end;

  procedure CheckVersion;
  var
    mVersion: string;
  begin
    mVersion := VersionOf(AOptions);
    if (mVersion = '') or (mVersion = '0.0.0.0') then
    begin
      mFindings := mFindings + [Finding(TAtlasReleaseIssue.VersionMissing, TAtlasReleaseCheck.VersionInfo, mVersion,
        False)];
    end
    else if (AOptions.LastVersion <> '') and SameText(mVersion, AOptions.LastVersion) and
      not IsOn(AOptions.AutoIncrementVersion, False) then
    begin
      mFindings := mFindings + [Finding(TAtlasReleaseIssue.VersionUnchanged, TAtlasReleaseCheck.VersionInfo, mVersion,
        False)];
    end;
  end;

  procedure CheckOutput;
  var
    mOutput: string;
  begin
    mOutput := ResolveFolder(AOptions.OutputFolder, AOptions.Configuration, AOptions.Platform);
    if SameText(mOutput, ResolveFolder(AOptions.DebugOutputFolder, TAtlasReleaseOptions.cDebugConfiguration,
      AOptions.Platform)) then
    begin
      mFindings := mFindings + [Finding(TAtlasReleaseIssue.OutputFolder, TAtlasReleaseCheck.OutputFolder, mOutput,
        False)];
    end;
  end;

begin
  mFindings := nil;
  if Enabled(TAtlasReleaseCheck.DebugDefine) then
  begin
    CheckDefines;
  end;
  Option(TAtlasReleaseIssue.DebugInfo, TAtlasReleaseCheck.DebugInfo, AOptions.DebugInformation, True);
  // „Mit Debug-Informationen linken“ zählt nur, wenn keine Debug-Informationen gewollt sind.
  if Enabled(TAtlasReleaseCheck.DebugInfo) and not Expected(TAtlasReleaseCheck.DebugInfo) and
    IsOn(AOptions.DebugInfoInExe, False) then
  begin
    mFindings := mFindings + [Finding(TAtlasReleaseIssue.DebugInfoInExe, TAtlasReleaseCheck.DebugInfo,
      AOptions.DebugInfoInExe, False)];
  end;
  Option(TAtlasReleaseIssue.StackFrames, TAtlasReleaseCheck.StackFrames, AOptions.StackFrames, False);
  Option(TAtlasReleaseIssue.Assertions, TAtlasReleaseCheck.Assertions, AOptions.Assertions, True);
  Option(TAtlasReleaseIssue.RangeChecks, TAtlasReleaseCheck.RangeChecks, AOptions.RangeChecks, False);
  Option(TAtlasReleaseIssue.OverflowChecks, TAtlasReleaseCheck.OverflowChecks, AOptions.OverflowChecks, False);
  if Enabled(TAtlasReleaseCheck.MemoryLeaks) and not AOptions.IsPackage and (AOptions.Source <> '') then
  begin
    CheckLeaks;
  end;
  if Enabled(TAtlasReleaseCheck.VersionInfo) then
  begin
    CheckVersion;
  end;
  if Enabled(TAtlasReleaseCheck.OutputFolder) and not AOptions.IsPackage and AOptions.HasDebugConfiguration and
    not SameText(AOptions.Configuration, TAtlasReleaseOptions.cDebugConfiguration) then
  begin
    CheckOutput;
  end;
  Result := mFindings;
end;

class function TAtlasReleaseGuard.FindingsKey(const AOptions: TAtlasReleaseOptions;
  const AFindings: TAtlasReleaseFindings): string;
var
  mItem: TAtlasReleaseFinding;
begin
  Result := AnsiUpperCase(AOptions.Project) + '|' + UpperCase(AOptions.Configuration) + '|' +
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
    if SameText(FPending[Result].Options.Project, AFileName) then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

/// <summary>Ausgang der Prüfung. Mit build.gate = block lässt eine Erlaubnis den Build durch (#2639); ohne
/// build.gateOverride lässt derselbe Befund kurz nach dem Abbruch den zweiten Versuch durch (bewusst übergangen).
/// </summary>
function TAtlasReleaseGuardParticipant.OutcomeOf(const AProject: TAtlasCompileProject;
  const ASettings: TAtlasReleaseSettings; const AOptions: TAtlasReleaseOptions;
  const AFindings: TAtlasReleaseFindings): TAtlasReleaseOutcome;
var
  mKey: string;
begin
  if Length(AFindings) = 0 then
  begin
    Exit(TAtlasReleaseOutcome.Passed);
  end;
  if ASettings.Gate <> TAtlasBuildGate.Block then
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
  mKey := TAtlasReleaseGuard.FindingsKey(AOptions, AFindings);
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
