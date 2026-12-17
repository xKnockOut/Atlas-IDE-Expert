/// <summary>Aktionen der Kachel „Testergebnisse“: Projekt und Test öffnen, erneut ausführen, debuggen, vergleichen,
/// Build-Seite.</summary>
/// <remarks>
/// Aktionen der Kachel „Testergebnisse“ (#763), Umsetzung von
/// IAtlasTestResultsActions in der Shell (#3093): Projekt öffnen (Willkommensseite), Test öffnen (für
/// Fehlschläge vom Server über die Testunit im Projekt gesucht),
/// „Fehlgeschlagene erneut ausführen“ (#69) und „Im Debugger“ (#585) über das
/// Modul Tests aus der Registry (IAtlasTestRunner, IAtlasTestsSource),
/// „Vergleichen“ (#1779) über IAtlasTestValues desselben Moduls, „Im
/// Browser“ die Seite des Builds. Ohne Modul Tests meldet „erneut ausführen“,
/// dass die Tests aus sind. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Shell.TestActions;

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Access,
  Atlas.IDE.Tracker.Shell.WelcomeLink,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Tracker.Issues.Contract.TestResults;

type
  /// <summary>Aktionen der Kachel: Projekt öffnen, Test öffnen, ausführen und debuggen, Seite des Builds.</summary>
  TAtlasTestResultsActions = class(TInterfacedObject, IAtlasTestResultsActions)
  private
    FLink: TAtlasTrackerWelcomeLink;
    FAccess: IAtlasCiAccess;
    FMessage: TAtlasMessageSink;
    /// <summary>Projekt AProject öffnen, falls nötig; False mit Meldung, wenn es fehlt.</summary>
    function EnsureOpen(const AProject: string): Boolean;
    /// <summary>Datei und Zeile des Tests AItem; vom Server über die Testunit im Projekt gesucht.</summary>
    function Locate(const ARow: TAtlasTestRow; const AItem: TAtlasTestFailureItem; out AFileName: string;
      out ALine: Integer): Boolean;
    /// <summary>Testprojekt der Zeile; ohne eigenes das Projekt.</summary>
    class function TestProjectOf(const ARow: TAtlasTestRow): string; static;
    /// <summary>Ist die Datei AFileName in der IDE geöffnet?</summary>
    class function ProjectIsOpen(const AFileName: string): Boolean; static;
  public
    /// <summary>Aktionen mit Verbindung zur Willkommensseite, Zugang zum Build-Server und Meldungen über
    /// AMessage.</summary>
    constructor Create(ALink: TAtlasTrackerWelcomeLink; const AAccess: IAtlasCiAccess; const AMessage: TProc<string>);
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
    procedure OpenBuildPage(const AJob: TAtlasCiJob; ANumber: Integer);
    /// <inheritdoc/>
    function JobOfProject(const AProject: string): TAtlasCiJob;
  end;


implementation

uses
  Winapi.Windows,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Files,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Platform.TeamFile,
  Atlas.IDE.Base.Platform.Results.Commands,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

const
  cHttps = 'https://';
  cHttp = 'http://';

{ TAtlasTestResultsActions }

constructor TAtlasTestResultsActions.Create(ALink: TAtlasTrackerWelcomeLink; const AAccess: IAtlasCiAccess;
  const AMessage: TProc<string>);
begin
  inherited Create;
  FLink := ALink;
  FAccess := AAccess;
  FMessage := TAtlasMessageSink.Create(AMessage);
end;

function TAtlasTestResultsActions.EnsureOpen(const AProject: string): Boolean;
var
  mActions: IOTAActionServices;
begin
  Result := False;
  if not FileExists(AProject) then
  begin
    FMessage.Say(TAtlasTestResultsStrings.Fmt(TAtlasTestResultsTextId.WelcomeProjectsMissing, [AProject]));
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

function TAtlasTestResultsActions.Locate(const ARow: TAtlasTestRow; const AItem: TAtlasTestFailureItem;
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
      Result := mTests.LocateByName(TestProjectOf(ARow), AItem.Test, AFileName, ALine);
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
      FMessage.Say(TAtlasTestResultsStrings.Fmt(TAtlasTestResultsTextId.WelcomeTestsNotFound, [AItem.Test]));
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
      mRunner.RunTests(TestProjectOf(ARow), ATests);
      Exit;
    end;
  end;
  FMessage.Say(TAtlasStrings.Text(TAtlasTextId.TestsRunOff));
end;

procedure TAtlasTestResultsActions.Debug(const ARow: TAtlasTestRow; const AItem: TAtlasTestFailureItem);
var
  mItem: IInterface;
  mTests: IAtlasTestsSource;
  mReason: string;
begin
  if not EnsureOpen(ARow.Project) then
  begin
    Exit;
  end;
  for mItem in TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasTestsSource) do
  begin
    if Supports(mItem, IAtlasTestsSource, mTests) then
    begin
      if not mTests.DebugByName(TestProjectOf(ARow), AItem.Test, mReason) and (mReason <> '') then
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

procedure TAtlasTestResultsActions.OpenBuildPage(const AJob: TAtlasCiJob; ANumber: Integer);
var
  mProvider: IAtlasCiProvider;
  mUrl: string;
begin
  mProvider := nil;
  if FAccess <> nil then
  begin
    mProvider := FAccess.Provider(AJob.Provider);
  end;
  if mProvider = nil then
  begin
    Exit;
  end;
  mUrl := mProvider.BuildPage(AJob, ANumber);
  // Nur Web-Adressen aus der eingetragenen Adresse, nie etwas aus der Antwort des Servers.
  if mUrl.StartsWith(cHttps, True) or mUrl.StartsWith(cHttp, True) then
  begin
    TAtlasTrackerFiles.Shell.Open(mUrl);
  end;
end;

function TAtlasTestResultsActions.JobOfProject(const AProject: string): TAtlasCiJob;
var
  mTeam: TAtlasTeamSettings;
  mProvider: string;
begin
  mTeam := TAtlasIdeTeamFile.ForProject(AProject);
  mProvider := mTeam.Ci.Provider;
  if mProvider = '' then
  begin
    mProvider := TAtlasSettings.Current.WelcomePageTestsCiProvider;
  end;
  Result := TAtlasCiJob.Create(mProvider, mTeam.Ci.Url, mTeam.Ci.Job, mTeam.Ci.Multibranch, '');
end;

end.
