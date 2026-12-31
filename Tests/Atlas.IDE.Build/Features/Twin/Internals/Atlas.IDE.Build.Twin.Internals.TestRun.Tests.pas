unit Atlas.IDE.Build.Twin.Internals.TestRun.Tests;

// Tests des Testlaufs nach dem Bau (#2303) mit einem gefälschten Prozess, der den Bericht schreibt.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Build.Framework.MatrixRows.Contract,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Build.Twin.Internals.TestRun;

type
  /// <summary>Testprogramm, das FReport als Bericht hinterlässt und mit Exit-Code 3 endet.</summary>
  TReportRunner = class(TInterfacedObject, IAtlasVcsRunner)
  private
    FReport: string;
    FOutcome: TAtlasVcsOutcome;
    FReportFile: string;
    FCall: string;
    FTimeoutMs: Cardinal;
  public
    /// <inheritdoc/>
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTwinTestProgramTests = class
  private
    FRunner: TReportRunner;
    FRunnerRef: IAtlasVcsRunner;
    FBuilt: TAtlasMatrixRow;
    FSavedLanguage: TAtlasLanguage;
    /// <summary>Zeile des Testlaufs.</summary>
    function Row: TAtlasMatrixRow;
    /// <summary>Der Testlauf hat kein Ergebnis und nennt AReason.</summary>
    procedure CheckNoResult(const AReason: string);
    /// <summary>Zeile, auf die die Meldung zum roten Test zeigt, wenn seine Unit aus ABytes besteht.</summary>
    function PlaceIn(const ABytes: TBytes): Integer;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ReadsTheReport;
    [Test]
    procedure PlaceIsFoundInAnyEncodingOfTheIde;
    [Test]
    procedure StartsTheProgramInItsFolder;
    [Test]
    procedure DeletesTheReport;
    [Test]
    procedure NoReportNamesTheExitCode;
    [Test]
    procedure EmptyReportIsNoSuccess;
    [Test]
    procedure MissingProgramIsNamed;
    /// <summary>Der Prozessläufer meldet Failed, wenn das Programm mehr schrieb, als er aufhebt; es lief zu Ende.
    /// </summary>
    [Test]
    procedure TooMuchOutputKeepsTheReport;
    [Test]
    procedure TooMuchOutputWithoutReportNamesTheExitCode;
    [Test]
    procedure TimeoutAndCancelHaveAReason;
    [Test]
    procedure WithoutOutputNothingStarts;
    [Test]
    procedure StoppedRunKeepsTheProject;
  end;

implementation

uses
  System.StrUtils,
  System.IOUtils,
  Atlas.Tests.Files;

const
  cReport = '<?xml version="1.0" encoding="UTF-8"?><test-results total="2" failures="1"><test-suite type="Fixture" ' +
    'name="TKasseTests"><results><test-case name="Kasse.Tests.TKasseTests.Zahlt" executed="True" result="Success" ' +
    'time="0.010"/><test-case name="Kasse.Tests.TKasseTests.Storniert" executed="True" result="Failure" ' +
    'time="0.020"><failure><message>rot</message></failure></test-case></results></test-suite></test-results>';
  cEmptyReport = '<?xml version="1.0" encoding="UTF-8"?><test-results total="0"></test-results>';
  cXmlOption = '--xmlfile:';

{ TReportRunner }

function TReportRunner.Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
  ATimeoutMs: Cardinal): TAtlasVcsRunResult;
var
  mArgument: string;
begin
  FCall := AWorkingDir + '|' + AExecutable;
  FTimeoutMs := ATimeoutMs;
  for mArgument in AArguments do
  begin
    if StartsText(cXmlOption, mArgument) then
    begin
      FReportFile := mArgument.Substring(Length(cXmlOption));
    end;
  end;
  if FReport <> '' then
  begin
    TFile.WriteAllText(FReportFile, FReport, TEncoding.UTF8);
  end;
  Result := TAtlasVcsRunResult.Make(FOutcome, 3, nil);
end;

{ TAtlasTwinTestProgramTests }

procedure TAtlasTwinTestProgramTests.SetUp;
begin
  FSavedLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FRunner := TReportRunner.Create;
  FRunnerRef := FRunner;
  FRunner.FReport := cReport;
  FBuilt := Default(TAtlasMatrixRow);
  FBuilt.Combo.Project := 'Kasse.Tests.dproj';
  FBuilt.Combo.Platform := 'Win64';
  FBuilt.Output := TPath.Combine('Bin', 'Kasse.Tests.exe');
end;

procedure TAtlasTwinTestProgramTests.TearDown;
begin
  TAtlasStrings.Language := FSavedLanguage;
  FRunnerRef := nil;
  FBuilt := Default(TAtlasMatrixRow);
end;

function TAtlasTwinTestProgramTests.Row: TAtlasMatrixRow;
begin
  Result := TAtlasTwinTestProgram.Run(FRunnerRef, FBuilt);
end;

procedure TAtlasTwinTestProgramTests.CheckNoResult(const AReason: string);
var
  mRow: TAtlasMatrixRow;
begin
  mRow := Row;
  Assert.IsTrue(mRow.IsTestRun);
  Assert.IsTrue(mRow.State = TAtlasMatrixState.NotBuilt);
  Assert.Contains(mRow.Reason, AReason);
end;

procedure TAtlasTwinTestProgramTests.ReadsTheReport;
var
  mRow: TAtlasMatrixRow;
begin
  mRow := Row;
  Assert.IsTrue(mRow.State = TAtlasMatrixState.Failed);
  Assert.AreEqual(1, mRow.TestsPassed);
  Assert.AreEqual(2, mRow.TestsTotal);
  Assert.AreEqual('Win64', mRow.Combo.Platform);
  Assert.Contains(mRow.Messages[0].Text, 'Storniert');
end;

function TAtlasTwinTestProgramTests.PlaceIn(const ABytes: TBytes): Integer;
var
  mFolder: string;
begin
  mFolder := TPath.Combine(TPath.GetTempPath, 'atlas-twinplace-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  ForceDirectories(mFolder);
  try
    FBuilt.Combo.Project := TPath.Combine(mFolder, 'Kasse.Tests.dproj');
    TFile.WriteAllText(FBuilt.Combo.Project, '<DCCReference Include="Kasse.Tests.pas"/>');
    TFile.WriteAllBytes(TPath.Combine(mFolder, 'Kasse.Tests.pas'), ABytes);
    Result := Row.Messages[0].Line;
  finally
    TTestData.DeleteFolder(mFolder);
  end;
end;

procedure TAtlasTwinTestProgramTests.PlaceIsFoundInAnyEncodingOfTheIde;
const
  cSource = ' Kasse'#13#10'procedure TKasseTests.Storniert;'#13#10;
begin
  // Ein Umlaut in ANSI ($E4) ist kein gültiges UTF-8: Delphis TEncoding.UTF8 löst dafür eine Ausnahme aus.
  Assert.AreEqual(2, PlaceIn(TBytes.Create($2F, $2F, $E4) + TEncoding.ASCII.GetBytes(cSource)), 'ANSI');
  Assert.AreEqual(2, PlaceIn(TEncoding.UTF8.GetBytes('//ä' + cSource)), 'UTF-8 ohne BOM');
  Assert.AreEqual(2, PlaceIn(TEncoding.Unicode.GetPreamble + TEncoding.Unicode.GetBytes('//ä' + cSource)), 'UTF-16');
end;

procedure TAtlasTwinTestProgramTests.StartsTheProgramInItsFolder;
begin
  Row;
  Assert.AreEqual('Bin|' + FBuilt.Output, FRunner.FCall);
  Assert.AreEqual(Int64(1800000), Int64(FRunner.FTimeoutMs));
end;

procedure TAtlasTwinTestProgramTests.DeletesTheReport;
begin
  Row;
  Assert.IsTrue(FRunner.FReportFile <> '');
  Assert.IsFalse(FileExists(FRunner.FReportFile));
end;

procedure TAtlasTwinTestProgramTests.NoReportNamesTheExitCode;
begin
  FRunner.FReport := '';
  CheckNoResult('Exit-Code 3');
end;

procedure TAtlasTwinTestProgramTests.EmptyReportIsNoSuccess;
begin
  FRunner.FReport := cEmptyReport;
  CheckNoResult('keine Tests');
end;

procedure TAtlasTwinTestProgramTests.MissingProgramIsNamed;
begin
  FRunner.FOutcome := TAtlasVcsOutcome.ToolMissing;
  CheckNoResult(FBuilt.Output);
end;

procedure TAtlasTwinTestProgramTests.TooMuchOutputKeepsTheReport;
var
  mRow: TAtlasMatrixRow;
begin
  FRunner.FOutcome := TAtlasVcsOutcome.Failed;
  mRow := Row;
  Assert.AreEqual('', mRow.Reason);
  Assert.IsTrue(mRow.State = TAtlasMatrixState.Failed);
  Assert.AreEqual(2, mRow.TestsTotal);
end;

procedure TAtlasTwinTestProgramTests.TooMuchOutputWithoutReportNamesTheExitCode;
begin
  FRunner.FOutcome := TAtlasVcsOutcome.Failed;
  FRunner.FReport := '';
  CheckNoResult('Exit-Code 3');
end;

procedure TAtlasTwinTestProgramTests.TimeoutAndCancelHaveAReason;
begin
  FRunner.FOutcome := TAtlasVcsOutcome.TimedOut;
  CheckNoResult('30 Minuten');
  FRunner.FOutcome := TAtlasVcsOutcome.Cancelled;
  CheckNoResult('abgebrochen');
end;

procedure TAtlasTwinTestProgramTests.WithoutOutputNothingStarts;
begin
  FBuilt.Output := '';
  CheckNoResult('-Setup');
  Assert.AreEqual('', FRunner.FCall);
end;

procedure TAtlasTwinTestProgramTests.StoppedRunKeepsTheProject;
var
  mRow: TAtlasMatrixRow;
begin
  mRow := TAtlasTwinTestProgram.Stopped(FBuilt);
  Assert.IsTrue(mRow.IsTestRun);
  Assert.AreEqual('Kasse.Tests.dproj', mRow.Combo.Project);
  Assert.Contains(mRow.Reason, 'abgebrochen');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTwinTestProgramTests);

end.
