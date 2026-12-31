/// <summary>Projektänderungen in der IDE: setzt die Dienste aus Serverbefehl, Versionsverwaltung, Stand beim Öffnen und
/// Projektoptionen zusammen.</summary>
/// <remarks>
/// Projektänderungen (#561) in der IDE: setzt die Dienste des Fensters „Projektänderungen“
/// (Atlas.IDE.Build.ProjectChanges.Hosting.Service) mit allem zusammen, was nur die IDE kann: den Serverbefehl im
/// Hintergrund (nebenläufig zu anderen Befehlen, gebunden an den Scope des Moduls), die aktive Projektdatei, den
/// Stand davor aus der Versionsverwaltung (Git oder SVN; sonst der Stand beim Öffnen des Projekts, den der Teil beim
/// Öffnen festhält), den Zustand „ungespeichert“, „Rückgängig“ über die Projektoptionen der IDE und die
/// Meldungsansicht. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.ProjectChanges;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasBuildShellProjectChanges = class
  public
    /// <summary>Dienste an den Teil anmelden und den Stand der offenen Projekte festhalten; AScope bindet die
    /// Antworten des Servers an das Modul.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Dienste zurücknehmen; spätere Antworten erreichen nichts mehr.</summary>
    class procedure Stop; static;
    /// <summary>Sind die Dienste angemeldet?</summary>
    class function Started: Boolean; static;
    /// <summary>Befehl „Projektänderungen anzeigen …“.</summary>
    class procedure Show; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  ToolsAPI,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.VersionControl,
  Atlas.VersionControl.Repository.Contract,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Files.OpenWatch,
  Atlas.ToolsApi.Files.ProjectOptions,
  Atlas.IDE.Build.ProjectChanges.Contract,
  Atlas.IDE.Build.ProjectChanges.Providers.View,
  Atlas.IDE.Build.ProjectChanges.Hosting.Service;

var
  GScope: IAtlasModuleScope;
  GStarted: Boolean;
  /// <summary>Text jeder Projektdatei, als der Teil sie zuerst sah (beim Öffnen), je Dateiname in Kleinschreibung.
  /// </summary>
  GOpened: TDictionary<string, string>;
  GWatch: Integer;
  GWatching: Boolean;

/// <summary>Nebenläufig zu einem Hintergrundbefehl; startet den Server bei Bedarf.</summary>
function RunCommand(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
begin
  Result := (TAtlasIdeHost.ActiveSession <> nil) and
    TAtlasIdeHost.RunServerCommandAsync(GScope, TAtlasFeature.Build, ACommand, AArgumentsJson, ATimeoutMs, ADone);
end;

procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

/// <summary>Hält den Text jedes offenen Projekts fest, das der Teil noch nicht kennt.</summary>
procedure RememberOpened;
var
  mProject, mText: string;
begin
  if GOpened = nil then
  begin
    Exit;
  end;
  for mProject in TAtlasIdeFiles.GroupProjectFiles do
  begin
    if not GOpened.ContainsKey(TPathKeys.KeyOf(mProject)) and TAtlasIdeFiles.SourceText(mProject, mText) and
      (mText <> '') then
    begin
      GOpened.Add(TPathKeys.KeyOf(mProject), mText);
    end;
  end;
end;

/// <summary>Stand davor aus dem Festgehaltenen; Found = False, wenn der Teil das Projekt nie gesehen hat.</summary>
function OpenedBaseline(const AProject: string): TAtlasProjectBaseline;
begin
  Result := Default(TAtlasProjectBaseline);
  Result.Source := TAtlasProjectBaselineSource.Opened;
  Result.Found := (GOpened <> nil) and GOpened.TryGetValue(TPathKeys.KeyOf(AProject), Result.Text);
end;

/// <summary>Stand im Repository (Git HEAD, SVN BASE); im Hintergrund.</summary>
function CommittedText(const AProject: string; out AText: string): Boolean;
var
  mLogic: IAtlasProjectChangesLogic;
  mBytes: TBytes;
begin
  AText := '';
  Result := TAtlasIdeVcs.ForFolder(ExtractFilePath(AProject)).FileAt(AProject, '', mBytes) = TAtlasVcsOutcome.Ok;
  if Result then
  begin
    mLogic := TAtlasProjectChangesReader.Create;
    AText := mLogic.TextOfBytes(mBytes);
    Result := AText <> '';
  end;
end;

procedure LoadBaseline(const AProject: string; const ADone: TProc<TAtlasProjectBaseline>);
var
  mFound: Boolean;
  mText: string;
begin
  mFound := False;
  mText := '';
  if TAtlasIdeVcs.Available and TAtlasIdeVcs.Run(
    procedure
    begin
      mFound := CommittedText(AProject, mText);
    end,
    procedure
    var
      mBaseline: TAtlasProjectBaseline;
    begin
      if mFound then
      begin
        mBaseline := Default(TAtlasProjectBaseline);
        mBaseline.Found := True;
        mBaseline.Text := mText;
        mBaseline.Source := TAtlasProjectBaselineSource.Commit;
        ADone(mBaseline);
      end
      else
      begin
        ADone(OpenedBaseline(AProject));
      end;
    end) then
  begin
    Exit;
  end;
  ADone(OpenedBaseline(AProject));
end;

function ProjectModified(const AProject: string): Boolean;
var
  mModule: IOTAModule;
begin
  mModule := TAtlasIdeFiles.ProjectModule(AProject);
  Result := (mModule <> nil) and TAtlasIdeFiles.ProjectModified(mModule);
end;

/// <summary>Nimmt AChange auf jeder Ebene zurück, auf der die Option in den betroffenen Spalten gesetzt wird.
/// </summary>
function UndoChange(const AProject: string; const AChange: TAtlasProjectChange): TAtlasProjectUndoOutcome;
var
  mLogic: IAtlasProjectChangesLogic;
  mSite: TAtlasProjectChangeSite;
  mCurrent, mNew: string;
  mDone, mFailed: Integer;
begin
  mLogic := TAtlasProjectChangesReader.Create;
  mDone := 0;
  mFailed := 0;
  for mSite in AChange.Sites do
  begin
    if TAtlasIdeOptionLevels.OwnValue(AProject, mSite.IsBase, mSite.Config, mSite.Platform, AChange.Option,
      mCurrent) and mLogic.UndoValue(AChange, mCurrent, mNew) and
      TAtlasIdeOptionLevels.SetOwnValue(AProject, mSite.IsBase, mSite.Config, mSite.Platform, AChange.Option,
      mNew) then
    begin
      Inc(mDone);
    end
    else
    begin
      Inc(mFailed);
    end;
  end;
  Result := TAtlasProjectUndoOutcome.Unavailable;
  if mDone > 0 then
  begin
    Result := TAtlasProjectUndoOutcome.Done;
    if mFailed > 0 then
    begin
      Result := TAtlasProjectUndoOutcome.Partial;
    end;
  end;
end;

{ TAtlasBuildShellProjectChanges }

class procedure TAtlasBuildShellProjectChanges.Start(const AScope: IAtlasModuleScope);
var
  mServices: TAtlasProjectChangesServices;
begin
  GScope := AScope;
  GOpened := TDictionary<string, string>.Create;
  RememberOpened;
  GWatch := TAtlasIdeOpenWatch.RegisterProjects(RememberOpened);
  GWatching := True;
  mServices := Default(TAtlasProjectChangesServices);
  mServices.Logic := TAtlasProjectChangesReader.Create;
  mServices.Run := RunCommand;
  mServices.Project :=
    function: string
    begin
      Result := TAtlasIdeFiles.ActiveProjectFile;
    end;
  mServices.Baseline := LoadBaseline;
  mServices.Modified := ProjectModified;
  mServices.Undo := UndoChange;
  mServices.Message := HostMessage;
  TAtlasIdeProjectChanges.Install(mServices);
  GStarted := True;
end;

class procedure TAtlasBuildShellProjectChanges.Stop;
begin
  TAtlasIdeProjectChanges.Uninstall;
  if GWatching then
  begin
    TAtlasIdeOpenWatch.Unregister(GWatch);
    GWatching := False;
  end;
  FreeAndNil(GOpened);
  GScope := nil;
  GStarted := False;
end;

class function TAtlasBuildShellProjectChanges.Started: Boolean;
begin
  Result := GStarted;
end;

class procedure TAtlasBuildShellProjectChanges.Show;
begin
  TAtlasIdeProjectChanges.Execute;
end;

end.
