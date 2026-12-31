/// <summary>Teilnehmer des Release-Build-Wächters (#533) an den Compile-Ereignissen.</summary>
/// <remarks>Prüft vor dem Build einer Release-Konfiguration die Optionen und merkt nach dem Erfolg die Version. Die
/// Prüfungen liegen in Atlas.IDE.BuildPipeline.Pipeline.Internals.ReleaseGuard; Optionen, Meldung und Einstellungen
/// reicht die Shell herein. Nur im Hauptthread.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Adapters.ReleaseGuard;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.GateBranches,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.Internals.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.Internals.ReleaseGuard;

type
  /// <summary>Teilnehmer an den Compile-Ereignissen (#527): prüft vor dem Build und merkt nach dem Erfolg die
  /// Version.</summary>
  TAtlasReleaseGuardParticipant = class(TAtlasCompileParticipant)
  private type
    TPending = record
      Options: TAtlasReleaseOptions;
      Version: string;
    end;
  private
    FSettings: TAtlasReleaseConfigFunc;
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
    /// <summary>Einmal übersteuern (#2639): Erlaubnisse (geteilt), Empfänger und vorgemerkte Frage.</summary>
    FGrants: IAtlasGateOverrideGrants;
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
    constructor Create(const ASettings: TAtlasReleaseConfigFunc; const ARead: TAtlasReleaseReadFunc;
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

{ TAtlasReleaseGuardParticipant }

constructor TAtlasReleaseGuardParticipant.Create(const ASettings: TAtlasReleaseConfigFunc;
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
  // Auch vor einem Build, den der Wächter nicht prüft: Dessen Ende gehört nicht zum Release-Build davor.
  DropPending(AProject.FileName);
  mSettings := TAtlasReleaseSettings.From(FSettings(AProject));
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
  DropPending(AProject.FileName);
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
  mSettings := TAtlasReleaseSettings.From(FSettings(AProject));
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
