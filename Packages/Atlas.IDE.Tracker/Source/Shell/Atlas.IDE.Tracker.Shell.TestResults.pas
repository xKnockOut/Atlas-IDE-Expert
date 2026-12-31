/// <summary>Teil „Testergebnisse“ des Moduls Tracker: Kachel, Aktionen und Zuhörer der Zusammenfassungen.</summary>
/// <remarks>
/// Teil „Testergebnisse“ (#763) des Moduls Tracker, Rolle Shell: Kachel mit eigener Verbindung zur Willkommensseite,
/// Aktionen und Zuhörer der Zusammenfassungen; abgefragt wird erst beim Anzeigen. Alle Anmeldungen laufen über den
/// Scope des Moduls (Regel 4). Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Shell.TestResults;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tracker.Issues.Contract.Access,
  Atlas.IDE.Tracker.Issues.Contract.Settings;

type
  TAtlasTrackerShellTests = class
  public
    /// <summary>Startet den Teil mit dem Scope des Moduls, dem Zugang zum Build-Server und den Einstellungen des
    /// Features.</summary>
    class procedure Start(const AScope: IAtlasModuleScope; const ACiAccess: IAtlasCiAccess;
      const ASettings: IAtlasIssuesSettings); static;
    /// <summary>Löst zuerst Kachel und Zuhörer, dann die Abfrage (wartet kurz auf den Build-Server).</summary>
    class procedure Stop; static;
    /// <summary>Läuft der Teil?</summary>
    class function Started: Boolean; static;
    /// <summary>Zugang zum Build-Server für die .atlas des aktiven Projekts (#763).</summary>
    class procedure EnterCredentials; static;
    /// <summary>Befehl „Zugang zum Build-Server“ sichtbar: ci.login und laufende Kachel.</summary>
    class function LoginVisible: Boolean; static;
    /// <summary>welcomePage.tests, .maxFailures und .ci (#763) neu anwenden.</summary>
    class procedure Refresh; static;
  end;

implementation

uses
  Atlas.IDE.Base.Core.Host,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.Plugin.Registration.Contract,
  Atlas.ToolsApi.Projects.TeamFile,
  Atlas.IDE.Tracker.Issues.Contract.Welcome,
  Atlas.IDE.Tracker.Issues.Contract.TestResults,
  Atlas.IDE.Tracker.Issues.Providers.Environment,
  Atlas.IDE.Tracker.Issues.Providers.TestResults,
  Atlas.IDE.Tracker.Adapters.WelcomeLink,
  Atlas.IDE.Tracker.Adapters.TestActions,
  Atlas.IDE.Tracker.Shell.HostAdapters;

var
  GWelcome: TAtlasTrackerWelcomeLink;
  GWelcomeRef: IAtlasTrackerWelcome;
  GActions: TAtlasTestResultsActions;
  GActionsRef: IAtlasTestResultsActions;
  GTests: TAtlasIdeTestResults;
  GTestsRef: IInterface;
  GRegistrations: TArray<IAtlasRegistration>;

procedure TestsMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

/// <summary>Stand der .atlas eines Projekts für „Testergebnisse“.</summary>
function TestsTeamOf(const AProject: string): TAtlasTeamSettings;
begin
  Result := TAtlasIdeTeamFile.ForProject(AProject);
end;

/// <summary>Volle Namen der Tests ATests aus den Testmethoden AMethods.</summary>
function FullNamesOf(const ATests, AMethods: TArray<string>): TArray<string>;
begin
  Result := TAtlasIdeTestResults.FullNames(ATests, AMethods);
end;

/// <summary>Job des Build-Servers zu AProject.</summary>
function JobOf(const ACi: TAtlasTeamCi; const ADefaultProvider, AProject: string): TAtlasCiJob;
begin
  Result := TAtlasIdeTestResults.JobOfProject(ACi, ADefaultProvider, AProject);
end;

/// <summary>Dienste des Features für die Aktionen der Kachel, mit dem Zugang ACiAccess und den Einstellungen ASettings.
/// </summary>
function ActionServices(const ACiAccess: IAtlasCiAccess;
  const ASettings: IAtlasIssuesSettings): TAtlasTestActionsServices;
begin
  Result := Default(TAtlasTestActionsServices);
  Result.Access := ACiAccess;
  Result.Environment := TAtlasTrackerEnvironment.Create;
  Result.Settings := ASettings;
  Result.FullNames := FullNamesOf;
  Result.JobOf := JobOf;
end;

{ TAtlasTrackerShellTests }

class procedure TAtlasTrackerShellTests.Start(const AScope: IAtlasModuleScope; const ACiAccess: IAtlasCiAccess;
  const ASettings: IAtlasIssuesSettings);
var
  mServices: TAtlasTestResultsServices;
begin
  GWelcome := TAtlasTrackerWelcomeLink.Create(TAtlasTrackerWelcomeLink.RegistryLookup);
  GWelcomeRef := GWelcome;
  GActions := TAtlasTestResultsActions.Create(GWelcome, ActionServices(ACiAccess, ASettings), TestsMessage);
  GActionsRef := GActions;
  mServices := Default(TAtlasTestResultsServices);
  mServices.Welcome := GWelcomeRef;
  mServices.Access := ACiAccess;
  mServices.Actions := GActionsRef;
  mServices.TeamOf := TestsTeamOf;
  mServices.Message := TestsMessage;
  GTests := TAtlasIdeTestResults.Create(mServices);
  GTestsRef := GTests;
  GTests.Start;
  GRegistrations := TAtlasTrackerAdapters.ProvideTests(AScope, GTests);
end;

class procedure TAtlasTrackerShellTests.Stop;
var
  mIndex: Integer;
begin
  for mIndex := High(GRegistrations) downto 0 do
  begin
    GRegistrations[mIndex].Revoke;
  end;
  GRegistrations := nil;
  if GTests <> nil then
  begin
    GTests.Stop;
  end;
  GTests := nil;
  GTestsRef := nil;
  if GActions <> nil then
  begin
    GActions.Detach;
  end;
  GActions := nil;
  GActionsRef := nil;
  if GWelcome <> nil then
  begin
    GWelcome.Detach;
  end;
  GWelcome := nil;
  GWelcomeRef := nil;
end;

class function TAtlasTrackerShellTests.Started: Boolean;
begin
  Result := GTests <> nil;
end;

class procedure TAtlasTrackerShellTests.EnterCredentials;
begin
  if GTests <> nil then
  begin
    GTests.EnterCredentialsForActive;
  end;
end;

class function TAtlasTrackerShellTests.LoginVisible: Boolean;
begin
  Result := TAtlasSettings.Current.CiLogin and (GTests <> nil);
end;

class procedure TAtlasTrackerShellTests.Refresh;
begin
  if GTests <> nil then
  begin
    GTests.Refresh;
  end;
end;

end.
