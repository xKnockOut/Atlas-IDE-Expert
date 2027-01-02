/// <summary>Teilnehmer der Prüfung vor dem Kompilieren (#529) an den Compile-Ereignissen.</summary>
/// <remarks>Prüft vor dem Compile die geänderten Units im Zeitlimit und merkt nach dem Erfolg ihre Stände. Was geändert
/// ist, was zählt und wann geprüft wird, entscheidet Atlas.IDE.BuildPipeline.Pipeline.Internals.Gate; Units, Prüfung,
/// Meldung und Einstellungen reicht die Shell herein. Nur im Hauptthread.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Adapters.Gate;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.GateBranches,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Gate,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.Internals.CoChange,
  Atlas.IDE.BuildPipeline.Pipeline.Internals.Gate,
  Atlas.IDE.BuildPipeline.Pipeline.Internals.GateOverride;

type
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
      /// <summary>Fehlende Begleitänderungen, die als Fehler zählen; auch in Findings.</summary>
      CoChangeErrors: TAtlasGateFindings;
    end;
  private
    FSettings: TAtlasGateConfigFunc;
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
    /// <summary>Einmal übersteuern (#2639): Erlaubnisse (geteilt), Empfänger und vorgemerkte Frage.</summary>
    FGrants: IAtlasGateOverrideGrants;
    FOnBlocked: TAtlasGateOverrideAskProc;
    FTicket: TAtlasGateOverrideTicket;
    /// <summary>Prüfung der Begleitänderungen (#3921), im Besitz; nil = keine.</summary>
    FCoChange: TAtlasGateCoChange;
    /// <summary>Läuft ein Gruppenlauf, und wie viele ms gingen darin schon an die Begleitänderungen (#4320)?</summary>
    FInGroup: Boolean;
    FCoChangeSpent: Int64;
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
    /// <summary>Fehlende Begleitänderungen dazunehmen (#3921), mit dem, was von ihrem eigenen Zeitlimit für diesen Lauf
    /// übrig ist, mindestens der Restzeit der Prüfung (#4320); auch nach überschrittenem Zeitlimit der Units.</summary>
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
    constructor Create(const ASettings: TAtlasGateConfigFunc; const AUnits: TAtlasGateUnitsFunc;
      const ACheck: TAtlasGateCheckFunc; const AReport: TAtlasGateReportFunc; const AClock: TAtlasClockFunc);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure GroupStarted(AKind: TAtlasCompileKind); override;
    /// <inheritdoc/>
    procedure GroupFinished(ASucceeded: Boolean; ADurationMs: Int64); override;
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean; override;
    procedure CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string); override;
    procedure ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean; ADurationMs: Int64);
      override;
    function StepReport(const AProject: TAtlasCompileProject; ARan: Boolean; out AStep: TAtlasBuildStep): Boolean;
      override;
    /// <summary>Prüfung der Begleitänderungen (#3921) einschalten: AQuery fragt den Server, AReport bekommt die
    /// Meldungen. Ohne sie prüft der Teilnehmer nur die Units.</summary>
    procedure UseCoChange(const AQuery: TAtlasGateCoChangeFunc; const AReport: TAtlasGateCoChangeReport);
    /// <summary>Wer den Schritt der Schrittübersicht baut (Texte, Hosting); ohne ihn meldet die Prüfung keinen.
    /// </summary>
    property OnStep: TAtlasGateStepFunc read FStep write FStep;
    /// <summary>Erlaubnisse zum einmaligen Übersteuern (#2639); von allen Teilnehmern geteilt. Ohne sie gibt es keine.
    /// </summary>
    property Grants: IAtlasGateOverrideGrants read FGrants write FGrants;
    /// <summary>Wer die Frage „Build blockiert“ stellt, sobald die IDE den Abbruch gemeldet hat (#2639); ohne ihn
    /// bleibt es beim Abbruch.</summary>
    property OnBlocked: TAtlasGateOverrideAskProc read FOnBlocked write FOnBlocked;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Plugin.Build.PipelineSettings;

{ TAtlasBuildGateParticipant }

constructor TAtlasBuildGateParticipant.Create(const ASettings: TAtlasGateConfigFunc;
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

procedure TAtlasBuildGateParticipant.GroupStarted(AKind: TAtlasCompileKind);
begin
  FInGroup := True;
  FCoChangeSpent := 0;
end;

procedure TAtlasBuildGateParticipant.GroupFinished(ASucceeded: Boolean; ADurationMs: Int64);
begin
  FInGroup := False;
end;

procedure TAtlasBuildGateParticipant.UseCoChange(const AQuery: TAtlasGateCoChangeFunc;
  const AReport: TAtlasGateCoChangeReport);
begin
  FCoChange.Free;
  FCoChange := TAtlasGateCoChange.Create(AQuery, AReport);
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
  mSettings := TAtlasGateSettings.From(FSettings(AProject));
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
  mSettings := TAtlasGateSettings.From(FSettings(AProject));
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
var
  mStarted: Int64;
begin
  if (FCoChange = nil) or not ASettings.CoChange then
  begin
    Exit;
  end;
  if not FInGroup then
  begin
    FCoChangeSpent := 0;
  end;
  mStarted := Now_;
  ARun.CoChangeErrors := FCoChange.Check(AProject,
    Integer(ASettings.TimeoutMs - (mStarted - ARun.StartedAt)),
    Integer(TAtlasBuildGateCheck.cCoChangeTimeoutMs - FCoChangeSpent), ARun.CoChange);
  ARun.Findings := ARun.Findings + ARun.CoChangeErrors;
  Inc(FCoChangeSpent, Now_ - mStarted);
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
  if ARun.TimedOut and (ASettings.Gate = TAtlasBuildGate.Block) and (Length(ARun.CoChangeErrors) > 0) then
  begin
    // Nur die Units sind unvollständig geprüft, die Begleitänderungen nicht (#4320). Der Schlüssel nennt nur sie: Wie
    // weit die Units kamen, ist beim nächsten Versuch anders.
    ARun.Outcome := BlockOutcome(AProject, ASettings,
      TAtlasBuildGateCheck.Key(AProject.FileName, nil, ARun.CoChangeErrors));
  end
  else if ARun.TimedOut then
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
