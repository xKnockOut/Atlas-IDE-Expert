/// <summary>Teil „Meine Issues“ des Moduls Tracker: Sitzung, Kacheln, „Issue anlegen“, Arbeitsstand, bekannte Fehler,
/// „Prüfen“.</summary>
/// <remarks>
/// Teil „Meine Issues“ (#765) des Moduls Tracker, Rolle Shell: Sitzung mit Vorschau, Beginnen, Board, Zeiterfassung,
/// Anhängen und „Issue anlegen“ (#1268); die Kacheln „Meine Issues“, „Sprint“ (#1277) und „Versionen“,
/// IAtlasIssueCreation für Base (#1355), der Arbeitsstand je Issue (#2052), bekannte Fehler (#2460) und „Prüfen“
/// (#2126). Haken der Sitzung über die Dienste der IDE. Alle Anmeldungen laufen über den Scope des Moduls (Regel 4).
/// Hauptthread; nur der Transport des Trackers läuft auch im Hintergrund.</remarks>
unit Atlas.IDE.Tracker.Shell.MyIssues;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.IdeMyIssues;

type
  TAtlasTrackerShellMyIssues = class
  public
    /// <summary>Zugang zum Tracker von Install bis Uninstall (nil löst); der Transport liest ihn im Hintergrund.
    /// </summary>
    class procedure UseAccess(const AAccess: IAtlasTrackerAccess); static;
    /// <summary>Startet die Sitzung, „Issue anlegen“ und die Kacheln und meldet sie über AScope an.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Löst zuerst Kacheln und „Issue anlegen“, dann die Sitzung (wartet auf laufende Anfragen).</summary>
    class procedure Stop; static;
    /// <summary>Die laufende Sitzung; nil ohne „Meine Issues“.</summary>
    class function Session: TAtlasIdeIssues; static;
    /// <summary>Token des Trackers eingetragen oder entfernt, auch in den Einstellungen: Rechte und Sperren (#2437)
    /// gelten nur für den Zugang, mit dem sie gelesen wurden.</summary>
    class procedure AccessChanged; static;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Settings.Hosting.Options,
  Atlas.IDE.Tracker.Issues.IssuesContext,
  Atlas.IDE.Tracker.Issues.IssueWorkStatus,
  Atlas.IDE.Tracker.Adapters.IssueDrafts,
  Atlas.IDE.Tracker.Adapters.IssueWork,
  Atlas.IDE.Tracker.Issues.IssueHandoff,
  Atlas.IDE.Tracker.Adapters.IssueHandoff,
  Atlas.IDE.Tracker.Adapters.KnownErrors,
  Atlas.IDE.Base.Foundation.IssueDrafts,
  Atlas.IDE.Base.Foundation.KnownErrors,
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.Base.Foundation.IssueHandoff,
  Atlas.IDE.Tracker.Issues.KnownErrorSearch,
  Atlas.IDE.Tracker.Issues.TrackerAccess,
  Atlas.IDE.Tracker.Issues.IdeNewIssue,
  Atlas.IDE.Tracker.Shell.WelcomeLink,
  Atlas.IDE.Tracker.Shell.HostAdapters,
  Atlas.IDE.Tracker.Shell.Mentions,
  Atlas.IDE.Tracker.Shell.IssueTests,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Welcome,
  Atlas.IDE.Tracker.Issues.Contract.Services;

const
  // Zusatzfeld der Zeiterfassung im Statusfeld (#1267).
  cIssueTimeExtra = 'issueTime';
  // Seiten und Tabellen des Abschnitts Issue-Tracker für „Einstellungen“, „zuordnen …“ und „Abfragen bearbeiten …“.
  cSettingConnections = 'IssuesConnections';
  cSettingProjects = 'IssuesProjects';
  cSettingQueries = 'IssuesQueries';

var
  GWelcome: TAtlasTrackerWelcomeLink;
  GWelcomeRef: IAtlasTrackerWelcome;
  GIssues: TAtlasIdeIssues;
  GIssuesRef: IInterface;
  /// <summary>Zugang zum Tracker von Install bis Uninstall; der Transport liest ihn im Hintergrund.</summary>
  GAccess: IAtlasTrackerAccess;
  /// <summary>Kacheln der Willkommensseite und „Issue anlegen“ für Base, solange MyIssues läuft.</summary>
  GTiles: TArray<IAtlasRegistration>;
  /// <summary>Aktives Issue und Zustand für den Arbeitsstand je Issue (#2052), solange MyIssues läuft.</summary>
  GIssueWork: TAtlasTrackerIssueWork;
  /// <summary>Notizen an Issues weitergeben (#3336), solange MyIssues läuft; GIssueHandoffRef hält das Objekt.
  /// </summary>
  GIssueHandoff: TAtlasTrackerIssueHandoff;
  /// <summary>Hält GIssueHandoff am Leben.</summary>
  GIssueHandoffRef: IInterface;
  GKnownErrors: TAtlasTrackerKnownErrors;
  GKnownErrorsRef: IInterface;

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
begin
  Result := TAtlasTrackerAccess.TransportOver(GAccess, AProvider, ATarget);
end;

function CredentialsOf(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): Boolean;
var
  mAccess: IAtlasTrackerAccess;
begin
  mAccess := GAccess;
  Result := (mAccess <> nil) and mAccess.EnterToken(AProvider, ATarget);
  if Result then
  begin
    TAtlasTrackerShellMyIssues.AccessChanged;
  end;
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

/// <summary>„Jetzt abfragen“ holt auch die offenen Issues zu den Units (#2139) neu.</summary>
procedure RequeryMentions;
begin
  if TAtlasTrackerShellMentions.Current <> nil then
  begin
    TAtlasTrackerShellMentions.Current.Expire;
  end;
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
  mHooks.Requeried := RequeryMentions;
  mHooks.RightsRead := TAtlasIdeNewIssue.RightsRead;
  mHooks.TestCatalog := TAtlasTrackerShellIssueTests.Catalog;
  Result.Context.Hooks := mHooks;
end;

procedure StartIssues(const AScope: IAtlasModuleScope);
var
  mIssueWork: IInterface;
begin
  GWelcome := TAtlasTrackerWelcomeLink.Create(TAtlasTrackerWelcomeLink.RegistryLookup);
  GWelcomeRef := GWelcome;
  GIssues := CreateIssues;
  GIssuesRef := GIssues as IInterface;
  GIssues.Start;
  // „Issue anlegen …“ (#1268): Tracker, Transport und „Beginnen“ wie „Meine Issues“.
  TAtlasIdeNewIssue.Start(GIssues, NewIssueMessage);
  GTiles := TAtlasTrackerAdapters.ProvideIssues(AScope, GIssues);
  GIssueWork := TAtlasTrackerIssueWork.Create(GIssues.Context, GIssues.Services);
  mIssueWork := TAtlasIssueWorkSourceAdapter.Create(GIssueWork) as IAtlasIssueWorkSource;
  // Dasselbe je Branch (#2586) für das Fenster „Atlas-Branches“ und das aktive Issue für den Vorschlag der
  // Commit-Nachricht (#2587) der Versionsverwaltung.
  GTiles := GTiles + [AScope.Provide(IAtlasIssueWorkSource, mIssueWork),
    AScope.Provide(IAtlasBranchIssues, mIssueWork), AScope.Provide(IAtlasCommitIssue, mIssueWork)];
  // Notizen an Issues weitergeben (#3336) für das Modul Lesezeichen.
  GIssueHandoff := TAtlasTrackerIssueHandoff.Create(GIssues.Context, GIssues.Services);
  GIssueHandoffRef := GIssueHandoff as IInterface;
  GTiles := GTiles + [AScope.Provide(IAtlasIssueHandoff,
    TAtlasIssueHandoffAdapter.Create(GIssueHandoff) as IAtlasIssueHandoff)];
  // Bekannte Fehler beim Exception-Halt (#2460) für den Debugger.
  GKnownErrors := TAtlasTrackerKnownErrors.Create(GIssues.Context, GIssues.Services,
    TAtlasNewIssueEntry.Create);
  GKnownErrorsRef := GKnownErrors as IInterface;
  GTiles := GTiles + [AScope.Provide(IAtlasKnownErrors,
    TAtlasKnownErrorsAdapter.Create(GKnownErrors) as IAtlasKnownErrors)];
  // Fehler-Issue aus Exceptions, Absturz- und Leckberichten (#2643) für den Debugger.
  GTiles := GTiles + [AScope.Provide(IAtlasIssueDrafts,
    TAtlasIssueDraftsAdapter.Create(TAtlasNewIssueEntry.Create) as IAtlasIssueDrafts)];
  // „Prüfen“ (#2126): Ende der betroffenen Tests.
  if GIssues.Services.Tracking.Review <> nil then
  begin
    GTiles := GTiles + [TAtlasTrackerAdapters.ProvideReview(AScope, GIssues.Services.Tracking.Review)];
  end;
  // Tests zu den Punkten der Checkliste (#2644) und Prüfung beim Beenden (#2053): Ende der Läufe, Kommen und Gehen
  // des Moduls Tests.
  TAtlasTrackerShellIssueTests.Start(AScope, GIssues.Services.Preview.Parts.Tests,
    GIssues.Services.Finish.TestsFinished);
end;

procedure StopIssues;
var
  mIndex: Integer;
begin
  TAtlasTrackerShellIssueTests.Stop;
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
  if GIssueHandoff <> nil then
  begin
    GIssueHandoff.Detach;
  end;
  GIssueHandoff := nil;
  GIssueHandoffRef := nil;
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

{ TAtlasTrackerShellMyIssues }

class procedure TAtlasTrackerShellMyIssues.UseAccess(const AAccess: IAtlasTrackerAccess);
begin
  GAccess := AAccess;
end;

class procedure TAtlasTrackerShellMyIssues.Start(const AScope: IAtlasModuleScope);
begin
  StartIssues(AScope);
end;

class procedure TAtlasTrackerShellMyIssues.Stop;
begin
  StopIssues;
end;

class procedure TAtlasTrackerShellMyIssues.AccessChanged;
begin
  if Session <> nil then
  begin
    Session.Services.Rights.AccessChanged;
  end;
end;

class function TAtlasTrackerShellMyIssues.Session: TAtlasIdeIssues;
begin
  Result := GIssues;
end;

end.
