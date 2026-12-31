/// <summary>Bereich „Projekte“ in der IDE: Quelle des Bereichs und Anmeldung als Bereich atlas.projects.</summary>
/// <remarks>
/// Bereich „Projekte“ in der IDE (#592): Quelle des Bereichs
/// (IAtlasProjectsSource) und Anmeldung als Bereich atlas.projects der
/// Willkommensseite (bzw. des Fensters „Atlas-Start“).
/// - Liste: zuletzt geöffnete Projekte und Projektgruppen der IDE (Registry
///   &lt;Basis&gt;\Closed Projects), höchstens welcomePage.maxProjects; Schalter
///   welcomePage.projectStatus.
/// - Die Projekt-Zusammenfassungen schreibt der Kern
///   (TAtlasIdeProjectSummaries, #1455), auch ohne Willkommensseite. Der Bereich
///   hört als IAtlasProjectSummaryListener auf Änderungen und zeichnet neu;
///   beim Anzeigen fragt er die Versionsverwaltung über den Kern frisch ab
///   (welcomePage.refreshVcs, je Projekt höchstens einmal je Minute).
/// - Auswahl (#758): Mit eingeschaltetem Projektverlauf oder „Meine Issues“
///   (#765) wählt ein Klick auf eine Zeile das Projekt für diese Bereiche
///   (Doppelklick öffnet); Select meldet ihnen die Änderung.
/// - Schnellaktionen (#764): Die Quelle der Knopfleiste (QuickActions) bekommt
///   jeder Frame; VcsOf liefert ihr den Stand der Versionsverwaltung, Refresh
///   fragt nach Pull neu ab.
/// - Die Willkommensseite startet keinen Server und liest nur lokale Dateien.</remarks>
unit Atlas.IDE.Welcome.Shell.Projects;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Projects.Summary,
  Atlas.IDE.Base.Core.Projects.Summaries,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Welcome.Page.Contract.Sources,
  Atlas.IDE.Base.Foundation.Projects,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Welcome.Page.Contract;

type
  TAtlasIdeProjects = class(TInterfacedObject, IAtlasProjectsSource, IAtlasProjectSummaryListener)
  public const
    /// <summary>Reihenfolge außerhalb des Atlas-Layouts.</summary>
    cOrder = 20;
  private
    FMessage: TAtlasMessageSink;
    FStopped: Boolean;
    // Hört auf die Zusammenfassungen des Kerns (#1455), solange der Bereich läuft.
    FListening: IAtlasRegistration;
    // Für den Projektverlauf gewähltes Projekt (#758); '' = keins.
    FSelected: string;
    // Quelle der Schnellaktionen (#764); nil = keine Knöpfe.
    FQuickActions: IAtlasQuickActionsSource;
    /// <summary>Lässt „Projekte“ und den Projektverlauf neu zeichnen, solange nicht angehalten.</summary>
    procedure Changed;
    /// <summary>Ist der Projektverlauf eingeschaltet?</summary>
    class function TrendsOn: Boolean; static;
    /// <summary>Ist das Projekt AFileName in der IDE geöffnet?</summary>
    class function ProjectOpen(const AFileName: string): Boolean; static;
    /// <summary>Projekt-Zusammenfassungen des Kerns.</summary>
    class function Summaries: TAtlasIdeProjectSummaries; static;
  public
    /// <summary>AMessage: Zeile in die Meldungsansicht.</summary>
    constructor Create(const AMessage: TProc<string>);
    destructor Destroy; override;
    /// <summary>Bereich und Fabrik anmelden, auf die Zusammenfassungen hören.</summary>
    procedure Start;
    /// <summary>Alles abmelden (beim Entladen); danach wirkungslos.</summary>
    procedure Stop;
    /// <summary>Anmeldung des Bereichs „Projekte“ mit Titel, Spalte und Schalter.</summary>
    function Section: TAtlasWelcomeSection;
    /// <summary>Stand der Versionsverwaltung von AProject: frisch abgefragt (diese Sitzung), sonst aus der
    /// Zusammenfassung; Empty ohne (#764).</summary>
    function VcsOf(const AProject: string): TAtlasProjectVcs;
    /// <summary>Branch und Änderungen von AProject jetzt neu abfragen (nach Pull, #764), auch innerhalb der Minute.
    /// </summary>
    procedure Refresh(const AProject: string);
    { IAtlasProjectSummaryListener }
    /// <inheritdoc/>
    procedure SummaryChanged(const AProject: string);
    { IAtlasProjectsSource }
    /// <inheritdoc/>
    function Entries: TAtlasProjectEntries;
    /// <inheritdoc/>
    procedure Open(const AProject: string);
    /// <inheritdoc/>
    procedure OpenAt(const AProject: string; const ATarget: TAtlasProjectLocation);
    /// <inheritdoc/>
    procedure OpenFolder(const AProject: string);
    /// <inheritdoc/>
    procedure CreateBranch(const AProject: string);
    /// <summary>„Arbeitskopien …“ (#1292): Tabelle; danach die Zeile neu abfragen.</summary>
    procedure ShowWorkingCopies(const AProject: string);
    /// <inheritdoc/>
    function WorkingCopies: Boolean;
    /// <inheritdoc/>
    procedure Remove(const AProject: string);
    /// <inheritdoc/>
    procedure Shown;
    /// <inheritdoc/>
    function Selectable: Boolean;
    /// <inheritdoc/>
    procedure Select(const AProject: string);
    /// <inheritdoc/>
    function Selected: string;
    /// <summary>Quelle der Schnellaktionen (#764) für neue Frames; vor Start setzen.</summary>
    property QuickActions: IAtlasQuickActionsSource read FQuickActions write FQuickActions;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.ShellAPI,
  System.Classes,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Welcome.Shell.Settings,
  Atlas.IDE.Welcome.Shell.Texts,
  Atlas.IDE.Welcome.Page.Hosting.Frame,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Results.Commands,
  Atlas.IDE.Base.Core.VersionControl,
  Atlas.IDE.Welcome.Shell.Search,
  Atlas.IDE.Welcome.Page.Hosting.Projects,
  Atlas.IDE.Welcome.Foundation.Ids,
  Atlas.IDE.Welcome.Shell.PageAccess;

{ TAtlasIdeProjects }

constructor TAtlasIdeProjects.Create(const AMessage: TProc<string>);
begin
  inherited Create;
  FMessage := TAtlasMessageSink.Create(AMessage);
end;

destructor TAtlasIdeProjects.Destroy;
begin
  Stop;
  inherited;
end;

procedure TAtlasIdeProjects.Changed;
begin
  if FStopped then
  begin
    Exit;
  end;
  TAtlasWelcomeSections.Default.Changed(TAtlasWelcomeIds.cProjects);
  // Der Projektverlauf (#758) liest dieselben Zusammenfassungen und folgt der Auswahl.
  TAtlasWelcomeSections.Default.Changed(TAtlasWelcomeIds.cHistory);
  // Ebenso die Testergebnisse (#763, Abschnitt "tests" und Branch für den Multibranch-Job).
  TAtlasWelcomeSections.Default.Changed(TAtlasWelcomeIds.cTests);
  // Und „Meine Issues“ (#765): Auswahl, Branch (Branch → Ticket) und Art der Versionsverwaltung.
  TAtlasWelcomeSections.Default.Changed(TAtlasWelcomeIds.cIssues);
  // Die Versionen gehören ebenfalls zum gewählten Projekt.
  TAtlasWelcomeSections.Default.Changed(TAtlasWelcomeIds.cVersions);
end;

class function TAtlasIdeProjects.TrendsOn: Boolean;
begin
  Result := TAtlasSettings.Current.WelcomePageTrends;
end;

class function TAtlasIdeProjects.ProjectOpen(const AFileName: string): Boolean;
var
  mModules: IOTAModuleServices;
begin
  Result := Supports(BorlandIDEServices, IOTAModuleServices, mModules) and (mModules.FindModule(AFileName) <> nil);
end;

class function TAtlasIdeProjects.Summaries: TAtlasIdeProjectSummaries;
begin
  Result := TAtlasIdeProjectSummaries.Current;
end;

procedure TAtlasIdeProjects.Start;
var
  mKeep: IAtlasProjectsSource;
begin
  FStopped := False;
  mKeep := Self;
  TAtlasWelcomeViews.Register(TAtlasWelcomeIds.cProjects,
    function(AOwner: TComponent): TAtlasWelcomeSectionFrame
    var
      Frame: TAtlasWelcomeProjectsFrame;
    begin
      Frame := TAtlasWelcomeProjectsFrame.Create(AOwner);
      Frame.Source := mKeep;
      // Schnellaktionen (#764): dieselbe Quelle für jeden Frame.
      Frame.QuickActions := QuickActions;
      Result := Frame;
    end);
  TAtlasWelcomeSections.Default.Add(Section);
  // Zusammenfassungen schreibt der Kern (#1455); der Bereich zeichnet nach jeder Änderung neu.
  FListening := AtlasModuleRegistry.Provide(IAtlasProjectSummaryListener, Self as IAtlasProjectSummaryListener);
end;

procedure TAtlasIdeProjects.Stop;
begin
  if FStopped then
  begin
    Exit;
  end;
  FStopped := True;
  if FListening <> nil then
  begin
    FListening.Revoke;
  end;
  FListening := nil;
  TAtlasWelcomeViews.Unregister(TAtlasWelcomeIds.cProjects);
  TAtlasWelcomeSections.Default.Remove(TAtlasWelcomeIds.cProjects);
  FQuickActions := nil;
end;

function TAtlasIdeProjects.Section: TAtlasWelcomeSection;
begin
  Result := TAtlasWelcomeSection.Create(TAtlasWelcomeIds.cProjects,
    TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.WelcomeProjectsTitle), cOrder, TAtlasWelcomeColumn.Left,
    function: Boolean
    begin
      Result := TAtlasWelcomeSettings.Current.WelcomePageProjectStatus;
    end);
end;

function TAtlasIdeProjects.VcsOf(const AProject: string): TAtlasProjectVcs;
begin
  Result := TAtlasProjectVcs.Empty;
  if not FStopped and (Summaries <> nil) then
  begin
    Result := Summaries.VcsOf(AProject);
  end;
end;

procedure TAtlasIdeProjects.Refresh(const AProject: string);
begin
  if not FStopped and (Summaries <> nil) then
  begin
    Summaries.Refresh(AProject);
  end;
end;

procedure TAtlasIdeProjects.SummaryChanged(const AProject: string);
begin
  Changed;
end;

function TAtlasIdeProjects.Entries: TAtlasProjectEntries;
var
  mRecent: TArray<string>;
  mIndex: Integer;
  mVcs: TAtlasProjectVcs;
  mRoot: string;
  mSummaries: TAtlasIdeProjectSummaries;
begin
  Result := nil;
  if FStopped then
  begin
    Exit;
  end;
  mRecent := nil;
  try
    mRecent := TAtlasIdeWelcomeSearch.ClosedProjects;
  except
    // Registry nicht lesbar: leere Liste statt eines Fehlers in der Willkommensseite.
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.WelcomePage, E);
  end;
  mRoot := TAtlasIdeProjectSummaries.Folder;
  Result := TAtlasPageRules.Cards.ProjectEntries(mRecent,
    function(const AProject: string; out ASummary: TAtlasProjectSummary): Boolean
    begin
      Result := TAtlasProjectSummaries.Load(mRoot, AProject, ASummary);
    end,
    TAtlasWelcomeSettings.Current.WelcomePageMaxProjects);
  mSummaries := Summaries;
  if mSummaries = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to High(Result) do
  begin
    if mSummaries.LiveVcs(Result[mIndex].Project, mVcs) then
    begin
      Result[mIndex].Summary.Vcs := mVcs;
      Result[mIndex].VcsFresh := True;
    end;
    Result[mIndex].VcsQuerying := mSummaries.Querying(Result[mIndex].Project);
  end;
end;

procedure TAtlasIdeProjects.Open(const AProject: string);
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    var
      Actions: IOTAActionServices;
    begin
      if not FileExists(AProject) then
      begin
        FMessage.Say(TAtlasWelcomeShellStrings.Fmt(TAtlasWelcomeShellTextId.WelcomeProjectsMissing, [AProject]));
        Exit;
      end;
      if Supports(BorlandIDEServices, IOTAActionServices, Actions) then
      begin
        TAtlasGuard.RunIde(
          procedure
          begin
            Actions.OpenProject(AProject, True);
          end);
      end;
    end);
end;

procedure TAtlasIdeProjects.OpenAt(const AProject: string; const ATarget: TAtlasProjectLocation);
var
  mTarget: TAtlasProjectLocation;
begin
  mTarget := ATarget;
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    var
      Actions: IOTAActionServices;
      Line, Column: Integer;
    begin
      if not FileExists(AProject) then
      begin
        FMessage.Say(TAtlasWelcomeShellStrings.Fmt(TAtlasWelcomeShellTextId.WelcomeProjectsMissing, [AProject]));
        Exit;
      end;
      // Erst das Projekt (wie die Liste der IDE), dann die erste Meldung.
      if not ProjectOpen(AProject) and Supports(BorlandIDEServices, IOTAActionServices, Actions) then
      begin
        TAtlasGuard.RunIde(
          procedure
          begin
            Actions.OpenProject(AProject, True);
          end);
      end;
      if mTarget.IsEmpty or not FileExists(mTarget.FileName) then
      begin
        Exit;
      end;
      // Die Zusammenfassung zählt ab 1, der Editor ab 0.
      Line := mTarget.Line - 1;
      if Line < 0 then
      begin
        Line := 0;
      end;
      Column := mTarget.Column - 1;
      if Column < 0 then
      begin
        Column := 0;
      end;
      TAtlasIdeResults.Open(mTarget.FileName, Line, Column);
    end);
end;

procedure TAtlasIdeProjects.OpenFolder(const AProject: string);
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      if FileExists(AProject) then
      begin
        // Explorer mit markierter Projektdatei.
        ShellExecute(0, 'open', 'explorer.exe', PChar('/select,"' + AProject + '"'), nil, SW_SHOWNORMAL);
      end
      else if DirectoryExists(ExtractFileDir(AProject)) then
      begin
        ShellExecute(0, 'open', PChar(ExtractFileDir(AProject)), nil, nil, SW_SHOWNORMAL);
      end
      else
      begin
        FMessage.Say(TAtlasWelcomeShellStrings.Fmt(TAtlasWelcomeShellTextId.WelcomeProjectsMissing, [AProject]));
      end;
    end);
end;

procedure TAtlasIdeProjects.CreateBranch(const AProject: string);
var
  mKeep: IAtlasProjectsSource;
  mProject: string;
begin
  // Dialog „Branch anlegen“ (#1288); danach Branch und Änderungen der Zeile neu abfragen.
  mKeep := Self;
  mProject := AProject;
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      TAtlasIdeVcs.Dialogs.CreateBranchFor(mProject,
        procedure
        begin
          // mKeep hält den Bereich bis hierher; nach dem Beenden nichts mehr abfragen.
          if (mKeep <> nil) and not FStopped then
          begin
            Refresh(mProject);
          end;
        end);
    end);
end;

procedure TAtlasIdeProjects.ShowWorkingCopies(const AProject: string);
var
  mKeep: IAtlasProjectsSource;
  mProject: string;
begin
  mKeep := Self;
  mProject := AProject;
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      TAtlasIdeVcs.Dialogs.ShowWorkingCopies(mProject,
        procedure
        begin
          // mKeep hält den Bereich bis hierher; nach dem Beenden nichts mehr abfragen.
          if (mKeep <> nil) and not FStopped then
          begin
            Refresh(mProject);
          end;
        end);
    end);
end;

function TAtlasIdeProjects.WorkingCopies: Boolean;
begin
  Result := TAtlasSettings.Current.VcsExternalsShow;
end;

procedure TAtlasIdeProjects.Remove(const AProject: string);
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      // Nur dieser Bereich: Die Liste „Zuletzt geöffnet“ der IDE bleibt unverändert.
      if Summaries <> nil then
      begin
        Summaries.SetHidden(AProject, True);
      end;
    end);
end;

procedure TAtlasIdeProjects.Shown;
var
  mEntry: TAtlasProjectEntry;
begin
  if FStopped or (Summaries = nil) or not TAtlasSettings.Current.WelcomePageRefreshVcs then
  begin
    Exit;
  end;
  for mEntry in Entries do
  begin
    Summaries.QueryIfStale(mEntry.Project);
  end;
end;

function TAtlasIdeProjects.Selectable: Boolean;
begin
  // Ohne Projektverlauf und „Meine Issues“ (#765) hat eine Auswahl keinen Zweck: Klick öffnet wie bisher (#592).
  Result := not FStopped and (TrendsOn or TAtlasSettings.Current.WelcomePageIssues);
end;

procedure TAtlasIdeProjects.Select(const AProject: string);
begin
  if FStopped or (TAtlasProjectSummaries.NormalizedPath(AProject) = TAtlasProjectSummaries.NormalizedPath(FSelected))
  then
  begin
    Exit;
  end;
  FSelected := AProject;
  Changed;
end;

function TAtlasIdeProjects.Selected: string;
begin
  Result := FSelected;
end;

end.
