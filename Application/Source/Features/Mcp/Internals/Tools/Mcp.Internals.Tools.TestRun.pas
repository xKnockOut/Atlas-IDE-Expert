/// <summary>MCP-Werkzeuge run_tests und get_last_tests.</summary>
/// <remarks>
/// Hosted-Feature Mcp: MCP-Modus (--mcp, #48), DUnitX-Testläufe (run_tests, #69) und der letzte Testlauf der IDE
/// (get_last_tests, #2409).</remarks>
unit Mcp.Internals.Tools.TestRun;

interface

uses
  Mcp.Internals.Tools.Context;

/// <summary>Meldet run_tests an.</summary>
procedure AddRunTests(const AContext: TMcpToolContext);
/// <summary>Meldet get_last_tests an.</summary>
procedure AddGetLastTests(const AContext: TMcpToolContext);

implementation

uses
  System.SysUtils,
  // Inline-Funktionen von TJSONArray (H2443).
  System.Generics.Collections,
  System.IOUtils,
  System.JSON,
  Mcp.Contract.Errors,
  Mcp.Internals.Arguments,
  Mcp.Internals.Server,
  Mcp.Internals.BuildTools,
  Mcp.Internals.TestRuns,
  Mcp.Internals.TestTools,
  Mcp.Internals.ProfileTools,
  Mcp.Internals.LastTests,
  Atlas.Text.TestResults.RunFile,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Compiler.LimitedRun,
  Atlas.Text.Lines,
  Atlas.Common.Compiler.Contract.IdeBuild,
  Atlas.Common.Index.CacheDirectory,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Mutation.Report,
  Atlas.Common.JsonRpc.Contract,
  Mcp.Internals.CompilerMessageTools,
  Mcp.Internals.IndexTools,
  Mcp.Internals.Paths,
  Atlas.Common.Localization.RequestTexts,
  Mcp.Internals.IdeConnection,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.FileEncoding;

type
{$SCOPEDENUMS ON}
  TMcpTestRunText = (RunTestsTool, RunTestsProject, RunTestsTests, RunTestsBuild, RunTestsConfiguration,
    RunTestsPlatform, RunTestsTimeoutSeconds, BuildFailed, TimedOut, ExeMissing, GetLastTestsTool,
    GetLastTestsProject, GetLastTestsOnly, GetLastTestsMax, GetLastTestsFormat);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMcpTestRunText] of TAtlasText = (
    (De: 'Führt die DUnitX-Tests eines Testprojekts aus (#69) und liefert bestandene, fehlgeschlagene und ' +
    'übersprungene Tests; jeder fehlgeschlagene Test mit Meldung, erwartetem und tatsächlichem Wert, Datei ' +
    'und Zeile. Startet die vorhandene Test-EXE ohne Compiler; mit build: true baut es das Projekt vorher in ' +
    'der laufenden IDE wie build_project. Die Plattform kommt aus dem Testprojekt (ein Projekt nur für Win64 ' +
    'läuft als Win64). Das Testprogramm braucht den XML-Logger von DUnitX (Vorlage von RAD Studio).';
    En: 'Runs the DUnitX tests of a test project (#69) and returns passed, failed and skipped tests; each failed ' +
    'test with message, expected and actual value, file and line. Starts the existing test EXE without a ' +
    'compiler; with build: true it first builds the project in the running IDE like build_project. The ' +
    'platform comes from the test project (a project only for Win64 runs as Win64). The test program needs ' +
    'the XML logger of DUnitX (RAD Studio template).'),
    (De: 'Testprojekt (.dproj mit Pfad, Dateiname oder Name); leer = das einzige DUnitX-Projekt unter dem ' +
    'Arbeitsordner';
    En: 'Test project (.dproj with path, file name or name); empty = the only DUnitX project below the working ' +
    'folder'),
    (De: 'Nur diese Tests: Unit.Fixture oder Unit.Fixture.Methode; leer = alle';
    En: 'Only these tests: Unit.Fixture or Unit.Fixture.Method; empty = all'),
    (De: 'Vorher in der IDE bauen (make)'; En: 'Build in the IDE first (make)'),
    (De: 'z. B. Debug; leer = Vorgabe des Projekts'; En: 'e.g. Debug; empty = project default'),
    (De: 'z. B. Win64; leer = Vorgabe des Projekts, sonst die erste aktivierte Plattform';
    En: 'e.g. Win64; empty = project default, otherwise the first enabled platform'),
    (De: 'Zeitlimit des Testlaufs in Sekunden (höchstens 3600)';
    En: 'Time limit of the test run in seconds (at most 3600)'),
    (De: 'Build fehlgeschlagen; Tests nicht ausgeführt.'; En: 'Build failed; tests not run.'),
    (De: 'Testlauf nach %d s abgebrochen (timeoutSeconds).'; En: 'Test run aborted after %d s (timeoutSeconds).'),
    (De: 'Test-EXE fehlt: %s. Mit "build": true bauen oder das Projekt in der IDE für %s/%s bauen.';
    En: 'Test EXE missing: %s. Build with "build": true or build the project in the IDE for %s/%s.'),
    (De: 'Ergebnis des letzten Testlaufs in der IDE ohne neuen Lauf (#2409): Testprojekt, Plattform, ' +
    'Konfiguration, Zeitpunkt, Dauer und Zahlen; je Test Meldung, Datei und Zeile, erwartet und erhalten, ' +
    'Protokollauszug und Marken neu rot, wieder grün, wackelig, Leck und veraltet (Testunit seit dem Lauf ' +
    'geändert). Erst hier nachsehen, dann gezielt run_tests mit tests. Ohne laufende IDE die zuletzt abgelegte ' +
    'Fassung mit Zeitstempel. Lesend.';
    En: 'Result of the last test run in the IDE without a new run (#2409): test project, platform, ' +
    'configuration, time, duration and counts; per test message, file and line, expected and actual, log ' +
    'excerpt and marks newly red, green again, flaky, leak and stale (test unit changed since the run). Look ' +
    'here first, then run_tests with tests for the ones that matter. Without a running IDE the last stored ' +
    'version with time stamp. Read-only.'),
    (De: 'Testprojekt (Name, .dproj oder Pfad); leer = letzter Lauf, bevorzugt unter dem Arbeitsordner';
    En: 'Test project (name, .dproj or path); empty = last run, preferably below the working folder'),
    (De: 'failed (Vorgabe): rote Tests; flaky: wackelnde; slow: langsamste zuerst; leaks: mit Leck; stale: ' +
    'veraltete Ergebnisse; all: alle';
    En: 'failed (default): red tests; flaky: flaky ones; slow: slowest first; leaks: with leak; stale: stale ' +
    'results; all: all'),
    (De: 'Höchstens so viele Tests (Vorgabe 20, bis 500); der Rest als Zahl';
    En: 'At most this many tests (default 20, up to 500); the rest as a number'),
    (De: 'text oder json'; En: 'text or json'));

/// <summary>Quelldatei über AReadText zeilenweise; False, wenn sie fehlt.</summary>
function SourceLines(const AReadText: TDocumentReadText): TMcpReadLines;
begin
  Result :=
    function(const AFileName: string; out ALines: TArray<string>): Boolean
    var
      mText: string;
    begin
      ALines := nil;
      Result := AReadText(AFileName, mText);
      if Result then
      begin
        ALines := TTextLines.SplitLines(mText);
      end;
    end;
end;

/// <summary>Zeitlimit aus timeoutSeconds, begrenzt auf TMcpTestTools.cMaxTimeoutSeconds.</summary>
function TestTimeoutOf(const AArguments: TJSONObject): Integer;
begin
  if (AArguments = nil) or not AArguments.TryGetValue<Integer>('timeoutSeconds', Result) or (Result <= 0) then
  begin
    Result := TMcpTestTools.cDefaultTimeoutSeconds;
  end;
  if Result > TMcpTestTools.cMaxTimeoutSeconds then
  begin
    Result := TMcpTestTools.cMaxTimeoutSeconds;
  end;
end;

/// <summary>Mit build: true vorher in der IDE bauen; True mit dem Bericht in AReport, wenn das scheitert.</summary>
function BuildBeforeTestsFailed(const AIde: TMcpIde; const ARoot: string; const ATarget: TMcpTestTarget;
  const AArguments: TJSONObject; out AReport: string): Boolean;
var
  mBuildFirst: Boolean;
  mBuild: TIdeBuild;
begin
  AReport := '';
  if (AArguments = nil) or not AArguments.TryGetValue<Boolean>('build', mBuildFirst) then
  begin
    mBuildFirst := False;
  end;
  Result := False;
  if mBuildFirst then
  begin
    mBuild := AIde.BuildInIde(ARoot, ATarget.Project, 'make', ATarget.Configuration, ATarget.Platform,
      Default(TMcpIdeOpen));
    Result := not mBuild.Success;
    if Result then
    begin
      AReport := cTexts[TMcpTestRunText.BuildFailed].Text + sLineBreak +
        TMcpBuildTools.Report(mBuild, ARoot, '');
    end;
  end;
end;

/// <summary>Startet die Test-EXE und liefert den Bericht; EMcpToolError nach dem Zeitlimit ATimeout,
/// EJsonRpcRequestCancelled, wenn der Client die Anfrage abbricht oder fort ist. ALines liest die Quellen der
/// Tests.</summary>
function RunTestExe(const AProcess: ICompilerProcess; const ALines: TMcpReadLines;
  const ATarget: TMcpTestTarget; const ATests: TArray<string>; ATimeout: Integer; const AInfo: TProjectInfo): string;
var
  mRequest: TMcpTestRunRequest;
  mRun: TMcpTestRun;
begin
  mRequest.Target := ATarget;
  mRequest.Tests := ATests;
  mRequest.Limits := TRunLimits.Make(Int64(ATimeout) * 1000, CancelledOfRequest());
  mRun := TMcpTestRuns.Run(AProcess, mRequest);
  if mRun.EndKind = TLimitedRunEnd.TimedOut then
  begin
    raise EMcpToolError.Create(cTexts[TMcpTestRunText.TimedOut].Fmt([ATimeout]));
  end;
  if mRun.EndKind = TLimitedRunEnd.Cancelled then
  begin
    raise EJsonRpcRequestCancelled.Create;
  end;
  Result := TMcpTestTools.Report(ATarget, ATests, mRun.Results, mRun.Process, AInfo.Units, ALines);
end;

function ToolRunTests(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mTarget: TMcpTestTarget;
  mInfo: TProjectInfo;
  mTests: TArray<string>;
  mTimeout: Integer;
begin
  mTarget := TMcpTestRuns.TargetOf(
    TMcpTestRuns.ProjectOf(AContext.Root, TMcpArgs.OptionalString(AArguments, 'project'), AContext.Encodings),
    TMcpArgs.OptionalString(AArguments, 'configuration'), TMcpArgs.OptionalString(AArguments, 'platform'),
    AContext.Encodings, mInfo);
  mTests := TMcpTestTools.TestsOf(AArguments);
  mTimeout := TestTimeoutOf(AArguments);
  if BuildBeforeTestsFailed(TMcpIde.ForWorkspace(AContext.Adapters.Process, AContext.Workspace), AContext.Root,
    mTarget, AArguments, Result) then
  begin
    Exit;
  end;
  if not FileExists(mTarget.Executable) then
  begin
    raise EMcpToolError.Create(cTexts[TMcpTestRunText.ExeMissing].Fmt([mTarget.Executable, mTarget.Configuration,
      mTarget.Platform]));
  end;
  Result := RunTestExe(AContext.Adapters.NewProcess(), SourceLines(AContext.Reader()), mTarget, mTests, mTimeout,
    mInfo);
end;

procedure AddRunTests(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('run_tests', cTexts[TMcpTestRunText.RunTestsTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"project":{"type":"string","description":%s},' +
      '"tests":{"type":"array","items":{"type":"string"},' +
      '"description":%s},' +
      '"build":{"type":"boolean","default":false,"description":%s},' +
      '"configuration":{"type":"string","description":%s},' +
      '"platform":{"type":"string","description":%s},' +
      '"timeoutSeconds":{"type":"integer","default":600,"description":%s}}}',
      [cTexts[TMcpTestRunText.RunTestsProject].Text,
      cTexts[TMcpTestRunText.RunTestsTests].Text,
      cTexts[TMcpTestRunText.RunTestsBuild].Text,
      cTexts[TMcpTestRunText.RunTestsConfiguration].Text,
      cTexts[TMcpTestRunText.RunTestsPlatform].Text,
      cTexts[TMcpTestRunText.RunTestsTimeoutSeconds].Text]),
    ContextTool(AContext, ToolRunTests), TMcpToolKind.Process);
end;

/// <summary>Abgelegte Testläufe der IDE (#2409); unlesbare Dateien fallen weg.</summary>
function LoadTestRuns(const AFolder: string): TArray<TTestRunFile>;
var
  mFile, mText: string;
  mRun: TTestRunFile;
begin
  Result := nil;
  if not TDirectory.Exists(AFolder) then
  begin
    Exit;
  end;
  for mFile in TDirectory.GetFiles(AFolder, '*.json') do
  begin
    // Das Plugin schreibt UTF-8 und ersetzt die Datei atomar; gesperrt oder halb geschrieben zählt wie nicht
    // vorhanden.
    if TFileEncoding.TryLoadText(mFile, nil, mText) and TTestRunFiles.Parse(mText, mRun) then
    begin
      Result := Result + [mRun];
    end;
  end;
end;

/// <summary>Letzte Schreibzeit von AFileName in UTC; 0, wenn die Datei fehlt.</summary>
function WrittenUtc(const AFileName: string): TDateTime;
begin
  Result := 0;
  if FileExists(AFileName) then
  begin
    Result := TFile.GetLastWriteTimeUtc(AFileName);
  end;
end;

function ToolGetLastTests(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFolder, mReason: string;
  mRuns: TArray<TTestRunFile>;
  mRequest: TMcpLastTestsRequest;
  mIndex: Integer;
begin
  mRequest := TMcpLastTestsRequest.FromArguments(AArguments);
  mFolder := TTestRunFiles.Folder(TIndexCacheDirectory.DefaultRoot);
  mRuns := LoadTestRuns(mFolder);
  if Length(mRuns) = 0 then
  begin
    Exit(TMcpLastTests.NoRuns(mFolder));
  end;
  mIndex := TMcpLastTests.Pick(mRuns, AContext.Root, mRequest.Project, mReason);
  if mIndex < 0 then
  begin
    raise EMcpToolError.Create(mReason);
  end;
  Result := TMcpLastTests.Report(mRuns[mIndex], TMcpLastTests.StaleUnits(mRuns[mIndex], WrittenUtc,
    TMcpIde.Create(AContext.Adapters.Process).EditorDirtyFiles), mRequest);
end;

procedure AddGetLastTests(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('get_last_tests', cTexts[TMcpTestRunText.GetLastTestsTool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"project":{"type":"string","description":%s},' +
      '"only":{"type":"string","enum":["failed","flaky","slow","leaks","stale","all"],"default":"failed",' +
      '"description":%s},' +
      '"max":{"type":"integer","minimum":1,"maximum":500,"default":20,"description":%s},' +
      '"format":{"type":"string","enum":["text","json"],"default":"text","description":%s}}}',
      [cTexts[TMcpTestRunText.GetLastTestsProject].Text,
      cTexts[TMcpTestRunText.GetLastTestsOnly].Text,
      cTexts[TMcpTestRunText.GetLastTestsMax].Text,
      cTexts[TMcpTestRunText.GetLastTestsFormat].Text]),
    ContextTool(AContext, ToolGetLastTests));
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.Tools.TestRun', cTexts);

end.
