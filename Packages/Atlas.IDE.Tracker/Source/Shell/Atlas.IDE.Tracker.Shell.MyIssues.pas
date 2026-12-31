/// <summary>Teil „Meine Issues“ des Moduls Tracker: Sitzung, Kacheln, „Issue anlegen“, „Prüfen“.</summary>
/// <remarks>
/// Teil „Meine Issues“ (#765) des Moduls Tracker, Rolle Shell: Sitzung mit Vorschau, Beginnen, Board, Zeiterfassung,
/// Anhängen und „Issue anlegen“ (#1268); die Kacheln „Meine Issues“, „Sprint“ (#1277) und „Versionen“,
/// IAtlasIssueCreation für Base (#1355) und „Prüfen“ (#2126). Was der Tracker anderen Modulen anbietet, meldet
/// Atlas.IDE.Tracker.Shell.IssueOffers an. Haken der Sitzung über die Dienste der IDE. Alle Anmeldungen laufen über den
/// Scope des Moduls (Regel 4). Hauptthread; nur der Transport des Trackers läuft auch im Hintergrund.</remarks>
unit Atlas.IDE.Tracker.Shell.MyIssues;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Session;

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
    class function Session: IAtlasIssuesSession; static;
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
  Atlas.IDE.Base.Core.Modules.BaseServices,
  Atlas.IDE.Tracker.Adapters.WelcomeLink,
  Atlas.IDE.Tracker.Shell.HostAdapters,
  Atlas.IDE.Tracker.Shell.Mentions,
  Atlas.IDE.Tracker.Shell.IssueCounts,
  Atlas.IDE.Tracker.Shell.IssueOffers,
  Atlas.IDE.Tracker.Shell.IssuesLink,
  Atlas.IDE.Tracker.Shell.QueryAssist,
  Atlas.IDE.Tracker.Shell.IssueTests,
  Atlas.IDE.Tracker.Shell.IssueTile,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Tracker.Issues.Providers.Session,
  Atlas.IDE.Tracker.Shell.Environment;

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
  GSession: IAtlasIssuesSession;
  /// <summary>Kacheln der Willkommensseite und „Issue anlegen“ für Base, solange MyIssues läuft.</summary>
  GTiles: TArray<IAtlasRegistration>;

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
  TAtlasBaseServices.SettingsPages.ShowSetting(cSettingConnections, '');
end;

// Knopf „Tracker-Einstellungen …“ der Issue-Vorschau (#1264).
procedure ShowTrackerSettings;
begin
  TAtlasGuard.Run(TAtlasFeature.Settings, ShowConnections);
end;

// „zuordnen …“ (#1261): Seite Issue-Tracker mit vorbefüllter Zeile der Tabelle Projekte.
procedure AssignProject(AMatch: string);
begin
  TAtlasBaseServices.SettingsPages.ShowSetting(cSettingProjects, AMatch);
end;

// „Abfragen bearbeiten …“ (#1262): Seite Issue-Tracker bei der Tabelle Abfragen.
procedure EditQueries;
begin
  TAtlasBaseServices.SettingsPages.ShowSetting(cSettingQueries, '');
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

/// <summary>Haken der Sitzung über die Dienste der IDE.</summary>
function SessionHooks: TAtlasIdeIssuesHooks;
begin
  Result := Default(TAtlasIdeIssuesHooks);
  Result.Provider := ProviderOf;
  Result.Transport := TAtlasTrackerShellLink.Transport;
  Result.Credentials := CredentialsOf;
  Result.TimeStatus := TimeStatus;
  Result.Settings := ShowTrackerSettings;
  Result.AssignProject := AssignProject;
  Result.EditQueries := EditQueries;
  Result.Requeried := RequeryMentions;
  Result.TestCatalog := TAtlasTrackerShellIssueTests.Catalog;
  Result.FilterTag := TAtlasTrackerShellIssueTile.FilterTag;
end;

procedure StartIssues(const AScope: IAtlasModuleScope);
var
  mOffers: IAtlasIssuesOffers;
begin
  GWelcome := TAtlasTrackerWelcomeLink.Create(TAtlasTrackerWelcomeLink.RegistryLookup);
  GWelcomeRef := GWelcome as IInterface;
  GSession := TAtlasIssuesSession.Create(GWelcome, SessionHooks, IssuesMessage, NewIssueMessage,
    TAtlasTrackerShellEnvironment.Current);
  TAtlasTrackerShellLink.UseSession(GSession);
  // Dazu „Issue anlegen …“ (#1268).
  GSession.Start;
  mOffers := GSession.NewOffers;
  GTiles := TAtlasTrackerAdapters.ProvideIssues(AScope, GSession.Tiles, mOffers.NewIssue);
  TAtlasTrackerShellIssueOffers.Start(AScope, mOffers);
  // „Prüfen“ (#2126): Ende der betroffenen Tests.
  if GSession.Tests.Review <> nil then
  begin
    GTiles := GTiles + [TAtlasTrackerAdapters.ProvideReview(AScope, GSession.Tests.Review)];
  end;
  // Tests zu den Punkten der Checkliste (#2644) und Prüfung beim Beenden (#2053): Ende der Läufe, Kommen und Gehen
  // des Moduls Tests.
  TAtlasTrackerShellIssueTests.Start(AScope, GSession.Tests);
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
  TAtlasTrackerShellIssueOffers.Stop;
  // Wartet auf laufende Anfragen.
  if GSession <> nil then
  begin
    GSession.Stop;
  end;
  TAtlasTrackerShellLink.UseSession(nil);
  GSession := nil;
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
  if GSession <> nil then
  begin
    GSession.AccessChanged;
  end;
end;

class function TAtlasTrackerShellMyIssues.Session: IAtlasIssuesSession;
begin
  Result := GSession;
end;

class function TAtlasTrackerShellMyIssues.Trackers: TArray<TAtlasTrackerTarget>;
var
  mActive: TAtlasTrackerTarget;
begin
  Result := nil;
  if GSession = nil then
  begin
    Exit;
  end;
  Result := GSession.LinkTargets;
  if GSession.CodeTarget(mActive) then
  begin
    Result := Result + [mActive];
  end;
end;

class function TAtlasTrackerShellMyIssues.CacheFolder: string;
begin
  Result := TAtlasIssuesSession.CacheFolder;
end;

class procedure TAtlasTrackerShellMyIssues.TokenEntered;
begin
  AccessChanged;
  if GSession <> nil then
  begin
    GSession.QueryNow;
  end
  else
  begin
    RequeryMentions;
  end;
end;

end.
