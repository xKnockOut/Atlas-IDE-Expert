unit Atlas.IDE.Build.Twin.Internals.TestRows.Tests;

// Tests des Testlaufs nach dem Bau-Zwilling (#2303): Auswahl der Testprojekte, Fundstelle eines Tests und Zeile des
// Laufs aus dem Bericht.

interface

uses
  DUnitX.TestFramework,
  Atlas.Text.TestResults,
  Atlas.IDE.Build.Framework.MatrixRows.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTwinTestRunTests = class
  private
    FFolder: string;
    FBuilt: TAtlasMatrixRow;
    /// <summary>Bericht mit einem Test je Eintrag von AOutcomes.</summary>
    class function Report(const AOutcomes: TArray<TTestOutcome>): TTestRunResult; static;
    /// <summary>Schreibt AText nach AName im Testordner.</summary>
    procedure Put(const AName, AText: string);
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SelectsByNameOrMask;
    [Test]
    procedure EmptySettingSelectsNothing;
    [Test]
    procedure PassedRunCountsAllTests;
    [Test]
    procedure RedTestBecomesAMessageWithItsPlace;
    [Test]
    procedure UnknownUnitKeepsTheMessage;
    [Test]
    procedure RunWithoutReportIsNotBuilt;
    [Test]
    procedure MethodLineIgnoresCommentsAndOtherClasses;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Twin.Internals.TestRows,
  Atlas.Tests.Files;

/// <summary>Quelltext der Testunit AFileName.</summary>
function ReadUnit(const AFileName: string): string;
begin
  Result := TFile.ReadAllText(AFileName, TEncoding.UTF8);
end;

procedure TAtlasTwinTestRunTests.SetUp;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-twintest-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  ForceDirectories(FFolder);
  FBuilt := Default(TAtlasMatrixRow);
  FBuilt.Combo.Project := TPath.Combine(FFolder, 'App.Tests.dproj');
  FBuilt.Combo.Platform := 'Win64';
  FBuilt.Combo.Config := 'Debug';
  FBuilt.State := TAtlasMatrixState.Succeeded;
  FBuilt.Output := TPath.Combine(FFolder, 'App.Tests.exe');
  FBuilt.Warnings := 3;
end;

procedure TAtlasTwinTestRunTests.TearDown;
begin
  TTestData.DeleteFolder(FFolder);
  FFolder := '';
  FBuilt := Default(TAtlasMatrixRow);
end;

procedure TAtlasTwinTestRunTests.Put(const AName, AText: string);
begin
  ForceDirectories(ExtractFilePath(TPath.Combine(FFolder, AName)));
  TFile.WriteAllText(TPath.Combine(FFolder, AName), AText);
end;

class function TAtlasTwinTestRunTests.Report(const AOutcomes: TArray<TTestOutcome>): TTestRunResult;
var
  mIndex: Integer;
begin
  Result := Default(TTestRunResult);
  Result.Valid := True;
  Result.DurationMs := 1500;
  SetLength(Result.Cases, Length(AOutcomes));
  for mIndex := 0 to High(AOutcomes) do
  begin
    Result.Cases[mIndex].UnitName := 'App.Suche.Tests';
    Result.Cases[mIndex].Fixture := 'TSucheTests';
    Result.Cases[mIndex].Method := 'Findet';
    Result.Cases[mIndex].Outcome := AOutcomes[mIndex];
  end;
end;

procedure TAtlasTwinTestRunTests.SelectsByNameOrMask;
begin
  Assert.IsTrue(TAtlasTwinTestRun.Selected('Atlas.Tests', 'C:\G\Tests\Atlas.Tests.dproj'));
  Assert.IsTrue(TAtlasTwinTestRun.Selected('X; atlas.tests', TTestData.Native('C:\g\Tests\Atlas.Tests.dproj')),
    'Schreibweise egal');
  Assert.IsTrue(TAtlasTwinTestRun.Selected('X, *.Tests', 'C:\G\Atlas.Plugin.Tests.dproj'));
  Assert.IsFalse(TAtlasTwinTestRun.Selected('Atlas.Tests', 'C:\G\Atlas.Plugin.Tests.dproj'));
end;

procedure TAtlasTwinTestRunTests.EmptySettingSelectsNothing;
begin
  Assert.IsFalse(TAtlasTwinTestRun.Selected('', 'C:\G\Atlas.Tests.dproj'));
  Assert.IsFalse(TAtlasTwinTestRun.Selected(' , ;', 'C:\G\Atlas.Tests.dproj'));
end;

procedure TAtlasTwinTestRunTests.PassedRunCountsAllTests;
var
  mRow: TAtlasMatrixRow;
begin
  mRow := TAtlasTwinTestRun.RowOf(FBuilt, Report([TTestOutcome.Passed, TTestOutcome.Passed, TTestOutcome.Skipped]),
    ReadUnit);
  Assert.IsTrue(mRow.IsTestRun);
  Assert.AreEqual(Ord(TAtlasMatrixState.Succeeded), Ord(mRow.State));
  Assert.AreEqual(2, mRow.TestsPassed);
  Assert.AreEqual(3, mRow.TestsTotal);
  Assert.AreEqual(Int64(1500), mRow.DurationMs);
  Assert.AreEqual(0, mRow.Warnings, 'die Zahlen des Baus stehen in dessen Zeile');
  Assert.AreEqual(FBuilt.Combo.Project, mRow.Combo.Project);
  Assert.AreEqual('Win64', mRow.Combo.Platform);
end;

procedure TAtlasTwinTestRunTests.RedTestBecomesAMessageWithItsPlace;
var
  mResult: TTestRunResult;
  mRow: TAtlasMatrixRow;
begin
  Put('App.Tests.dproj', '<DCCReference Include="Suche\App.Suche.Tests.pas"/>');
  Put(TPath.Combine('Suche', 'App.Suche.Tests.pas'),
    'unit App.Suche.Tests;'#13#10'procedure TSucheTests.Findet;'#13#10);
  mResult := Report([TTestOutcome.Passed, TTestOutcome.Failed]);
  mResult.Cases[1].CaseName := 'Leer';
  mResult.Cases[1].Message := 'Expected 1'#13#10'but got 2';
  mRow := TAtlasTwinTestRun.RowOf(FBuilt, mResult, ReadUnit);
  Assert.AreEqual(Ord(TAtlasMatrixState.Failed), Ord(mRow.State));
  Assert.AreEqual(1, mRow.Errors);
  Assert.AreEqual(1, Integer(Length(mRow.Messages)));
  Assert.AreEqual('TSucheTests.Findet.Leer: Expected 1 but got 2', mRow.Messages[0].Text);
  Assert.AreEqual(Ord(TAtlasCompilerSeverity.Error), Ord(mRow.Messages[0].Severity));
  Assert.AreEqual(TPath.Combine(TPath.Combine(FFolder, 'Suche'), 'App.Suche.Tests.pas'), mRow.Messages[0].FileName);
  Assert.AreEqual(2, mRow.Messages[0].Line);
end;

procedure TAtlasTwinTestRunTests.UnknownUnitKeepsTheMessage;
var
  mRow: TAtlasMatrixRow;
begin
  Put('App.Tests.dproj', '<DCCReference Include="Andere.App.Suche.Tests.pas"/>');
  mRow := TAtlasTwinTestRun.RowOf(FBuilt, Report([TTestOutcome.Error]), ReadUnit);
  Assert.AreEqual(1, mRow.Errors);
  Assert.AreEqual('TSucheTests.Findet', mRow.Messages[0].Text, 'ohne Meldung kein Doppelpunkt');
  Assert.AreEqual('', mRow.Messages[0].FileName);
  Assert.AreEqual(0, mRow.Messages[0].Line);
end;

procedure TAtlasTwinTestRunTests.RunWithoutReportIsNotBuilt;
var
  mResult: TTestRunResult;
  mRow: TAtlasMatrixRow;
begin
  mResult := Default(TTestRunResult);
  mResult.Error := 'kein Bericht';
  mRow := TAtlasTwinTestRun.RowOf(FBuilt, mResult, ReadUnit);
  Assert.IsTrue(mRow.IsTestRun);
  Assert.AreEqual(Ord(TAtlasMatrixState.NotBuilt), Ord(mRow.State));
  Assert.AreEqual('kein Bericht', mRow.Reason);
end;

procedure TAtlasTwinTestRunTests.MethodLineIgnoresCommentsAndOtherClasses;
const
  cSource = '    procedure Findet;'#10'// procedure TSucheTests.Findet;'#10'procedure TAndereTests.Findet;'#10 +
    'PROCEDURE tsuchetests.findet(A: Integer);'#10'procedure TSucheTests.FindetNicht;'#10;
begin
  Assert.AreEqual(4, TAtlasTwinTestRun.MethodLine(cSource, 'TSucheTests', 'Findet'));
  Assert.AreEqual(5, TAtlasTwinTestRun.MethodLine(cSource, 'TSucheTests', 'FindetNicht'));
  Assert.AreEqual(0, TAtlasTwinTestRun.MethodLine(cSource, 'TSucheTests', 'Fehlt'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTwinTestRunTests);

end.
