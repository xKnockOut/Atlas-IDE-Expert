/// <summary>Baut ein offenes Projekt auf Auftrag über IOTAProjectBuilder (#261) und meldet Ergebnis und
/// Compilermeldungen.</summary>
/// <remarks>
/// Genutzt vom Eingang für KI-Assistenten (MCP) (Modul KI-Assistenten, MCP-Werkzeug build_project), von anderen Modulen
/// über IAtlasBuildJobs, etwa „Öffnen und bauen“ der Willkommensseite (#764), und vom Neustart nach dem Übersteuern
/// (#2639).
/// - Abgelehnt wird mit Grund, wenn der Debugger läuft, schon ein Build oder die Compilerprüfung (#548) läuft, ein
///   eigener Auftrag noch offen ist oder das Projekt nicht offen ist.
/// - Konfiguration und Plattform ('' = wie in der IDE) gelten nur für diesen Build; danach stellt der Läufer die vorige
///   Auswahl wieder her.
/// - Während des Builds tragen die Compile-Ereignisse (#527) requestedBy "mcp" bzw. den Auftraggeber; der Build zählt
///   als Build des Benutzers (kein Hintergrund), damit get_last_build ihn zeigt.
/// - Der Compiler läuft modal im Hauptthread. Schlägt der Build fehl, wartet der Fortschrittsdialog auf OK; nur während
///   des eigenen Builds drückt der Läufer dort OK (wie die Prüfung beim Speichern, nie Abbrechen).
/// - Die Meldungen liest der Leser des Meldungsfensters (#528) kurz nach dem Ende; Base reicht sie über
///   IAtlasCompilerMessagesListener (MessagesRead) weiter. Kommen sie nicht binnen cMessagesWaitMs, meldet der Läufer
///   das Ergebnis ohne sie.
/// - Bricht ein Teilnehmer der Compile-Ereignisse den eigenen Build ab (etwa der Release-Build-Wächter mit build.gate =
///   block, #533), endet der Auftrag als „nicht gebaut“ mit dessen Grund (AError), nicht als fehlgeschlagener Build.
/// </remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.Runner;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls,
  ToolsAPI,
  PlatformAPI,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.Messages,
  Atlas.Plugin.Build.Contract.Participants,
  Atlas.Plugin.Build.Contract.Requests,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Runner;

type
  /// <summary>Grund, aus dem kein Auftrag gebaut wird (Entscheidung der Logik).</summary>
  TAtlasBuildRefusalFunc = reference to function(ABusy, AForeignBuild, ADebugging: Boolean;
    AKind: TAtlasCompileKind): TAtlasBuildRefusal;

  /// <summary>Was der Läufer von außen braucht; die Shell reicht es herein.</summary>
  TAtlasIdeBuildRunnerHooks = record
    Refusal: TAtlasBuildRefusalFunc;
    /// <summary>Läuft die Compilerprüfung beim Speichern (#548) oder ihr Fortschrittsdialog?</summary>
    CompilerBusy: TFunc<Boolean>;
    /// <summary>OK im Fortschrittsdialog des Compilers drücken (nie Abbrechen).</summary>
    PressProgressOk: TProc;
  end;

  // TAtlasBuildDoneProc steht in Atlas.Plugin.Build.Contract.Requests (ein Typ, sonst E2010 unter Delphi 12).
  TAtlasIdeBuildRunner = class
  public const
    cMessagesWaitMs = 5000;
  private type
    TWatcher = class(TAtlasCompileParticipant)
    private
      FOwner: TAtlasIdeBuildRunner;
    public
      procedure GroupStarted(AKind: TAtlasCompileKind); override;
      procedure GroupFinished(ASucceeded: Boolean; ADurationMs: Int64); override;
      procedure ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean; ADurationMs: Int64);
        override;
      procedure CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string); override;
    end;
  private
    FEvents: TAtlasCompileEvents;
    FHooks: TAtlasIdeBuildRunnerHooks;
    /// <summary>Teilnehmer, der die Ereignisse des laufenden Auftrags an den Läufer gibt.</summary>
    FWatcher: IAtlasCompileParticipant;
    FTimer: TTimer;
    /// <summary>Ein Auftrag läuft (Build oder Warten auf die Meldungen).</summary>
    FBusy: Boolean;
    /// <summary>BuildProject läuft gerade.</summary>
    FBuilding: Boolean;
    /// <summary>Ein Build, den nicht dieser Läufer gestartet hat, läuft.</summary>
    FForeignBuild: Boolean;
    FRequest: TAtlasBuildRequest;
    FReport: TAtlasBuildReport;
    FProjectSeen: Boolean;
    FMessagesSeen: Boolean;
    /// <summary>Grund, aus dem ein Teilnehmer den eigenen Build abgebrochen hat; '' = keiner.</summary>
    FCancelReason: string;
    FWaitStarted: Int64;
    FOnDone: TAtlasBuildDoneProc;
    /// <summary>Auftraggeber des laufenden Auftrags (Forget, #1906).</summary>
    FRequestedBy: string;
    /// <summary>Takt des Zeitgebers: während des Builds den Fortschrittsdialog bestätigen, danach nach der Wartezeit
    /// auf die Meldungen den Auftrag beenden.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Auftrag beenden: Zeitgeber anhalten und den Rückruf einmal mit dem Bericht rufen.</summary>
    procedure Finish;
    /// <summary>Läuft gerade ein Prozess im Debugger der IDE?</summary>
    class function Debugging: Boolean; static;
    /// <summary>Warum die IDE gerade keinen Auftrag der Art AKind annimmt (Debugger, laufender Build); '' = sie nimmt
    /// ihn an.</summary>
    function StateRefusal(AKind: TAtlasCompileKind): string;
    /// <summary>Auftrag ARequest für AProject beginnen: Zustand zurücksetzen und den Zeitgeber starten.</summary>
    procedure BeginRequest(const ARequest: TAtlasBuildRequest; const AProject: IOTAProject;
      const AOnDone: TAtlasBuildDoneProc);
    function RunBuild(const ARequest: TAtlasBuildRequest; const AProject: IOTAProject;
      const AConfigurations: IOTAProjectOptionsConfigurations; const APlatforms: IOTAProjectPlatforms;
      const ARequestedBy: string): Boolean;
    procedure EndRequest(const AReason: string);
    procedure CompleteRequest(ASucceeded: Boolean; AStarted: Int64);
  public
    /// <summary>AEvents gehört dem Aufrufer und muss länger leben; der Wächter wird dort an- und in Destroy
    /// abgemeldet.</summary>
    constructor Create(AEvents: TAtlasCompileEvents; const AHooks: TAtlasIdeBuildRunnerHooks);
    destructor Destroy; override;
    /// <summary>Hauptthread: baut ARequest.Project. False mit Grund in AReason, wenn nicht gebaut wird; sonst kommt
    /// das Ergebnis über AOnDone (auch bei einem Fehler unterwegs).</summary>
    function Start(const ARequest: TAtlasBuildRequest; const ARequestedBy: string; const AOnDone: TAtlasBuildDoneProc;
      out AReason: string): Boolean;
    /// <summary>Grund, aus dem gerade kein Build ginge (fremder Build, Debugger, laufender Auftrag); '' = bereit.
    /// </summary>
    function Obstacle: string;
    /// <summary>Meldungen des Lesers (#528); gehören sie zum eigenen Build, gehen sie ins Ergebnis.</summary>
    procedure MessagesRead(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject);
    /// <summary>Rückruf des laufenden Auftrags von ARequestedBy verwerfen (Auftraggeber entladen, #1906).</summary>
    procedure Forget(const ARequestedBy: string);
    /// <summary>Läuft ein Auftrag (Build oder Warten auf die Meldungen)?</summary>
    property Busy: Boolean read FBusy;
  end;

implementation

uses
  Winapi.Windows,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.Hangs,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Texts;

const
  // Takt, in dem der Lauf den Fortschritt bestätigt und auf die Meldungen wartet.
  cTickMs = 250;
  /// <summary>Tätigkeit für die Hänger-Diagnose (Protokoll).</summary>
  cActivity = 'Build für KI-Assistent';

function NowMs: Int64;
begin
  Result := GetTickCount64;
end;

{ TAtlasIdeBuildRunner.TWatcher }

procedure TAtlasIdeBuildRunner.TWatcher.GroupStarted(AKind: TAtlasCompileKind);
begin
  if (FOwner <> nil) and not FOwner.FBuilding then
  begin
    FOwner.FForeignBuild := True;
  end;
end;

procedure TAtlasIdeBuildRunner.TWatcher.GroupFinished(ASucceeded: Boolean; ADurationMs: Int64);
begin
  if (FOwner <> nil) and not FOwner.FBuilding then
  begin
    FOwner.FForeignBuild := False;
  end;
end;

procedure TAtlasIdeBuildRunner.TWatcher.ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
  ADurationMs: Int64);
begin
  if (FOwner = nil) or not FOwner.FBuilding or not TPathKeys.Same(AProject.FileName, FOwner.FRequest.Project) then
  begin
    Exit;
  end;
  FOwner.FProjectSeen := True;
  FOwner.FReport.Project := AProject;
  FOwner.FReport.Succeeded := ASucceeded;
  FOwner.FReport.DurationMs := ADurationMs;
end;

procedure TAtlasIdeBuildRunner.TWatcher.CompileCancelled(const AProject: TAtlasCompileProject;
  const AReason: string);
begin
  // Auch der Abbruch eines abhängigen Projekts verhindert den eigenen Build; der erste Grund zählt.
  if (FOwner = nil) or not FOwner.FBuilding or (FOwner.FCancelReason <> '') then
  begin
    Exit;
  end;
  FOwner.FCancelReason := AReason;
  if FOwner.FCancelReason = '' then
  begin
    FOwner.FCancelReason := TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.McpRefusedCancelled);
  end;
end;

{ TAtlasIdeBuildRunner }

constructor TAtlasIdeBuildRunner.Create(AEvents: TAtlasCompileEvents; const AHooks: TAtlasIdeBuildRunnerHooks);
var
  mWatcher: TWatcher;
begin
  inherited Create;
  FEvents := AEvents;
  FHooks := AHooks;
  mWatcher := TWatcher.Create;
  FWatcher := mWatcher;
  mWatcher.FOwner := Self;
  // Destroy meldet den Wächter ab und lässt ihn los (Regel 3).
  FEvents.Add(FWatcher);
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := False;
end;

destructor TAtlasIdeBuildRunner.Destroy;
begin
  FTimer.Free;
  // Erst trennen, dann abmelden: Nach dem Entladen des Moduls darf kein Wächter mehr in den Ereignissen stehen.
  (FWatcher as TWatcher).FOwner := nil;
  FEvents.Remove(FWatcher);
  FWatcher := nil;
  // Offener Auftrag: ohne Ergebnis abschließen, damit der Auftraggeber nicht wartet.
  if FBusy and Assigned(FOnDone) then
    try
      FOnDone(FReport, TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.McpRefusedShutdown));
    except
      on E: Exception do
        TAtlasGuard.Log('Build-Pipeline: Abschluss beim Beenden: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
    end;
  inherited;
end;

procedure TAtlasIdeBuildRunner.Tick(Sender: TObject);
begin
  try
    // Läuft auch in der modalen Schleife des Compilers weiter.
    if FBuilding then
    begin
      FHooks.PressProgressOk();
      Exit;
    end;
    if FBusy and (NowMs - FWaitStarted >= cMessagesWaitMs) then
    begin
      Finish;
    end;
  except
    // Keine Exception an die IDE (#493).
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Build, E);
  end;
end;

function ConfigurationKnown(const AConfigurations: IOTAProjectOptionsConfigurations; const AName: string): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := 0 to AConfigurations.ConfigurationCount - 1 do
  begin
    if SameText(AConfigurations.Configurations[mIndex].Name, AName) then
    begin
      Exit(True);
    end;
  end;
end;

procedure TAtlasIdeBuildRunner.Finish;
var
  mDone: TAtlasBuildDoneProc;
begin
  if not FBusy then
  begin
    Exit;
  end;
  FBusy := False;
  FTimer.Enabled := False;
  mDone := FOnDone;
  FOnDone := nil;
  if Assigned(mDone) then
  begin
    mDone(FReport, '');
  end;
end;

/// <summary>Grund, aus dem ARequest nicht zum offenen Projekt passt; '' = passt. AConfigurations und APlatforms
/// sind nur gesetzt, wenn der Auftrag Konfiguration bzw. Plattform nennt.</summary>
function TargetRefusal(const ARequest: TAtlasBuildRequest; out AProject: IOTAProject;
  out AConfigurations: IOTAProjectOptionsConfigurations; out APlatforms: IOTAProjectPlatforms): string;
var
  mServices: IOTAModuleServices;
begin
  Result := '';
  AConfigurations := nil;
  APlatforms := nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) or
    not Supports(mServices.FindModule(ARequest.Project), IOTAProject, AProject) or (AProject.ProjectBuilder = nil) then
  begin
    Result := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.McpRefusedProjectClosed,
      [ExtractFileName(ARequest.Project)]);
  end
  else if (ARequest.Configuration <> '') and
    (not Supports(AProject.ProjectOptions, IOTAProjectOptionsConfigurations, AConfigurations) or
    not ConfigurationKnown(AConfigurations, ARequest.Configuration)) then
  begin
    Result := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.McpRefusedConfiguration,
      [ARequest.Configuration]);
  end
  else if (ARequest.Platform <> '') and
    (not Supports(AProject, IOTAProjectPlatforms, APlatforms) or not APlatforms.Enabled[ARequest.Platform]) then
  begin
    Result := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.McpRefusedPlatform, [ARequest.Platform]);
  end;
end;

class function TAtlasIdeBuildRunner.Debugging: Boolean;
var
  mDebugger: IOTADebuggerServices;
begin
  Result := Supports(BorlandIDEServices, IOTADebuggerServices, mDebugger) and (mDebugger.ProcessCount > 0);
end;

/// <summary>Grund, aus dem der Läufer gerade nicht baut; '' = bereit.</summary>
function TAtlasIdeBuildRunner.StateRefusal(AKind: TAtlasCompileKind): string;
begin
  // Ein offener Fortschrittsdialog bzw. modaler Dialog zählt als fremder Build: Die Anfrage käme sonst in dessen
  // Nachrichtenschleife an, also mitten im laufenden Compileraufruf der IDE.
  case FHooks.Refusal(FBusy, FForeignBuild or FEvents.Background or FHooks.CompilerBusy(), Debugging, AKind) of
    TAtlasBuildRefusal.Busy:
      Result := TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.McpRefusedBusy);
    TAtlasBuildRefusal.ForeignBuild:
      Result := TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.McpRefusedForeignBuild);
    TAtlasBuildRefusal.Debugging:
      Result := TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.McpRefusedDebugging);
    TAtlasBuildRefusal.Kind:
      Result := TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.McpRefusedKind);
  else
    Result := '';
  end;
end;

function TAtlasIdeBuildRunner.Obstacle: string;
begin
  // Make geht immer; was bleibt, liegt am Zustand der IDE.
  Result := StateRefusal(TAtlasCompileKind.Make);
end;

procedure TAtlasIdeBuildRunner.BeginRequest(const ARequest: TAtlasBuildRequest; const AProject: IOTAProject;
  const AOnDone: TAtlasBuildDoneProc);
begin
  FRequest := ARequest;
  FRequest.Project := AProject.FileName;
  FOnDone := AOnDone;
  FReport := Default(TAtlasBuildReport);
  FReport.Project.FileName := AProject.FileName;
  FReport.Project.Kind := ARequest.Kind;
  FProjectSeen := False;
  FMessagesSeen := False;
  FCancelReason := '';
  FBusy := True;
  FBuilding := True;
  FTimer.Enabled := True;
end;

/// <summary>BuildProject mit der Konfiguration und Plattform des Auftrags; danach gilt wieder die Auswahl des
/// Benutzers.</summary>
function TAtlasIdeBuildRunner.RunBuild(const ARequest: TAtlasBuildRequest; const AProject: IOTAProject;
  const AConfigurations: IOTAProjectOptionsConfigurations; const APlatforms: IOTAProjectPlatforms;
  const ARequestedBy: string): Boolean;
const
  cModes: array[TAtlasCompileKind] of TOTACompileMode = (cmOTAMake, cmOTABuild, cmOTACheck, cmOTAMakeUnit,
    cmOTAClean, cmOTALink);
var
  mOldConfiguration, mOldPlatform: string;
begin
  mOldConfiguration := AProject.CurrentConfiguration;
  mOldPlatform := AProject.CurrentPlatform;
  try
    // Nur für diesen Build umschalten; der Benutzer findet danach seine Auswahl wieder. Über IOTAProject:
    // ActiveConfigurationName und CurrentPlatform der Hilfsschnittstellen sind nur lesbar.
    if (AConfigurations <> nil) and not SameText(mOldConfiguration, ARequest.Configuration) then
    begin
      AProject.CurrentConfiguration := ARequest.Configuration;
    end;
    if (APlatforms <> nil) and not SameText(mOldPlatform, ARequest.Platform) then
    begin
      AProject.CurrentPlatform := ARequest.Platform;
    end;
    FReport.Project.Configuration := AProject.CurrentConfiguration;
    FReport.Project.Platform := AProject.CurrentPlatform;
    FEvents.RequestedBy := ARequestedBy;
    try
      Result := AProject.ProjectBuilder.BuildProject(cModes[ARequest.Kind], False, True);
    finally
      FEvents.RequestedBy := '';
    end;
  finally
    FBuilding := False;
    if (AConfigurations <> nil) and not SameText(AProject.CurrentConfiguration, mOldConfiguration) then
    begin
      AProject.CurrentConfiguration := mOldConfiguration;
    end;
    if (APlatforms <> nil) and not SameText(AProject.CurrentPlatform, mOldPlatform) then
    begin
      AProject.CurrentPlatform := mOldPlatform;
    end;
  end;
end;

/// <summary>Auftrag ohne Warten auf Meldungen mit AReason abschließen.</summary>
procedure TAtlasIdeBuildRunner.EndRequest(const AReason: string);
begin
  FBusy := False;
  FTimer.Enabled := False;
  if Assigned(FOnDone) then
  begin
    FOnDone(FReport, AReason);
  end;
  FOnDone := nil;
end;

/// <summary>Build fertig: auf die Meldungen warten oder, wenn sie schon da sind, abschließen.</summary>
procedure TAtlasIdeBuildRunner.CompleteRequest(ASucceeded: Boolean; AStarted: Int64);
begin
  if not FProjectSeen then
  begin
    // Ohne Ereignis des Compilers: Ergebnis von BuildProject und eigene Messung.
    FReport.Succeeded := ASucceeded;
    FReport.DurationMs := NowMs - AStarted;
  end;
  FReport.FinishedAt := Now;
  FWaitStarted := NowMs;
  if FMessagesSeen then
  begin
    Finish;
  end;
end;

function TAtlasIdeBuildRunner.Start(const ARequest: TAtlasBuildRequest; const ARequestedBy: string;
  const AOnDone: TAtlasBuildDoneProc; out AReason: string): Boolean;
var
  mProject: IOTAProject;
  mConfigurations: IOTAProjectOptionsConfigurations;
  mPlatforms: IOTAProjectPlatforms;
  mStarted: Int64;
  mSucceeded: Boolean;
  mActivity: IInterface;
begin
  AReason := StateRefusal(ARequest.Kind);
  if AReason = '' then
  begin
    AReason := TargetRefusal(ARequest, mProject, mConfigurations, mPlatforms);
  end;
  if AReason <> '' then
  begin
    Exit(False);
  end;
  FRequestedBy := ARequestedBy;
  BeginRequest(ARequest, mProject, AOnDone);
  mActivity := TAtlasActivity.Scope(cActivity);
  mStarted := NowMs;
  try
    mSucceeded := RunBuild(ARequest, mProject, mConfigurations, mPlatforms, ARequestedBy);
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.Build, E);
      EndRequest(TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.McpBuildException, [E.Message]));
      Exit(True);
    end;
  end;
  if FCancelReason <> '' then
  begin
    // Abgebrochen vor dem Compile (#533): nicht gebaut, mit Grund; keine Meldungen abwarten.
    EndRequest(FCancelReason);
  end
  else
  begin
    CompleteRequest(mSucceeded, mStarted);
  end;
  Result := True;
end;

procedure TAtlasIdeBuildRunner.MessagesRead(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject);
begin
  if not FBusy or FMessagesSeen or not TPathKeys.Same(AProject.FileName, FRequest.Project) then
  begin
    Exit;
  end;
  FMessagesSeen := True;
  FReport.Messages := AMessages;
  // Der Leser kann mitten im modalen Build kommen (Warteschlange); dann schließt Start ab.
  if not FBuilding then
  begin
    Finish;
  end;
end;

procedure TAtlasIdeBuildRunner.Forget(const ARequestedBy: string);
begin
  if SameText(FRequestedBy, ARequestedBy) then
  begin
    FOnDone := nil;
  end;
end;

end.
