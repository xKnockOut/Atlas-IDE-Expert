/// <summary>Aktionen der Kachel „Testergebnisse“: Projekt und Test öffnen, erneut ausführen, debuggen, vergleichen,
/// Build-Seite.</summary>
/// <remarks>
/// Aktionen der Kachel „Testergebnisse“ (#763), Umsetzung von
/// IAtlasTestResultsActions (#3093): Projekt öffnen (Willkommensseite), Test öffnen (für
/// Fehlschläge vom Server über die Testunit im Projekt gesucht; nennt der
/// Bericht die Unit nicht, über die Namen aller Testmethoden; auf deren Lesen
/// wartet Core.TestNameWait im Takt, #4348),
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
  Vcl.ExtCtrls,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.IDE.Tracker.Adapters.WelcomeLink,
  Atlas.IDE.Tracker.Core.TestNameWait,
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
    FWait: TAtlasTestNameWait;
    FTimer: TTimer;
    /// <summary>Projekt AProject öffnen, falls nötig; False mit Meldung, wenn es fehlt.</summary>
    function EnsureOpen(const AProject: string): Boolean;
    /// <summary>Datei und Zeile des Tests namens ATest im Testprojekt der Zeile.</summary>
    function LocateName(const ARow: TAtlasTestRow; const ATest: string; out AFileName: string;
      out ALine: Integer): Boolean;
    /// <summary>Namen aller Testmethoden vom Modul Tests, ohne zu warten; ohne das Modul leer.</summary>
    function ReadNames(out ANames: TArray<string>): Boolean;
    /// <summary>Takt des Wartens auf die Namen.</summary>
    procedure TimerTick(ASender: TObject);
    /// <summary>Ruft AThen mit ATests als vollen Namen (für --run). Die Namen aller Testmethoden braucht es nur, wenn
    /// einer von ATests so nicht zu finden ist; werden sie noch gelesen, folgt AThen später.</summary>
    procedure WithFullNames(const ARow: TAtlasTestRow; const ATests: TArray<string>; const AThen: TAtlasTestNamesThen);
    /// <summary>Erster Name aus ANames, der im Testprojekt der Zeile steht; sonst ATest.</summary>
    function NameInProject(const ARow: TAtlasTestRow; const ATest: string; const ANames: TArray<string>): string;
    /// <summary>Öffnet den Test ATest im Testprojekt der Zeile; Meldung, wenn es ihn dort nicht gibt.</summary>
    procedure OpenByName(const ARow: TAtlasTestRow; const ATest: string);
    /// <summary>Führt die Tests ATests (volle Namen) über das Modul Tests aus; Meldung ohne das Modul.</summary>
    procedure RunTests(const ARow: TAtlasTestRow; const ATests: TArray<string>);
    /// <summary>Startet den Test ATest (voller Name) im Debugger.</summary>
    procedure DebugTest(const ARow: TAtlasTestRow; const ATest: string);
    /// <summary>Testprojekt der Zeile; ohne eigenes das Projekt.</summary>
    class function TestProjectOf(const ARow: TAtlasTestRow): string; static;
    /// <summary>Ist die Datei AFileName in der IDE geöffnet?</summary>
    class function ProjectIsOpen(const AFileName: string): Boolean; static;
  public
    /// <summary>Aktionen mit Verbindung zur Willkommensseite, den Diensten AServices und Meldungen über AMessage.
    /// </summary>
    constructor Create(ALink: TAtlasTrackerWelcomeLink; const AServices: TAtlasTestActionsServices;
      const AMessage: TProc<string>);
    /// <summary>Gibt Zeitgeber und wartende Aktionen frei.</summary>
    destructor Destroy; override;
    /// <summary>Beim Stoppen: wartende Aktionen verwerfen und die Verbindung zur Willkommensseite loslassen; „Projekt
    /// öffnen“ ist danach wirkungslos.</summary>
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
  /// <summary>Takt des Wartens auf die Testnamen in Millisekunden, wie IAtlasTestCatalog.TryAllMethods ihn nennt.
  /// </summary>
  cWaitInterval = 100;
  /// <summary>Nach so vielen Takten (30 s) geht es mit den kurzen Namen weiter.</summary>
  cWaitTicks = 300;

{ TAtlasTestResultsActions }

constructor TAtlasTestResultsActions.Create(ALink: TAtlasTrackerWelcomeLink; const AServices: TAtlasTestActionsServices;
  const AMessage: TProc<string>);
begin
  inherited Create;
  FLink := ALink;
  FServices := AServices;
  FMessage := TAtlasMessageSink.Create(AMessage);
  FWait := TAtlasTestNameWait.Create(ReadNames, cWaitTicks);
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cWaitInterval;
  FTimer.OnTimer := TimerTick;
end;

destructor TAtlasTestResultsActions.Destroy;
begin
  FTimer.Free;
  FWait.Free;
  inherited Destroy;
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

function TAtlasTestResultsActions.ReadNames(out ANames: TArray<string>): Boolean;
var
  mCatalog: IAtlasTestCatalog;
begin
  ANames := nil;
  // Jedes Mal neu gefragt: Das Modul kann inzwischen fehlen (Regel 3).
  Result := not TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasTestCatalog, mCatalog) or
    mCatalog.TryAllMethods(ANames);
end;

procedure TAtlasTestResultsActions.TimerTick(ASender: TObject);
begin
  TAtlasGuard.RunIde(
    procedure
    begin
      // Zuerst aus: Eine Aktion darf den Zeitgeber selbst wieder einschalten.
      FTimer.Enabled := False;
      if not FWait.Tick then
      begin
        FTimer.Enabled := True;
      end;
    end);
end;

procedure TAtlasTestResultsActions.WithFullNames(const ARow: TAtlasTestRow; const ATests: TArray<string>;
  const AThen: TAtlasTestNamesThen);
var
  mTest, mFileName: string;
  mLine: Integer;
  mMissing: Boolean;
  mTests: TArray<string>;
  mThen: TAtlasTestNamesThen;
begin
  mMissing := False;
  for mTest in ATests do
  begin
    mMissing := mMissing or not LocateName(ARow, mTest, mFileName, mLine);
  end;
  if not mMissing then
  begin
    AThen(ATests);
    Exit;
  end;
  mTests := ATests;
  mThen := AThen;
  if not FWait.Run(
    procedure(const AMethods: TArray<string>)
    begin
      mThen(FServices.FullNames(mTests, AMethods));
    end) then
  begin
    FMessage.Say(TAtlasTrackerCoreTexts.Fmt(TAtlasTrackerCoreTextId.ReadingTests, [string.Join(', ', ATests)]));
    FTimer.Enabled := True;
  end;
end;

function TAtlasTestResultsActions.NameInProject(const ARow: TAtlasTestRow; const ATest: string;
  const ANames: TArray<string>): string;
var
  mName, mFileName: string;
  mLine: Integer;
begin
  Result := ATest;
  for mName in ANames do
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
  FTimer.Enabled := False;
  FWait.Cancel;
  FLink := nil;
end;

procedure TAtlasTestResultsActions.OpenByName(const ARow: TAtlasTestRow; const ATest: string);
var
  mFileName: string;
  mLine: Integer;
begin
  if LocateName(ARow, ATest, mFileName, mLine) then
  begin
    // Die Zusammenfassung zählt ab 1, der Editor ab 0.
    TAtlasIdeResults.Open(mFileName, mLine - 1, 0);
  end
  else
  begin
    FMessage.Say(TAtlasTrackerCoreTexts.Fmt(TAtlasTrackerCoreTextId.TestNotFound, [ATest]));
  end;
end;

procedure TAtlasTestResultsActions.OpenTest(const ARow: TAtlasTestRow; const AItem: TAtlasTestFailureItem);
var
  mRow: TAtlasTestRow;
  mTest: string;
begin
  if not EnsureOpen(ARow.Project) then
  begin
    Exit;
  end;
  if (AItem.FileName <> '') and FileExists(AItem.FileName) then
  begin
    TAtlasIdeResults.Open(AItem.FileName, AItem.Line - 1, 0);
    Exit;
  end;
  mRow := ARow;
  mTest := AItem.Test;
  WithFullNames(ARow, [mTest],
    procedure(const ANames: TArray<string>)
    begin
      OpenByName(mRow, NameInProject(mRow, mTest, ANames));
    end);
end;

procedure TAtlasTestResultsActions.RunTests(const ARow: TAtlasTestRow; const ATests: TArray<string>);
var
  mItem: IInterface;
  mRunner: IAtlasTestRunner;
begin
  // Genau diese Tests (--run), im Testprojekt des letzten Laufs; über das Modul Tests.
  for mItem in TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasTestRunner) do
  begin
    if Supports(mItem, IAtlasTestRunner, mRunner) then
    begin
      mRunner.RunTests(TestProjectOf(ARow), ATests);
      Exit;
    end;
  end;
  FMessage.Say(TAtlasStrings.Text(TAtlasTextId.TestsRunOff));
end;

procedure TAtlasTestResultsActions.RerunFailed(const ARow: TAtlasTestRow; const ATests: TArray<string>);
var
  mRow: TAtlasTestRow;
begin
  if (Length(ATests) = 0) or not EnsureOpen(ARow.Project) then
  begin
    Exit;
  end;
  mRow := ARow;
  WithFullNames(ARow, ATests,
    procedure(const ANames: TArray<string>)
    begin
      RunTests(mRow, ANames);
    end);
end;

procedure TAtlasTestResultsActions.DebugTest(const ARow: TAtlasTestRow; const ATest: string);
var
  mItem: IInterface;
  mTests: IAtlasTestsSource;
  mReason: string;
begin
  for mItem in TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasTestsSource) do
  begin
    if Supports(mItem, IAtlasTestsSource, mTests) then
    begin
      if not mTests.DebugByName(TestProjectOf(ARow), ATest, mReason) and (mReason <> '') then
      begin
        FMessage.Say(mReason);
      end;
      Exit;
    end;
  end;
end;

procedure TAtlasTestResultsActions.Debug(const ARow: TAtlasTestRow; const AItem: TAtlasTestFailureItem);
var
  mRow: TAtlasTestRow;
  mTest: string;
begin
  if not EnsureOpen(ARow.Project) then
  begin
    Exit;
  end;
  mRow := ARow;
  mTest := AItem.Test;
  WithFullNames(ARow, [mTest],
    procedure(const ANames: TArray<string>)
    begin
      DebugTest(mRow, NameInProject(mRow, mTest, ANames));
    end);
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
