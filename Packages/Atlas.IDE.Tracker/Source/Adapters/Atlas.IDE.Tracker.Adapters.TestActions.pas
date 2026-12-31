/// <summary>Aktionen der Kachel „Testergebnisse“: Projekt und Test öffnen, erneut ausführen, debuggen, vergleichen,
/// Build-Seite.</summary>
/// <remarks>
/// Aktionen der Kachel „Testergebnisse“ (#763), Umsetzung von
/// IAtlasTestResultsActions (#3093): Projekt öffnen (Willkommensseite), Test öffnen (für
/// Fehlschläge vom Server über die Testunit im Projekt gesucht; nennt der
/// Bericht die Unit nicht, über die Namen aller Testmethoden),
/// „Fehlgeschlagene erneut ausführen“ (#69) und „Im Debugger“ (#585) über das
/// Modul Tests aus der Registry (IAtlasTestRunner, IAtlasTestsSource),
/// „Vergleichen“ (#1779) über IAtlasTestValues desselben Moduls, „Im
/// Browser“ die Seite des Builds. Ohne Modul Tests meldet „erneut ausführen“,
/// dass die Tests aus sind. Dienste des Features (Einstellungen, Umgebung,
/// Namen der Tests, Job eines Projekts) reicht die Shell herein. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Adapters.TestActions;

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.IDE.Tracker.Adapters.WelcomeLink,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Tracker.Issues.Contract.TestResults,
  Atlas.IDE.Tracker.Issues.Contract.Access,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Contract.Settings;

type
  /// <summary>ATests als volle Namen Unit.Fixture.Methode; die Unit kommt aus den Testmethoden AMethods.</summary>
  TAtlasTestFullNamesFunc = reference to function(const ATests, AMethods: TArray<string>): TArray<string>;
  /// <summary>Job des Build-Servers zu AProject aus ACi der .atlas, sonst aus „origin“; ohne Server leer.</summary>
  TAtlasTestJobFunc = reference to function(const ACi: TAtlasTeamCi; const ADefaultProvider, AProject: string):
    TAtlasCiJob;

  /// <summary>Dienste des Features, von der Shell gesetzt; alle sind Pflicht.</summary>
  TAtlasTestActionsServices = record
    /// <summary>Zugang zum Build-Server.</summary>
    Access: IAtlasCiAccess;
    /// <summary>Öffnet die Seite des Builds.</summary>
    Environment: IAtlasTrackerEnvironment;
    /// <summary>Einstellungen des Moduls (Anbieter ohne eigene Angabe).</summary>
    Settings: IAtlasIssuesSettings;
    FullNames: TAtlasTestFullNamesFunc;
    JobOf: TAtlasTestJobFunc;
  end;

  /// <summary>Aktionen der Kachel: Projekt öffnen, Test öffnen, ausführen und debuggen, Seite des Builds.</summary>
  TAtlasTestResultsActions = class(TInterfacedObject, IAtlasTestResultsActions)
  private
    FLink: TAtlasTrackerWelcomeLink;
    FServices: TAtlasTestActionsServices;
    FMessage: TAtlasMessageSink;
    /// <summary>Projekt AProject öffnen, falls nötig; False mit Meldung, wenn es fehlt.</summary>
    function EnsureOpen(const AProject: string): Boolean;
    /// <summary>Datei und Zeile des Tests namens ATest im Testprojekt der Zeile.</summary>
    function LocateName(const ARow: TAtlasTestRow; const ATest: string; out AFileName: string;
      out ALine: Integer): Boolean;
    /// <summary>Wie LocateName, auch für einen Namen ohne Unit.</summary>
    function Locate(const ARow: TAtlasTestRow; const AItem: TAtlasTestFailureItem; out AFileName: string;
      out ALine: Integer): Boolean;
    /// <summary>ATests als volle Namen für --run. Das Lesen aller Testunits kostet beim ersten Mal Zeit: nur, wenn ein
    /// Name so nicht zu finden ist.</summary>
    function FullNames(const ARow: TAtlasTestRow; const ATests: TArray<string>): TArray<string>;
    /// <summary>Voller Name des Tests ATest im Testprojekt der Zeile, bei mehreren Units der erste; ATest selbst, wenn
    /// er dort nicht steht.</summary>
    function NameInProject(const ARow: TAtlasTestRow; const ATest: string): string;
    /// <summary>Testprojekt der Zeile; ohne eigenes das Projekt.</summary>
    class function TestProjectOf(const ARow: TAtlasTestRow): string; static;
    /// <summary>Ist die Datei AFileName in der IDE geöffnet?</summary>
    class function ProjectIsOpen(const AFileName: string): Boolean; static;
  public
    /// <summary>Aktionen mit Verbindung zur Willkommensseite, den Diensten AServices und Meldungen über AMessage.
    /// </summary>
    constructor Create(ALink: TAtlasTrackerWelcomeLink; const AServices: TAtlasTestActionsServices;
      const AMessage: TProc<string>);
    /// <summary>Beim Stoppen: die Verbindung zur Willkommensseite loslassen; „Projekt öffnen“ ist danach
    /// wirkungslos.</summary>
    procedure Detach;
    /// <inheritdoc/>
    procedure OpenTest(const ARow: TAtlasTestRow; const AItem: TAtlasTestFailureItem);
    /// <inheritdoc/>
    procedure RerunFailed(const ARow: TAtlasTestRow; const ATests: TArray<string>);
    /// <inheritdoc/>
    procedure Debug(const ARow: TAtlasTestRow; const AItem: TAtlasTestFailureItem);
    /// <inheritdoc/>
    function CanCompare(const AItem: TAtlasTestFailureItem): Boolean;
    /// <inheritdoc/>
    procedure Compare(const AItem: TAtlasTestFailureItem);
    /// <inheritdoc/>
    procedure OpenProject(const ARow: TAtlasTestRow);
    /// <inheritdoc/>
    procedure OpenBuildPage(const AJob: TAtlasCiJob; const ABuild: TAtlasCiBuild);
    /// <inheritdoc/>
    function JobOfProject(const AProject: string): TAtlasCiJob;
  end;

implementation

uses
  Winapi.Windows,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.ToolsApi.Projects.TeamFile,
  Atlas.ToolsApi.Results.Commands,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Core.Texts;

const
  cHttps = 'https://';
  cHttp = 'http://';

{ TAtlasTestResultsActions }

constructor TAtlasTestResultsActions.Create(ALink: TAtlasTrackerWelcomeLink; const AServices: TAtlasTestActionsServices;
  const AMessage: TProc<string>);
begin
  inherited Create;
  FLink := ALink;
  FServices := AServices;
  FMessage := TAtlasMessageSink.Create(AMessage);
end;

function TAtlasTestResultsActions.EnsureOpen(const AProject: string): Boolean;
var
  mActions: IOTAActionServices;
begin
  Result := False;
  if not FileExists(AProject) then
  begin
    FMessage.Say(TAtlasTrackerCoreTexts.Fmt(TAtlasTrackerCoreTextId.ProjectMissing, [AProject]));
  end
  else if ProjectIsOpen(AProject) then
  begin
    // Schon offen: nicht neu laden.
    Result := True;
  end
  else if Supports(BorlandIDEServices, IOTAActionServices, mActions) then
  begin
    TAtlasGuard.RunIde(
      procedure
      begin
        mActions.OpenProject(AProject, True);
      end);
    Result := ProjectIsOpen(AProject);
  end;
end;

function TAtlasTestResultsActions.LocateName(const ARow: TAtlasTestRow; const ATest: string;
  out AFileName: string; out ALine: Integer): Boolean;
var
  mItem: IInterface;
  mTests: IAtlasTestsSource;
begin
  AFileName := '';
  ALine := 0;
  Result := False;
  // Fehlschlag vom Server: Test in seiner Testunit im Projekt suchen (Modul Tests).
  for mItem in TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasTestsSource) do
  begin
    if not Result and Supports(mItem, IAtlasTestsSource, mTests) then
    begin
      Result := mTests.LocateByName(TestProjectOf(ARow), ATest, AFileName, ALine);
    end;
  end;
end;

function TAtlasTestResultsActions.FullNames(const ARow: TAtlasTestRow; const ATests: TArray<string>): TArray<string>;
var
  mTest, mFileName: string;
  mLine: Integer;
  mMissing: Boolean;
  mCatalog: IAtlasTestCatalog;
begin
  Result := ATests;
  mMissing := False;
  for mTest in ATests do
  begin
    mMissing := mMissing or not LocateName(ARow, mTest, mFileName, mLine);
  end;
  if mMissing and TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasTestCatalog, mCatalog) then
  begin
    Result := FServices.FullNames(ATests, mCatalog.AllMethods);
  end;
end;

function TAtlasTestResultsActions.Locate(const ARow: TAtlasTestRow; const AItem: TAtlasTestFailureItem;
  out AFileName: string; out ALine: Integer): Boolean;
begin
  Result := LocateName(ARow, NameInProject(ARow, AItem.Test), AFileName, ALine);
end;

function TAtlasTestResultsActions.NameInProject(const ARow: TAtlasTestRow; const ATest: string): string;
var
  mName, mFileName: string;
  mLine: Integer;
begin
  Result := ATest;
  for mName in FullNames(ARow, [ATest]) do
  begin
    if LocateName(ARow, mName, mFileName, mLine) then
    begin
      Exit(mName);
    end;
  end;
end;

class function TAtlasTestResultsActions.TestProjectOf(const ARow: TAtlasTestRow): string;
begin
  Result := ARow.TestProject;
  if Result = '' then
  begin
    Result := ARow.Project;
  end;
end;

class function TAtlasTestResultsActions.ProjectIsOpen(const AFileName: string): Boolean;
var
  mModules: IOTAModuleServices;
begin
  Result := Supports(BorlandIDEServices, IOTAModuleServices, mModules) and (mModules.FindModule(AFileName) <> nil);
end;

procedure TAtlasTestResultsActions.Detach;
begin
  FLink := nil;
end;

procedure TAtlasTestResultsActions.OpenTest(const ARow: TAtlasTestRow; const AItem: TAtlasTestFailureItem);
var
  mFileName: string;
  mLine: Integer;
begin
  mFileName := AItem.FileName;
  mLine := AItem.Line;
  if (mFileName = '') or not FileExists(mFileName) then
  begin
    if not EnsureOpen(ARow.Project) then
    begin
      Exit;
    end;
    if not Locate(ARow, AItem, mFileName, mLine) then
    begin
      FMessage.Say(TAtlasTrackerCoreTexts.Fmt(TAtlasTrackerCoreTextId.TestNotFound, [AItem.Test]));
      Exit;
    end;
  end
  else if not EnsureOpen(ARow.Project) then
  begin
    Exit;
  end;
  // Die Zusammenfassung zählt ab 1, der Editor ab 0.
  TAtlasIdeResults.Open(mFileName, mLine - 1, 0);
end;

procedure TAtlasTestResultsActions.RerunFailed(const ARow: TAtlasTestRow; const ATests: TArray<string>);
var
  mItem: IInterface;
  mRunner: IAtlasTestRunner;
begin
  if (Length(ATests) = 0) or not EnsureOpen(ARow.Project) then
  begin
    Exit;
  end;
  // Genau diese Tests (--run), im Testprojekt des letzten Laufs; über das Modul Tests.
  for mItem in TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasTestRunner) do
  begin
    if Supports(mItem, IAtlasTestRunner, mRunner) then
    begin
      mRunner.RunTests(TestProjectOf(ARow), FullNames(ARow, ATests));
      Exit;
    end;
  end;
  FMessage.Say(TAtlasStrings.Text(TAtlasTextId.TestsRunOff));
end;

procedure TAtlasTestResultsActions.Debug(const ARow: TAtlasTestRow; const AItem: TAtlasTestFailureItem);
var
  mItem: IInterface;
  mTests: IAtlasTestsSource;
  mName, mReason: string;
begin
  if not EnsureOpen(ARow.Project) then
  begin
    Exit;
  end;
  mName := NameInProject(ARow, AItem.Test);
  for mItem in TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasTestsSource) do
  begin
    if Supports(mItem, IAtlasTestsSource, mTests) then
    begin
      if not mTests.DebugByName(TestProjectOf(ARow), mName, mReason) and (mReason <> '') then
      begin
        FMessage.Say(mReason);
      end;
      Exit;
    end;
  end;
end;

procedure TAtlasTestResultsActions.OpenProject(const ARow: TAtlasTestRow);
begin
  if FLink <> nil then
  begin
    FLink.Open(ARow.Project);
  end;
end;

function TAtlasTestResultsActions.CanCompare(const AItem: TAtlasTestFailureItem): Boolean;
var
  mValues: IAtlasTestValues;
begin
  // Vergleich des ersten laufenden Moduls (#1779); jedes Mal neu gefragt (Regel 3).
  Result := AItem.Local and (AItem.Test <> '') and
    TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasTestValues, mValues) and mValues.HasValues(AItem.Test);
end;

procedure TAtlasTestResultsActions.Compare(const AItem: TAtlasTestFailureItem);
var
  mValues: IAtlasTestValues;
begin
  if (AItem.Test <> '') and TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasTestValues, mValues) then
  begin
    mValues.Compare(AItem.Test);
  end;
end;

procedure TAtlasTestResultsActions.OpenBuildPage(const AJob: TAtlasCiJob; const ABuild: TAtlasCiBuild);
var
  mProvider: IAtlasCiProvider;
  mUrl: string;
begin
  mProvider := nil;
  if FServices.Access <> nil then
  begin
    mProvider := FServices.Access.Provider(AJob.Provider);
  end;
  if mProvider = nil then
  begin
    Exit;
  end;
  mUrl := mProvider.BuildPage(AJob, ABuild);
  // Nur Web-Adressen aus der eingetragenen Adresse, nie etwas aus der Antwort des Servers.
  if mUrl.StartsWith(cHttps, True) or mUrl.StartsWith(cHttp, True) then
  begin
    FServices.Environment.Shell.Open(mUrl);
  end;
end;

function TAtlasTestResultsActions.JobOfProject(const AProject: string): TAtlasCiJob;
begin
  Result := FServices.JobOf(TAtlasIdeTeamFile.ForProject(AProject).Ci,
    FServices.Settings.CiProvider, AProject);
end;

end.
