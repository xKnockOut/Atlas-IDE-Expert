/// <summary>Quellen der Bereiche der Willkommensseite anlegen und mit Base und anderen Modulen verbinden.</summary>
/// <remarks>
/// Quellen der Bereiche der Willkommensseite (#753) anlegen und verbinden:
/// „Neu in Atlas“, „Projekte“, „Projektverlauf“, „Nicht gesichert“,
/// Schnellaktionen, „Weiterarbeiten“ mit dem Reiter „Issues“, Zustand,
/// „Atlas entdecken“, Hilfe und Einrichtung. Die Dienste kommen von Base
/// (TAtlasIdeHost) und anderen Modulen (TAtlasWelcomeNeighbors). Dazu die Ziele
/// der Ereignisse anderer Module (Aufgaben, Testläufe, Befehlsnutzung).</remarks>
unit Atlas.IDE.Welcome.Shell.Composition.Sources;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Commands.Palette,
  Atlas.IDE.Welcome.Shell.Composition.Areas,
  Atlas.IDE.Welcome.Adapters.Continue.Issues,
  Atlas.IDE.Welcome.Adapters.Listener;

type
  /// <summary>Führt AProc als benannten Schritt aus (Startzeiten in atlas.log).</summary>
  TAtlasWelcomeStep = reference to procedure(const AName: string; const AProc: TProc);

  TAtlasWelcomeSourcesBuild = class
  public
    /// <summary>Warnung in der Meldungsansicht.</summary>
    class procedure Warn(AText: string); static;
    /// <summary>Führt den Befehl AId der IDE aus.</summary>
    class procedure Execute(AId: string); static;
    /// <summary>Befehle der Palette.</summary>
    class function PaletteCommands: TArray<TAtlasCommand>; static;
    /// <summary>„Neu in Atlas“ (#756), „Projekte“ (#592), „Projektverlauf“ (#758) und „Nicht gesichert“ (#762).
    /// </summary>
    class procedure StartProjectSections(AAreas: TAtlasIdeWelcomeSources; const AStep: TAtlasWelcomeStep); static;
    /// <summary>Schnellaktionen (#764), „Weiterarbeiten“ (#755), Zustand (#754), „Atlas entdecken“ (#757), Hilfe
    /// (#766) und Einrichtung (#759).</summary>
    class procedure StartWorkSections(AAreas: TAtlasIdeWelcomeSources; const AStep: TAtlasWelcomeStep); static;
    /// <summary>Reiter „Issues“ der Quellen; nil ohne Quellen oder ohne „Weiterarbeiten“.</summary>
    class function Issues(AAreas: TAtlasIdeWelcomeSources): TAtlasIdeContinueIssues; static;
    /// <summary>Ereignisse anderer Module an die Quellen, die ACurrent gerade liefert; ohne (nil) fallen sie weg.
    /// </summary>
    class function ListenerHooks(const ACurrent: TFunc<TAtlasIdeWelcomeSources>): TAtlasWelcomeListenerHooks;
      static;
  end;

implementation

uses
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.Base.Foundation.BuildTools,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Modules.BaseServices,
  Atlas.IDE.Welcome.Adapters.WhatsNew,
  Atlas.IDE.Welcome.Adapters.Projects,
  Atlas.IDE.Welcome.Adapters.Trends,
  Atlas.IDE.Welcome.Adapters.Unsaved,
  Atlas.IDE.Welcome.Adapters.QuickActions,
  Atlas.IDE.Welcome.Adapters.Continue,
  Atlas.IDE.Welcome.Adapters.Continue.Host,
  Atlas.IDE.Welcome.Adapters.State,
  Atlas.IDE.Welcome.Adapters.Discover,
  Atlas.IDE.Welcome.Adapters.Help,
  Atlas.IDE.Welcome.Adapters.Setup,
  Atlas.IDE.Welcome.Shell.Neighbors,
  Atlas.IDE.Welcome.Page.Contract.Access,
  Atlas.IDE.Welcome.Page.Providers.ContinueWork,
  Atlas.IDE.Welcome.Shell.AdapterAccess,
  Atlas.IDE.Welcome.Shell.DiscoverUsage,
  Atlas.IDE.Welcome.Shell.Composition.SourceParts;

procedure Note(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

function PaletteHas(AId: string): Boolean;
var
  mCommand: TAtlasCommand;
begin
  Result := False;
  for mCommand in TAtlasIdeHost.PaletteCommands do
  begin
    Result := Result or SameText(mCommand.Id, AId);
  end;
end;

procedure TryCommand(AId: string);
begin
  TAtlasIdeDiscover.TryCommand(AId);
end;

procedure ShowKeys;
begin
  TAtlasIdeHost.ShowKeyMap;
end;

procedure ShowVcsServer(AFolder: string);
begin
  TAtlasBaseServices.SettingsPages.ShowVcsServer(AFolder);
end;

/// <summary>Schnellaktionen (#764) mit dem Stand aus „Projekte“ und den Diensten anderer Module.</summary>
function CreateQuickActions(const APage: TAtlasPageAccess; ASource: TAtlasIdeProjects): TAtlasIdeQuickActions;
var
  mProjects: TAtlasQuickProjects;
begin
  mProjects := Default(TAtlasQuickProjects);
  if ASource <> nil then
  begin
    mProjects.VcsOf :=
      function(AProject: string): TAtlasProjectVcs
      begin
        Result := ASource.VcsOf(AProject);
      end;
    mProjects.OpenFolder :=
      procedure(AProject: string)
      begin
        ASource.OpenFolder(AProject);
      end;
    mProjects.Refresh :=
      procedure(AProject: string)
      begin
        ASource.Refresh(AProject);
      end;
  end;
  Result := TAtlasIdeQuickActions.Create(APage, TAtlasWelcomeSourceParts.QuickActions, mProjects, Note);
  Result.Hooks := TAtlasWelcomeNeighbors.QuickActionHooks;
end;

{ TAtlasWelcomeSourcesBuild }

class procedure TAtlasWelcomeSourcesBuild.Warn(AText: string);
begin
  TAtlasIdeHost.Warning(AText);
end;

class procedure TAtlasWelcomeSourcesBuild.Execute(AId: string);
begin
  TAtlasIdeHost.ExecuteCommand(AId);
end;

class function TAtlasWelcomeSourcesBuild.PaletteCommands: TArray<TAtlasCommand>;
begin
  Result := TAtlasIdeHost.PaletteCommands;
end;

class procedure TAtlasWelcomeSourcesBuild.StartProjectSections(AAreas: TAtlasIdeWelcomeSources;
  const AStep: TAtlasWelcomeStep);
var
  mPage: TAtlasPageAccess;
begin
  mPage := TAtlasWelcomeAdapterAccess.All(AAreas.Sections);
  AStep('WhatsNew',
    procedure
    begin
      AAreas.WhatsNew := TAtlasIdeWhatsNew.Create(mPage, PaletteHas, Execute, Warn,
        TAtlasWelcomeSourceParts.NewsTitle());
    end);
  AStep('Projects',
    procedure
    begin
      AAreas.Projects := TAtlasIdeProjects.Create(mPage, Warn);
    end);
  AStep('Trends',
    procedure
    begin
      AAreas.Trends := TAtlasIdeTrends.Create(mPage, AAreas.Projects, TAtlasWelcomeSourceParts.TrendsTitle());
    end);
  AStep('Unsaved',
    procedure
    begin
      AAreas.Unsaved := TAtlasIdeUnsaved.Create(mPage, Warn, TAtlasWelcomeSourceParts.PushConfirm());
    end);
end;

class procedure TAtlasWelcomeSourcesBuild.StartWorkSections(AAreas: TAtlasIdeWelcomeSources;
  const AStep: TAtlasWelcomeStep);
var
  mPage: TAtlasPageAccess;
begin
  mPage := TAtlasWelcomeAdapterAccess.All(AAreas.Sections);
  // Meldungen tragen Pfade und gehen deshalb nur in die Meldungsansicht.
  AStep('QuickActions',
    procedure
    begin
      AAreas.QuickActions := CreateQuickActions(mPage, AAreas.Projects);
    end);
  AStep('Continue',
    procedure
    begin
      AAreas.ContinueWork := TAtlasIdeContinue.Create(mPage, Warn,
        TAtlasContinueWork.Create(TAtlasIdeContinueHost.Create(mPage, Warn)),
        TAtlasWelcomeSourceParts.Issues(mPage));
      AAreas.ContinueWork.OnServerAccess := ShowVcsServer;
    end);
  AStep('State',
    procedure
    begin
      AAreas.State := TAtlasIdeWelcomeState.CreateForHost(mPage);
    end);
  AStep('Discover',
    procedure
    begin
      AAreas.Discover := TAtlasIdeDiscover.Create(mPage, TAtlasWelcomeDiscoverUsage.Source(),
        TAtlasWelcomeDiscoverUsage.TitleText(), PaletteCommands, TryCommand, Warn);
    end);
  AStep('Help',
    procedure
    begin
      AAreas.Help := TAtlasIdeHelp.Create(mPage, ShowKeys, TAtlasWelcomeSourceParts.HelpTitle());
    end);
  AStep('Setup',
    procedure
    begin
      AAreas.Setup := TAtlasIdeSetup.Create(mPage, Note, TAtlasWelcomeSourceParts.Setup);
    end);
end;

class function TAtlasWelcomeSourcesBuild.Issues(AAreas: TAtlasIdeWelcomeSources): TAtlasIdeContinueIssues;
begin
  Result := nil;
  if (AAreas <> nil) and (AAreas.ContinueWork <> nil) then
  begin
    Result := AAreas.ContinueWork.Issues as TAtlasIdeContinueIssues;
  end;
end;

class function TAtlasWelcomeSourcesBuild.ListenerHooks(const ACurrent: TFunc<TAtlasIdeWelcomeSources>):
  TAtlasWelcomeListenerHooks;
var
  mCurrent: TFunc<TAtlasIdeWelcomeSources>;
begin
  mCurrent := ACurrent;
  Result := Default(TAtlasWelcomeListenerHooks);
  Result.TaskFinished :=
    procedure(AProject: string; AResult: TAtlasTaskResult)
    var
      mAreas: TAtlasIdeWelcomeSources;
    begin
      mAreas := mCurrent();
      if (mAreas <> nil) and (mAreas.QuickActions <> nil) then
      begin
        mAreas.QuickActions.TaskFinished(AProject, AResult);
      end;
    end;
  // Ergebnis in der Zeile des Projekts; die Karte Tests (#763) liest die Projekt-Zusammenfassung.
  Result.TestsFinished :=
    procedure(AProject: string; APassed, AFailed: Integer)
    var
      mAreas: TAtlasIdeWelcomeSources;
    begin
      mAreas := mCurrent();
      if (mAreas <> nil) and (mAreas.QuickActions <> nil) then
      begin
        mAreas.QuickActions.TestsFinished(AProject, APassed, AFailed);
      end;
    end;
  Result.UsageReset :=
    procedure
    var
      mAreas: TAtlasIdeWelcomeSources;
    begin
      mAreas := mCurrent();
      if (mAreas <> nil) and (mAreas.Discover <> nil) then
      begin
        mAreas.Discover.Refresh;
      end;
    end;
end;

end.
