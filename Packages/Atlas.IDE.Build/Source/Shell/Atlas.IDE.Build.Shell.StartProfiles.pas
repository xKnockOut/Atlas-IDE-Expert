/// <summary>Startprofile in der IDE: setzt den Ablauf mit Startoptionen, Meldungen, Fenster, Statusfeld und Takt
/// zusammen.</summary>
/// <remarks>
/// Startprofile (#575) in der IDE: setzt den Ablauf (Atlas.IDE.Build.StartProfiles.Providers.Coordinator) mit dem
/// zusammen, was nur die IDE kann: Startoptionen und .atlas aus Base, Meldungen, Fenster des Features
/// (Atlas.IDE.Build.StartProfiles.Hosting.Service), Statusfeld und Takt. Den Ablauf gibt es auch ohne laufenden Teil
/// StartProfiles (Willkommensseite, #764); er lebt bis zum Abmelden des Moduls (Release). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.StartProfiles;

interface

uses
  Atlas.IDE.Build.StartProfiles.Contract;

type
  TAtlasBuildShellStartProfiles = class
  public
    /// <summary>Ablauf der Startprofile; legt ihn beim ersten Aufruf an.</summary>
    class function Coordinator: IAtlasStartProfiles; static;
    /// <summary>Statusfeld und Takt anlegen (Teil StartProfiles der Feature-Tabelle).</summary>
    class procedure Start; static;
    /// <summary>Takt anhalten und das Statusfeld entfernen.</summary>
    class procedure Stop; static;
    /// <summary>Ist der Teil der Startprofile gestartet?</summary>
    class function Started: Boolean; static;
    /// <summary>Namen der Projektaufgaben für den Dialog „Startprofile bearbeiten“ (before und after); die
    /// Zusammensetzung des Moduls kennt den Läufer der Aufgaben, dieser Teil nicht (kein Zyklus). nil = keine.
    /// </summary>
    class procedure UseTaskNames(const AValue: TAtlasStartTaskNames); static;
    /// <summary>Beim Abmelden des Moduls: Takt und Ablauf freigeben.</summary>
    class procedure Release; static;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  ToolsAPI,
  Atlas.Plugin.Commands.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.Plugin.StartProfiles.Store,
  Atlas.IDE.Build.Shell.Settings,
  Atlas.IDE.Build.StartProfiles.Contract.Edit,
  Atlas.IDE.Build.StartProfiles.Hosting.EditDialog,
  Atlas.IDE.Build.StartProfiles.Hosting.Service,
  Atlas.IDE.Build.StartProfiles.Providers.Coordinator,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Projects.StartOptions,
  Atlas.ToolsApi.Projects.TeamFile;

const
  cStartProfileExtra = 'startProfile';

var
  GStartProfiles: IAtlasStartProfiles;
  GStartProfileTicker: TAtlasIdeStartProfileTicker;
  GTaskNames: TAtlasStartTaskNames;

/// <summary>Startoptionen und .atlas aus Base.</summary>
procedure AddAccess(var AHost: TAtlasStartProfileHost);
begin
  AHost.Access.Folder := TAtlasIdeStartOptions.Folder;
  AHost.Access.TeamOf :=
    function(const AProject: string): TAtlasTeamSettings
    begin
      // ForProject ist leer, wenn die Projektdatei (#486) ausgeschaltet ist.
      Result := TAtlasIdeTeamFile.ForProject(AProject);
    end;
  AHost.Access.ReadOptions :=
    function(const AProject: string; out AOptions: TAtlasStartOptions): Boolean
    var
      mProject: IOTAProject;
    begin
      AOptions := Default(TAtlasStartOptions);
      mProject := TAtlasIdeStartOptions.FindProject(AProject);
      Result := mProject <> nil;
      if Result then
      begin
        TAtlasIdeStartOptions.ReadOptions(mProject, AOptions);
      end;
    end;
  AHost.Access.WriteOptions :=
    function(const AProject: string; const AOptions: TAtlasStartOptions; out AReason: string): Boolean
    var
      mProject: IOTAProject;
    begin
      AReason := '';
      mProject := TAtlasIdeStartOptions.FindProject(AProject);
      if mProject = nil then
      begin
        AReason := TAtlasStrings.Fmt(TAtlasTextId.StartProfilesNotOpen, [ExtractFileName(AProject)]);
        Exit(False);
      end;
      Result := TAtlasIdeStartOptions.WriteOptions(mProject, AOptions, AReason);
    end;
end;

/// <summary>Projekte der IDE: aktives, öffnen, temporär, aktiv machen.</summary>
procedure AddProjects(var AHost: TAtlasStartProfileHost);
begin
  AHost.ActiveProject :=
    function: TAtlasStartProject
    var
      mProject: IOTAProject;
    begin
      Result := Default(TAtlasStartProject);
      mProject := TAtlasIdeStartOptions.ActiveProject;
      if mProject <> nil then
      begin
        Result.FileName := mProject.FileName;
        Result.Configuration := mProject.CurrentConfiguration;
        Result.Platform := mProject.CurrentPlatform;
      end;
    end;
  AHost.OpenProject :=
    function(const AFileName: string; out AOpened: string): Boolean
    var
      mProject: IOTAProject;
    begin
      AOpened := '';
      mProject := TAtlasIdeStartOptions.FindProject(AFileName);
      Result := mProject <> nil;
      if Result then
      begin
        AOpened := mProject.FileName;
      end;
    end;
  AHost.TemporaryProject :=
    function: string
    begin
      Result := TAtlasIdeStartOptions.TemporaryProject;
    end;
  AHost.RecoverTemporary :=
    procedure(AFileName: string)
    var
      mProject: IOTAProject;
    begin
      mProject := TAtlasIdeStartOptions.FindProject(AFileName);
      if mProject <> nil then
      begin
        TAtlasIdeStartOptions.RecoverTemporary(mProject);
      end;
    end;
  AHost.MakeActive :=
    procedure(AFileName: string)
    var
      mProject: IOTAProject;
    begin
      mProject := TAtlasIdeStartOptions.FindProject(AFileName);
      if mProject <> nil then
      begin
        TAtlasIdeStartOptions.MakeActive(mProject);
      end;
    end;
end;

/// <summary>Meldungen, Debugger, Ausführen und die Fenster des Features.</summary>
procedure AddWindows(var AHost: TAtlasStartProfileHost);
begin
  AHost.Say :=
    procedure(AText: string)
    begin
      TAtlasIdeStartOptions.Say(AText);
    end;
  AHost.Debugging :=
    function: Boolean
    begin
      Result := TAtlasIdeStartOptions.Debugging;
    end;
  AHost.Execute :=
    function(ADebugger: Boolean; out AReason: string): Boolean
    begin
      Result := TAtlasIdeStartOptions.Execute(ADebugger, AReason);
    end;
  AHost.OpenTeamFile :=
    procedure
    begin
      TAtlasIdeTeamFile.OpenInEditor;
    end;
  AHost.OpenFile :=
    procedure(AFileName: string)
    begin
      TAtlasIdeStartProfileWindows.OpenFile(AFileName);
    end;
  AHost.AskName :=
    function(const ATitle, APrompt: string; var AName: string): Boolean
    begin
      Result := TAtlasIdeStartProfileWindows.AskName(ATitle, APrompt, AName);
    end;
  AHost.ShowPicker :=
    procedure(const ACommands: TArray<TAtlasCommand>; const AOnPick: TProc<string>)
    begin
      TAtlasIdeStartProfileWindows.ShowPicker(ACommands, AOnPick, TAtlasIdeHost.PopupArea);
    end;
  AHost.TaskNames :=
    function(const AProject: string): TArray<string>
    begin
      Result := nil;
      if Assigned(GTaskNames) then
      begin
        Result := GTaskNames(AProject);
      end;
    end;
  AHost.EditProfiles :=
    function(const AModel: IAtlasStartEditModel; const ATexts: TAtlasStartEditDialogTexts;
      const AProjectName: string): TAtlasStartEditOutcome
    begin
      Result := TAtlasStartEditDialog.Execute(AModel, ATexts, AProjectName);
    end;
end;

/// <summary>Was der Ablauf der Startprofile von der IDE braucht: Base (Startoptionen, .atlas, Meldungen) und die
/// Fenster des Features.</summary>
function StartProfileHost: TAtlasStartProfileHost;
begin
  Result := Default(TAtlasStartProfileHost);
  AddAccess(Result);
  AddProjects(Result);
  AddWindows(Result);
end;

procedure ShowStartProfileStatus(const AText, AHint: string);
begin
  if (AText = '') or not TAtlasBuildShellSettings.Current.StartProfilesStatusField then
  begin
    TAtlasIdeHost.SetStatusExtra(cStartProfileExtra, '');
    Exit;
  end;
  TAtlasIdeHost.SetStatusField(cStartProfileExtra, AText, AHint,
    procedure(APoint: TPoint)
    begin
      TAtlasBuildShellStartProfiles.Coordinator.ShowPicker;
    end);
end;

{ TAtlasBuildShellStartProfiles }

class function TAtlasBuildShellStartProfiles.Coordinator: IAtlasStartProfiles;
begin
  if GStartProfiles = nil then
  begin
    GStartProfiles := TAtlasStartProfileCoordinator.Create(StartProfileHost);
  end;
  Result := GStartProfiles;
end;

class procedure TAtlasBuildShellStartProfiles.Start;
begin
  Coordinator.SetStatusHandler(ShowStartProfileStatus);
  Coordinator.Start;
  GStartProfileTicker := TAtlasIdeStartProfileTicker.Create(
    procedure
    begin
      TAtlasBuildShellStartProfiles.Coordinator.Tick;
    end);
end;

class procedure TAtlasBuildShellStartProfiles.Stop;
begin
  FreeAndNil(GStartProfileTicker);
  if GStartProfiles <> nil then
  begin
    // Stop meldet noch Text '' und entfernt so das Feld; danach kein Empfänger mehr.
    GStartProfiles.Stop;
    GStartProfiles.SetStatusHandler(nil);
  end;
  TAtlasIdeHost.SetStatusExtra(cStartProfileExtra, '');
end;

class function TAtlasBuildShellStartProfiles.Started: Boolean;
begin
  Result := (GStartProfiles <> nil) and GStartProfiles.Started;
end;

class procedure TAtlasBuildShellStartProfiles.UseTaskNames(const AValue: TAtlasStartTaskNames);
begin
  GTaskNames := AValue;
end;

class procedure TAtlasBuildShellStartProfiles.Release;
begin
  FreeAndNil(GStartProfileTicker);
  GStartProfiles := nil;
  GTaskNames := nil;
end;

end.
