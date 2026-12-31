/// <summary>„Betroffene bauen“ in der IDE: setzt den Ablauf mit Gruppe, Zielen, Auswahl und Build über die Open Tools
/// API zusammen.</summary>
/// <remarks>
/// „Betroffene bauen“ (#565) in der IDE: setzt den Ablauf (Atlas.IDE.Build.Affected.Hosting.Service) mit allem
/// zusammen, was nur die IDE kann: die geöffnete .groupproj, Konfiguration und Plattform der Projekte, die Auswahl im
/// Dialog und den Build der gewählten Projekte über IOTACompileServices (in der Reihenfolge der Liste). Ein Befehl auf
/// Abruf; der Teil hält nur den Bereich für den Serverbefehl. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.Affected;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasBuildShellAffected = class
  public
    /// <summary>Legt den Ablauf mit dem Bereich AScope des Moduls an.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Gibt den Ablauf frei und vergisst den Bereich.</summary>
    class procedure Stop; static;
    /// <summary>Ist der Ablauf angelegt?</summary>
    class function Started: Boolean; static;
    /// <summary>Der Teil der Feature-Tabelle: ohne Compile-Ereignisse läuft er nicht, weil die Fingerabdrücke aus
    /// den Builds kommen (#569).</summary>
    class function Part(const AScope: IAtlasModuleScope): IAtlasFeaturePart; static;
    /// <summary>Befehl „Betroffene Projekte bauen“.</summary>
    class procedure Run; static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.ToolsApi.Files.Service,
  Atlas.Text.Json,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Build.Affected.Contract,
  Atlas.IDE.Build.Affected.Providers.View,
  Atlas.IDE.Build.Affected.Hosting.Dialog,
  Atlas.IDE.Build.Affected.Hosting.Service,
  Atlas.IDE.Build.Shell.Rebuild;

const
  cCommand = 'atlas.server.groupAffected';
  cTimeoutMs = 60000;

var
  GService: TAtlasAffectedService;
  GScope: IAtlasModuleScope;

{ Dienste der IDE }

function ServerRun(const AArguments: string; const ADone: TProc<string>): Boolean;
begin
  Result := (GScope <> nil) and TAtlasIdeHost.RunServerCommandAsync(GScope, TAtlasFeature.Build, cCommand,
    AArguments, cTimeoutMs, ADone);
end;

function GroupProjects: TArray<IOTAProject>;
var
  mModules: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
  mIndex: Integer;
begin
  Result := nil;
  if Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    mGroup := mModules.MainProjectGroup;
    if mGroup <> nil then
    begin
      for mIndex := 0 to mGroup.ProjectCount - 1 do
      begin
        Result := Result + [mGroup.Projects[mIndex]];
      end;
    end;
  end;
end;

/// <summary>[{"file","config","platform"}] der Projekte der Gruppe, wie die IDE sie eingestellt hat.</summary>
function Targets: string;
var
  mProject: IOTAProject;
  mItems: TArray<string>;
begin
  mItems := nil;
  for mProject in GroupProjects do
  begin
    mItems := mItems + ['{"file":' + TJsonText.Quote(mProject.FileName) + ',"config":' +
      TJsonText.Quote(mProject.CurrentConfiguration) + ',"platform":' + TJsonText.Quote(mProject.CurrentPlatform) +
      '}'];
  end;
  Result := '[' + string.Join(',', mItems) + ']';
end;

/// <summary>Baut die Projekte in der Reihenfolge von AFiles (Make); die Ereignisse tragen keinen Auftraggeber, also
/// zählt der Build wie ein eigener (Fingerabdruck wird danach gespeichert).</summary>
function BuildFiles(AFiles: TArray<string>): Boolean;
var
  mServices: IOTACompileServices;
  mProjects: TArray<IOTAProject>;
  mProject: IOTAProject;
  mFile: string;
begin
  Result := False;
  mProjects := nil;
  for mFile in AFiles do
  begin
    mProject := TAtlasIdeFiles.GroupProject(mFile);
    if (mProject <> nil) and (mProject.ProjectBuilder <> nil) then
    begin
      mProjects := mProjects + [mProject];
    end;
  end;
  if (Length(mProjects) > 0) and Supports(BorlandIDEServices, IOTACompileServices, mServices) then
  begin
    mServices.CompileProjects(mProjects, cmOTAMake, False, True);
    Result := True;
  end;
end;

function Services: TAtlasAffectedServices;
begin
  Result := Default(TAtlasAffectedServices);
  Result.Logic := TAtlasAffectedReader.Create;
  Result.GroupFile := TAtlasIdeFiles.GroupFile;
  Result.Compiler := TAtlasBuildShellRebuild.CompilerVersion;
  Result.Targets := Targets;
  Result.Run := ServerRun;
  Result.Choose := TAtlasAffectedDialog.Choose;
  Result.Build := BuildFiles;
  Result.Message :=
    procedure(AText: string)
    begin
      TAtlasIdeHost.Message(AText);
    end;
  Result.Defer :=
    procedure(AAction: TProc)
    begin
      TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
        procedure
        begin
          AAction();
        end);
    end;
end;

{ TAtlasBuildShellAffected }

class procedure TAtlasBuildShellAffected.Start(const AScope: IAtlasModuleScope);
begin
  GScope := AScope;
  GService := TAtlasAffectedService.Create(Services);
end;

class procedure TAtlasBuildShellAffected.Stop;
begin
  FreeAndNil(GService);
  GScope := nil;
end;

class function TAtlasBuildShellAffected.Started: Boolean;
begin
  Result := GService <> nil;
end;

class function TAtlasBuildShellAffected.Part(const AScope: IAtlasModuleScope): IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('Affected',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := ALevel = TAtlasSafeLevel.Normal;
    end, Started,
    procedure
    begin
      Start(AScope);
    end, Stop);
end;

class procedure TAtlasBuildShellAffected.Run;
begin
  if GService <> nil then
  begin
    GService.Run;
  end;
end;

end.
