/// <summary>Tests von Mcp.Internals.TestRuns: Lauf eines DUnitX-Testprogramms (#69, #3932).</summary>
/// <remarks>
/// Testprojekt nach Pfad oder Name, Ziel mit Plattform und EXE, Ergebnis aus dem XML-Bericht mit den gewählten Tests in
/// --run, Ende durch das Zeitlimit; die Berichtsdatei bleibt nicht liegen.</remarks>
unit Mcp.Internals.TestRuns.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests der Klasse TMcpTestRuns.</summary>
  [TestFixture]
  TMcpTestRunsTests = class
  private
    /// <summary>Ordner mit dem Testprojekt.</summary>
    FFolder: string;
    /// <summary>Voller Name der Datei AName im Ordner.</summary>
    function PathOf(const AName: string): string;
    /// <summary>ProjectOf mit dem Arbeitsordner ARoot und seinem Pfadwächter; AExtraRoot: weiterer lesbarer Ordner wie
    /// ein Bibliothekspfad, '' = keiner.</summary>
    function ProjectIn(const ARoot, AWanted: string; const AExtraRoot: string = ''): string;
    /// <summary>Erwartet EMcpToolError von ProjectIn; Ergebnis ist die Meldung.</summary>
    function RefusalIn(const ARoot, AWanted: string; const AExtraRoot: string = ''): string;
  public
    /// <summary>Legt das Testprojekt an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Räumt den Ordner weg.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Das Testprojekt über Namen, relativen und vollen Pfad.</summary>
    [Test]
    procedure FindsProjectByNameAndPath;
    /// <summary>Ein Testprojekt außerhalb des Arbeitsordners ist ein Fehler: mit vollem Pfad, über „..“ und auch in
    /// einem Bibliothekspfad, in dem die Werkzeuge nur lesen.</summary>
    [Test]
    procedure ProjectOutsideIsRefused;
    /// <summary>Ein Projekt ohne DUnitX ist ein Fehler, nach Pfad und nach Name.</summary>
    [Test]
    procedure ProjectWithoutDUnitXIsRefused;
    /// <summary>Ziel mit Konfiguration, Plattform und Pfad der Test-EXE.</summary>
    [Test]
    procedure TargetNamesExecutable;
    /// <summary>Ergebnis aus dem Bericht; nur die gewählten Tests laufen.</summary>
    [Test]
    procedure RunReadsReport;
    /// <summary>Namen mit Komma (Fälle wie Summe(1,2)) stehen in einer Liste, weil DUnitX --run am Komma trennt.
    /// </summary>
    [Test]
    procedure NamesWithCommaGoIntoList;
    /// <summary>Nach dem Zeitlimit ist der Prozess beendet und das Ergebnis leer.</summary>
    [Test]
    procedure RunEndsAtTimeout;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Process.Contract,
  Atlas.Common.Process.LimitedRun,
  Atlas.Common.Projects.Contract,
  Atlas.Tests.FakeTestProgram,
  Atlas.Tests.FakeTestProject,
  Atlas.Tests.TempFolder,
  Mcp.Contract.Errors,
  Mcp.Internals.Paths,
  Mcp.Internals.TestRuns,
  Mcp.Internals.TestTools;

procedure TMcpTestRunsTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-testruns-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  TFakeTestProject.Write(FFolder, TFakeTestProject.cExeOutput);
end;

procedure TMcpTestRunsTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
end;

function TMcpTestRunsTests.PathOf(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, AName.Replace('/', PathDelim));
end;

function TMcpTestRunsTests.ProjectIn(const ARoot, AWanted, AExtraRoot: string): string;
var
  mGuard: TMcpPathGuard;
begin
  mGuard := TMcpPathGuard.Create(ARoot,
    function: TArray<string>
    begin
      Result := TArray<string>.Create(AExtraRoot);
    end);
  try
    Result := TMcpTestRuns.ProjectOf(mGuard, ARoot, AWanted, nil);
  finally
    mGuard.Free;
  end;
end;

function TMcpTestRunsTests.RefusalIn(const ARoot, AWanted, AExtraRoot: string): string;
var
  mProject: string;
begin
  Result := '';
  try
    mProject := ProjectIn(ARoot, AWanted, AExtraRoot);
  except
    on E: EMcpToolError do
    begin
      Result := E.Message;
    end;
  end;
  Assert.IsNotEmpty(Result, 'angenommen: ' + mProject);
end;

procedure TMcpTestRunsTests.FindsProjectByNameAndPath;
begin
  Assert.AreEqual(PathOf('Tests/Pruefung.dproj'), ProjectIn(FFolder, 'Pruefung'));
  Assert.AreEqual(PathOf('Tests/Pruefung.dproj'), ProjectIn(FFolder, 'Tests/Pruefung.dproj'));
  Assert.AreEqual(PathOf('Tests/Pruefung.dproj'), ProjectIn(FFolder, PathOf('Tests/Pruefung.dproj')));
  Assert.AreEqual(PathOf('Tests/Pruefung.dproj'), ProjectIn(FFolder, ''), 'das einzige Testprojekt');
end;

procedure TMcpTestRunsTests.ProjectOutsideIsRefused;
var
  mRoot: string;
begin
  mRoot := PathOf('Arbeit');
  ForceDirectories(mRoot);
  Assert.Contains(RefusalIn(mRoot, PathOf('Tests/Pruefung.dproj')), 'Pruefung.dproj');
  Assert.Contains(RefusalIn(mRoot, '../Tests/Pruefung.dproj'), 'Pruefung.dproj');
  Assert.Contains(RefusalIn(mRoot, TPath.Combine(mRoot, '../Tests/Pruefung.dproj'.Replace('/', PathDelim))),
    'Pruefung.dproj');
  Assert.Contains(RefusalIn(mRoot, PathOf('Tests/Pruefung.dproj'), PathOf('Tests')), 'Pruefung.dproj',
    'Bibliothekspfad');
end;

procedure TMcpTestRunsTests.ProjectWithoutDUnitXIsRefused;
begin
  TFile.WriteAllText(PathOf('Tests/Pruefung.dpr'), 'program Pruefung;'#13#10'begin'#13#10'end.'#13#10);
  Assert.Contains(RefusalIn(FFolder, 'Tests/Pruefung.dproj'), 'DUnitX.TestFramework');
  Assert.Contains(RefusalIn(FFolder, 'Pruefung'), 'DUnitX.TestFramework');
end;

procedure TMcpTestRunsTests.TargetNamesExecutable;
var
  mInfo: TProjectInfo;
  mTarget: TMcpTestTarget;
begin
  mTarget := TMcpTestRuns.TargetOf(PathOf('Tests/Pruefung.dproj'), '', '', nil, mInfo);
  Assert.AreEqual('Win32', mTarget.Platform);
  Assert.AreEqual('Debug', mTarget.Configuration);
  Assert.Contains(mTarget.Executable, 'Pruefung.exe');
  Assert.AreEqual(ExtractFileDir(mTarget.Executable), mTarget.WorkingDir);
end;

procedure TMcpTestRunsTests.RunReadsReport;
var
  mProgram: TFakeTestProgram;
  mProcess: IProcessRunner;
  mRequest: TMcpTestRunRequest;
  mRun: TMcpTestRun;
begin
  mProgram := TFakeTestProgram.Create(TFakeTestProgram.Report(['Gruen'], ['Rot'], []));
  mProcess := mProgram;
  mRequest := Default(TMcpTestRunRequest);
  mRequest.Target.Executable := 'T.exe';
  mRequest.Tests := ['U.TFix'];
  mRequest.Limits := TRunLimits.Make(0, nil);
  mRun := TMcpTestRuns.Run(mProcess, mRequest);
  Assert.AreEqual(Ord(TLimitedRunEnd.Finished), Ord(mRun.EndKind));
  Assert.AreEqual(2, mRun.Results.Total);
  Assert.AreEqual(1, Integer(Length(mRun.Results.Failures)));
  Assert.AreEqual('DUnitX', mRun.Process.Output[0]);
  Assert.Contains(string.Join(' ', mProgram.Request.Arguments), 'U.TFix');
  Assert.IsFalse(FileExists(mProgram.Request.Arguments[1].Substring(Length('--xmlfile:'))), 'Berichtsdatei entfernt');
end;

procedure TMcpTestRunsTests.NamesWithCommaGoIntoList;
const
  cOption = '--runlist:';
var
  mProgram: TFakeTestProgram;
  mProcess: IProcessRunner;
  mRequest: TMcpTestRunRequest;
  mArguments: string;
begin
  mProgram := TFakeTestProgram.Create(TFakeTestProgram.Report(['Gruen'], [], []));
  mProcess := mProgram;
  mRequest := Default(TMcpTestRunRequest);
  mRequest.Tests := ['U.TFix.Summe(1,2)'];
  mRequest.Limits := TRunLimits.Make(0, nil);
  TMcpTestRuns.Run(mProcess, mRequest);
  mArguments := string.Join(' ', mProgram.Request.Arguments);
  Assert.IsFalse(mArguments.Contains('--run:'), mArguments);
  Assert.IsTrue(mArguments.Contains(cOption), mArguments);
  Assert.IsFalse(FileExists(mArguments.Substring(mArguments.IndexOf(cOption) + Length(cOption))), 'Liste entfernt');
end;

procedure TMcpTestRunsTests.RunEndsAtTimeout;
var
  mProcess: IProcessRunner;
  mRequest: TMcpTestRunRequest;
  mRun: TMcpTestRun;
begin
  mProcess := TFakeTestProgram.Create(TFakeTestProgram.cHangs);
  mRequest := Default(TMcpTestRunRequest);
  mRequest.Limits := TRunLimits.Make(50, nil);
  mRun := TMcpTestRuns.Run(mProcess, mRequest);
  Assert.AreEqual(Ord(TLimitedRunEnd.TimedOut), Ord(mRun.EndKind));
  Assert.AreEqual(0, mRun.Results.Total);
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpTestRunsTests);

end.
