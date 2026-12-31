/// <summary>Gemeinsames der Tests zur Kachel „Testergebnisse“: zwei Projekte mit Läufen und eine Quelle, die ihre
/// Aufrufe merkt.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.TestResults.TestSupport;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Internals.TestResults,
  Atlas.IDE.Tracker.Issues.Contract.TestResults,
  Atlas.IDE.Tracker.Issues.Contract.TestResultsView;

const
  /// <summary>Testprojekt mit zwei Fehlschlägen.</summary>
  cTestProject = 'C:\Projekte\Atlas\Atlas.Tests.dproj';

type
  /// <summary>Quelle des Bereichs für die Tests; merkt sich die Aufrufe.</summary>
  TFakeTestResults = class(TInterfacedObject, IAtlasTestResultsSource)
  public
    FView: TAtlasTestResultsView;
    Calls: TArray<string>;
    Login: Boolean;
    /// <summary>Test, zu dem es erwartet und erhalten gibt (#1779); '' = keiner.</summary>
    Comparable: string;
    function View: TAtlasTestResultsView;
    procedure Select(const AProject: string);
    procedure OpenTest(const ARow: TAtlasTestRow; const AFailure: TAtlasTestFailureItem);
    procedure RerunFailed(const ARow: TAtlasTestRow; const ATests: TArray<string>);
    procedure Debug(const ARow: TAtlasTestRow; const AFailure: TAtlasTestFailureItem);
    function CanCompare(const AFailure: TAtlasTestFailureItem): Boolean;
    procedure Compare(const AFailure: TAtlasTestFailureItem);
    procedure Browse(const ARow: TAtlasTestRow);
    procedure QueryNow(const ARow: TAtlasTestRow);
    procedure Credentials(const ARow: TAtlasTestRow);
    procedure OpenProject(const ARow: TAtlasTestRow);
    function CanEnterCredentials: Boolean;
    procedure Shown;
  end;

/// <summary>Jetzt in den Tests: 16.10.2026 19:41 UTC.</summary>
function NowUtc0: TDateTime;
/// <summary>Build ANumber mit 400 bestandenen und AFailed fehlgeschlagenen Tests.</summary>
function Build(ANumber: Integer; AOutcome: TAtlasCiOutcome; AFailed: Integer): TAtlasCiBuild;
/// <summary>Kasse: alle 57 bestanden, ohne Build-Server.</summary>
function GreenProject: TAtlasTestProject;
/// <summary>Atlas.Tests (lokal rot, Server rot) und Kasse.Tests (alle ok, ohne Build-Server).</summary>
function SampleView(ACi: Boolean): TAtlasTestResultsView;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.Plugin.Projects.Summary,
  Atlas.Plugin.Projects.TestSupport;

function NowUtc0: TDateTime;
begin
  Result := EncodeDate(2026, 10, 16) + EncodeTime(19, 41, 0, 0);
end;

/// <summary>Atlas.Tests: 412 bestanden, 3 übersprungen, 2 fehlgeschlagen (Beispiel aus dem Issue).</summary>
function LocalRun: TAtlasProjectTests;
begin
  Result := TAtlasProjectTests.Empty;
  Result.Known := True;
  Result.At := NowUtc0;
  Result.Project := cTestProject;
  Result.Passed := 412;
  Result.Failed := 2;
  Result.Skipped := 3;
  Result.DurationMs := 18400;
  Result.Failures := [
    Failure('Atlas.Core.Index.Tests.TIndexTests.FindsDeclarations', 'Erwartet 3 Deklarationen, gefunden 0',
      'C:\Projekte\Atlas\Atlas.Core.Index.Tests.pas', 214),
    Failure('Atlas.IDE.Editor.Hover.Tests.THoverTests.ShowsDocumentation', 'Zugriffsverletzung',
      'C:\Projekte\Atlas\Atlas.IDE.Editor.Hover.Tests.pas', 88)];
end;

function GreenRun: TAtlasProjectTests;
begin
  Result := TAtlasProjectTests.Empty;
  Result.Known := True;
  Result.Project := 'C:\Projekte\Kasse\Kasse.Tests.dproj';
  Result.Passed := 57;
  Result.DurationMs := 2100;
end;

function Job: TAtlasCiJob;
begin
  Result := TAtlasCiJob.Create('jenkins', 'https://ci.firma.de', 'atlas', True, 'main');
end;

function Build(ANumber: Integer; AOutcome: TAtlasCiOutcome; AFailed: Integer): TAtlasCiBuild;
var
  mIndex: Integer;
  mItem: TAtlasCiFailure;
begin
  Result := TAtlasCiBuild.Empty;
  Result.Number := ANumber;
  Result.Outcome := AOutcome;
  Result.TestsKnown := True;
  Result.Passed := 400;
  Result.Failed := AFailed;
  for mIndex := 1 to AFailed do
  begin
    mItem.Test := 'Atlas.Server.Tests.TServerTests.Case' + IntToStr(mIndex);
    mItem.Message := 'Server ' + IntToStr(mIndex);
    Result.Failures := Result.Failures + [mItem];
  end;
end;

function Project(const AFile: string; const ATests: TAtlasProjectTests; const AJob: TAtlasCiJob;
  const ABuild: TAtlasCiBuild): TAtlasTestProject;
begin
  Result.Project := AFile;
  Result.Summary := TAtlasProjectSummary.Create(AFile);
  Result.Summary.Tests := ATests;
  Result.Summary.Ci := TAtlasProjectCi.Empty;
  if ABuild.Number > 0 then
  begin
    // Abgerufen vor 40 Minuten.
    Result.Summary.Ci := TAtlasTestResults.Recorded(TAtlasProjectCi.Empty, AJob, True, ABuild,
      TAtlasCiFetchError.None, IncMinute(NowUtc0, -40));
  end;
  Result.Job := AJob;
  Result.Querying := False;
end;

function NoJob: TAtlasCiJob;
begin
  Result := TAtlasCiJob.Create('', '', '', False, '');
end;

function GreenProject: TAtlasTestProject;
begin
  Result := Project('C:\Projekte\Kasse\Kasse.dproj', GreenRun, NoJob, TAtlasCiBuild.Empty);
end;

function SampleView(ACi: Boolean): TAtlasTestResultsView;
begin
  Result := TAtlasTestResults.View([
    Project(cTestProject, LocalRun, Job, Build(482, TAtlasCiOutcome.Unstable, 1)),
    GreenProject], '', 5, ACi);
end;

{ TFakeTestResults }

function TFakeTestResults.View: TAtlasTestResultsView;
begin
  Result := FView;
end;

procedure TFakeTestResults.Select(const AProject: string);
begin
  Calls := Calls + ['select ' + ExtractFileName(AProject)];
end;

procedure TFakeTestResults.OpenTest(const ARow: TAtlasTestRow; const AFailure: TAtlasTestFailureItem);
begin
  Calls := Calls + ['open ' + ARow.Name + ' ' + AFailure.Test];
end;

procedure TFakeTestResults.RerunFailed(const ARow: TAtlasTestRow; const ATests: TArray<string>);
begin
  Calls := Calls + ['rerun ' + ARow.Name + ' ' + string.Join(',', ATests)];
end;

procedure TFakeTestResults.Debug(const ARow: TAtlasTestRow; const AFailure: TAtlasTestFailureItem);
begin
  Calls := Calls + ['debug ' + ARow.Name + ' ' + AFailure.Test];
end;

function TFakeTestResults.CanCompare(const AFailure: TAtlasTestFailureItem): Boolean;
begin
  Result := (Comparable <> '') and SameText(AFailure.Test, Comparable);
end;

procedure TFakeTestResults.Compare(const AFailure: TAtlasTestFailureItem);
begin
  Calls := Calls + ['compare ' + AFailure.Test];
end;

procedure TFakeTestResults.Browse(const ARow: TAtlasTestRow);
begin
  Calls := Calls + ['browse ' + ARow.Name + ' ' + IntToStr(ARow.Ci.Build.Number)];
end;

procedure TFakeTestResults.QueryNow(const ARow: TAtlasTestRow);
begin
  Calls := Calls + ['query ' + ARow.Name];
end;

procedure TFakeTestResults.Credentials(const ARow: TAtlasTestRow);
begin
  Calls := Calls + ['login ' + ARow.Job.Server];
end;

procedure TFakeTestResults.OpenProject(const ARow: TAtlasTestRow);
begin
  Calls := Calls + ['project ' + ARow.Name];
end;

function TFakeTestResults.CanEnterCredentials: Boolean;
begin
  Result := Login;
end;

procedure TFakeTestResults.Shown;
begin
  Calls := Calls + ['shown'];
end;

end.
