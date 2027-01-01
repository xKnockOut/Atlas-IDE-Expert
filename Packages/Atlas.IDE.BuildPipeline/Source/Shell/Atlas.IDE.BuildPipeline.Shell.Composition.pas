/// <summary>Modul Build-Pipeline: setzt Läufer, Prüfung, Wächter und Bewertung zusammen und meldet das Modul
/// an.</summary>
/// <remarks>
/// Modul Build-Pipeline (#1455): ruft die Teile Shell.* in fester Reihenfolge auf; sie erzeugen den Teilnehmer für den
/// Quelltextstand (#2628, Shell.SourceInfo), den Release-Build-Wächter (#533, Shell.Checks), die Prüfung von SDK und
/// Bereitstellung (#2659, Shell.Delivery), die Prüfung vor dem Kompilieren (#529, Shell.Gate), den Läufer der Builds
/// auf Auftrag (#261) und die Bewertung mit Zusammenfassung (#530, beide Shell.Builds). Sie meldet in ihrer
/// Initialisierung das Modul „atlas.buildpipeline“ (Modulschalter buildPipeline) bei der Registry von Base an und
/// stellt über dessen Scope bereit:
/// - die Teile der Feature-Tabelle (BuildPipeline: Läufer, Wächter und Prüfung an den Compile-Ereignissen),
/// - die Befehle „Release-Build prüfen“, „Auslieferung prüfen“, „BuildInfo.inc anlegen“ und „Build-Ereignisse
///   anzeigen“ (Palette),
/// - für Base die Hörer der gelesenen Compilermeldungen und die Bewertung eines Builds des Benutzers
///   (Atlas.IDE.Base.Core.BuildPipeline); die Folgen gehen über TAtlasBuildPipeline.Announce an jeden
///   IAtlasBuildVerdictListener,
/// - für andere Module und die Willkommensseite die Builds auf Auftrag (IAtlasBuildJobs,
///   Atlas.IDE.Base.Foundation.BuildPipeline), für das Modul KI-Assistenten dieselben Builds samt Compilermeldungen
///   (IAtlasBuildRequests, #1888). Compile-Ereignisse und Server erreicht das Modul nur über TAtlasIdeHost; seine
///   Teilnehmer meldet es beim Stoppen ab, Antworten des Servers kommen nach dem Abmelden nicht mehr an (Regel 3).
///   Abmelden in der Finalisierung, solange Base läuft (Regel 5); passt die Vertragsversion von Base nicht, meldet sich
///   das Modul nicht an (Regel 7).
/// - für die Projekt-Zusammenfassungen einen Hörer, der das Statusfeld mit der Stufe der Prüfung je Branch nachführt
///   (#2634, Atlas.IDE.BuildPipeline.Shell.GateLevel). Die Modulklasse (Atlas.IDE.BuildPipeline.Adapters.Module)
///   bekommt ihre Teile als Methodenreferenzen: Prüfung und Wächter aus Atlas.IDE.BuildPipeline.Shell.Checks, Builds
///   auf Auftrag und Bewertung aus Atlas.IDE.BuildPipeline.Shell.Builds.</remarks>
unit Atlas.IDE.BuildPipeline.Shell.Composition;

interface

implementation

uses
  System.SysUtils,
  Atlas.Text.Product.Version,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.Requests,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.BuildPipeline,
  Atlas.IDE.Base.Foundation.BuildRequests,
  Atlas.IDE.Base.Foundation.Projects,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.IDE.BuildPipeline.Shell.Settings,
  Atlas.IDE.BuildPipeline.Shell.Texts,
  Atlas.IDE.BuildPipeline.Shell.Checks,
  Atlas.IDE.BuildPipeline.Shell.Sbom,
  Atlas.IDE.BuildPipeline.Shell.DeliveryPage,
  Atlas.IDE.BuildPipeline.Shell.BuildEvents,
  Atlas.IDE.BuildPipeline.Shell.SourceInfo,
  Atlas.IDE.BuildPipeline.Shell.GateLevel,
  Atlas.IDE.BuildPipeline.Shell.Builds,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.SettingsSection,
  Atlas.IDE.BuildPipeline.Adapters.GateSummaries,
  Atlas.IDE.BuildPipeline.Adapters.Module;

var
  GScope: IAtlasModuleScope;

{ Teil BuildPipeline }

procedure StartPipeline;
var
  mEvents: TAtlasCompileEvents;
begin
  mEvents := TAtlasIdeHost.CompileEvents;
  if mEvents = nil then
  begin
    Exit;
  end;
  // Include-Datei mit dem Quelltextstand (#2628): vor allen Prüfungen, sie bricht nie ab.
  TAtlasPipelineSourceInfo.Start(mEvents);
  TAtlasPipelineSbom.Start(GScope);
  TAtlasPipelineChecks.Start(mEvents);
  TAtlasPipelineBuilds.Start(mEvents);
  TAtlasPipelineGateLevel.Start;
end;

procedure StopPipeline;
begin
  TAtlasPipelineGateLevel.Stop;
  // Der Eingang hält den Läufer: zuerst gehen.
  TAtlasPipelineBuilds.Stop;
  TAtlasPipelineChecks.Stop(TAtlasIdeHost.CompileEvents);
  TAtlasPipelineSbom.Stop;
  TAtlasPipelineSourceInfo.Stop(TAtlasIdeHost.CompileEvents);
end;

/// <summary>Branch eines Projekts geändert: Statusfeld mit der Stufe der Prüfung nachführen (#2634).</summary>
procedure UpdateGateStatus;
begin
  TAtlasPipelineGateLevel.UpdateStatus;
end;

function PipelineStarted: Boolean;
begin
  Result := TAtlasPipelineBuilds.Started;
end;

function Parts: TArray<IAtlasFeaturePart>;
begin
  Result := [
    // Läufer, Wächter und Prüfung: solange Base die Compile-Ereignisse hat.
    TAtlasFeaturePart.When('BuildPipeline',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := TAtlasIdeHost.CompileEvents <> nil;
      end, PipelineStarted, StartPipeline, StopPipeline)];
end;

/// <summary>Abschnitte des Moduls im Optionsdialog (#1456): ab der Anmeldung, damit sich das Modul auch
/// ausgeschaltet einstellen lässt.</summary>
procedure ProvideSettingsSections;
begin
  TAtlasSettingsSectionAdapter.ProvideIn(GScope, TAtlasBuildPipelineCompilerSection);
  TAtlasSettingsSectionAdapter.ProvideIn(GScope, TAtlasBuildPipelineReleaseSection);
end;

/// <summary>Builds auf Auftrag und Meldungen für die Modulklasse.</summary>
procedure AddBuildHooks(var AHooks: TAtlasBuildPipelineModuleHooks);
begin
  AHooks.StartJob :=
    function(const AJob: TAtlasBuildJob; const ADone: TAtlasBuildJobDone; out AReason: string): Boolean
    begin
      Result := TAtlasPipelineBuilds.StartJob(AJob, ADone, AReason);
    end;
  AHooks.StartRequest :=
    function(const ARequest: TAtlasBuildRequest; const ARequestedBy: string; const AOnDone: TAtlasBuildDoneProc;
      out AReason: string): Boolean
    begin
      Result := TAtlasPipelineBuilds.StartRequest(ARequest, ARequestedBy, AOnDone, AReason);
    end;
  AHooks.Forget :=
    procedure(const ARequestedBy: string)
    begin
      TAtlasPipelineBuilds.Forget(ARequestedBy);
    end;
  AHooks.Busy :=
    function: Boolean
    begin
      Result := TAtlasPipelineBuilds.Busy;
    end;
  AHooks.Obstacle :=
    function: string
    begin
      Result := TAtlasPipelineBuilds.Obstacle;
    end;
  AHooks.MessagesRead :=
    procedure(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject)
    begin
      TAtlasPipelineBuilds.MessagesRead(AMessages, AProject);
    end;
  AHooks.Evaluate :=
    function(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean): Boolean
    begin
      Result := TAtlasPipelineBuilds.Evaluate(GScope, AMessages, AProject, ASucceeded);
    end;
end;

/// <summary>Was die Modulklasse von der Shell braucht.</summary>
function ModuleHooks: TAtlasBuildPipelineModuleHooks;
begin
  Result := Default(TAtlasBuildPipelineModuleHooks);
  AddBuildHooks(Result);
  Result.CheckRelease :=
    procedure
    begin
      TAtlasPipelineChecks.CheckRelease;
    end;
  Result.CheckReleaseVisible :=
    function: Boolean
    begin
      Result := TAtlasPipelineChecks.CheckReleaseVisible;
    end;
  Result.CreateSourceInfo :=
    procedure
    begin
      TAtlasPipelineSourceInfo.CreateNow;
    end;
  Result.CheckDelivery :=
    procedure
    begin
      TAtlasPipelineDeliveryPage.Show;
    end;
  Result.CheckDeliveryVisible :=
    function: Boolean
    begin
      Result := TAtlasPipelineDeliveryPage.Visible;
    end;
  Result.CheckDeliveryCaption :=
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.CommandDelivery);
  Result.ShowBuildEvents :=
    procedure
    begin
      TAtlasPipelineBuildEvents.Show;
    end;
  Result.ShowBuildEventsVisible :=
    function: Boolean
    begin
      Result := TAtlasPipelineBuildEvents.Visible;
    end;
  Result.ShowBuildEventsCaption :=
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.CommandBuildEvents);
  Result.CreateSourceInfoCaption :=
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.CommandSourceInfo);
  Result.CheckReleaseCaption := TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.ReleaseCheckCommand);
end;

/// <summary>Modul anmelden und seine Beiträge bereitstellen; False, wenn Base fehlt oder die Vertragsversion
/// nicht passt.</summary>
function RegisterModule: Boolean;
var
  mRegistry: IAtlasModuleRegistry;
  mModule: TAtlasBuildPipelineModule;
  mRef: IInterface;
  mPart: IAtlasFeaturePart;
begin
  Result := False;
  // Regel 7: zuerst die Vertragsversion von Base, gegen die dieses Modul übersetzt ist.
  if not TAtlasModuleHost.Admit(TAtlasBuildPipelineModule.cModuleId, cAtlasCoreContractVersion, TAtlasVersion.cVersion,
    GScope, mRegistry) then
  begin
    Exit;
  end;
  mModule := TAtlasBuildPipelineModule.Create(ModuleHooks);
  mRef := mModule as IAtlasModule;
  GScope := mRegistry.RegisterModule(mModule);
  GScope.Own(TAtlasPipelineShellSettings.AddRule);
  for mPart in Parts do
  begin
    GScope.Provide(IAtlasFeaturePart, mPart);
  end;
  GScope.Provide(IAtlasCommandSource, mRef);
  // Für Base: gelesene Compilermeldungen und Bewertung eines Builds des Benutzers.
  GScope.Provide(IAtlasCompilerMessagesListener, mRef);
  // Branch geändert (Projekt-Zusammenfassung): Statusfeld mit der Stufe der Prüfung nachführen (#2634).
  GScope.Provide(IAtlasProjectSummaryListener,
    TAtlasGateSummaryListener.Create(UpdateGateStatus) as IAtlasProjectSummaryListener);
  GScope.Provide(IAtlasBuildEvaluator, mRef);
  // Vertrag zwischen Modulen: Builds auf Auftrag für Tests, Build-Werkzeuge und Willkommensseite.
  GScope.Provide(IAtlasBuildJobs, mRef);
  GScope.Provide(IAtlasBuildRequests, mRef);
  ProvideSettingsSections;
  Result := True;
end;

procedure UnregisterModule;
begin
  TAtlasModuleHost.Unregister(GScope, TAtlasBuildPipelineModule.cModuleId, HInstance, nil);
end;

initialization
  TAtlasModuleHost.Load(TAtlasBuildPipelineModule.cModuleId, RegisterModule, UnregisterModule);

finalization
  TAtlasModuleHost.Unload(TAtlasBuildPipelineModule.cModuleId, HInstance, UnregisterModule);

end.
