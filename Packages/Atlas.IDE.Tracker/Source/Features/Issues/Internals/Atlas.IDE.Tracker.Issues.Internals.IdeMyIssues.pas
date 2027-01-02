/// <summary>Bereich „Meine Issues“ in der IDE: Quelle der Kachel, Abfrage und Befehle.</summary>
/// <remarks>
/// Bereich „Meine Issues“ in der IDE (#765): Quelle des Bereichs (IAtlasIssuesSource für die
/// Kachel; angemeldet wird sie in Atlas.IDE.Tracker.Shell.MyIssues),
/// Abfrage beim Issue-Tracker im Hintergrund, „Beginnen“, das aktuelle
/// Issue im Statusfeld (#591) und das Commit-Präfix.
/// - Projekt: das in „Projekte“ gewählte, sonst das aktive der IDE, sonst das
///   oberste der Liste. Tracker (Anbieter, Adresse, Projekt) aus dessen .atlas
///   (#486, Abschnitt tracker); issues.tracker ersetzt den
///   Anbieter. Ohne tracker in der .atlas gilt die
///   persönliche Zuordnung (#1261, TAtlasTrackerProjects.Resolve: .dproj, dann
///   die geöffnete .groupproj, dann der längste Ordner) mit der Verbindung aus
///   issues.connections; ohne beides bietet der Bereich „zuordnen …“ an
///   (Hook AssignProject öffnet die Seite Issue-Tracker mit vorbefüllter Zeile).
///   „Zugang zum Issue-Tracker hinterlegen …“ nutzt dieselbe Auflösung.
/// - Abfrage (#1262): die passenden aus issues.queries (ohne eigene je
///   Anbieter „Mir zugewiesen“), davon die je Projekt gewählte (Klappliste,
///   SelectQuery; gemerkt im Abschnitt "issues" der Zusammenfassung) bzw. mit
///   issues.queryPicker aus die erste. Ein Wechsel fragt gleich ab; die
///   Trefferzahl je Abfrage bleibt für die Klappliste stehen.
///   „Abfragen bearbeiten …“ öffnet die Seite Issue-Tracker (Hook EditQueries).
///   Dahinter stehen die in YouTrack gespeicherten Suchen (#2439,
///   issues.savedQueries); Tools übernimmt sie in issues.queries und grenzt
///   die gewählte Abfrage zusätzlich ein (#2438).
/// - Abfrage nur mit welcomePage.issues (Vorgabe aus; sonst kein Netz), beim
///   Anzeigen, höchstens alle 10 Minuten (gemerkt im Abschnitt "issues" der
///   Projekt-Zusammenfassung), im Hintergrund mit 5 s. Ohne Token im
///   Anmeldespeicher kein Netzzugriff („Zugang hinterlegen“). Ohne Netz bleibt
///   der letzte Stand mit „Stand vom …“; kein Dialog.
/// - „Beginnen“: Git legt den Branch nach Muster von der Basis an (main, sonst
///   master) und checkt ihn aus, SVN kopiert ^/trunk nach ^/branches/&lt;Name&gt; und
///   wechselt mit svn switch; ein vorhandener Branch wird nur ausgecheckt. Bei
///   lokalen Änderungen fragt Atlas vorher. start=remember merkt nur die
///   Kennung. Danach öffnet Atlas das Projekt. Fehlt der Branch noch, zeigt
///   Atlas mit vcs.branch.confirm vorher den Dialog „Branch anlegen“ (#1288,
///   TAtlasIdeBranching) mit Name, Basis und den Schritten; die Schritte kommen
///   in jedem Fall aus TAtlasVcsBranchPlan, je Schritt eine Zeile in der
///   Meldungsansicht. Git-Optionen (#1289): Ohne Dialog gelten die Vorgaben
///   aus vcs.branch.git.* (bei uncommitted = ask fragt Atlas „Mitnehmen“,
///   „Beiseitelegen“ oder „Abbrechen“); mit Dialog stehen sie dort. Scheitert
///   der Abruf, fragt Atlas nur nach dem Dialog nach dem lokalen Stand, sonst
///   bricht es ab. Mit worktree gilt das Issue für das Projekt im neuen Ordner,
///   und Atlas bietet an, es dort zu öffnen.
/// - Commit-Präfix (issues.commitPattern), solange ein Issue
///   aktuell ist: im Commit-Dialog der IDE (das Nachrichtenfeld wird einmal je
///   Dialog vorne ergänzt) und, nach einmaliger Zustimmung je Projekt, über den
///   Git-Hook prepare-commit-msg (Atlas.IDE.Tracker.Issues.Internals.CommitHook).
/// - Statusfeld: Zeile atlas.issue „Issue: ATL-123 Titel“; Klick beendet das
///   Issue nach Rückfrage.
/// - Tracker nachführen (#1266, issues.syncState, TAtlasIdeTrackerSync): nach
///   „Beginnen“ Zustand, Zuweisung und Kommentar; „Beenden“ (Statusfeld,
///   Kontextmenü, Knopf der Vorschau) zeigt statt der Rückfrage den Dialog
///   „ATL-123 beenden“, beendet wird nach „Senden“; Kommentare aus der Vorschau.
/// - Zeiterfassung (#1267, issues.timeTracking, TAtlasIdeTrackerTime): die Uhr
///   folgt dem aktuellen Issue (UpdateStatus); nach „Beenden“ und beim Wechsel
///   auf ein anderes Issue der Dialog „… buchen?“; {time} im Beenden-Dialog;
///   Befehl Atlas.IssueTimeOpen (ShowTimeOpen). Das Zusatzfeld im Statusfeld
///   zeigt TAtlasIdeIssueState mit dem Zustand (#2124) über den Hook
///   TimeStatus der Komposition.
/// - Issue-Links "#312" in Begründungen (#1123): Adresse aus dem Tracker des
///   aktuellen Projekts (IssueUrl), anderen Modulen angeboten über
///   IAtlasIssuesOffers.Links; ohne Tracker sind die Links nicht anklickbar.
/// - Issue-Vorschau (#1264, issues.preview): Klick auf Zeile oder Kennung zeigt
///   das Issue im Fenster „Atlas-Issue“ (TAtlasIdeIssuePreview, Zwischenspeicher
///   %LOCALAPPDATA%\Atlas\issues), Strg+Klick öffnet den Browser; Befehl
///   Atlas.IssueShow fragt nach einer Kennung (ShowPreviewPrompt).
/// - Issue-Kennungen im Editor (#1265, Atlas.IDE.Tracker.Issues.Hosting.CodeLinks): CodeTarget
///   (Tracker des aktiven Projekts, wie „Issue anzeigen …“), ShowIssue
///   (Vorschau bzw. Browser), BrowseIssue und StartIssue („Beginnen“ mit dem
///   Titel aus dem Zwischenspeicher bzw. einer Kurzabfrage).
/// - Warnung beim Beginnen (#1279, issues.warnBlocked): vorher liest die
///   Vorschau die Verknüpfungen des Issues (CheckBlocked); ist ein „hängt ab
///   von“-Issue offen, fragt Atlas „ATL-129 blockiert dieses Issue und ist noch
///   offen“ mit „Trotzdem beginnen“ und „ATL-129 ansehen“. Ohne Antwort und ohne
///   Zwischenspeicher beginnt es ohne Rückfrage (kein Netz hält die Arbeit auf).
/// - Sprint-Kachel (#1277, TAtlasIdeSprint): gleicher Tracker wie der Bereich,
///   lädt nach jeder Abfrage mit (keine eigene Schleife). „meine offen“ bzw.
///   „meine erledigt“ filtern die Liste auf die Issues des Sprints („Gefiltert:
///   … · alle zeigen“ hebt den Filter auf); ohne den Bereich öffnet der Klick
///   das Board.
/// - Issues in der Befehlspalette (#1270, issues.paletteSearch):
///   TAtlasIdeIssueSearch (PaletteSearch) mit dem Tracker des aktiven Projekts
///   (ActiveTarget), demselben Transport, der Vorschau, „Beginnen“ und den
///   zuletzt in der Vorschau geöffneten Issues.
/// - Kommentar-Editor (#1278, issues.commentEditor): TAtlasIdeCommentService
///   (CommentAssist) mit demselben Anbieter und Transport, den zuletzt in der
///   Vorschau geöffneten Issues und dem Ordner des Projekts; Entwürfe in
///   %LOCALAPPDATA%\Atlas\issues\drafts.json, für die Vorschau und den
///   Beenden-Dialog.
/// - Meldungen zu meinen Issues (#1271, issues.notify): TAtlasIdeIssueNotify
///   fragt den Tracker des aktuellen Projekts und die persönlichen
///   Verbindungen ab; Issues mit neuen Änderungen tragen bis zum Öffnen einen
///   Punkt (Zeile und Titel des Bereichs). Öffnen des Bereichs fragt sofort.
/// - An Issue anhängen (#1276, issues.attach): TAtlasIdeIssueAttach mit
///   Anbieter und Transport wie die Vorschau; Befehl Atlas.IssueAttach
///   (AttachPrompt: aktuelles Issue vorgewählt, Vorschläge aus der Liste),
///   „Anhängen …“ im Fenster „Atlas-Issue“ und Zeile atlas.issue.attach im
///   Statusfeld unter dem aktuellen Issue.
/// - Protokoll anonym: nur Anbieter, Anzahl, Ergebnis und Fehlerart, nie
///   Adresse, Projekt, Kennung, Titel oder Token.
/// Anbieter, Transport (mit Token aus dem Anmeldespeicher) und Zugangsdialog
/// kommen über Hooks aus der Komposition (Context.Hooks).
/// - Tracker-Projekt (#1927): Die Klappliste wählt statt „Automatisch“ ein
///   Tracker-Projekt aus issues.projects (SelectProject, issues.welcomeProject)
///   oder „Alle Tracker-Projekte“ (#1928): dann eine Gruppe je Tracker-Projekt
///   mit höchstens issues.allProjects.perGroup Zeilen, eine Abfrage für alle
///   (nur Abfragen, die jedes Projekt kennt); eine Zeile bedient ihr Projekt
///   (Context.Selection.Focus).
/// - „Alle zusammen“ (#2645, issues.allTogether): dieselben Ansichten in einer
///   Liste mit Quelle je Zeile, gemeinsamer Sortierung und Filtern
///   (TAtlasMyIssuesPlan.TogetherView, SelectTogether); abgefragt wird wie bei
///   „Alle Tracker-Projekte“ nacheinander, nie zweimal zugleich.
/// - Nach Stimmen (#2457, SelectTogether): Zeilen eines Projekts bzw. jeder Gruppe
///   nach Stimmen statt in der Folge der Abfrage; nur mit issues.reactions.
/// - Wieder geöffnet (#2127, issues.reopened): Marke, Grund und
///   „Weiterarbeiten“ auf dem alten Branch (Services.Reopened, Starter.Resume).
/// - Rechte im Tracker (#2437): View trägt je Zeile, warum „Beginnen“ und
///   „Prüfen“ gesperrt sind (LocksFor, TAtlasMyIssuesPlan.RowLocks); der
///   Bereich zeichnet nur, was dort steht.
/// Aufbau (#1455): TAtlasIdeIssues ist die Quelle der Kachel und hält die
/// Teile Kontext (Atlas.IDE.Tracker.Issues.Internals.IssuesContext), Dienste (IssuesServices),
/// Befehle (IssueCommands), Statusfeld und Titel (IssuesStatus), Abfrage
/// (IssuesQuery) sowie Beginnen und Beenden (IssueStart).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeMyIssues;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Welcome,
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext,
  Atlas.IDE.Tracker.Issues.Internals.IssuesServices,
  Atlas.IDE.Tracker.Issues.Internals.IssueCommands,
  Atlas.IDE.Tracker.Issues.Internals.IssuesStatus,
  Atlas.IDE.Tracker.Issues.Internals.IssuesQuery,
  Atlas.IDE.Tracker.Issues.Internals.IssueStart,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.MyIssuesView,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type
  TAtlasIdeIssues = class(TInterfacedObject, IAtlasIdeIssuesActions, IAtlasIssuesSource)
  private
    FContext: TAtlasIdeIssuesContext;
    FServices: TAtlasIdeIssuesServices;
    FCommands: TAtlasIdeIssueCommands;
    FStatus: TAtlasIdeIssuesStatus;
    FQuery: TAtlasIdeIssuesQuery;
    FStarter: TAtlasIdeIssueStart;
    FTitle: TAtlasIdeIssuesTitle;
  public
    /// <summary>AWelcome: Projekte der Willkommensseite und Meldungen an ihre Kacheln (gehört dem Aufrufer, lebt bis
    /// nach Stop). AMessage: Zeile in die Meldungsansicht. AEnvironment: Fenster, Dateizugriff und Shell.</summary>
    constructor Create(AWelcome: IAtlasTrackerWelcome; const AMessage: TProc<string>;
      const AEnvironment: IAtlasTrackerEnvironment);
    destructor Destroy; override;
    /// <summary>Dienste, Statuszeile und Takt anmelden; die Hooks (Context.Hooks) vorher setzen.</summary>
    procedure Start; overload;
    /// <summary>Alles abmelden und kurz auf die Abfrage warten (beim Entladen); danach wirkungslos.</summary>
    procedure Stop;
    /// <summary>Nach geänderten Einstellungen oder anderem Projekt: Sichtbarkeit, Titel und Inhalt neu.</summary>
    procedure Refresh;
    /// <summary>Titel der Kachel: „Meine Issues · Projekt“, mit Punkt bei neuen Änderungen (#1271).</summary>
    function TileTitle: string;
    { IAtlasIdeIssuesActions }
    /// <inheritdoc/>
    procedure UpdateTileInfo;
    /// <inheritdoc/>
    procedure SetFilter(const ACaption: string; const AIssues: TArray<TAtlasTrackerIssue>);
    /// <inheritdoc/>
    function ViewOf(const AProject: string): TAtlasIssuesView;
    { IAtlasIssuesSource }
    /// <inheritdoc/>
    function View: TAtlasIssuesView;
    /// <summary>Regeln für die Ansicht (IAtlasIssuesSource.Rules).</summary>
    function Rules: IAtlasMyIssuesRules;
    /// <inheritdoc/>
    procedure Shown;
    /// <inheritdoc/>
    procedure Start(const AIssue: TAtlasTrackerIssue; AMode: TAtlasIssueStart); overload;
    /// <inheritdoc/>
    procedure StartIn(const AProject: string; const AIssue: TAtlasTrackerIssue; AMode: TAtlasIssueStart);
    /// <inheritdoc/>
    procedure Browse(const AIssue: TAtlasTrackerIssue);
    /// <inheritdoc/>
    procedure Preview(const AIssue: TAtlasTrackerIssue);
    /// <inheritdoc/>
    procedure BrowsePullRequest(const AIssue: TAtlasTrackerIssue);
    /// <inheritdoc/>
    procedure QueryNow;
    /// <inheritdoc/>
    procedure Credentials;
    /// <inheritdoc/>
    function CanEnterCredentials: Boolean;
    /// <inheritdoc/>
    procedure EndActive;
    /// <inheritdoc/>
    procedure AssignProject;
    /// <inheritdoc/>
    procedure SelectQuery(const AKey: string);
    /// <inheritdoc/>
    procedure ClearFilter;
    /// <inheritdoc/>
    procedure SelectProject(const AKey: string);
    /// <inheritdoc/>
    procedure SelectTogether(AOrder: TAtlasMergeOrder; const AFilter: TAtlasMergeFilter);
    /// <inheritdoc/>
    procedure EditProjects;
    /// <inheritdoc/>
    procedure IssueAction(const AIssue: TAtlasTrackerIssue; AAction: TAtlasIssueAction);
    /// <inheritdoc/>
    function Tools: IAtlasIssuesTools;
    /// <summary>Projekt, Tracker, Zustand und Hooks der Komposition.</summary>
    property Context: TAtlasIdeIssuesContext read FContext;
    /// <summary>Vorschau, Board, Sprint, Zeiterfassung, Palettensuche, Meldungen, Anhängen.</summary>
    property Services: TAtlasIdeIssuesServices read FServices;
    /// <summary>Befehle (Issue anzeigen, Kennungen im Editor, Anhängen).</summary>
    property Commands: TAtlasIdeIssueCommands read FCommands;
    /// <summary>Abfrage und Zugang (Atlas.TrackerLogin).</summary>
    property Query: TAtlasIdeIssuesQuery read FQuery;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Internals.MyIssuesPlan,
  Atlas.IDE.Tracker.Issues.Internals.QueryNarrowing,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Vcs,
  Atlas.IDE.Tracker.Issues.Internals.IdeWorkflow,
  Atlas.IDE.Tracker.Issues.Internals.MyIssues,
  Atlas.IDE.Tracker.Issues.Internals.MyIssuesRules,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Contract.Session;

const
  cRowActions: array[TAtlasIssueAction] of TAtlasIssueRowAction = (TAtlasIssueRowAction.Continue,
    TAtlasIssueRowAction.Dismiss, TAtlasIssueRowAction.Reason, TAtlasIssueRowAction.Review,
    TAtlasIssueRowAction.Star);

/// <summary>Bei „Alle Tracker-Projekte“ und „Alle zusammen“: das Projekt der Zeile AIssue gilt für die folgende
/// Aktion. Steht sie nicht mehr eindeutig in der Liste, eine Meldung und False: Die Aktion träfe sonst das Projekt
/// der zuletzt bedienten Zeile.</summary>
function FocusIssue(AIssues: TAtlasIdeIssues; const AIssue: TAtlasTrackerIssue): Boolean;
var
  mProject: string;
begin
  if not AIssues.Context.Selection.AllMode then
  begin
    Exit(True);
  end;
  mProject := TAtlasMyIssuesPlan.ProjectOfRow(AIssues.View, AIssue);
  Result := mProject <> '';
  if Result then
  begin
    AIssues.Context.Selection.Focus(mProject);
  end
  else
  begin
    AIssues.Context.Messages.Say(TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesRowGone,
      [AIssue.Key]));
  end;
end;

{ TAtlasIdeIssues }

constructor TAtlasIdeIssues.Create(AWelcome: IAtlasTrackerWelcome; const AMessage: TProc<string>;
  const AEnvironment: IAtlasTrackerEnvironment);
begin
  inherited Create;
  FContext := TAtlasIdeIssuesContext.Create(AWelcome, AMessage, AEnvironment);
  FServices := TAtlasIdeIssuesServices.Create(FContext);
  FCommands := TAtlasIdeIssueCommands.Create(FContext, FServices);
  FStatus := TAtlasIdeIssuesStatus.Create(FContext, FServices, FCommands);
  FQuery := TAtlasIdeIssuesQuery.Create(FContext, FServices, FStatus);
  FStarter := TAtlasIdeIssueStart.Create(FContext, FServices, FStatus);
  FTitle := TAtlasIdeIssuesTitle.Create(FContext, FServices);
end;

function TAtlasIdeIssues.Rules: IAtlasMyIssuesRules;
begin
  // Ohne Zustand; die Ansicht hält sie.
  Result := TAtlasMyIssuesRules.Create;
end;

destructor TAtlasIdeIssues.Destroy;
begin
  Stop;
  FTitle.Free;
  FStarter.Free;
  FQuery.Free;
  FStatus.Free;
  FCommands.Free;
  FServices.Free;
  FContext.Free;
  inherited;
end;

procedure TAtlasIdeIssues.Start;
begin
  FContext.Started := True;
  // Die Teile halten den Besitzer über Actions bis Stop (Ring).
  FContext.Actions := Self;
  FStatus.Start;
  FTitle.Reset;
  FServices.Start;
  Refresh;
end;

procedure TAtlasIdeIssues.Stop;
begin
  if not FContext.Started then
  begin
    Exit;
  end;
  FContext.Started := False;
  // Zuerst die Zeiterfassung (in Services.Stop): Sie schreibt die letzte Zeit und bucht über Sync.
  FServices.Stop;
  FContext.Filter := Default(TAtlasIssuesFilter);
  FStatus.Stop;
  // Die Abfrage bricht beim Abbruchsignal ab (Transport); kurz warten, dann sich selbst überlassen.
  FQuery.Release(True);
  FContext.Welcome := nil;
  FContext.Hooks := Default(TAtlasIdeIssuesHooks);
  FServices.OnRightsRead := nil;
  // Zuletzt: löst den Ring; danach kann diese Quelle freigegeben sein.
  FContext.Actions := nil;
end;

procedure TAtlasIdeIssues.Refresh;
var
  mTitle: string;
begin
  if not FContext.Started then
  begin
    Exit;
  end;
  // Einstellungen geändert (Anbieter, Abfrage): .atlas und Ziel neu.
  FContext.ForgetTargets;
  FServices.Refresh;
  mTitle := FTitle.Last;
  // Titel oder welcomePage.issues geändert: die Seite liest die Kachel neu; sonst nur der Inhalt.
  FTitle.Update;
  FStatus.Update;
  FQuery.SettingsChanged;
  if mTitle = FTitle.Last then
  begin
    FContext.Changed;
  end;
end;

function TAtlasIdeIssues.TileTitle: string;
begin
  Result := FTitle.Text;
end;

procedure TAtlasIdeIssues.UpdateTileInfo;
begin
  FTitle.Update;
end;

procedure TAtlasIdeIssues.SetFilter(const ACaption: string; const AIssues: TArray<TAtlasTrackerIssue>);
begin
  FCommands.SetFilter(ACaption, AIssues);
end;

/// <summary>„Alle Tracker-Projekte“ (#1928): Gruppen, sortiert wie die Ansicht ABase des gezeigten Projekts.</summary>
function AllView(AIssues: TAtlasIdeIssues; const ABase: TAtlasIssuesView): TAtlasIssuesView;
var
  mChoice: TAtlasTrackerChoice;
  mGroups: TArray<TAtlasIssuesGroupView>;
  mGroup: TAtlasIssuesGroupView;
begin
  mGroups := nil;
  for mChoice in AIssues.Context.Selection.Choices do
  begin
    mGroup.Caption := mChoice.Caption;
    mGroup.Project := mChoice.Match;
    mGroup.View := TAtlasMyIssuesPlan.InOrder(AIssues.ViewOf(mChoice.Match), ABase.Together.Order,
      ABase.Together.Filter);
    mGroups := mGroups + [mGroup];
  end;
  Result := TAtlasMyIssuesPlan.AllView(ABase, mGroups, TAtlasTrackerIssuesSettings.Current.IssuesAllProjectsPerGroup);
end;

/// <summary>„Alle zusammen“ (#2645): eine Liste aus den Ansichten aller Tracker-Projekte auf der Ansicht ABase des
/// gezeigten Projekts mit deren Sortierung und Filter; der eigene Login kommt aus den Meldungen zu meinen Issues.
/// </summary>
function TogetherView(AIssues: TAtlasIdeIssues; const ABase: TAtlasIssuesView): TAtlasIssuesView;
var
  mChoice: TAtlasTrackerChoice;
  mSources: TArray<TAtlasIssuesTogetherSource>;
  mSource: TAtlasIssuesTogetherSource;
begin
  mSources := nil;
  for mChoice in AIssues.Context.Selection.Choices do
  begin
    mSource := Default(TAtlasIssuesTogetherSource);
    mSource.Choice := mChoice;
    mSource.Target := AIssues.Context.TargetOf(mChoice.Match);
    mSource.EndStates := TAtlasIdeTrackerSync.Options(mSource.Target).EndStates;
    if AIssues.Services.Notify <> nil then
    begin
      mSource.Me := AIssues.Services.Notify.LoginOf(mSource.Target);
    end;
    mSource.View := AIssues.ViewOf(mChoice.Match);
    mSources := mSources + [mSource];
  end;
  Result := TAtlasMyIssuesPlan.TogetherView(ABase, mSources, ABase.Together.Order, ABase.Together.Filter);
end;

/// <summary>Trägt in AView ein, was die Kachel zu den Abfragen des Projekts mit dem Ziel ACached zeigt: Auswahl,
/// Trefferzahlen und zusätzlicher Filter (#2439, #2440, #2438).</summary>
procedure AddQueries(AContext: TAtlasIdeIssuesContext; const ACached: TAtlasIssuesCachedTarget;
  const AProvider: IAtlasTrackerProvider; var AView: TAtlasIssuesView);
var
  mState: TAtlasIssuesState;
begin
  AView.Queries := ACached.Queries;
  AView.QueryIndex := ACached.QueryIndex;
  // Kopie: Nach einem anderen Tracker gelten die gemerkten Zahlen hier nicht mehr.
  mState := AContext.StateOf(AView.Project);
  mState.CountFor(ACached.Target);
  AView.QueryCounts := TAtlasMyIssues.QueryCounts(mState, ACached.Queries);
  AView.Picker := TAtlasTrackerIssuesSettings.Current.IssuesQueryPicker;
  AView.QueryCountsExact := TAtlasTrackerIssuesSettings.Current.IssuesCountsQueries and mState.CountsExact;
  AView.QueryText := TAtlasQueryNarrowing.SentText(AProvider, ACached.Target);
  AView.Extra := AContext.Selection.ExtraOf(AView.Project);
  AView.CanNarrow := ACached.Target.Configured and not AContext.Selection.AllMode;
end;

/// <summary>Filter der Sprint-Kachel (#1277) in AView, wenn er für das Projekt gesetzt wurde. Nur in der Ansicht eines
/// Projekts: Bei „Alle“ und „Alle zusammen“ nennt ihn nichts und hebt ihn nichts auf.</summary>
procedure AddSprintFilter(AContext: TAtlasIdeIssuesContext; var AView: TAtlasIssuesView);
begin
  if TAtlasMyIssuesPlan.FilterApplies(AContext.Filter.Caption, AContext.Filter.Project, AView.Project) then
  begin
    AView.Filter := AContext.Filter.Caption;
    AView.Items := AContext.Filter.Issues;
  end;
end;

/// <summary>Sperren der Zeilen von AView nach den Rechten im Tracker (#2437); Tracker je Projekt nur einmal
/// bestimmt.</summary>
function LocksFor(AIssues: TAtlasIdeIssues; const AView: TAtlasIssuesView): TArray<TAtlasIssueRowLocks>;
begin
  Result := TAtlasMyIssuesPlan.RowLocks(AView, AIssues.Services.Rights.Link,
    function(const AProject: string): TAtlasIssuesRowTracker
    begin
      Result.Target := AIssues.Context.TargetOf(AProject);
      Result.StartNeedsRight := AIssues.Services.Rights.StartNeedsRight(Result.Target);
      Result.ReviewNeedsRight := AIssues.Services.Rights.ReviewNeedsRight(Result.Target);
    end);
end;

function TAtlasIdeIssues.ViewOf(const AProject: string): TAtlasIssuesView;
var
  mCached: TAtlasIssuesCachedTarget;
  mTarget: TAtlasTrackerTarget;
  mProvider: IAtlasTrackerProvider;
begin
  Result := Default(TAtlasIssuesView);
  Result.Items := nil;
  if AProject = '' then
  begin
    Result.Status := TAtlasIssuesStatus.NotConfigured;
    Exit;
  end;
  mCached := FContext.CachedTargetOf(AProject);
  mTarget := mCached.Target;
  Result := TAtlasMyIssues.View(FContext.StateOf(AProject), mTarget, FContext.BranchOf(AProject));
  Result.Project := AProject;
  Result.ProjectName := FContext.Selection.ProjectName(AProject);
  Result.Connection := mCached.Connection;
  Result.CanAssign := FContext.CanAssign;
  mProvider := FContext.ProviderOf(mTarget.Provider);
  if mProvider <> nil then
  begin
    Result.Tracker := mProvider.Caption;
  end;
  Result.TrackerProject := mTarget.Project;
  AddQueries(FContext, mCached, mProvider, Result);
  Result.Querying := TAtlasMyIssuesPlan.SameProject(FContext.QueryProject, AProject);
  Result.Starting := FContext.StartProject <> '';
  if SameText(FContext.Notice.Project, AProject) then
  begin
    Result.Notice := FContext.Notice.Text;
    Result.NoticeFailed := FContext.Notice.Failed;
  end;
  Result.Options := FServices.Options;
  Result.Options.MainBranch := TAtlasTrackerVcs.Create(FContext.Environment.Views).MainBranchOf(AProject,
    TAtlasIdeFiles.GroupOfProject(AProject));
  Result.VcsKind := FContext.Selection.VcsKindOf(AProject);
  Result.Unseen := FServices.UnseenOf(mTarget);
  // Wieder geöffnete Issues (#2127).
  if FServices.Reopened <> nil then
  begin
    Result.Reopened := FServices.Reopened.Marks(AProject);
  end;
  // „Prüfen“ (#2126) an Zeilen im Prüfzustand.
  if FServices.Tracking.Review <> nil then
  begin
    Result.ReviewStates := TAtlasIdeTrackerSync.Options(mTarget).ReviewStates;
  end;
end;

function TAtlasIdeIssues.View: TAtlasIssuesView;
var
  mReactions: Boolean;
begin
  Result := Default(TAtlasIssuesView);
  Result.Items := nil;
  if not FContext.Started or not TAtlasIdeIssuesTargets.Active then
  begin
    Exit;
  end;
  mReactions := TAtlasTrackerIssuesSettings.Current.IssuesReactions;
  Result := TAtlasMyIssuesPlan.InOrder(ViewOf(FContext.Selection.CurrentProject),
    TAtlasMyIssuesPlan.OrderOf(FContext.Selection.Order, mReactions), FContext.Selection.Filter);
  Result.Together.OrderBefore := FContext.Selection.OrderBefore;
  if FContext.Selection.TogetherMode then
  begin
    Result := TogetherView(Self, Result);
  end
  else if FContext.Selection.AllMode then
  begin
    Result := AllView(Self, Result);
  end
  else
  begin
    AddSprintFilter(FContext, Result);
  end;
  Result.Locks := LocksFor(Self, Result);
  FContext.Selection.AddChoices(Result);
  Result.OffersVotes := mReactions;
  if not mReactions then
  begin
    Result := TAtlasMyIssuesPlan.WithoutVotes(Result);
  end;
  // Anderes Projekt oder Punkt (#1271): Titel „Meine Issues · <Projekt>“ nachziehen, nicht mitten im Zeichnen.
  if TAtlasMyIssuesMessages.TitleText(Result.ProjectName, Length(Result.Unseen) > 0) <> FTitle.Last then
  begin
    FTitle.Queue;
  end;
end;

procedure TAtlasIdeIssues.Shown;
begin
  FQuery.Fetch(False);
  // Meldungen zu meinen Issues: beim Öffnen des Bereichs gleich nachsehen (höchstens einmal je Minute).
  if FServices.Notify <> nil then
  begin
    FServices.Notify.PollNow;
  end;
end;

procedure TAtlasIdeIssues.Start(const AIssue: TAtlasTrackerIssue; AMode: TAtlasIssueStart);
begin
  // Bei „Alle“ nimmt „Beginnen“ das Tracker-Projekt der Zeile und dessen Arbeitskopie (#1928).
  if FocusIssue(Self, AIssue) then
  begin
    FStarter.Start(FContext.Selection.CurrentProject, AIssue, AMode);
  end;
end;

procedure TAtlasIdeIssues.StartIn(const AProject: string; const AIssue: TAtlasTrackerIssue; AMode: TAtlasIssueStart);
begin
  // Bei „Alle“ zeigt der Bereich danach das Projekt, in dem begonnen wurde.
  FContext.Selection.Focus(AProject);
  FStarter.Start(AProject, AIssue, AMode);
end;

procedure TAtlasIdeIssues.Browse(const AIssue: TAtlasTrackerIssue);
begin
  if FocusIssue(Self, AIssue) then
  begin
    FCommands.Browse(AIssue);
  end;
end;

procedure TAtlasIdeIssues.Preview(const AIssue: TAtlasTrackerIssue);
begin
  if FocusIssue(Self, AIssue) then
  begin
    FCommands.Preview(AIssue);
  end;
end;

procedure TAtlasIdeIssues.BrowsePullRequest(const AIssue: TAtlasTrackerIssue);
begin
  if FocusIssue(Self, AIssue) then
  begin
    FCommands.BrowsePullRequest(AIssue);
  end;
end;

procedure TAtlasIdeIssues.QueryNow;
begin
  FQuery.QueryNow;
end;

procedure TAtlasIdeIssues.Credentials;
begin
  FQuery.Credentials;
end;

function TAtlasIdeIssues.CanEnterCredentials: Boolean;
begin
  Result := FContext.CanEnterCredentials;
end;

procedure TAtlasIdeIssues.EndActive;
begin
  FStarter.EndActive;
end;

procedure TAtlasIdeIssues.AssignProject;
begin
  FQuery.AssignProject;
end;

procedure TAtlasIdeIssues.SelectQuery(const AKey: string);
begin
  FQuery.SelectQuery(AKey);
end;

function TAtlasIdeIssues.Tools: IAtlasIssuesTools;
begin
  Result := FQuery.Tools;
end;

procedure TAtlasIdeIssues.ClearFilter;
begin
  FCommands.ClearFilter;
end;

procedure TAtlasIdeIssues.SelectProject(const AKey: string);
begin
  TAtlasGuard.Run(TAtlasFeature.Tracker,
    procedure
    begin
      FContext.Selection.Choose(AKey);
      FQuery.Fetch(False);
    end);
end;

procedure TAtlasIdeIssues.SelectTogether(AOrder: TAtlasMergeOrder; const AFilter: TAtlasMergeFilter);
begin
  // Nur neu ordnen: Filter und Sortierung fragen keinen Tracker.
  FContext.Selection.SetTogether(AOrder, AFilter);
end;

procedure TAtlasIdeIssues.EditProjects;
begin
  // Dieselbe Seite Issue-Tracker wie „Abfragen bearbeiten …“; danach gelten Zeilen und Wahl neu.
  FQuery.Tools.EditQueries;
end;

procedure TAtlasIdeIssues.IssueAction(const AIssue: TAtlasTrackerIssue; AAction: TAtlasIssueAction);
var
  mReopen: TAtlasTrackerReopen;
  mProject: string;
begin
  if not FocusIssue(Self, AIssue) then
  begin
    Exit;
  end;
  mProject := FContext.Selection.CurrentProject;
  case TAtlasMyIssuesPlan.StepOf(cRowActions[AAction], FServices.Reopened <> nil) of
    TAtlasIssueRowStep.Review:
      // „Prüfen“ (#2126): Bei „Alle“ gilt das Tracker-Projekt der Zeile (FocusIssue).
      if FServices.Tracking.Review <> nil then
      begin
        FServices.Tracking.Review.Review(AIssue, FServices.Options);
      end;
    TAtlasIssueRowStep.Resume:
      begin
        // Ohne Marke (schon ausgeblendet): Weiterarbeiten ohne gemerkten Branch, wie „Beginnen“.
        if (FServices.Reopened = nil) or not FServices.Reopened.Find(mProject, AIssue.Key, mReopen) then
        begin
          mReopen := Default(TAtlasTrackerReopen);
        end;
        FStarter.Resume(AIssue, mReopen.Branch);
      end;
    TAtlasIssueRowStep.Dismiss:
      FServices.Reopened.Dismiss(mProject, AIssue.Key);
    TAtlasIssueRowStep.Reason:
      FServices.Reopened.ShowComment(mProject, AIssue.Key);
    TAtlasIssueRowStep.Star:
      FServices.Stars.ToggleRow(mProject, AIssue);
    TAtlasIssueRowStep.Skip:
      ; // Ohne Dienst der wieder geöffneten Issues gibt es keine Marke.
  end;
end;

end.
