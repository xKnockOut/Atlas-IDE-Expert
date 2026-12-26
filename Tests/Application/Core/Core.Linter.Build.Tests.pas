/// <summary>Tests für --build (#2303): Schalter, Exit-Codes und Ausgabe.</summary>
unit Core.Linter.Build.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Compiler.Contract,
  Core.BackgroundBuild;

type
  /// <summary>Der Befehl mit nachgestelltem Tools/Build-Ide.ps1.</summary>
  [TestFixture]
  TLinterBuildTests = class
  private
    /// <summary>Ordner des Tests.</summary>
    FFolder: string;
    /// <summary>Projektdatei.</summary>
    FProject: string;
    /// <summary>Datei aus --output.</summary>
    FOutput: string;
    /// <summary>Zeilen des nachgestellten Skripts.</summary>
    FScript: TArray<string>;
    /// <summary>Exit-Code des nachgestellten Skripts.</summary>
    FScriptExit: Integer;
    /// <summary>Letzter Aufruf des Skripts.</summary>
    FLast: TCompilerRequest;
    /// <summary>Stellt das Skript nach.</summary>
    function Answer(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer;
    /// <summary>Prozessläufer, der Answer aufruft; eigene Routine, sonst hielte sich der Rahmen von Host selbst fest.
    /// </summary>
    function NewProcess: ICompilerProcess;
    /// <summary>Host mit dem nachgestellten Skript, ohne Delphi.</summary>
    function Host: TCoreBuildHost;
    /// <summary>--build mit der zweiten IDE und AArgs; Exit-Code.</summary>
    function Run(const AArgs: TArray<string>): Integer;
    /// <summary>Alles, was --build mit AArgs bei --format json auf stderr meldet.</summary>
    function Reported(const AArgs: TArray<string>): string;
  public
    /// <summary>Ordner mit Projekt und Skript.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Räumt den Ordner weg.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>--build und seine Begleiter landen in den Optionen; der Befehl heißt build.</summary>
    [Test]
    procedure ParsesOptions;
    /// <summary>Alles gebaut: Exit-Code 0, das Ergebnis als JSON in --output.</summary>
    [Test]
    procedure SuccessWritesJsonAndExitsClean;
    /// <summary>Ohne --format steht das Ergebnis als Text da.</summary>
    [Test]
    procedure TextIsTheDefault;
    /// <summary>Ein Projekt mit Fehlern: Exit-Code 1, das Ergebnis steht trotzdem da.</summary>
    [Test]
    procedure FailedProjectExitsWithOne;
    /// <summary>Abbruch: Exit-Code 3 und kein Ergebnis, das nach Erfolg aussähe.</summary>
    [Test]
    procedure AbortWritesNoResult;
    /// <summary>--build-mode make übersetzt nur Geändertes; ohne Angabe wird alles neu übersetzt.</summary>
    [Test]
    procedure ModeReachesTheBuild;
    /// <summary>Unbekannte Werte und ein fehlendes Ziel: Exit-Code 3, ohne etwas zu starten.</summary>
    [Test]
    procedure WrongArgumentsStartNothing;
    /// <summary>Auch ein früher Abbruch steht bei --format json als Zeile mit "error" auf stderr.</summary>
    [Test]
    procedure EarlyReasonIsJson;
    /// <summary>Ein Fehler des Programms selbst ist ein Abbruch, kein Absturz.</summary>
    [Test]
    procedure ExceptionIsAnAbort;
    /// <summary>Fehlt der Ordner aus --output, endet der Aufruf vor dem Bau mit Exit-Code 3 und nennt ihn.</summary>
    [Test]
    procedure MissingOutputFolderStartsNothing;
    /// <summary>Lässt sich das Ergebnis nach dem Bau nicht schreiben, ist das ein Abbruch (3); 1 hieße „nicht
    /// gebaut“.</summary>
    [Test]
    procedure UnwritableOutputIsAnAbort;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Compiler.TwinReport,
  Atlas.Common.Findings.Output,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Tests.TempFolder,
  Core.CommandLine,
  Core.Linter.Build;

type
  /// <summary>Antwort auf einen Aufruf.</summary>
  TAnswer = reference to function(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer;

  /// <summary>Prozessläufer, der jeden Aufruf an eine Methode des Tests gibt.</summary>
  TAnsweringProcess = class(TInterfacedObject, ICompilerProcess)
  private
    /// <summary>Antwort des Tests.</summary>
    FAnswer: TAnswer;
  public
    /// <summary>Läufer mit der Antwort AAnswer.</summary>
    constructor Create(const AAnswer: TAnswer);
    /// <summary>Gibt den Aufruf weiter.</summary>
    function Run(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer;
    /// <summary>Ohne Wirkung.</summary>
    procedure Cancel;
  end;

{ TAnsweringProcess }

constructor TAnsweringProcess.Create(const AAnswer: TAnswer);
begin
  inherited Create;
  FAnswer := AAnswer;
end;

function TAnsweringProcess.Run(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer;
begin
  Result := FAnswer(ARequest, AOnLine);
end;

procedure TAnsweringProcess.Cancel;
begin
end;

{ TLinterBuildTests }

procedure TLinterBuildTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasLinterBuild' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(FFolder);
  FProject := TPath.Combine(FFolder, 'App.dproj');
  FOutput := TPath.Combine(FFolder, 'ergebnis.txt');
  TFile.WriteAllText(FProject, '<Project><PropertyGroup><MainSource>App.dpr</MainSource></PropertyGroup></Project>');
  TFile.WriteAllText(TPath.Combine(FFolder, 'Build-Ide.ps1'), '#');
  FScript := ['{"step":{"project":"App.dproj","ok":true,"seconds":4,"summary":{"warnings":2}}}'];
  FScriptExit := 0;
end;

procedure TLinterBuildTests.TearDown;
begin
  FScript := nil;
  FLast := Default(TCompilerRequest);
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
  FProject := '';
  FOutput := '';
end;

function TLinterBuildTests.Answer(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer;
var
  mLine: string;
begin
  FLast := ARequest;
  if FScriptExit = MaxInt then
  begin
    raise EInOutError.Create('Platte voll');
  end;
  for mLine in FScript do
  begin
    AOnLine(mLine);
  end;
  Result := FScriptExit;
end;

function TLinterBuildTests.NewProcess: ICompilerProcess;
begin
  Result := TAnsweringProcess.Create(Answer);
end;

function TLinterBuildTests.Host: TCoreBuildHost;
begin
  Result := Default(TCoreBuildHost);
  Result.NewProcess :=
    function: ICompilerProcess
    begin
      Result := NewProcess;
    end;
  Result.Logger := TLogger.Create;
  Result.PowerShell := 'pwsh';
  Result.TempFolder := FFolder;
end;

function TLinterBuildTests.Run(const AArgs: TArray<string>): Integer;
begin
  Result := TLinterBuild.Run(TCommandLineOptions.Parse(TArray<string>.Create('--build', FProject, '--build-way', 'ide',
    '--build-script', TPath.Combine(FFolder, 'Build-Ide.ps1'), '--output', FOutput) + AArgs), Host);
end;

function TLinterBuildTests.Reported(const AArgs: TArray<string>): string;
var
  mReport: TTwinReport;
  mLines: string;
begin
  mLines := '';
  mReport := TTwinReport.Create(TTwinReportFormat.Json,
    procedure(const ALine: string)
    begin
      mLines := mLines + ALine;
    end);
  try
    TLinterBuild.Build(TCommandLineOptions.Parse(TArray<string>.Create('--build', FProject) + AArgs), Host, mReport);
  finally
    mReport.Free;
  end;
  Result := mLines;
end;

procedure TLinterBuildTests.ParsesOptions;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--build', 'Kasse.groupproj', '--build-mode', 'make', '--build-way',
    'compiler', '--build-script=Build-Ide.ps1', '--config', 'Debug', '--platform', 'Win64', '--format', 'json']);
  Assert.AreEqual('Kasse.groupproj', mOptions.BuildTarget);
  Assert.AreEqual('make', mOptions.BuildModeText);
  Assert.AreEqual('compiler', mOptions.BuildWayText);
  Assert.AreEqual('Build-Ide.ps1', mOptions.BuildScript);
  Assert.AreEqual('Debug', mOptions.ProjectConfig);
  Assert.AreEqual('Win64', mOptions.ProjectPlatform);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
  Assert.AreEqual('build', mOptions.RunCommand);
end;

procedure TLinterBuildTests.SuccessWritesJsonAndExitsClean;
begin
  Assert.AreEqual(TFindingsOutput.cExitClean, Run(['--format', 'json']));
  Assert.Contains(TFile.ReadAllText(FOutput), '"ok":true');
  Assert.Contains(TFile.ReadAllText(FOutput), '"warnings":2');
end;

procedure TLinterBuildTests.TextIsTheDefault;
begin
  Assert.AreEqual(TFindingsOutput.cExitClean, Run([]));
  Assert.Contains(TFile.ReadAllText(FOutput), 'OK    App (4 s)');
  Assert.IsTrue(TFile.ReadAllText(FOutput).EndsWith(sLineBreak), 'die nächste Zeile der Konsole beginnt neu');
end;

procedure TLinterBuildTests.FailedProjectExitsWithOne;
begin
  FScript := ['{"step":{"project":"App.dproj","ok":false,"seconds":4,"summary":{"errors":1},"messages":' +
    '[{"severity":"error","file":"U.pas","line":3,"code":"E2003","text":"Undeclared identifier"}]}}'];
  FScriptExit := 1;
  Assert.AreEqual(TFindingsOutput.cExitFindings, Run([]));
  Assert.Contains(TFile.ReadAllText(FOutput), 'U.pas(3): E2003 Undeclared identifier');
end;

procedure TLinterBuildTests.AbortWritesNoResult;
begin
  FScript := ['{"error":"Profil AtlasBuild fehlt"}'];
  FScriptExit := 1;
  Assert.AreEqual(TFindingsOutput.cExitFailure, Run(['--format', 'json']));
  Assert.IsFalse(TFile.Exists(FOutput));
end;

procedure TLinterBuildTests.ModeReachesTheBuild;
begin
  Run([]);
  Assert.Contains(string.Join(' ', FLast.Arguments), '-Mode build');
  Run(['--build-mode', 'make']);
  Assert.Contains(string.Join(' ', FLast.Arguments), '-Mode make');
end;

procedure TLinterBuildTests.WrongArgumentsStartNothing;
begin
  Assert.AreEqual(TFindingsOutput.cExitFailure, Run(['--build-mode', 'clean']));
  Assert.AreEqual(TFindingsOutput.cExitFailure, Run(['--build-way', 'msbuild']));
  Assert.AreEqual(TFindingsOutput.cExitFailure, Run(['--format', 'sarif']));
  Assert.AreEqual(TFindingsOutput.cExitFailure, Run(['--build', TPath.Combine(FFolder, 'Fehlt.dproj')]));
  Assert.AreEqual('', FLast.Executable);
end;

procedure TLinterBuildTests.EarlyReasonIsJson;
var
  mErrors: string;
begin
  mErrors := Reported(['--build', TPath.Combine(FFolder, 'Fehlt.dproj')]);
  Assert.IsTrue(mErrors.StartsWith('{"error":'), mErrors);
  Assert.Contains(mErrors, 'Fehlt.dproj');
  mErrors := Reported(['--build-mode', 'clean']);
  Assert.IsTrue(mErrors.StartsWith('{"error":'), mErrors);
  Assert.Contains(mErrors, 'clean');
end;

procedure TLinterBuildTests.ExceptionIsAnAbort;
begin
  FScriptExit := MaxInt;
  Assert.AreEqual(TFindingsOutput.cExitFailure, Run([]));
  Assert.IsFalse(TFile.Exists(FOutput));
end;

procedure TLinterBuildTests.MissingOutputFolderStartsNothing;
var
  mErrors: string;
begin
  FOutput := TPath.Combine(TPath.Combine(FFolder, 'fehlt'), 'ergebnis.json');
  Assert.AreEqual(TFindingsOutput.cExitFailure, Run(['--format', 'json']));
  Assert.AreEqual('', FLast.Executable, 'der Bau beginnt nicht erst');
  mErrors := Reported(['--output', FOutput]);
  Assert.IsTrue(mErrors.StartsWith('{"error":'), mErrors);
  Assert.Contains(mErrors, 'fehlt');
end;

procedure TLinterBuildTests.UnwritableOutputIsAnAbort;
begin
  // Ein Ordner anstelle der Datei: Schreiben scheitert auf jedem System.
  TDirectory.CreateDirectory(FOutput);
  Assert.AreEqual(TFindingsOutput.cExitFailure, Run([]));
  Assert.AreEqual(TFindingsOutput.cExitFailure, Run(['--format', 'json']));
  Assert.AreEqual('pwsh', FLast.Executable, 'gebaut wurde');
end;

initialization
  TDUnitX.RegisterTestFixture(TLinterBuildTests);

end.
