/// <summary>Teilnehmer der Prüfung von SDK und Bereitstellung (#2659) an den Compile-Ereignissen.</summary>
/// <remarks>Ein Teilnehmer je Schritt: prüft vor dem Bauen bzw. die Dateien neben der EXE danach. Die Entscheidungen
/// liegen in Atlas.IDE.BuildPipeline.Pipeline.Internals.Delivery; Angaben, Meldung und Einstellungen reicht die Shell
/// herein.
/// - Wie der Release-Wächter (#533): Mit block bricht ein Befund den Build ab; einmal übersteuern (#2639) über
///   Erlaubnis (Grants) und Frage nach dem Abbruch (OnBlocked, Quelle Delivery), ohne build.gateOverride läuft ein
///   zweiter Build mit denselben Befunden binnen 10 s (TAtlasGateRepeat). Aufträge ohne Benutzer werden blockiert, ohne
///   dass gefragt wird.
/// - Läuft nie für Hintergrundprüfungen (#548), Syntaxprüfung und Clean.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Adapters.Delivery;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.GateBranches,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Delivery,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.Internals.Delivery,
  Atlas.IDE.BuildPipeline.Pipeline.Internals.GateOverride;

type
  /// <summary>Teilnehmer an den Compile-Ereignissen (#527) für einen der beiden Schritte.</summary>
  TAtlasDeliveryParticipant = class(TAtlasCompileParticipant)
  private
    FPart: TAtlasDeliveryPart;
    FSettings: TAtlasDeliveryConfigFunc;
    FRead: TAtlasDeliveryReadFunc;
    FReport: TAtlasDeliveryReportFunc;
    FExists: TAtlasDeliveryExistsFunc;
    FClock: TAtlasClockFunc;
    FStep: TAtlasDeliveryStepFunc;
    FAddStep: TAtlasDeliveryAddStepProc;
    /// <summary>Ergebnis des letzten Laufs und ob er den Schritt betraf (#2302).</summary>
    FInfo: TAtlasDeliveryRunInfo;
    FInfoApplies: Boolean;
    FInfoLevel: TAtlasGateLevel;
    FRepeat: TAtlasGateRepeat;
    FGrants: IAtlasGateOverrideGrants;
    FOnBlocked: TAtlasGateOverrideAskProc;
    FTicket: TAtlasGateOverrideTicket;
    function OutcomeOf(const AProject: TAtlasCompileProject; const ASettings: TAtlasDeliverySettings;
      const AInput: TAtlasDeliveryInput; const AFindings: TAtlasDeliveryFindings): TAtlasDeliveryOutcome;
    /// <summary>Erlaubnis zum einmaligen Übersteuern für AProject zurücknehmen (nach Abbruch oder Ende des
    /// Builds).</summary>
    procedure Revoke(const AProject: TAtlasCompileProject);
    procedure CheckAfterBuild(const AProject: TAtlasCompileProject);
  public
    /// <summary>AExists und AClock nil = Dateisystem bzw. Uhr des Systems.</summary>
    constructor Create(APart: TAtlasDeliveryPart; const ASettings: TAtlasDeliveryConfigFunc;
      const ARead: TAtlasDeliveryReadFunc; const AReport: TAtlasDeliveryReportFunc;
      const AExists: TAtlasDeliveryExistsFunc; const AClock: TAtlasClockFunc);
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean; override;
    procedure CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string); override;
    procedure ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean; ADurationMs: Int64);
      override;
    function StepReport(const AProject: TAtlasCompileProject; ARan: Boolean; out AStep: TAtlasBuildStep): Boolean;
      override;
    /// <summary>Wer den Schritt der Schrittübersicht baut (Texte, Hosting); ohne ihn meldet der Teilnehmer keinen.
    /// </summary>
    property OnStep: TAtlasDeliveryStepFunc read FStep write FStep;
    /// <summary>Wer den Schritt nach dem Bauen an den Ablauf hängt (Windows); ohne ihn bleibt es bei der Meldung.
    /// </summary>
    property OnAddStep: TAtlasDeliveryAddStepProc read FAddStep write FAddStep;
    /// <summary>Erlaubnisse zum einmaligen Übersteuern (#2639); von allen Teilnehmern geteilt. Ohne sie gibt es keine.
    /// </summary>
    property Grants: IAtlasGateOverrideGrants read FGrants write FGrants;
    /// <summary>Wer die Frage „Build blockiert“ stellt, sobald die IDE den Abbruch gemeldet hat (#2639).</summary>
    property OnBlocked: TAtlasGateOverrideAskProc read FOnBlocked write FOnBlocked;
  end;

implementation

uses
  Atlas.Plugin.Build.PipelineSettings;

{ TAtlasDeliveryParticipant }

constructor TAtlasDeliveryParticipant.Create(APart: TAtlasDeliveryPart; const ASettings: TAtlasDeliveryConfigFunc;
  const ARead: TAtlasDeliveryReadFunc; const AReport: TAtlasDeliveryReportFunc;
  const AExists: TAtlasDeliveryExistsFunc; const AClock: TAtlasClockFunc);
begin
  inherited Create;
  FPart := APart;
  FSettings := ASettings;
  FRead := ARead;
  FReport := AReport;
  FExists := AExists;
  FClock := AClock;
  if not Assigned(FExists) then
  begin
    FExists := TAtlasDelivery.FilesOnDisk();
  end;
end;

function TAtlasDeliveryParticipant.CancelCompile(const AProject: TAtlasCompileProject;
  out AReason: string): Boolean;
var
  mSettings: TAtlasDeliverySettings;
  mInput: TAtlasDeliveryInput;
  mFindings: TAtlasDeliveryFindings;
  mAsking: Boolean;
begin
  AReason := '';
  Result := False;
  FInfo := Default(TAtlasDeliveryRunInfo);
  FInfoApplies := False;
  mSettings := TAtlasDeliverySettings.From(FPart, FSettings(AProject));
  FInfoLevel := mSettings.Level;
  if not TAtlasDelivery.Applies(mSettings, AProject) or not TAtlasDelivery.RunsBefore(AProject.Platform) or
    not FRead(AProject, FPart, mInput) then
  begin
    Exit;
  end;
  FInfoApplies := True;
  mFindings := TAtlasDelivery.Evaluate(FPart, mInput, FExists);
  FInfo.Part := FPart;
  FInfo.Platform := mInput.Platform;
  FInfo.Findings := mFindings;
  FInfo.Outcome := OutcomeOf(AProject, mSettings, mInput, mFindings);
  mAsking := TAtlasGateOverride.Offered(mSettings.OverrideOffered, AProject);
  AReason := FReport(AProject, FInfo, mSettings.Level, mAsking);
  if FInfo.Outcome <> TAtlasDeliveryOutcome.Blocked then
  begin
    Exit;
  end;
  if mAsking then
  begin
    FTicket.Put(TAtlasGateOverride.Ask(TAtlasGateOverrideSource.Delivery, AProject, Length(mFindings),
      TAtlasGateOverride.KindsOfDelivery(mFindings)));
  end;
  Result := True;
end;

procedure TAtlasDeliveryParticipant.CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string);
begin
  // Abgebrochen (von uns oder einem anderen Teilnehmer): eine Erlaubnis zum einmaligen Übersteuern gilt nicht mehr.
  Revoke(AProject);
  // Erst jetzt fragen: Die IDE hat den Abbruch hinter sich, im Compile-Ereignis darf kein Dialog stehen.
  FTicket.Deliver(AProject, FOnBlocked);
end;

procedure TAtlasDeliveryParticipant.ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
  ADurationMs: Int64);
begin
  Revoke(AProject);
  if ASucceeded and TAtlasDelivery.RunsAfter(FPart, AProject.Platform) then
  begin
    CheckAfterBuild(AProject);
  end;
end;

function TAtlasDeliveryParticipant.StepReport(const AProject: TAtlasCompileProject; ARan: Boolean;
  out AStep: TAtlasBuildStep): Boolean;
var
  mSettings: TAtlasDeliverySettings;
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
  mSettings := TAtlasDeliverySettings.From(FPart, FSettings(AProject));
  Result := TAtlasDelivery.Applies(mSettings, AProject) and TAtlasDelivery.RunsBefore(AProject.Platform);
  if Result then
  begin
    AStep := FStep(Default(TAtlasDeliveryRunInfo), mSettings.Level, False);
  end;
end;

procedure TAtlasDeliveryParticipant.Revoke(const AProject: TAtlasCompileProject);
begin
  if FGrants <> nil then
  begin
    FGrants.Revoke(AProject.FileName);
  end;
end;

/// <summary>Ausgang der Prüfung. Mit Stufe block lässt eine Erlaubnis den Build durch (#2639); ohne build.gateOverride
/// lässt derselbe Befund kurz nach dem Abbruch den zweiten Versuch durch (bewusst übergangen).</summary>
function TAtlasDeliveryParticipant.OutcomeOf(const AProject: TAtlasCompileProject;
  const ASettings: TAtlasDeliverySettings; const AInput: TAtlasDeliveryInput;
  const AFindings: TAtlasDeliveryFindings): TAtlasDeliveryOutcome;
begin
  if Length(AFindings) = 0 then
  begin
    Exit(TAtlasDeliveryOutcome.Passed);
  end;
  if ASettings.Gate <> TAtlasBuildGate.Block then
  begin
    Exit(TAtlasDeliveryOutcome.Reported);
  end;
  if (FGrants <> nil) and FGrants.Active(AProject.FileName) then
  begin
    Exit(TAtlasDeliveryOutcome.Overridden);
  end;
  Result := TAtlasDeliveryOutcome.Blocked;
  if not ASettings.OverrideOffered and
    FRepeat.Passes(TAtlasDelivery.FindingsKey(FPart, AInput, AFindings), TAtlasClocks.Millis(FClock)) then
  begin
    Result := TAtlasDeliveryOutcome.Overridden;
  end;
end;

/// <summary>Windows nach dem Bauen: Dateien neben der EXE prüfen, melden und den Schritt anhängen. Es gibt nichts mehr
/// abzubrechen; auch die Stufe block meldet nur.</summary>
procedure TAtlasDeliveryParticipant.CheckAfterBuild(const AProject: TAtlasCompileProject);
var
  mSettings: TAtlasDeliverySettings;
  mInput: TAtlasDeliveryInput;
  mInfo: TAtlasDeliveryRunInfo;
begin
  mSettings := TAtlasDeliverySettings.From(FPart, FSettings(AProject));
  if not TAtlasDelivery.Applies(mSettings, AProject) or not FRead(AProject, FPart, mInput) then
  begin
    Exit;
  end;
  mInfo := Default(TAtlasDeliveryRunInfo);
  mInfo.Part := FPart;
  mInfo.Platform := mInput.Platform;
  mInfo.Findings := TAtlasDelivery.Evaluate(FPart, mInput, FExists);
  if Length(mInfo.Findings) > 0 then
  begin
    mInfo.Outcome := TAtlasDeliveryOutcome.Reported;
    FReport(AProject, mInfo, mSettings.Level, False);
  end;
  if Assigned(FStep) and Assigned(FAddStep) then
  begin
    FAddStep(AProject, FStep(mInfo, mSettings.Level, True));
  end;
end;

end.
