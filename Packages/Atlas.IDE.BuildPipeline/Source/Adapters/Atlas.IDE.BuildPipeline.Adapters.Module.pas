/// <summary>Modulklasse der Build-Pipeline: erfüllt IAtlasModule und reicht Befehle, Builds auf Auftrag,
/// Compilermeldungen und Bewertung an die Shell weiter.</summary>
/// <remarks>
/// Modulklasse der Build-Pipeline (#1455): erfüllt IAtlasModule und die Beiträge, die die Shell
/// (Atlas.IDE.BuildPipeline.Shell.Composition) über den Scope des Moduls bereitstellt:
/// - die Befehle „Release-Build prüfen“ (#533), „Auslieferung prüfen“ (#2661), „BuildInfo.inc anlegen“ (#2628) und
///   „Build-Ereignisse anzeigen“ (#3950) für die Palette,
/// - für Base die Hörer der gelesenen Compilermeldungen und die Bewertung eines Builds des Benutzers (#530,
///   Atlas.Plugin.Build.Contract); die Folgen gehen über TAtlasBuildPipeline.Announce an jeden
///   IAtlasBuildVerdictListener,
/// - für andere Module und die Willkommensseite die Builds auf Auftrag (IAtlasBuildJobs), für das Modul KI-Assistenten
///   dieselben Builds samt Compilermeldungen (IAtlasBuildRequests, #1888). Was dahinter steht (Läufer, Bewertung,
///   Befehl), reicht die Shell als Methodenreferenzen in TAtlasBuildPipelineModuleHooks herein; die Modulklasse kennt
///   keine Unit des Features.</remarks>
unit Atlas.IDE.BuildPipeline.Adapters.Module;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.Requests,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.BuildPipeline,
  Atlas.IDE.Base.Foundation.BuildRequests;

type
  /// <summary>IAtlasBuildJobs.Start.</summary>
  TAtlasBuildJobStartFunc = reference to function(const AJob: TAtlasBuildJob; const ADone: TAtlasBuildJobDone;
    out AReason: string): Boolean;
  /// <summary>IAtlasBuildRequests.Start.</summary>
  TAtlasBuildRequestStartFunc = reference to function(const ARequest: TAtlasBuildRequest;
    const ARequestedBy: string; const AOnDone: TAtlasBuildDoneProc; out AReason: string): Boolean;
  /// <summary>IAtlasBuildRequests.Forget.</summary>
  TAtlasBuildForgetProc = reference to procedure(const ARequestedBy: string);
  /// <summary>IAtlasCompilerMessagesListener.MessagesRead.</summary>
  TAtlasBuildMessagesProc = reference to procedure(const AMessages: TArray<TAtlasCompilerMessage>;
    const AProject: TAtlasCompileProject);
  /// <summary>IAtlasBuildEvaluator.Evaluate.</summary>
  TAtlasBuildEvaluateFunc = reference to function(const AMessages: TArray<TAtlasCompilerMessage>;
    const AProject: TAtlasCompileProject; ASucceeded: Boolean): Boolean;

  /// <summary>Was die Modulklasse von der Shell braucht.</summary>
  TAtlasBuildPipelineModuleHooks = record
    StartJob: TAtlasBuildJobStartFunc;
    StartRequest: TAtlasBuildRequestStartFunc;
    Forget: TAtlasBuildForgetProc;
    /// <summary>Läuft ein Build auf Auftrag?</summary>
    Busy: TFunc<Boolean>;
    /// <summary>IAtlasBuildRequests.Obstacle.</summary>
    Obstacle: TFunc<string>;
    MessagesRead: TAtlasBuildMessagesProc;
    Evaluate: TAtlasBuildEvaluateFunc;
    /// <summary>Befehl „Release-Build prüfen“: Ausführen, sichtbar (build.releaseGuard), Beschriftung.</summary>
    CheckRelease: TProc;
    CheckReleaseVisible: TFunc<Boolean>;
    CheckReleaseCaption: string;
    /// <summary>Befehl „BuildInfo.inc anlegen“ (#2628): Ausführen, Beschriftung.</summary>
    CreateSourceInfo: TProc;
    CreateSourceInfoCaption: string;
    /// <summary>Befehl „Auslieferung prüfen“ (#2661): Ausführen, sichtbar (buildPipeline.delivery), Beschriftung.
    /// </summary>
    CheckDelivery: TProc;
    CheckDeliveryVisible: TFunc<Boolean>;
    CheckDeliveryCaption: string;
    /// <summary>Befehl „Build-Ereignisse anzeigen“ (#3950): Ausführen, sichtbar (buildPipeline.buildEvents),
    /// Beschriftung.</summary>
    ShowBuildEvents: TProc;
    ShowBuildEventsVisible: TFunc<Boolean>;
    ShowBuildEventsCaption: string;
  end;

  TAtlasBuildPipelineModule = class(TInterfacedObject, IAtlasModule, IAtlasCommandSource, IAtlasBuildJobs,
    IAtlasBuildRequests, IAtlasCompilerMessagesListener, IAtlasBuildEvaluator)
  public const
    cModuleId = 'atlas.buildpipeline';
    cSwitch = 'buildPipeline';
    cCheckReleaseId = 'Atlas.CheckRelease';
    cSourceInfoId = 'Atlas.CreateBuildInfo';
    cDeliveryId = 'Atlas.CheckDelivery';
    cBuildEventsId = 'Atlas.ShowBuildEvents';
  private
    FActive: Boolean;
    FHooks: TAtlasBuildPipelineModuleHooks;
  public
    /// <summary>AHooks: Beiträge der Shell, an die das Modul alle Aufrufe weiterreicht.</summary>
    constructor Create(const AHooks: TAtlasBuildPipelineModuleHooks);
    /// <inheritdoc/>
    function Info: TAtlasModuleInfo;
    /// <inheritdoc/>
    procedure Start;
    /// <inheritdoc/>
    procedure Stop;
    /// <inheritdoc/>
    function IsActive: Boolean;
    /// <inheritdoc/>
    function Commands: TArray<TAtlasModuleCommand>;
    /// <summary>IAtlasBuildJobs.Start (Name wie IAtlasModule.Start, daher umgeleitet).</summary>
    function StartJob(const AJob: TAtlasBuildJob; const ADone: TAtlasBuildJobDone; out AReason: string): Boolean;
    function IAtlasBuildJobs.Start = StartJob;
    /// <summary>IAtlasBuildRequests.Start: Build samt Meldungen für den Eingang der KI-Assistenten (#1888).</summary>
    function StartRequest(const ARequest: TAtlasBuildRequest; const ARequestedBy: string;
      const AOnDone: TAtlasBuildDoneProc; out AReason: string): Boolean;
    function IAtlasBuildRequests.Start = StartRequest;
    /// <summary>IAtlasBuildRequests.Forget: Rückruf eines gehenden Auftraggebers verwerfen (#1906).</summary>
    procedure Forget(const ARequestedBy: string);
    /// <inheritdoc/>
    function Busy: Boolean;
    /// <inheritdoc/>
    function Obstacle: string;
    /// <summary>IAtlasCompilerMessagesListener: Compilermeldungen eines Builds an den Läufer der Builds auf Auftrag
    /// weiterreichen.</summary>
    procedure MessagesRead(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject);
    /// <inheritdoc/>
    function Evaluate(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean): Boolean;
  end;

implementation

uses
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Core.ModuleHost;

{ TAtlasBuildPipelineModule }

constructor TAtlasBuildPipelineModule.Create(const AHooks: TAtlasBuildPipelineModuleHooks);
begin
  inherited Create;
  FHooks := AHooks;
end;

function TAtlasBuildPipelineModule.Info: TAtlasModuleInfo;
begin
  // Wächter und Prüfung liefen mit den Compile-Ereignissen auch im abgesicherten Start (mit CheckOnSave); der
  // MCP-Eingang verlangt den normalen Start.
  Result := TAtlasModuleHost.Info(cModuleId, 'Build-Pipeline', TAtlasVersion.cVersion, HInstance,
    TAtlasSafeLevel.Safe, cSwitch);
end;

procedure TAtlasBuildPipelineModule.Start;
begin
  FActive := True;
end;

procedure TAtlasBuildPipelineModule.Stop;
begin
  FActive := False;
end;

function TAtlasBuildPipelineModule.IsActive: Boolean;
begin
  Result := FActive;
end;

function TAtlasBuildPipelineModule.Commands: TArray<TAtlasModuleCommand>;
var
  mCommand: TAtlasModuleCommand;
begin
  // Release-Build prüfen (#533) ohne Build; nur sichtbar, solange build.releaseGuard an ist.
  mCommand := Default(TAtlasModuleCommand);
  mCommand.Id := cCheckReleaseId;
  mCommand.Caption := FHooks.CheckReleaseCaption;
  mCommand.Run := FHooks.CheckRelease;
  mCommand.Visible := FHooks.CheckReleaseVisible;
  Result := [mCommand];
  // BuildInfo.inc anlegen (#2628): immer sichtbar, auch ohne eingeschaltetes build.sourceInfo.
  mCommand := Default(TAtlasModuleCommand);
  mCommand.Id := cSourceInfoId;
  mCommand.Caption := FHooks.CreateSourceInfoCaption;
  mCommand.Run := FHooks.CreateSourceInfo;
  Result := Result + [mCommand];
  // Auslieferung prüfen (#2661); nur sichtbar, solange buildPipeline.delivery an ist.
  mCommand := Default(TAtlasModuleCommand);
  mCommand.Id := cDeliveryId;
  mCommand.Caption := FHooks.CheckDeliveryCaption;
  mCommand.Run := FHooks.CheckDelivery;
  mCommand.Visible := FHooks.CheckDeliveryVisible;
  Result := Result + [mCommand];
  // Build-Ereignisse anzeigen (#3950); nur sichtbar, solange buildPipeline.buildEvents an ist.
  mCommand := Default(TAtlasModuleCommand);
  mCommand.Id := cBuildEventsId;
  mCommand.Caption := FHooks.ShowBuildEventsCaption;
  mCommand.Run := FHooks.ShowBuildEvents;
  mCommand.Visible := FHooks.ShowBuildEventsVisible;
  Result := Result + [mCommand];
end;

function TAtlasBuildPipelineModule.StartJob(const AJob: TAtlasBuildJob; const ADone: TAtlasBuildJobDone;
  out AReason: string): Boolean;
begin
  Result := FHooks.StartJob(AJob, ADone, AReason);
end;

function TAtlasBuildPipelineModule.StartRequest(const ARequest: TAtlasBuildRequest; const ARequestedBy: string;
  const AOnDone: TAtlasBuildDoneProc; out AReason: string): Boolean;
begin
  Result := FHooks.StartRequest(ARequest, ARequestedBy, AOnDone, AReason);
end;

procedure TAtlasBuildPipelineModule.Forget(const ARequestedBy: string);
begin
  FHooks.Forget(ARequestedBy);
end;

function TAtlasBuildPipelineModule.Busy: Boolean;
begin
  Result := FHooks.Busy();
end;

function TAtlasBuildPipelineModule.Obstacle: string;
begin
  Result := FHooks.Obstacle();
end;

procedure TAtlasBuildPipelineModule.MessagesRead(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject);
begin
  FHooks.MessagesRead(AMessages, AProject);
end;

function TAtlasBuildPipelineModule.Evaluate(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; ASucceeded: Boolean): Boolean;
begin
  Result := FHooks.Evaluate(AMessages, AProject, ASucceeded);
end;

end.
