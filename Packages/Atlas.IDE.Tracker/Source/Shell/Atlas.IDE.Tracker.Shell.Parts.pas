unit Atlas.IDE.Tracker.Shell.Parts;

// Teile, Befehle und Menüeinträge des Moduls Tracker (#1455), eigene
// Unit neben Atlas.IDE.Tracker.Shell.Composition, damit die Komposition nur
// anmeldet und die Adapter baut (Rolle Composition). Die Komposition übergibt
// Scope und Zugänge (Install) und reicht Teile, Befehle, Menü, Tasten,
// Einstellungen und Palette ihres Moduls hierher weiter. Die Adapter der Teile
// (Kacheln, Zuhörer, Palette, Kommentar-Hilfe) legt
// Atlas.IDE.Tracker.Shell.HostAdapters an.
// - MyIssues: „Meine Issues“ (#765) mit Vorschau, Beginnen, Board,
//   Zeiterfassung, Anhängen und „Issue anlegen“ (#1268); die Kacheln „Meine
//   Issues“ und „Sprint“ (#1277) und IAtlasIssueCreation für Base (#1355);
//   „Prüfen“ (#2126) hört als IAtlasTestsListener auf das Modul Tests.
// - IssueLinks und BlameIssues: Issue-Kennungen im Code (#1265) und in der
//   Zeilenhistorie (#1275); Base hält die Haken nur, solange BlameIssues läuft
//   (Regel 3).
// - TestResults: Kachel „Testergebnisse“ (#763) mit eigener Verbindung zur
//   Willkommensseite; hört als IAtlasProjectSummaryListener auf Base.
// Ohne MyIssues sind die Befehle des Trackers unsichtbar. Alle Anmeldungen
// laufen über den Scope des Moduls (Regel 4). Hauptthread; nur der Transport
// des Trackers läuft auch im Hintergrund.

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Access,
  Atlas.Plugin.Commands.Contract;

type
  TAtlasTrackerParts = class
  public
    /// <summary>Vor Parts: AScope des Moduls, AAccess Zugang zum Tracker, ACiAccess Zugang zum Build-Server.
    /// </summary>
    class procedure Install(const AScope: IAtlasModuleScope; const AAccess: IAtlasTrackerAccess;
      const ACiAccess: IAtlasCiAccess); static;
    /// <summary>Nach dem Abmelden (alle Teile gestoppt): Scope und Zugänge loslassen.</summary>
    class procedure Uninstall; static;
    class function Parts: TArray<IAtlasFeaturePart>; static;
    class function Commands: TArray<TAtlasModuleCommand>; static;
    class function MenuEntries: TArray<TAtlasMenuEntry>; static;
    class function Keys: TArray<TAtlasModuleKey>; static;
    /// <summary>Geänderte Einstellungen an „Meine Issues“, Sprint und „Testergebnisse“.</summary>
    class procedure ApplySettings; static;
    /// <summary>Issues in der Befehlspalette (#1270); nil ohne „Meine Issues“.</summary>
    class function PaletteSource: IAtlasPaletteSource; static;
  end;

implementation

uses
  System.Types,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Foundation.Host,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.Base.Core.LineChanges,
  Atlas.IDE.Settings.Options,
  Atlas.IDE.Tracker.Issues.IssuePreview,
  Atlas.IDE.Tracker.Issues.Hosting.CodeLinks,
  Atlas.IDE.Tracker.Issues.Hosting.BlameLinks,
  Atlas.IDE.Tracker.Issues.Contract.CodeLinks,
  Atlas.IDE.Tracker.Issues.CodeLinkPlan,
  Atlas.IDE.Tracker.Issues.BlameLinks,
  Atlas.IDE.Tracker.Issues.IssueLookups,
  Atlas.IDE.Tracker.Issues.IssuesContext,
  Atlas.IDE.Tracker.Issues.IssueWorkStatus,
  Atlas.IDE.Tracker.Adapters.IssueWork,
  Atlas.IDE.Tracker.Adapters.KnownErrors,
  Atlas.IDE.Base.Foundation.KnownErrors,
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.Tracker.Issues.KnownErrorSearch,
  Atlas.IDE.Tracker.Issues.IdeMyIssues,
  Atlas.IDE.Tracker.Issues.IdeNewIssue,
  Atlas.IDE.Tracker.Issues.IdeTestResults,
  Atlas.IDE.Tracker.Shell.WelcomeLink,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Shell.Texts,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Tracker.Shell.HostAdapters,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Tracker.Issues.Views,
  Atlas.IDE.Tracker.Issues.Hosting.BoardWindow,
  Atlas.IDE.Tracker.Issues.Hosting.FlowWindow,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Hosting.Prompts,
  Atlas.IDE.Tracker.Issues.Hosting.Host,
  Atlas.IDE.Tracker.Issues.Hosting.Notice,
  Atlas.IDE.Tracker.Issues.Hosting.TimeDialog,
  Atlas.IDE.Tracker.Issues.Hosting.EndDialog,
  Atlas.IDE.Tracker.Issues.Hosting.LinkDialogs,
  Atlas.IDE.Tracker.Issues.Hosting.AttachDialog,
  Atlas.IDE.Tracker.Issues.Hosting.ReviewDialog,
  Atlas.IDE.Tracker.Issues.Hosting.NewIssueDialog,
  Atlas.IDE.Tracker.Issues.Hosting.NewIssuePlace,
  Atlas.IDE.Tracker.Shell.IssueServices,
  Atlas.IDE.Tracker.Issues.Contract.Welcome,
  Atlas.IDE.Tracker.Issues.Contract.TestResults,
  Atlas.IDE.Tracker.Shell.TestActions,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.IDE.Foundation.TeamFile,
  Atlas.IDE.Projects.Summaries,
  Atlas.IDE.Base.Foundation.MouseHistory,
  Atlas.IDE.Base.Core.MouseHistory,
  Atlas.IDE.Tracker.Issues.Hosting.IssueWindow,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Foundation.DebugReport,
  Atlas.IDE.Foundation.ResultsWindow,
  Atlas.Plugin.Results.Model,
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.IDE.Problems.Files,
  ToolsAPI,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.Base.Core.VersionControl,
  Atlas.IDE.Projects.Context,
  Atlas.IDE.Tracker.Issues.Contract.Development,
  Atlas.IDE.Tracker.Issues.Contract.CommentRules,
  Atlas.IDE.Tracker.Issues.CommentEditor,
  Atlas.IDE.Tracker.Issues.Contract.Services;

const
  // Zusatzfeld der Zeiterfassung im Statusfeld (#1267).
  cIssueTimeExtra = 'issueTime';
  // Seiten und Tabellen des Abschnitts Issue-Tracker für „Einstellungen“, „zuordnen …“ und „Abfragen bearbeiten …“.
  cSettingConnections = 'IssuesConnections';
  cSettingProjects = 'IssuesProjects';
  cSettingQueries = 'IssuesQueries';

var
  GScope: IAtlasModuleScope;
  GIssueLinks: TAtlasIdeCodeLinks;
  GBlameIssues: TAtlasIdeBlameLinks;
  GWelcome: TAtlasTrackerWelcomeLink;
  GWelcomeRef: IAtlasTrackerWelcome;
  GIssues: TAtlasIdeIssues;
  GIssuesRef: IInterface;
  /// <summary>Zugang zum Tracker von Install bis Uninstall; der Transport liest ihn im Hintergrund.</summary>
  GAccess: IAtlasTrackerAccess;
  /// <summary>Zugang zum Build-Server für „Testergebnisse“.</summary>
  GCiAccess: IAtlasCiAccess;
  /// <summary>Kacheln der Willkommensseite und „Issue anlegen“ für Base, solange MyIssues läuft.</summary>
  GTiles: TArray<IAtlasRegistration>;
  /// <summary>Aktives Issue und Zustand für den Arbeitsstand je Issue (#2052), solange MyIssues läuft.</summary>
  GIssueWork: TAtlasTrackerIssueWork;
  GKnownErrors: TAtlasTrackerKnownErrors;
  GKnownErrorsRef: IInterface;
  /// <summary>„Testergebnisse“ (#763) mit eigener Verbindung zur Willkommensseite, solange TestResults läuft.
  /// </summary>
  GTestsWelcome: TAtlasTrackerWelcomeLink;
  GTestsWelcomeRef: IAtlasTrackerWelcome;
  GTestsActions: TAtlasTestResultsActions;
  GTestsActionsRef: IAtlasTestResultsActions;
  GTests: TAtlasIdeTestResults;
  GTestsRef: IInterface;
  GTestsRegistrations: TArray<IAtlasRegistration>;

{ „Meine Issues“ }

function SessionAvailable: Boolean;
begin
  Result := GIssues <> nil;
end;

function SessionTarget(out ATarget: TAtlasTrackerTarget): Boolean;
begin
  ATarget := TAtlasTrackerTarget.Create('', '', '', '');
  Result := SessionAvailable and GIssues.Commands.CodeTarget(ATarget);
end;

function CommitPattern: string;
begin
  Result := TAtlasSettings.Current.IssuesCommitPattern;
end;

function SessionPreview: TAtlasIdeIssuePreview;
begin
  Result := nil;
  if SessionAvailable then
  begin
    Result := GIssues.Services.Preview;
  end;
end;

procedure SessionShow(const ATarget: TAtlasTrackerTarget; const AKey: string);
begin
  if SessionAvailable then
  begin
    GIssues.Commands.ShowIssue(ATarget, AKey);
  end;
end;

procedure SessionBrowse(const ATarget: TAtlasTrackerTarget; const AKey: string);
begin
  if SessionAvailable then
  begin
    GIssues.Commands.BrowseIssue(ATarget, AKey);
  end;
end;

procedure SessionStart(const ATarget: TAtlasTrackerTarget; const AKey: string);
begin
  if SessionAvailable then
  begin
    GIssues.Commands.StartIssue(ATarget, AKey);
  end;
end;

function SessionCanStart: Boolean;
begin
  Result := SessionAvailable and GIssues.Context.CanStart;
end;

/// <summary>Haken der Kennungen im Code und der Zeilenhistorie: alles über „Meine Issues“ (Tracker wie dort,
/// Zwischenspeicher der Vorschau); ohne den Bereich wirkungslos.</summary>
function SessionLookups: IAtlasIssueLookups;
var
  mPreview: TAtlasIdeIssuePreview;
begin
  Result := nil;
  mPreview := SessionPreview;
  if mPreview <> nil then
  begin
    Result := TAtlasIssueLookupsAccess.Create(mPreview.Lookups);
  end;
end;

function PreviewActive: Boolean;
begin
  Result := TAtlasIdeIssuePreview.Active;
end;

/// <summary>Klick und Doppelklick der Issue-Liste im Ergebnisfenster (#1275) an AOpen bzw. ACommit; nil löst.
/// </summary>
procedure ResultsIssueActions(const AOpen, ACommit: TAtlasCodeLinksListAction);
begin
  TAtlasIdeResultsWindow.OnIssueOpen := nil;
  TAtlasIdeResultsWindow.OnIssueCommit := nil;
  if Assigned(AOpen) then
  begin
    TAtlasIdeResultsWindow.OnIssueOpen :=
      procedure(AList, AId: Integer)
      begin
        AOpen(AList, AId);
      end;
  end;
  if Assigned(ACommit) then
  begin
    TAtlasIdeResultsWindow.OnIssueCommit :=
      procedure(AList, AId: Integer)
      begin
        ACommit(AList, AId);
      end;
  end;
end;

function IssueHooks: TAtlasCodeLinksHooks;
begin
  Result := Default(TAtlasCodeLinksHooks);
  Result.Target := SessionTarget;
  Result.CommitPattern := CommitPattern;
  Result.Rules := TAtlasCodeLinkRules.Create;
  Result.BlameRules := TAtlasBlameRules.Create;
  Result.Lookups := SessionLookups;
  Result.PreviewActive := PreviewActive;
  Result.Show := SessionShow;
  Result.Browse := SessionBrowse;
  Result.Start := SessionStart;
  Result.CanStart := SessionCanStart;
  Result.LineChanges :=
    function: IAtlasLineChanges
    begin
      Result := TAtlasLineChangeMarks.Current;
    end;
  Result.ShowIssues :=
    procedure(const ATitle: string; AList: Integer; const AIssues: TArray<TAtlasResultIssue>)
    begin
      TAtlasIdeResultsWindow.ShowIssues(ATitle, AList, AIssues);
    end;
  Result.SetIssueText :=
    procedure(AList, AId: Integer; const AText: string)
    begin
      TAtlasIdeResultsWindow.SetIssueText(AList, AId, AText);
    end;
  Result.IssueActions :=
    procedure(const AOpen, ACommit: TAtlasCodeLinksListAction)
    begin
      ResultsIssueActions(AOpen, ACommit);
    end;
end;

{ Teile }

/// <summary>Nach „Meine Issues“ und nicht in der Stufe Minimal.</summary>
function WithSession(ALevel: TAtlasSafeLevel): Boolean;
begin
  Result := (ALevel <> TAtlasSafeLevel.Minimal) and SessionAvailable;
end;

function ProviderOf(const AName: string): IAtlasTrackerProvider;
var
  mAccess: IAtlasTrackerAccess;
begin
  Result := nil;
  mAccess := GAccess;
  if mAccess <> nil then
  begin
    Result := mAccess.Provider(AName);
  end;
end;

// Im Hintergrund-Thread: Token aus dem Anmeldespeicher, ohne Dialog; ohne Token kein Transport (kein Netz).
function TransportOf(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport;
var
  mAccess: IAtlasTrackerAccess;
begin
  Result := nil;
  mAccess := GAccess;
  if mAccess <> nil then
  begin
    Result := mAccess.Transport(AProvider, ATarget);
  end;
end;

function CredentialsOf(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): Boolean;
var
  mAccess: IAtlasTrackerAccess;
begin
  mAccess := GAccess;
  Result := (mAccess <> nil) and mAccess.EnterToken(AProvider, ATarget);
end;

// Nur Meldungsansicht: Die Zeilen können Branch-Namen enthalten. Jede Meldung folgt auf eine Aktion des Benutzers
// (Zugang, Beginnen, Git-Hook), deshalb sichtbar machen.
procedure IssuesMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
  TAtlasIdeHost.ShowMessages;
end;

procedure NewIssueMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

// Aktuelles Issue: „ATL-123 · In Bearbeitung · 1:25“ als Zusatzfeld im Statusfeld (#1267, #2124), Klick öffnet das
// Menü mit Übergängen und Uhr.
procedure TimeStatus(const AText, AHint: string; const AOnClick: TProc<TPoint>);
begin
  TAtlasIdeHost.SetStatusField(cIssueTimeExtra, AText, AHint, AOnClick);
end;

procedure ShowConnections;
begin
  TAtlasOptionsRegistration.ShowSetting(cSettingConnections);
end;

// Knopf „Tracker-Einstellungen …“ der Issue-Vorschau (#1264).
procedure ShowTrackerSettings;
begin
  TAtlasGuard.Run(TAtlasFeature.Settings, ShowConnections);
end;

// „zuordnen …“ (#1261): Seite Issue-Tracker mit vorbefüllter Zeile der Tabelle Projekte.
procedure AssignProject(AMatch: string);
begin
  TAtlasOptionsRegistration.ShowSetting(cSettingProjects, AMatch);
end;

// „Abfragen bearbeiten …“ (#1262): Seite Issue-Tracker bei der Tabelle Abfragen.
procedure EditQueries;
begin
  TAtlasOptionsRegistration.ShowSetting(cSettingQueries);
end;

function CreateIssues: TAtlasIdeIssues;
var
  mHooks: TAtlasIdeIssuesHooks;
begin
  Result := TAtlasIdeIssues.Create(GWelcomeRef, IssuesMessage);
  mHooks := Default(TAtlasIdeIssuesHooks);
  mHooks.Provider := ProviderOf;
  mHooks.Transport := TransportOf;
  mHooks.Credentials := CredentialsOf;
  mHooks.TimeStatus := TimeStatus;
  mHooks.Settings := ShowTrackerSettings;
  mHooks.AssignProject := AssignProject;
  mHooks.EditQueries := EditQueries;
  mHooks.CommentAssist := TAtlasTrackerAdapters.CommentAssist();
  Result.Context.Hooks := mHooks;
end;

procedure StartMyIssues;
begin
  GWelcome := TAtlasTrackerWelcomeLink.Create(TAtlasTrackerWelcomeLink.RegistryLookup);
  GWelcomeRef := GWelcome;
  GIssues := CreateIssues;
  GIssuesRef := GIssues as IInterface;
  GIssues.Start;
  // „Issue anlegen …“ (#1268): Tracker, Transport und „Beginnen“ wie „Meine Issues“.
  TAtlasIdeNewIssue.Start(GIssues, NewIssueMessage);
  GTiles := TAtlasTrackerAdapters.ProvideIssues(GScope, GIssues);
  GIssueWork := TAtlasTrackerIssueWork.Create(GIssues.Context, GIssues.Services);
  GTiles := GTiles + [GScope.Provide(IAtlasIssueWorkSource,
    TAtlasIssueWorkSourceAdapter.Create(GIssueWork) as IAtlasIssueWorkSource)];
  // Bekannte Fehler beim Exception-Halt (#2460) für den Debugger.
  GKnownErrors := TAtlasTrackerKnownErrors.Create(GIssues.Context, GIssues.Services,
    TAtlasNewIssueEntry.Create);
  GKnownErrorsRef := GKnownErrors as IInterface;
  GTiles := GTiles + [GScope.Provide(IAtlasKnownErrors,
    TAtlasKnownErrorsAdapter.Create(GKnownErrors) as IAtlasKnownErrors)];
  // „Prüfen“ (#2126): Ende der betroffenen Tests.
  if GIssues.Services.Tracking.Review <> nil then
  begin
    GTiles := GTiles + [TAtlasTrackerAdapters.ProvideReview(GScope, GIssues.Services.Tracking.Review)];
  end;
end;

procedure StopMyIssues;
var
  mIndex: Integer;
begin
  // Zuerst Kacheln und „Issue anlegen“: Die Seite gibt ihre Ansichten frei, solange die Quelle noch läuft.
  for mIndex := High(GTiles) downto 0 do
  begin
    GTiles[mIndex].Revoke;
  end;
  GTiles := nil;
  // Die Registry kann die Quelle noch halten: Danach antwortet sie leer.
  if GIssueWork <> nil then
  begin
    GIssueWork.Detach;
  end;
  GIssueWork := nil;
  if GKnownErrors <> nil then
  begin
    GKnownErrors.Detach;
  end;
  GKnownErrors := nil;
  GKnownErrorsRef := nil;
  // Vor „Meine Issues“: wartet auf laufende Anfragen.
  TAtlasIdeNewIssue.Stop;
  if GIssues <> nil then
  begin
    GIssues.Stop;
  end;
  GIssues := nil;
  GIssuesRef := nil;
  if GWelcome <> nil then
  begin
    GWelcome.Detach;
  end;
  GWelcome := nil;
  GWelcomeRef := nil;
end;

function MyIssuesStarted: Boolean;
begin
  Result := SessionAvailable;
end;

/// <summary>Stand der .atlas eines Projekts für „Testergebnisse“.</summary>
function TestsTeamOf(const AProject: string): TAtlasTeamSettings;
begin
  Result := TAtlasIdeTeamFile.ForProject(AProject);
end;

// „Testergebnisse“ (#763): Kachel und Zuhörer der Zusammenfassungen; abgefragt wird erst beim Anzeigen.
procedure StartTestResults;
var
  mServices: TAtlasTestResultsServices;
begin
  GTestsWelcome := TAtlasTrackerWelcomeLink.Create(TAtlasTrackerWelcomeLink.RegistryLookup);
  GTestsWelcomeRef := GTestsWelcome;
  GTestsActions := TAtlasTestResultsActions.Create(GTestsWelcome, GCiAccess, NewIssueMessage);
  GTestsActionsRef := GTestsActions;
  mServices := Default(TAtlasTestResultsServices);
  mServices.Welcome := GTestsWelcomeRef;
  mServices.Access := GCiAccess;
  mServices.Actions := GTestsActionsRef;
  mServices.TeamOf := TestsTeamOf;
  mServices.Message := NewIssueMessage;
  GTests := TAtlasIdeTestResults.Create(mServices);
  GTestsRef := GTests;
  GTests.Start;
  GTestsRegistrations := TAtlasTrackerAdapters.ProvideTests(GScope, GTests);
end;

procedure StopTestResults;
var
  mIndex: Integer;
begin
  // Zuerst Kachel und Zuhörer, dann die Abfrage (wartet kurz auf den Build-Server).
  for mIndex := High(GTestsRegistrations) downto 0 do
  begin
    GTestsRegistrations[mIndex].Revoke;
  end;
  GTestsRegistrations := nil;
  if GTests <> nil then
  begin
    GTests.Stop;
  end;
  GTests := nil;
  GTestsRef := nil;
  if GTestsActions <> nil then
  begin
    GTestsActions.Detach;
  end;
  GTestsActions := nil;
  GTestsActionsRef := nil;
  if GTestsWelcome <> nil then
  begin
    GTestsWelcome.Detach;
  end;
  GTestsWelcome := nil;
  GTestsWelcomeRef := nil;
end;

function TestResultsStarted: Boolean;
begin
  Result := GTests <> nil;
end;

// Issue-Kennungen im Code (#1265): issues.codeLinks prüft der Zeitgeber selbst (Schnellschalter ohne Neustart).
procedure StartIssueLinks;
begin
  GIssueLinks := TAtlasIdeCodeLinks.Create(IssueHooks);
end;

procedure StopIssueLinks;
begin
  FreeAndNil(GIssueLinks);
end;

function IssueLinksStarted: Boolean;
begin
  Result := GIssueLinks <> nil;
end;

// Issues in der Zeilenhistorie (#1275): issues.blameLinks prüfen die Haken selbst (Schnellschalter ohne Neustart).
procedure StartBlameIssues;
begin
  // Dieselben Haken wie die Kennungen im Code; die Zeilenhistorie bekommt ihre Ergänzungen (kein Zyklus).
  GBlameIssues := TAtlasIdeBlameLinks.Create(IssueHooks);
  TAtlasLineChangeMarks.SetBlameHooks(GBlameIssues.LineHooks);
end;

procedure StopBlameIssues;
begin
  // Base hält danach keinen Haken des Moduls mehr (Regel 3).
  TAtlasLineChangeMarks.SetBlameHooks(Default(TAtlasBlameHooks));
  FreeAndNil(GBlameIssues);
end;

function BlameIssuesStarted: Boolean;
begin
  Result := GBlameIssues <> nil;
end;

{ Befehle }

function Command(const AId, ACaption: string; const ARun: TProc;
  const AVisible: TFunc<Boolean>): TAtlasModuleCommand;
begin
  Result := TAtlasModuleContributions.NewCommand(AId, ACaption, ARun, AVisible);
end;

procedure EnterCredentials;
begin
  if SessionAvailable then
  begin
    GIssues.Query.EnterCredentialsForActive;
  end;
end;

function TrackerLoginVisible: Boolean;
begin
  Result := TAtlasSettings.Current.TrackerLogin and SessionAvailable;
end;

procedure EnterCiCredentials;
begin
  if GTests <> nil then
  begin
    GTests.EnterCredentialsForActive;
  end;
end;

function CiLoginVisible: Boolean;
begin
  Result := TAtlasSettings.Current.CiLogin and (GTests <> nil);
end;

procedure CreateIssueNow;
begin
  if SessionAvailable and TAtlasIdeNewIssue.Enabled then
  begin
    TAtlasIdeNewIssue.FromEditor;
  end;
end;

procedure CreateIssue;
begin
  // Läuft in „Issue anlegen“ der Willkommensseite, daher deren Sicherung.
  TAtlasGuard.Run(TAtlasFeature.Tracker, CreateIssueNow);
end;

function CreateIssueVisible: Boolean;
begin
  Result := SessionAvailable and TAtlasIdeNewIssue.Enabled;
end;

function CreateIssueKey: Integer;
begin
  Result := TAtlasSettings.Current.CreateIssueKey;
end;

procedure ShowPreviewPrompt;
begin
  if SessionAvailable then
  begin
    GIssues.Commands.ShowPreviewPrompt;
  end;
end;

function PreviewVisible: Boolean;
begin
  Result := TAtlasSettings.Current.IssuesPreview and SessionAvailable;
end;

procedure ShowBlameScope;
begin
  if GBlameIssues <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.BlameIssues, GBlameIssues.ShowScope);
  end;
end;

function BlameVisible: Boolean;
begin
  Result := TAtlasIdeBlameLinks.Enabled and (GBlameIssues <> nil);
end;

procedure ShowTimeOpen;
begin
  if SessionAvailable then
  begin
    GIssues.Services.Tracking.ShowTimeOpen;
  end;
end;

function TimeVisible: Boolean;
begin
  Result := TAtlasSettings.Current.IssuesTimeTracking and SessionAvailable;
end;

procedure ShowBoard;
begin
  if SessionAvailable and (GIssues.Services.Board <> nil) then
  begin
    GIssues.Services.Board.Show;
  end;
end;

function BoardVisible: Boolean;
begin
  Result := TAtlasSettings.Current.IssuesBoard and SessionAvailable;
end;

procedure ShowFlowMap;
begin
  if SessionAvailable and (GIssues.Services.FlowMap <> nil) then
  begin
    GIssues.Services.FlowMap.Show;
  end;
end;

function FlowMapVisible: Boolean;
begin
  Result := TAtlasSettings.Current.IssuesFlowMap and SessionAvailable;
end;

procedure AttachPrompt;
begin
  if SessionAvailable then
  begin
    GIssues.Commands.AttachPrompt;
  end;
end;

function AttachVisible: Boolean;
begin
  Result := TAtlasSettings.Current.IssuesAttach and SessionAvailable;
end;

/// <summary>Maustasten Zurück/Vor über dem Fenster „Atlas-Issue“ (#1889) über Base.</summary>
function IssueMouse: TAtlasIssueMouseHooks;
begin
  Result.Register :=
    function(AHandler: TAtlasMouseHistoryHandler): Integer
    begin
      Result := TAtlasMouseHistory.Register(AHandler);
    end;
  Result.Unregister :=
    procedure(AId: Integer)
    begin
      TAtlasMouseHistory.Unregister(AId);
    end;
end;

/// <summary>Projekte der Projektgruppe mit ihren Dateien (Hauptthread).</summary>
function GroupProjects: TArray<TAtlasIssueProject>;
var
  mServices: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
  mProject: IOTAProject;
  mIndex, mModule: Integer;
  mFiles: TArray<string>;
  mName: string;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  mGroup := mServices.MainProjectGroup;
  if mGroup = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mGroup.ProjectCount - 1 do
  begin
    mProject := mGroup.Projects[mIndex];
    if mProject = nil then
    begin
      Continue;
    end;
    // Module samt Projektquelltext (.dpr bzw. .dpk); Formulare kommen über die .pas dazu.
    mFiles := nil;
    for mModule := 0 to mProject.GetModuleCount - 1 do
    begin
      mName := mProject.GetModule(mModule).FileName;
      if mName <> '' then
      begin
        mFiles := mFiles + [mName];
      end;
    end;
    Result := Result + [TAtlasIssueProject.Create(mProject.FileName, mFiles)];
  end;
end;

/// <summary>Version des aktiven Projekts in der aktiven Konfiguration und Plattform; '' ohne.</summary>
function ProjectVersion: string;
var
  mModules: IOTAModuleServices;
  mProject: IOTAProject;
begin
  Result := '';
  mProject := nil;
  if Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    mProject := mModules.GetActiveProject;
  end;
  if mProject <> nil then
  begin
    Result := TAtlasIdeProjectContext.Version(mProject, mProject.CurrentConfiguration, mProject.CurrentPlatform);
  end;
end;

/// <summary>Dienste von Base für die Steuerung: bereiter KI-Anbieter (#2462), Dateien und Projekte der
/// Projektgruppe, Versionsverwaltung (#1891; ohne Modul das Null-Objekt von Base),
/// Projektversion.</summary>
function Services: TAtlasTrackerServices;
begin
  Result := Default(TAtlasTrackerServices);
  Result.AiText :=
    function: IAtlasAiText
    var
      mItem: IInterface;
    begin
      Result := nil;
      for mItem in TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasAiText) do
      begin
        if Supports(mItem, IAtlasAiText, Result) and Result.Ready then
        begin
          Exit;
        end;
      end;
      Result := nil;
    end;
  Result.Registry :=
    function: IAtlasModuleRegistry
    begin
      Result := AtlasModuleRegistry;
    end;
  Result.TeamTracker :=
    function(AProject: string): TAtlasTrackerTarget
    var
      mTeam: TAtlasTeamSettings;
    begin
      mTeam := TAtlasIdeTeamFile.ForProject(AProject);
      Result := TAtlasTrackerTarget.Create(mTeam.Tracker.Provider, mTeam.Tracker.Url, mTeam.Tracker.Project, '');
    end;
  Result.ProjectFileOf :=
    function(AFileName: string): string
    begin
      Result := TAtlasIdeProjectSummaries.ProjectFileOf(AFileName);
    end;
  Result.GroupFiles :=
    function: TArray<string>
    var
      mKey: string;
    begin
      Result := TAtlasIdeProblemFiles.GroupFiles(mKey);
    end;
  Result.GroupProjects :=
    function: TArray<TAtlasIssueProject>
    begin
      Result := GroupProjects;
    end;
  Result.Vcs :=
    function: IAtlasVcsService
    begin
      Result := TAtlasIdeVcs.Service;
    end;
  Result.VcsDialogs :=
    function: IAtlasVcsDialogs
    begin
      Result := TAtlasIdeVcs.Dialogs;
    end;
  Result.ProjectVersion :=
    function: string
    begin
      Result := ProjectVersion;
    end;
  TAtlasTrackerIssueServices.AddTo(Result);
end;

/// <summary>Bericht des Debuggers (#1455) aus der Registry; nil, solange kein Modul eine Debug-Sitzung kennt.
/// </summary>
function DebugReports: TFunc<IAtlasDebugReportSource>;
begin
  Result :=
    function: IAtlasDebugReportSource
    var
      mItem: IInterface;
    begin
      Result := nil;
      if AtlasModuleRegistry = nil then
      begin
        Exit;
      end;
      for mItem in AtlasModuleRegistry.FindAll(IAtlasDebugReportSource) do
      begin
        if Supports(mItem, IAtlasDebugReportSource, Result) then
        begin
          Exit;
        end;
      end;
    end;
end;

/// <summary>Fenster des Trackers für die Steuerung (Hosting).</summary>
function Windows: TAtlasTrackerWindows;
var
  mCommentRules: IAtlasCommentRules;
begin
  mCommentRules := TAtlasCommentRules.Create;
  Result := Default(TAtlasTrackerWindows);
  Result.Board := TAtlasBoardWindowView.Create;
  Result.Flow := TAtlasFlowWindowView.Create;
  Result.Prompts := TAtlasTrackerPrompts.Create;
  Result.Host := TAtlasTrackerHost.Create;
  Result.Time := TAtlasTimeDialogs.Create;
  Result.Workflow := TAtlasWorkflowDialogs.Create(mCommentRules);
  Result.Links := TAtlasLinkDialogs.Create;
  Result.Attach := TAtlasAttachDialogs.Create(DebugReports());
  Result.Review := TAtlasReviewDialogs.Create(mCommentRules);
  Result.NewIssue := TAtlasNewIssueDialogs.Create;
  Result.NewIssueEditor := TAtlasNewIssueEditor.Create;
  Result.Issue := TAtlasIssueWindowView.Create(IssueMouse);
  Result.Services := Services;
  Result.Notice := TAtlasNoticeView.Create;
end;

{ TAtlasTrackerParts }

class procedure TAtlasTrackerParts.Install(const AScope: IAtlasModuleScope; const AAccess: IAtlasTrackerAccess;
  const ACiAccess: IAtlasCiAccess);
begin
  GScope := AScope;
  GAccess := AAccess;
  GCiAccess := ACiAccess;
  TAtlasTrackerViews.Use(Windows);
end;

class procedure TAtlasTrackerParts.Uninstall;
begin
  TAtlasTrackerViews.Use(Default(TAtlasTrackerWindows));
  GScope := nil;
  GCiAccess := nil;
  GAccess := nil;
end;

class function TAtlasTrackerParts.Parts: TArray<IAtlasFeaturePart>;
begin
  // Zuerst „Meine Issues“ (Tracker und Vorschau), danach die Teile, die es brauchen; Abbau rückwärts.
  Result := [
    TAtlasFeaturePart.AtLevel('MyIssues', TAtlasSafeLevel.Safe, MyIssuesStarted, StartMyIssues, StopMyIssues),
    TAtlasFeaturePart.When('IssueLinks', WithSession, IssueLinksStarted, StartIssueLinks, StopIssueLinks),
    TAtlasFeaturePart.When('BlameIssues', WithSession, BlameIssuesStarted, StartBlameIssues, StopBlameIssues),
    // Unabhängig von „Meine Issues“: lokale Testläufe auch ohne Tracker.
    TAtlasFeaturePart.AtLevel('TestResults', TAtlasSafeLevel.Safe, TestResultsStarted, StartTestResults,
      StopTestResults)];
end;

class function TAtlasTrackerParts.Commands: TArray<TAtlasModuleCommand>;
var
  mCreate: TAtlasModuleCommand;
begin
  // Issue anlegen (#1268): aus Auswahl bzw. TODO im Editor; sichtbar mit issues.create.
  mCreate := Command('Atlas.CreateIssue', TAtlasStrings.Text(TAtlasTextId.CreateIssueCommand),
    CreateIssue, CreateIssueVisible);
  mCreate.Key := CreateIssueKey;
  Result := [
    // Zugang zum Issue-Tracker (#765): für die .atlas des aktiven Projekts; sichtbar mit TrackerLogin.
    Command('Atlas.TrackerLogin', TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.TrackerLoginCommand),
      EnterCredentials, TrackerLoginVisible),
    mCreate,
    // Issue-Vorschau (#1264): Kennung abfragen und das Issue in „Atlas-Issue“ zeigen; sichtbar mit issues.preview.
    Command('Atlas.IssueShow', TAtlasCommandsStrings.Text(TAtlasCommandsTextId.IssuePreviewCommand), ShowPreviewPrompt,
      PreviewVisible),
    // Issues zu dieser Methode (#1275); sichtbar mit issues.blameLinks.
    Command('Atlas.BlameIssues', TAtlasCommandsStrings.Text(TAtlasCommandsTextId.BlameIssuesCommand), ShowBlameScope,
      BlameVisible),
    // Offene Zeitbuchungen (#1267): sichtbar mit issues.timeTracking.
    Command('Atlas.IssueTimeOpen', TAtlasCommandsStrings.Text(TAtlasCommandsTextId.TimeOpenCommand), ShowTimeOpen,
      TimeVisible),
    // Atlas-Board (#1272): Sprint als Spalten nach Zustand; sichtbar mit issues.board.
    Command('Atlas.Board', TAtlasCommandsStrings.Text(TAtlasCommandsTextId.BoardCommand), ShowBoard, BoardVisible),
    // Atlas-Ablauf (#2125): genutzte Übergänge, Verweildauer, liegen gebliebene Issues; sichtbar mit issues.flowMap.
    Command('Atlas.FlowMap', TAtlasCommandsStrings.Text(TAtlasCommandsTextId.FlowCommand), ShowFlowMap,
      FlowMapVisible),
    // An Issue anhängen (#1276): Bildschirmfoto, Formular, Log, Debug-Notiz; sichtbar mit issues.attach.
    Command('Atlas.IssueAttach', TAtlasCommandsStrings.Text(TAtlasCommandsTextId.AttachCommand), AttachPrompt,
      AttachVisible),
    // Zugang zum Build-Server (#763): für die .atlas des aktiven Projekts; sichtbar mit ci.login und der Kachel.
    Command('Atlas.CiLogin', TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.CiLoginCommand), EnterCiCredentials,
      CiLoginVisible)];
end;

class function TAtlasTrackerParts.Keys: TArray<TAtlasModuleKey>;
var
  mKey: TAtlasModuleKey;
begin
  Result := nil;
  // Issue anlegen (#1268): frei belegbar, ohne Vorgabe.
  if TAtlasSettings.Current.CreateIssueKey = 0 then
  begin
    Exit;
  end;
  mKey := Default(TAtlasModuleKey);
  mKey.Id := 'Atlas.CreateIssue';
  mKey.Caption := TAtlasStrings.Text(TAtlasTextId.CreateIssueCommand);
  mKey.Key := TAtlasSettings.Current.CreateIssueKey;
  mKey.Priority := TAtlasKeyPriority.Shared;
  mKey.Run := CreateIssue;
  Result := [mKey];
end;

function MenuEntry(const ACommandId: string; APlace: TAtlasMenuPlace): TAtlasMenuEntry;
begin
  Result := Default(TAtlasMenuEntry);
  Result.CommandId := ACommandId;
  Result.Place := APlace;
end;

/// <summary>Eintrag im eigenen Untermenü des Atlas-Menüs („-“ = Trennlinie).</summary>
function AtlasEntry(const ACommandId: string): TAtlasMenuEntry;
begin
  Result := MenuEntry(ACommandId, TAtlasMenuPlace.AtlasMenu);
  Result.Section := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.MenuGroupTracker);
end;

class function TAtlasTrackerParts.MenuEntries: TArray<TAtlasMenuEntry>;
var
  mBoard, mFlow: TAtlasMenuEntry;
begin
  // Ansicht › Atlas › Board (#1272) mit dem bisherigen Text.
  mBoard := MenuEntry('Atlas.Board', TAtlasMenuPlace.ViewMenu);
  mBoard.Caption := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.BoardViewMenu);
  // Ansicht › Atlas › Ablauf (#2125).
  mFlow := MenuEntry('Atlas.FlowMap', TAtlasMenuPlace.ViewMenu);
  mFlow.Caption := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.FlowViewMenu);
  Result := [
    AtlasEntry('Atlas.IssueAttach'),
    mBoard,
    mFlow,
    // Issue anlegen (#1268): aus Auswahl bzw. TODO an der Schreibmarke, nur mit issues.create.
    MenuEntry('Atlas.CreateIssue', TAtlasMenuPlace.EditorContext)];
end;

class procedure TAtlasTrackerParts.ApplySettings;
begin
  // welcomePage.issues, issues.tracker, .query, die Muster, issues.notify, welcomePage.sprint (#765, #1277).
  if SessionAvailable then
  begin
    GIssues.Refresh;
  end;
  // welcomePage.tests, .maxFailures und .ci (#763).
  if GTests <> nil then
  begin
    GTests.Refresh;
  end;
end;

class function TAtlasTrackerParts.PaletteSource: IAtlasPaletteSource;
begin
  Result := nil;
  if SessionAvailable then
  begin
    Result := TAtlasTrackerAdapters.PaletteSource(GIssues);
  end;
end;


end.
