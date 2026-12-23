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
    /// <summary>Zugang zum Tracker von Install bis Uninstall (nil löst), auch für die Teile, die „Meine Issues“
    /// brauchen, und die Hilfe beim Tippen; der Transport liest ihn im Hintergrund.</summary>
    class procedure UseAccess(const AAccess: IAtlasTrackerAccess); static;
    /// <summary>Startet die Sitzung, „Issue anlegen“ und die Kacheln und meldet sie über AScope an.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Löst zuerst Kacheln und „Issue anlegen“, dann die Sitzung (wartet auf laufende Anfragen).</summary>
    class procedure Stop; static;
    /// <summary>Die laufende Sitzung; nil ohne „Meine Issues“.</summary>
    class function Session: TAtlasIdeIssues; static;
    /// <summary>Eingetragene Tracker: die des gezeigten und des aktiven Projekts (auch aus der .atlas), dazu
    /// Tracker-Projekte und Verbindungen aus den Einstellungen; leer ohne „Meine Issues“.</summary>
    class function Trackers: TArray<TAtlasTrackerTarget>; static;
    /// <summary>Ordner der Zwischenspeicher zu Issues (%LOCALAPPDATA%\Atlas\issues).</summary>
    class function CacheFolder: string; static;
    /// <summary>In den Einstellungen wurde ein Token hinterlegt: Listen, Zahlen und Issue-Nennungen gleich neu
    /// holen.</summary>
    class procedure TokenEntered; static;
    /// <summary>Token des Trackers eingetragen oder entfernt, auch in den Einstellungen: Rechte und Sperren (#2437)
    /// gelten nur für den Zugang, mit dem sie gelesen wurden.</summary>
    class procedure AccessChanged; static;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Diagnostics.Guard,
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
  Atlas.IDE.Tracker.Issues.IdeNewIssue,
  Atlas.IDE.Tracker.Shell.WelcomeLink,
  Atlas.IDE.Tracker.Shell.HostAdapters,
  Atlas.IDE.Tracker.Shell.Mentions,
  Atlas.IDE.Tracker.Shell.IssueCounts,
  Atlas.IDE.Tracker.Shell.IssuesLink,
  Atlas.IDE.Tracker.Shell.QueryAssist,
  Atlas.IDE.Tracker.Shell.IssueTests,
  Atlas.IDE.Tracker.Shell.IssueTile,
  Atlas.Plugin.Registration.Contract;

const
  // Zusatzfeld der Zeiterfassung im Statusfeld (#1267).
  cIssueTimeExtra = 'issueTime';
  // Seiten und Tabellen des Abschnitts Issue-Tracker für „Einstellungen“, „zuordnen …“ und „Abfragen bearbeiten …“.
  cSettingConnections = 'IssuesConnections';
  cSettingProjects = 'IssuesProjects';
  cSettingQueries = 'IssuesQueries';

var
  GWelcome: TAtlasTrackerWelcomeLink;
  /// <summary>Hält GWelcome am Leben.</summary>
  GWelcomeRef: IInterface;
  GIssues: TAtlasIdeIssues;
  GIssuesRef: IInterface;
  /// <summary>Kacheln der Willkommensseite und „Issue anlegen“ für Base, solange MyIssues läuft.</summary>
  GTiles: TArray<IAtlasRegistration>;
  /// <summary>Aktives Issue und Zustand für den Arbeitsstand je Issue (#2052), solange MyIssues läuft.</summary>
  GIssueWork: TAtlasTrackerIssueWork;
  /// <summary>Hält GIssueWork am Leben, auch nachdem die Registry den Adapter abgegeben hat.</summary>
  GIssueWorkRef: IInterface;
  /// <summary>Notizen an Issues weitergeben (#3336), solange MyIssues läuft; GIssueHandoffRef hält das Objekt.
  /// </summary>
  GIssueHandoff: TAtlasTrackerIssueHandoff;
  /// <summary>Hält GIssueHandoff am Leben.</summary>
  GIssueHandoffRef: IInterface;
  GKnownErrors: TAtlasTrackerKnownErrors;
  GKnownErrorsRef: IInterface;

/// <summary>Anbieter AName; nil, wenn es ihn nicht gibt.</summary>
function ProviderOf(const AName: string): IAtlasTrackerProvider;
begin
  // Eigene Routine: Der Haken nimmt den Namen als const.
  Result := TAtlasTrackerShellLink.Provider(AName);
end;

/// <summary>Token eintragen; danach gelten Rechte und Sperren neu.</summary>
function CredentialsOf(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := TAtlasTrackerShellLink.EnterToken(AProvider, ATarget);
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

/// <summary>„Jetzt abfragen“ holt auch die offenen Issues zu den Units (#2139) und ihre Zahlen (#2440) neu.</summary>
procedure RequeryMentions;
begin
  if TAtlasTrackerShellMentions.Current <> nil then
  begin
    TAtlasTrackerShellMentions.Current.Expire;
  end;
  TAtlasTrackerShellIssueCounts.Expire;
end;

function CreateIssues: TAtlasIdeIssues;
var
  mHooks: TAtlasIdeIssuesHooks;
begin
  Result := TAtlasIdeIssues.Create(GWelcome, IssuesMessage);
  mHooks := Default(TAtlasIdeIssuesHooks);
  mHooks.Provider := ProviderOf;
  mHooks.Transport := TAtlasTrackerShellLink.Transport;
  mHooks.Credentials := CredentialsOf;
  mHooks.TimeStatus := TimeStatus;
  mHooks.Settings := ShowTrackerSettings;
  mHooks.AssignProject := AssignProject;
  mHooks.EditQueries := EditQueries;
  mHooks.CommentAssist := TAtlasTrackerAdapters.CommentAssist();
  mHooks.Requeried := RequeryMentions;
  mHooks.RightsRead := TAtlasIdeNewIssue.RightsRead;
  mHooks.TestCatalog := TAtlasTrackerShellIssueTests.Catalog;
  mHooks.FilterTag := TAtlasTrackerShellIssueTile.FilterTag;
  Result.Context.Hooks := mHooks;
end;

procedure StartIssues(const AScope: IAtlasModuleScope);
var
  mIssueWork: IInterface;
begin
  GWelcome := TAtlasTrackerWelcomeLink.Create(TAtlasTrackerWelcomeLink.RegistryLookup);
  GWelcomeRef := GWelcome as IInterface;
  GIssues := CreateIssues;
  GIssuesRef := GIssues as IInterface;
  TAtlasTrackerShellLink.UseSession(GIssues);
  GIssues.Start;
  // „Issue anlegen …“ (#1268): Tracker, Transport und „Beginnen“ wie „Meine Issues“.
  TAtlasIdeNewIssue.Start(GIssues, NewIssueMessage);
  GTiles := TAtlasTrackerAdapters.ProvideIssues(AScope, GIssues);
  GIssueWork := TAtlasTrackerIssueWork.Create(GIssues.Context, GIssues.Services);
  GIssueWorkRef := GIssueWork as IInterface;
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
  GIssueWorkRef := nil;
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
  TAtlasTrackerShellLink.UseSession(nil);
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
  TAtlasTrackerShellLink.UseAccess(AAccess);
  TAtlasTrackerShellQueryAssist.UseAccess(AAccess);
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

class function TAtlasTrackerShellMyIssues.Trackers: TArray<TAtlasTrackerTarget>;
var
  mActive: TAtlasTrackerTarget;
begin
  Result := nil;
  if GIssues = nil then
  begin
    Exit;
  end;
  Result := GIssues.Services.LinkTargets;
  if GIssues.Commands.CodeTarget(mActive) then
  begin
    Result := Result + [mActive];
  end;
end;

class function TAtlasTrackerShellMyIssues.CacheFolder: string;
begin
  Result := TAtlasIdeIssuesTargets.IssuesFolder;
end;

class procedure TAtlasTrackerShellMyIssues.TokenEntered;
begin
  AccessChanged;
  if GIssues <> nil then
  begin
    GIssues.QueryNow;
  end
  else
  begin
    RequeryMentions;
  end;
end;

end.
