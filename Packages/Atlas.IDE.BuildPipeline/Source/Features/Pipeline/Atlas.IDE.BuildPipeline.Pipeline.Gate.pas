/// <summary>Prüfung vor dem Kompilieren: prüft die seit dem letzten erfolgreichen Compile geänderten Units, ohne VCL
/// und Open Tools API.</summary>
/// <remarks>
/// Prüfung vor dem Kompilieren (#529), ohne VCL und Open Tools API: Vor jedem make bzw. build, den der Benutzer
/// startet, prüft Atlas die Units, die sich seit dem letzten erfolgreichen Compile des Projekts geändert haben, auf
/// Syntaxfehler und Regeltreffer mit Schweregrad Fehler. Die IDE-Schicht liefert die Units mit ihrem Stand, prüft eine
/// Unit über den Server (mit den Puffern der IDE, auch ungespeichert) und meldet im Meldungsfenster; hier liegen die
/// Entscheidungen, testbar ohne IDE.
///
/// - Nicht geprüft: build.gate = off, Code Insight (fragt die Ereignisse gar nicht), Hintergrundprüfung (#548),
///   Aufträge (KI-Assistenten #261, „Öffnen und bauen“ #764), Syntaxprüfung, Clean und Link.
/// - Geändert ist eine Unit, deren Stand sich seit dem letzten erfolgreichen Compile geändert hat. Ohne gemerkten Stand
///   (erster Compile der Sitzung) zählt die Änderungszeit: neuer als die Ausgabedatei des Projekts; ohne Ausgabedatei
///   ist jede Unit geändert. Den Stand jedes Compiles merkt der Teilnehmer vor und übernimmt ihn erst, wenn der Compile
///   gelingt.
/// - Nur Fehler zählen: Schweregrad Fehler, nicht aus dem letzten Compilerlauf (source "dcc", der ist vom vorigen Build
///   und gleich überholt). Ein Regeltreffer mit Schweregrad Warnung blockiert nie.
/// - warn meldet und lässt den Compile laufen, block bricht ab. Ein zweiter Compile mit denselben Treffern und
///   unveränderten Units binnen cOverrideMs läuft trotzdem (bewusst übergehen, wie beim Release-Wächter #533).
/// - Zeitlimit build.gateTimeoutMs für die ganze Prüfung: Jede Unit bekommt nur die verbleibende Zeit; reicht sie
///   nicht, läuft der Compile ungehindert, und Atlas meldet das einmal je Sitzung.
/// - Stufe je Branch (#2634): Die Shell ermittelt die Stufe für den Branch der Arbeitskopie (build.gateByBranch,
///   Atlas.Plugin.Build.GateBranches) und reicht sie in den Einstellungen mit (Level); Prüfung und Release-Wächter
///   nutzen dieselbe. Der Bericht nennt den Branch.
/// - Einmal übersteuern (#2639, Atlas.IDE.BuildPipeline.Pipeline.GateOverride): Mit build.gateOverride gibt es das
///   stille Übergehen nicht mehr. Blockiert die Prüfung einen Build des Benutzers, merkt der Teilnehmer die Frage vor
///   und stellt sie über OnBlocked, nachdem die IDE den Abbruch gemeldet hat. Eine Erlaubnis (Grants) lässt den
///   nächsten Build des Projekts mit dem Ausgang Overridden laufen; sie endet mit diesem Build.
/// - Fehlende Begleitänderungen (#3921, build.gateCoChange, Atlas.IDE.BuildPipeline.Pipeline.CoChange): nach den Units
///   mit der Restzeit des Zeitlimits, auch wenn keine Unit geändert ist (Begleitänderungen betreffen auch Doku und
///   Projektdateien). Schweregrad Fehler zählt wie jeder andere Fehler, alles andere ist nur eine Meldung.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Gate;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.Plugin.Build.GateBranches,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Gate,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.CoChange,
  Atlas.IDE.BuildPipeline.Pipeline.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.ReleaseGuard;

type
  /// <summary>Einstellungen der Prüfung, aus den Plugin-Einstellungen zusammengesetzt.</summary>
  TAtlasGateSettings = record
    Gate: TAtlasBuildGate;
    /// <summary>build.gateTimeoutMs: Zeitlimit der ganzen Prüfung.</summary>
    TimeoutMs: Integer;
    /// <summary>Woher die Stufe kommt: build.gate oder die Zuordnung nach Branch (#2634).</summary>
    Level: TAtlasGateLevel;
    /// <summary>build.gateOverride (#2639): Ein blockierter Build wird nach dem Abbruch zur Frage, das stille
    /// Übergehen entfällt.</summary>
    OverrideOffered: Boolean;
    /// <summary>build.gateCoChange (#3921): auch fehlende Begleitänderungen prüfen.</summary>
    CoChange: Boolean;
    /// <summary>Einstellungen aus build.gate (Text) und dem Zeitlimit ATimeoutMs (auf den erlaubten Bereich begrenzt);
    /// Stufe ohne Branch-Zuordnung.</summary>
    class function Create(const AGate: string; ATimeoutMs: Integer): TAtlasGateSettings; static;
    /// <summary>Dieselben Einstellungen mit der Stufe ALevel (Branch-Zuordnung); Zeitlimit bleibt.</summary>
    function WithLevel(const ALevel: TAtlasGateLevel): TAtlasGateSettings;
    /// <summary>Dieselben Einstellungen mit build.gateOverride = AOffered.</summary>
    function WithOverride(AOffered: Boolean): TAtlasGateSettings;
    /// <summary>Dieselben Einstellungen mit build.gateCoChange = AChecked.</summary>
    function WithCoChange(AChecked: Boolean): TAtlasGateSettings;
  end;

  /// <summary>Units eines Projekts zum Zeitpunkt des Compiles; AOutputTime = Änderungszeit der Ausgabedatei, 0 ohne.
  /// False, wenn das Projekt nicht lesbar ist (dann keine Prüfung).</summary>
  TAtlasGateUnitsFunc = reference to function(const AProject: TAtlasCompileProject; out AUnits: TAtlasGateUnits;
    out AOutputTime: TDateTime): Boolean;
  /// <summary>Befunde einer Unit, höchstens ATimeoutMs lang; False = Zeitlimit überschritten oder Server nicht
  /// erreichbar (dann gilt die Unit als nicht geprüft).</summary>
  TAtlasGateCheckFunc = reference to function(const AFileName: string; ATimeoutMs: Integer;
    out AProblems: TArray<TAtlasProblem>): Boolean;

  /// <summary>Meldet das Ergebnis im Meldungsfenster; liefert bei Blocked den Grund für den Abbruch.
  /// ACheckedUnits = Zahl der geprüften Units, ANotifyTimeout = Zeitlimit zum ersten Mal in dieser Sitzung,
  /// ALevel = geltende Stufe und ihre Herkunft (Branch), AAsking = Atlas fragt nach dem Abbruch (#2639), die Meldung
  /// nennt dann nicht das Übergehen binnen 10 s.</summary>
  TAtlasGateReportFunc = reference to function(const AProject: TAtlasCompileProject;
    const AFindings: TAtlasGateFindings; ACheckedUnits: Integer; AOutcome: TAtlasGateOutcome;
    ANotifyTimeout: Boolean; const ALevel: TAtlasGateLevel; AAsking: Boolean): string;
  /// <summary>Einstellungen für AProject: Die Stufe hängt vom Branch seiner Arbeitskopie ab (#2634).</summary>
  TAtlasGateSettingsFunc = reference to function(const AProject: TAtlasCompileProject): TAtlasGateSettings;
  /// <summary>Schritt der Prüfung für die Schrittübersicht (#2302): AInfo = Ergebnis des Laufs, ARan = False, wenn
  /// ein Teilnehmer davor abgebrochen hat (dann nur Name und Stufe).</summary>
  TAtlasGateStepFunc = reference to function(const AInfo: TAtlasGateRunInfo; const ALevel: TAtlasGateLevel;
    ARan: Boolean): TAtlasBuildStep;

  TAtlasBuildGateCheck = class
  public const
    /// <summary>Zweiter Compile mit denselben Treffern in dieser Zeit läuft trotz block.</summary>
    cOverrideMs = TAtlasReleaseGuard.cOverrideMs;
    cMinTimeoutMs = TAtlasBuildPipelineSettings.cGateMinTimeoutMs;
    cMaxTimeoutMs = TAtlasBuildPipelineSettings.cGateMaxTimeoutMs;
  public
    /// <summary>Prüft Atlas diesen Lauf? Gate nicht off, make oder build, vom Benutzer, keine Hintergrundprüfung.
    /// </summary>
    class function Applies(const ASettings: TAtlasGateSettings; const AProject: TAtlasCompileProject): Boolean;
      static;
    /// <summary>Geänderte Units: Stand anders als in ARemembered; ohne gemerkten Stand neuer als AOutputTime (0 =
    /// keine Ausgabedatei: alle).</summary>
    class function Changed(const AUnits: TAtlasGateUnits; const ARemembered: TDictionary<string, string>;
      AOutputTime: TDateTime): TArray<string>; static;
    /// <summary>Zählt AProblem? Schweregrad Fehler und nicht aus dem letzten Compilerlauf.</summary>
    class function Counts(const AProblem: TAtlasProblem): Boolean; static;
    /// <summary>Schlüssel für „bewusst übergehen“: Projekt, Stände der geprüften Units und Treffer.</summary>
    class function Key(const AProject: string; const AStamps: TArray<string>;
      const AFindings: TAtlasGateFindings): string; static;
  end;

  /// <summary>Teilnehmer an den Compile-Ereignissen (#527): prüft vor dem Compile und merkt nach dem Erfolg die
  /// Stände der Units.</summary>
  TAtlasBuildGateParticipant = class(TAtlasCompileParticipant)
  private type
    TPending = record
      Project: string;
      Units: TAtlasGateUnits;
    end;
    /// <summary>Ergebnis der Prüfung der geänderten Units vor einem Compile.</summary>
    TGateRun = record
      Findings: TAtlasGateFindings;
      Stamps: TArray<string>;
      Checked: Integer;
      TimedOut: Boolean;
      NotifyTimeout: Boolean;
      Outcome: TAtlasGateOutcome;
      /// <summary>Beginn der Prüfung nach der Uhr des Teilnehmers (ms).</summary>
      StartedAt: Int64;
      /// <summary>Begleitänderungen, die nur gemeldet werden, und ob ihre Prüfung ausfiel (#3921).</summary>
      CoChange: TAtlasGateCoChangeInfo;
    end;
  private
    FSettings: TAtlasGateSettingsFunc;
    FUnits: TAtlasGateUnitsFunc;
    FCheck: TAtlasGateCheckFunc;
    FReport: TAtlasGateReportFunc;
    FClock: TAtlasClockFunc;
    FStep: TAtlasGateStepFunc;
    /// <summary>Ergebnis des letzten Laufs und ob er Atlas' Prüfung betraf (#2302).</summary>
    FInfo: TAtlasGateRunInfo;
    FInfoApplies: Boolean;
    FInfoLevel: TAtlasGateLevel;
    // Stände des letzten erfolgreichen Compiles: Projekt (groß) -> (Datei (groß) -> Stand).
    FRemembered: TObjectDictionary<string, TDictionary<string, string>>;
    FPending: TList<TPending>;
    FBlockedKey: string;
    FBlockedAt: Int64;
    FTimeoutNotified: Boolean;
    /// <summary>Einmal übersteuern (#2639): Erlaubnisse (nicht im Besitz), Empfänger und vorgemerkte Frage.</summary>
    FGrants: TAtlasGateOverrideGrants;
    FOnBlocked: TAtlasGateOverrideAskProc;
    FTicket: TAtlasGateOverrideTicket;
    /// <summary>Prüfung der Begleitänderungen (#3921), im Besitz; nil = keine.</summary>
    FCoChange: TAtlasGateCoChange;
    /// <summary>Prüfung der Begleitänderungen setzen; die bisherige wird freigegeben.</summary>
    procedure SetCoChange(AValue: TAtlasGateCoChange);
    /// <summary>Jetzt in Millisekunden nach der Uhr des Teilnehmers (in Tests ersetzbar).</summary>
    function Now_: Int64;
    /// <summary>Index des vorgemerkten Stands zum Projekt AFileName; -1 ohne.</summary>
    function PendingIndex(const AFileName: string): Integer;
    /// <summary>Stände der Units des letzten erfolgreichen Compiles von AProject (Datei groß geschrieben); nil
    /// ohne.</summary>
    function RememberedOf(const AProject: string): TDictionary<string, string>;
    procedure RememberPending(const AFileName: string; const AUnits: TAtlasGateUnits);
    /// <summary>Prüft die Units AChanged nacheinander im Zeitlimit; ein überschrittenes Limit beendet die Prüfung mit
    /// TimedOut.</summary>
    function RunChecks(const ASettings: TAtlasGateSettings; const AChanged: TArray<string>;
      const AUnits: TAtlasGateUnits): TGateRun;
    /// <summary>Fehlende Begleitänderungen in der Restzeit des Zeitlimits dazunehmen (#3921); nach überschrittenem
    /// Zeitlimit nicht.</summary>
    procedure RunCoChange(const AProject: TAtlasCompileProject; const ASettings: TAtlasGateSettings;
      var ARun: TGateRun);
    function BlockOutcome(const AProject: TAtlasCompileProject; const ASettings: TAtlasGateSettings;
      const AKey: string): TAtlasGateOutcome;
    function Decide(const AProject: TAtlasCompileProject; const ASettings: TAtlasGateSettings;
      var ARun: TGateRun): Boolean;
    /// <summary>Ergebnis des Laufs ARun für die Schrittübersicht merken (Ergebnis, Befunde, Zahl der geprüften
    /// Units).</summary>
    procedure NoteRun(const ARun: TGateRun);
    procedure PutQuestion(const AProject: TAtlasCompileProject; const ASettings: TAtlasGateSettings;
      const ARun: TGateRun);
  public
    /// <summary>AClock nil = Uhr des Systems (ms).</summary>
    constructor Create(const ASettings: TAtlasGateSettingsFunc; const AUnits: TAtlasGateUnitsFunc;
      const ACheck: TAtlasGateCheckFunc; const AReport: TAtlasGateReportFunc; const AClock: TAtlasClockFunc);
    destructor Destroy; override;
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean; override;
    procedure CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string); override;
    procedure ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean; ADurationMs: Int64);
      override;
    function StepReport(const AProject: TAtlasCompileProject; ARan: Boolean; out AStep: TAtlasBuildStep): Boolean;
      override;
    /// <summary>Wer den Schritt der Schrittübersicht baut (Texte, Hosting); ohne ihn meldet die Prüfung keinen.
    /// </summary>
    property OnStep: TAtlasGateStepFunc read FStep write FStep;
    /// <summary>Erlaubnisse zum einmaligen Übersteuern (#2639); gehören dem Aufrufer. Ohne sie gibt es keine.
    /// </summary>
    property Grants: TAtlasGateOverrideGrants read FGrants write FGrants;
    /// <summary>Wer die Frage „Build blockiert“ stellt, sobald die IDE den Abbruch gemeldet hat (#2639); ohne ihn
    /// bleibt es beim Abbruch.</summary>
    property OnBlocked: TAtlasGateOverrideAskProc read FOnBlocked write FOnBlocked;
    /// <summary>Prüfung der Begleitänderungen (#3921); gehört dem Teilnehmer. Ohne sie prüft er nur die Units.
    /// </summary>
    property CoChange: TAtlasGateCoChange read FCoChange write SetCoChange;
  end;

implementation

uses
  System.Math,
  Atlas.Text.PathKeys;

{ TAtlasGateSettings }

class function TAtlasGateSettings.Create(const AGate: string; ATimeoutMs: Integer): TAtlasGateSettings;
begin
  Result := Default(TAtlasGateSettings);
  Result.Gate := TAtlasBuildPipelineSettings.GateOf(AGate);
  Result.TimeoutMs := EnsureRange(ATimeoutMs, TAtlasBuildGateCheck.cMinTimeoutMs, TAtlasBuildGateCheck.cMaxTimeoutMs);
  Result.Level := TAtlasGateBranches.Resolve(nil, '', Result.Gate);
end;

function TAtlasGateSettings.WithLevel(const ALevel: TAtlasGateLevel): TAtlasGateSettings;
begin
  Result := Self;
  Result.Gate := ALevel.Gate;
  Result.Level := ALevel;
end;

function TAtlasGateSettings.WithOverride(AOffered: Boolean): TAtlasGateSettings;
begin
  Result := Self;
  Result.OverrideOffered := AOffered;
end;

function TAtlasGateSettings.WithCoChange(AChecked: Boolean): TAtlasGateSettings;
begin
  Result := Self;
  Result.CoChange := AChecked;
end;

{ TAtlasBuildGateCheck }

class function TAtlasBuildGateCheck.Applies(const ASettings: TAtlasGateSettings;
  const AProject: TAtlasCompileProject): Boolean;
begin
  Result := (ASettings.Gate <> TAtlasBuildGate.Off) and (AProject.Kind in [TAtlasCompileKind.Make,
    TAtlasCompileKind.Build]) and not AProject.Background and (AProject.RequestedBy = '');
end;

class function TAtlasBuildGateCheck.Changed(const AUnits: TAtlasGateUnits;
  const ARemembered: TDictionary<string, string>; AOutputTime: TDateTime): TArray<string>;
var
  mItem: TAtlasGateUnit;
  mStamp: string;
begin
  Result := nil;
  for mItem in AUnits do
  begin
    if mItem.FileName = '' then
    begin
      Continue;
    end;
    if (ARemembered <> nil) and ARemembered.TryGetValue(TPathKeys.KeyOf(mItem.FileName), mStamp) then
    begin
      if mStamp <> mItem.Stamp then
      begin
        Result := Result + [mItem.FileName];
      end;
    end
    else if (AOutputTime = 0) or (mItem.ModifiedAt = 0) or (mItem.ModifiedAt > AOutputTime) then
    begin
      Result := Result + [mItem.FileName];
    end;
  end;
end;

class function TAtlasBuildGateCheck.Counts(const AProblem: TAtlasProblem): Boolean;
begin
  Result := (AProblem.Severity = TAtlasProblemSeverity.Error) and not AProblem.Unnecessary and
    not SameText(AProblem.Source, TAtlasProblem.cCompilerSource);
end;

class function TAtlasBuildGateCheck.Key(const AProject: string; const AStamps: TArray<string>;
  const AFindings: TAtlasGateFindings): string;
var
  mParts: TArray<string>;
  mFinding: TAtlasGateFinding;
begin
  mParts := nil;
  for mFinding in AFindings do
  begin
    mParts := mParts + [Format('%s:%d:%d:%s', [TPathKeys.KeyOf(mFinding.FileName), mFinding.Problem.StartLine,
      mFinding.Problem.StartCharacter, mFinding.Problem.Code])];
  end;
  TArray.Sort<string>(mParts);
  Result := TPathKeys.KeyOf(AProject) + '|' + string.Join(';', AStamps) + '|' + string.Join(';', mParts);
end;

{ TAtlasBuildGateParticipant }

constructor TAtlasBuildGateParticipant.Create(const ASettings: TAtlasGateSettingsFunc;
  const AUnits: TAtlasGateUnitsFunc; const ACheck: TAtlasGateCheckFunc; const AReport: TAtlasGateReportFunc;
  const AClock: TAtlasClockFunc);
begin
  inherited Create;
  FSettings := ASettings;
  FUnits := AUnits;
  FCheck := ACheck;
  FReport := AReport;
  FClock := AClock;
  FRemembered := TObjectDictionary<string, TDictionary<string, string>>.Create([doOwnsValues]);
  FPending := TList<TPending>.Create;
end;

destructor TAtlasBuildGateParticipant.Destroy;
begin
  FCoChange.Free;
  FPending.Free;
  FRemembered.Free;
  inherited;
end;

procedure TAtlasBuildGateParticipant.SetCoChange(AValue: TAtlasGateCoChange);
begin
  if AValue <> FCoChange then
  begin
    FCoChange.Free;
    FCoChange := AValue;
  end;
end;

function TAtlasBuildGateParticipant.CancelCompile(const AProject: TAtlasCompileProject;
  out AReason: string): Boolean;
var
  mSettings: TAtlasGateSettings;
  mUnits: TAtlasGateUnits;
  mOutputTime: TDateTime;
  mChanged: TArray<string>;
  mRun: TGateRun;
  mReason: string;
  mReported: Boolean;
begin
  AReason := '';
  Result := False;
  FInfo := Default(TAtlasGateRunInfo);
  mSettings := FSettings(AProject);
  FInfoLevel := mSettings.Level;
  FInfoApplies := TAtlasBuildGateCheck.Applies(mSettings, AProject);
  if not FInfoApplies or not FUnits(AProject, mUnits, mOutputTime) then
  begin
    Exit;
  end;
  RememberPending(AProject.FileName, mUnits);
  mChanged := TAtlasBuildGateCheck.Changed(mUnits, RememberedOf(AProject.FileName), mOutputTime);
  mRun := RunChecks(mSettings, mChanged, mUnits);
  RunCoChange(AProject, mSettings, mRun);
  mReported := Decide(AProject, mSettings, mRun);
  NoteRun(mRun);
  if not mReported then
  begin
    Exit;
  end;
  mReason := FReport(AProject, mRun.Findings, mRun.Checked, mRun.Outcome, mRun.NotifyTimeout, mSettings.Level,
    TAtlasGateOverride.Offered(mSettings.OverrideOffered, AProject));
  if mRun.Outcome = TAtlasGateOutcome.Blocked then
  begin
    PutQuestion(AProject, mSettings, mRun);
    AReason := mReason;
    Result := True;
  end;
end;

/// <summary>Die Frage „Build blockiert“ vormerken, wenn Atlas sie stellen soll (#2639).</summary>
procedure TAtlasBuildGateParticipant.PutQuestion(const AProject: TAtlasCompileProject;
  const ASettings: TAtlasGateSettings; const ARun: TGateRun);
begin
  if TAtlasGateOverride.Offered(ASettings.OverrideOffered, AProject) then
  begin
    FTicket.Put(TAtlasGateOverride.Ask(TAtlasGateOverrideSource.Gate, AProject, Length(ARun.Findings),
      TAtlasGateOverride.KindsOfGate(ARun.Findings)));
  end;
end;

procedure TAtlasBuildGateParticipant.NoteRun(const ARun: TGateRun);
begin
  // Ohne geänderte Unit lief die Prüfung nur, wenn die Begleitänderungen einen Fehler ergaben.
  FInfo.Ran := (ARun.Checked > 0) or ARun.TimedOut or (Length(ARun.Findings) > 0);
  FInfo.Outcome := ARun.Outcome;
  FInfo.Findings := ARun.Findings;
  FInfo.CheckedUnits := ARun.Checked;
  FInfo.CoChange := ARun.CoChange;
end;

function TAtlasBuildGateParticipant.StepReport(const AProject: TAtlasCompileProject; ARan: Boolean;
  out AStep: TAtlasBuildStep): Boolean;
var
  mSettings: TAtlasGateSettings;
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
  Result := TAtlasBuildGateCheck.Applies(mSettings, AProject);
  if Result then
  begin
    AStep := FStep(Default(TAtlasGateRunInfo), mSettings.Level, False);
  end;
end;

procedure TAtlasBuildGateParticipant.CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string);
var
  mIndex: Integer;
begin
  // Abgebrochen (von uns oder einem anderen Teilnehmer): der vorgemerkte Stand gilt nicht, eine Erlaubnis auch
  // nicht mehr.
  mIndex := PendingIndex(AProject.FileName);
  if mIndex >= 0 then
  begin
    FPending.Delete(mIndex);
  end;
  if FGrants <> nil then
  begin
    FGrants.Revoke(AProject.FileName);
  end;
  // Erst jetzt fragen: Die IDE hat den Abbruch hinter sich, im Compile-Ereignis darf kein Dialog stehen.
  FTicket.Deliver(AProject, FOnBlocked);
end;

procedure TAtlasBuildGateParticipant.ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
  ADurationMs: Int64);
var
  mIndex: Integer;
  mPending: TPending;
  mStamps: TDictionary<string, string>;
  mItem: TAtlasGateUnit;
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
  if not ASucceeded then
  begin
    Exit;
  end;
  mStamps := TDictionary<string, string>.Create;
  for mItem in mPending.Units do
  begin
    if mItem.FileName <> '' then
    begin
      mStamps.AddOrSetValue(TPathKeys.KeyOf(mItem.FileName), mItem.Stamp);
    end;
  end;
  FRemembered.AddOrSetValue(TPathKeys.KeyOf(mPending.Project), mStamps);
end;

function TAtlasBuildGateParticipant.Now_: Int64;
begin
  Result := TAtlasClocks.Millis(FClock);
end;

/// <summary>Stände der Unit AFileName in AUnits.</summary>
function UnitStamps(const AUnits: TAtlasGateUnits; const AFileName: string): TArray<string>;
var
  mItem: TAtlasGateUnit;
begin
  Result := nil;
  for mItem in AUnits do
  begin
    if TPathKeys.Same(mItem.FileName, AFileName) then
    begin
      Result := Result + [mItem.Stamp];
    end;
  end;
end;

/// <summary>Probleme der Unit AFileName, die für das Gate zählen.</summary>
function CountedFindings(const AFileName: string; const AProblems: TArray<TAtlasProblem>): TAtlasGateFindings;
var
  mProblem: TAtlasProblem;
  mFinding: TAtlasGateFinding;
begin
  Result := nil;
  for mProblem in AProblems do
  begin
    if TAtlasBuildGateCheck.Counts(mProblem) then
    begin
      mFinding.FileName := AFileName;
      mFinding.Problem := mProblem;
      Result := Result + [mFinding];
    end;
  end;
end;

function TAtlasBuildGateParticipant.PendingIndex(const AFileName: string): Integer;
begin
  for Result := 0 to FPending.Count - 1 do
  begin
    if TPathKeys.Same(FPending[Result].Project, AFileName) then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

function TAtlasBuildGateParticipant.RememberedOf(const AProject: string): TDictionary<string, string>;
begin
  if not FRemembered.TryGetValue(TPathKeys.KeyOf(AProject), Result) then
  begin
    Result := nil;
  end;
end;

/// <summary>Stand vormerken: Gelingt der Compile, gilt er als letzter erfolgreicher.</summary>
procedure TAtlasBuildGateParticipant.RememberPending(const AFileName: string; const AUnits: TAtlasGateUnits);
var
  mPending: TPending;
  mIndex: Integer;
begin
  mPending.Project := AFileName;
  mPending.Units := AUnits;
  mIndex := PendingIndex(AFileName);
  if mIndex >= 0 then
  begin
    FPending[mIndex] := mPending;
  end
  else
  begin
    FPending.Add(mPending);
  end;
end;

function TAtlasBuildGateParticipant.RunChecks(const ASettings: TAtlasGateSettings; const AChanged: TArray<string>;
  const AUnits: TAtlasGateUnits): TGateRun;
var
  mRemaining: Int64;
  mFileName: string;
  mProblems: TArray<TAtlasProblem>;
begin
  Result := Default(TGateRun);
  Result.StartedAt := Now_;
  for mFileName in AChanged do
  begin
    mRemaining := ASettings.TimeoutMs - (Now_ - Result.StartedAt);
    if (mRemaining <= 0) or not FCheck(mFileName, Integer(mRemaining), mProblems) or
      (Now_ - Result.StartedAt > ASettings.TimeoutMs) then
    begin
      Result.TimedOut := True;
      Break;
    end;
    Inc(Result.Checked);
    Result.Stamps := Result.Stamps + UnitStamps(AUnits, mFileName);
    Result.Findings := Result.Findings + CountedFindings(mFileName, mProblems);
  end;
end;

procedure TAtlasBuildGateParticipant.RunCoChange(const AProject: TAtlasCompileProject;
  const ASettings: TAtlasGateSettings; var ARun: TGateRun);
begin
  if (FCoChange <> nil) and ASettings.CoChange and not ARun.TimedOut then
  begin
    ARun.Findings := ARun.Findings + FCoChange.Check(AProject,
      Integer(ASettings.TimeoutMs - (Now_ - ARun.StartedAt)), ARun.CoChange);
  end;
end;

/// <summary>Ausgang bei block: Eine Erlaubnis lässt den Build durch (#2639); sonst bricht er ab. Ohne
/// build.gateOverride lässt derselbe Befund kurz nach dem Abbruch den zweiten Versuch durch (bewusst übergangen).
/// </summary>
function TAtlasBuildGateParticipant.BlockOutcome(const AProject: TAtlasCompileProject;
  const ASettings: TAtlasGateSettings; const AKey: string): TAtlasGateOutcome;
begin
  if (FGrants <> nil) and FGrants.Active(AProject.FileName) then
  begin
    Exit(TAtlasGateOutcome.Overridden);
  end;
  if not ASettings.OverrideOffered then
  begin
    if (AKey = FBlockedKey) and (Now_ - FBlockedAt <= TAtlasBuildGateCheck.cOverrideMs) then
    begin
      FBlockedKey := '';
      Exit(TAtlasGateOutcome.Overridden);
    end;
    FBlockedKey := AKey;
    FBlockedAt := Now_;
  end;
  Result := TAtlasGateOutcome.Blocked;
end;

/// <summary>Ausgang in ARun festlegen; False, wenn nichts zu melden ist.</summary>
function TAtlasBuildGateParticipant.Decide(const AProject: TAtlasCompileProject; const ASettings: TAtlasGateSettings;
  var ARun: TGateRun): Boolean;
begin
  Result := True;
  if ARun.TimedOut then
  begin
    // Zeitlimit: Der Compile läuft ungehindert; was bis dahin gefunden wurde, steht trotzdem da.
    ARun.Outcome := TAtlasGateOutcome.TimedOut;
    ARun.NotifyTimeout := not FTimeoutNotified;
    FTimeoutNotified := True;
    Result := (Length(ARun.Findings) > 0) or ARun.NotifyTimeout;
  end
  else if Length(ARun.Findings) = 0 then
  begin
    Result := False;
  end
  else if ASettings.Gate <> TAtlasBuildGate.Block then
  begin
    ARun.Outcome := TAtlasGateOutcome.Reported;
  end
  else
  begin
    ARun.Outcome := BlockOutcome(AProject, ASettings,
      TAtlasBuildGateCheck.Key(AProject.FileName, ARun.Stamps, ARun.Findings));
  end;
end;

end.
