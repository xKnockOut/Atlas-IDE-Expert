unit Atlas.Plugin.Build.InternalError.Tests;

// Interne Compilerfehler (#566): Erkennung einer aufgezeichneten F2084-Meldung, Reihenfolge der Schritte mit dem
// zuletzt erfolgreichen zuerst, Auswahl der .dcu-Dateien (genau die der Unit und ihrer abhängigen Units), Ausgabeordner,
// Fehlerbericht und Batchdatei für den Neustart der IDE; alles ohne IDE.

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.InternalError,
  Atlas.Plugin.Build.InternalError;

type
  [TestFixture]
  TAtlasInternalErrorTests = class
  private
    function Msg(ASeverity: TAtlasCompilerSeverity; const ACode, AText, AFileName: string): TAtlasCompilerMessage;
  public
    [Test]
    procedure RecordedF2084MessageIsFoundWithItsUnit;
    [Test]
    procedure GermanMessageTextIsFoundWithoutCode;
    [Test]
    procedure OutOfMemoryOfTheCompilerIsFound;
    [Test]
    procedure OrdinaryErrorsAndWarningsAreNotInternal;
    [Test]
    procedure WarningWithTheTextIsNotInternal;
    [Test]
    procedure FirstInternalMessageWins;
    [Test]
    procedure NoMessagesMeansNoInternalError;
    [Test]
    procedure UnitNameComesFromTheFileNameWithBothSlashes;
    [Test]
    procedure DefaultOrderIsDeleteCleanRestart;
    [Test]
    procedure LastHelpfulStepComesFirst;
    [Test]
    procedure StepKeysRoundTrip;
    [Test]
    procedure UnknownStepKeyIsRefused;
    [Test]
    procedure UnitNamesHoldTheUnitFirstAndEachNameOnce;
    [Test]
    procedure DcuFilesAreExactlyTheOnesOfTheUnits;
    [Test]
    procedure DcuFilesIgnoreOtherExtensionsAndCase;
    [Test]
    procedure DcuFolderFillsPlatformAndConfiguration;
    [Test]
    procedure DcuFolderKeepsAbsolutePaths;
    [Test]
    procedure DcuFolderRefusesUnknownVariablesAndEmptyValues;
    [Test]
    procedure ReportHoldsMessageUnitCompilerAndNoFolders;
    [Test]
    procedure ReportFolderNamesUnitAndTime;
    [Test]
    procedure RestartScriptWaitsForTheProcessAndStartsTheIde;
    [Test]
    procedure RestartScriptEscapesPercentAndQuotes;
  end;

implementation

const
  cInternalText = 'Internal Error: URW1175';

{ TAtlasInternalErrorTests }

function TAtlasInternalErrorTests.Msg(ASeverity: TAtlasCompilerSeverity; const ACode, AText,
  AFileName: string): TAtlasCompilerMessage;
begin
  Result := Default(TAtlasCompilerMessage);
  Result.Severity := ASeverity;
  Result.Code := ACode;
  Result.Text := AText;
  Result.FileName := AFileName;
  Result.Line := 10;
end;

procedure TAtlasInternalErrorTests.RecordedF2084MessageIsFoundWithItsUnit;
var
  mError: TAtlasInternalError;
begin
  Assert.IsTrue(TAtlasInternalErrors.Find(
    TArray<TAtlasCompilerMessage>.Create(Msg(TAtlasCompilerSeverity.Fatal, 'F2084', cInternalText,
      'C:\P\Src\Main.Forms.pas')), mError));
  Assert.AreEqual(Ord(TAtlasInternalErrorKind.Internal), Ord(mError.Kind));
  Assert.AreEqual('F2084', mError.Code);
  Assert.AreEqual('Main.Forms', mError.UnitName);
  Assert.AreEqual('C:\P\Src\Main.Forms.pas', mError.FileName);
  Assert.AreEqual(cInternalText, mError.Text);
end;

procedure TAtlasInternalErrorTests.GermanMessageTextIsFoundWithoutCode;
var
  mError: TAtlasInternalError;
begin
  Assert.IsTrue(TAtlasInternalErrors.Find(
    TArray<TAtlasCompilerMessage>.Create(Msg(TAtlasCompilerSeverity.Error, '', 'Interner Fehler: AV0123',
      'C:\P\Util.pas')), mError));
  Assert.AreEqual('Util', mError.UnitName);
  Assert.AreEqual('', mError.Code);
end;

procedure TAtlasInternalErrorTests.OutOfMemoryOfTheCompilerIsFound;
var
  mError: TAtlasInternalError;
begin
  Assert.IsTrue(TAtlasInternalErrors.Find(
    TArray<TAtlasCompilerMessage>.Create(Msg(TAtlasCompilerSeverity.Fatal, 'F2063', 'Out of memory',
      'C:\P\Big.pas')), mError));
  Assert.AreEqual(Ord(TAtlasInternalErrorKind.OutOfMemory), Ord(mError.Kind));
  Assert.IsTrue(TAtlasInternalErrors.Find(
    TArray<TAtlasCompilerMessage>.Create(Msg(TAtlasCompilerSeverity.Fatal, '', 'Nicht genügend Speicher',
      'C:\P\Big.pas')), mError));
  Assert.AreEqual(Ord(TAtlasInternalErrorKind.OutOfMemory), Ord(mError.Kind));
end;

procedure TAtlasInternalErrorTests.OrdinaryErrorsAndWarningsAreNotInternal;
var
  mError: TAtlasInternalError;
begin
  Assert.IsFalse(TAtlasInternalErrors.Find(
    TArray<TAtlasCompilerMessage>.Create(
      Msg(TAtlasCompilerSeverity.Error, 'E2003', 'Undeclared identifier: ''Foo''', 'C:\P\A.pas'),
      Msg(TAtlasCompilerSeverity.Warning, 'W1000', 'Symbol is deprecated', 'C:\P\A.pas'),
      Msg(TAtlasCompilerSeverity.Fatal, 'F1026', 'File not found: ''B.pas''', 'C:\P\A.pas')), mError));
  Assert.AreEqual('', mError.UnitName);
end;

procedure TAtlasInternalErrorTests.WarningWithTheTextIsNotInternal;
var
  mError: TAtlasInternalError;
begin
  Assert.IsFalse(TAtlasInternalErrors.Find(
    TArray<TAtlasCompilerMessage>.Create(Msg(TAtlasCompilerSeverity.Warning, 'W9999', cInternalText, 'C:\P\A.pas')),
    mError));
end;

procedure TAtlasInternalErrorTests.FirstInternalMessageWins;
var
  mError: TAtlasInternalError;
begin
  Assert.IsTrue(TAtlasInternalErrors.Find(
    TArray<TAtlasCompilerMessage>.Create(
      Msg(TAtlasCompilerSeverity.Error, 'E2003', 'Undeclared identifier', 'C:\P\A.pas'),
      Msg(TAtlasCompilerSeverity.Fatal, 'F2084', cInternalText, 'C:\P\First.pas'),
      Msg(TAtlasCompilerSeverity.Fatal, 'F2084', cInternalText, 'C:\P\Second.pas')), mError));
  Assert.AreEqual('First', mError.UnitName);
end;

procedure TAtlasInternalErrorTests.NoMessagesMeansNoInternalError;
var
  mError: TAtlasInternalError;
begin
  Assert.IsFalse(TAtlasInternalErrors.Find(nil, mError));
end;

procedure TAtlasInternalErrorTests.UnitNameComesFromTheFileNameWithBothSlashes;
begin
  Assert.AreEqual('Main', TAtlasInternalErrors.UnitOf('C:\P\Src\Main.pas'));
  Assert.AreEqual('Main', TAtlasInternalErrors.UnitOf('/home/p/src/Main.pas'));
  Assert.AreEqual('Atlas.Core.Foo', TAtlasInternalErrors.UnitOf('C:\P\Atlas.Core.Foo.pas'));
  Assert.AreEqual('', TAtlasInternalErrors.UnitOf(''));
end;

procedure TAtlasInternalErrorTests.DefaultOrderIsDeleteCleanRestart;
var
  mSteps: TArray<TAtlasFixStep>;
begin
  mSteps := TAtlasInternalErrors.Steps(False, TAtlasFixStep.RestartIde);
  Assert.AreEqual(3, Integer(Length(mSteps)));
  Assert.AreEqual(Ord(TAtlasFixStep.DeleteDcus), Ord(mSteps[0]));
  Assert.AreEqual(Ord(TAtlasFixStep.CleanBuild), Ord(mSteps[1]));
  Assert.AreEqual(Ord(TAtlasFixStep.RestartIde), Ord(mSteps[2]));
end;

procedure TAtlasInternalErrorTests.LastHelpfulStepComesFirst;
var
  mSteps: TArray<TAtlasFixStep>;
begin
  mSteps := TAtlasInternalErrors.Steps(True, TAtlasFixStep.RestartIde);
  Assert.AreEqual(3, Integer(Length(mSteps)));
  Assert.AreEqual(Ord(TAtlasFixStep.RestartIde), Ord(mSteps[0]));
  Assert.AreEqual(Ord(TAtlasFixStep.DeleteDcus), Ord(mSteps[1]));
  Assert.AreEqual(Ord(TAtlasFixStep.CleanBuild), Ord(mSteps[2]));
  mSteps := TAtlasInternalErrors.Steps(True, TAtlasFixStep.CleanBuild);
  Assert.AreEqual(Ord(TAtlasFixStep.CleanBuild), Ord(mSteps[0]));
  Assert.AreEqual(Ord(TAtlasFixStep.DeleteDcus), Ord(mSteps[1]));
  Assert.AreEqual(Ord(TAtlasFixStep.RestartIde), Ord(mSteps[2]));
end;

procedure TAtlasInternalErrorTests.StepKeysRoundTrip;
var
  mStep, mBack: TAtlasFixStep;
begin
  for mStep := Low(TAtlasFixStep) to High(TAtlasFixStep) do
  begin
    Assert.IsTrue(TAtlasInternalErrors.TryStep(TAtlasInternalErrors.StepKey(mStep), mBack));
    Assert.AreEqual(Ord(mStep), Ord(mBack));
  end;
end;

procedure TAtlasInternalErrorTests.UnknownStepKeyIsRefused;
var
  mStep: TAtlasFixStep;
begin
  Assert.IsFalse(TAtlasInternalErrors.TryStep('', mStep));
  Assert.IsFalse(TAtlasInternalErrors.TryStep('format-disk', mStep));
end;

procedure TAtlasInternalErrorTests.UnitNamesHoldTheUnitFirstAndEachNameOnce;
var
  mNames: TArray<string>;
begin
  mNames := TAtlasInternalErrors.UnitNames('Core',
    TArray<string>.Create('Forms', 'core', '', 'Forms', 'Util'));
  Assert.AreEqual(3, Integer(Length(mNames)));
  Assert.AreEqual('Core', mNames[0]);
  Assert.AreEqual('Forms', mNames[1]);
  Assert.AreEqual('Util', mNames[2]);
  Assert.AreEqual(0, Integer(Length(TAtlasInternalErrors.UnitNames('', nil))));
end;

procedure TAtlasInternalErrorTests.DcuFilesAreExactlyTheOnesOfTheUnits;
var
  mFiles: TArray<string>;
begin
  mFiles := TAtlasInternalErrors.DcuFiles(
    TArray<string>.Create('Atlas.Core.Foo', 'Bar'),
    TArray<string>.Create(
      'C:\P\Win32\Debug\Atlas.Core.Foo.dcu',
      'C:\P\Win32\Debug\Atlas.Core.FooBar.dcu',
      'C:\P\Win32\Debug\Atlas.Core.dcu',
      'C:\P\Win32\Debug\Bar.dcu',
      'C:\P\Win32\Debug\Baz.dcu'));
  Assert.AreEqual(2, Integer(Length(mFiles)));
  Assert.AreEqual('C:\P\Win32\Debug\Atlas.Core.Foo.dcu', mFiles[0]);
  Assert.AreEqual('C:\P\Win32\Debug\Bar.dcu', mFiles[1]);
end;

procedure TAtlasInternalErrorTests.DcuFilesIgnoreOtherExtensionsAndCase;
var
  mFiles: TArray<string>;
begin
  mFiles := TAtlasInternalErrors.DcuFiles(
    TArray<string>.Create('Main'),
    TArray<string>.Create('C:\P\Main.pas', 'C:\P\Main.dcu.bak', 'C:\P\MAIN.DCU', 'C:\P\Main.res'));
  Assert.AreEqual(1, Integer(Length(mFiles)));
  Assert.AreEqual('C:\P\MAIN.DCU', mFiles[0]);
  Assert.AreEqual(0, Integer(Length(TAtlasInternalErrors.DcuFiles(nil, TArray<string>.Create('C:\P\Main.dcu')))));
end;

procedure TAtlasInternalErrorTests.DcuFolderFillsPlatformAndConfiguration;
begin
  Assert.AreEqual('C:\P\Win64\Release',
    TAtlasInternalErrors.DcuFolder('.\$(Platform)\$(Config)', 'C:\P\', 'Win64', 'Release'));
  Assert.AreEqual('C:\P\Out\Win32',
    TAtlasInternalErrors.DcuFolder('Out/$(platform)', 'C:\P', 'Win32', 'Debug'));
  Assert.AreEqual('C:\P\dcu', TAtlasInternalErrors.DcuFolder('$(ProjectDir)dcu\', 'C:\P', 'Win32', 'Debug'));
end;

procedure TAtlasInternalErrorTests.DcuFolderKeepsAbsolutePaths;
begin
  Assert.AreEqual('D:\Build\dcu\Win32',
    TAtlasInternalErrors.DcuFolder('D:\Build\dcu\$(Platform)', 'C:\P', 'Win32', 'Debug'));
  Assert.AreEqual('\\srv\share\dcu', TAtlasInternalErrors.DcuFolder('\\srv\share\dcu', 'C:\P', 'Win32', 'Debug'));
end;

procedure TAtlasInternalErrorTests.DcuFolderRefusesUnknownVariablesAndEmptyValues;
begin
  Assert.AreEqual('', TAtlasInternalErrors.DcuFolder('', 'C:\P', 'Win32', 'Debug'));
  Assert.AreEqual('', TAtlasInternalErrors.DcuFolder('   ', 'C:\P', 'Win32', 'Debug'));
  Assert.AreEqual('', TAtlasInternalErrors.DcuFolder('$(MyOwn)\dcu', 'C:\P', 'Win32', 'Debug'));
end;

procedure TAtlasInternalErrorTests.ReportHoldsMessageUnitCompilerAndNoFolders;
var
  mError: TAtlasInternalError;
  mReport: string;
begin
  Assert.IsTrue(TAtlasInternalErrors.Find(
    TArray<TAtlasCompilerMessage>.Create(Msg(TAtlasCompilerSeverity.Fatal, 'F2084', cInternalText,
      'C:\Users\Marco\Src\Main.pas')), mError));
  mReport := TAtlasInternalErrors.Report(mError, 'Delphi 12 (bds 23.0)', 'C:\Users\Marco\Proj\App.dproj', 'Release',
    'Win64');
  Assert.IsTrue(Pos(cInternalText, mReport) > 0);
  Assert.IsTrue(Pos('F2084', mReport) > 0);
  Assert.IsTrue(Pos('Unit: Main.pas', mReport) > 0);
  Assert.IsTrue(Pos('Compiler: Delphi 12 (bds 23.0)', mReport) > 0);
  Assert.IsTrue(Pos('Project: App.dproj', mReport) > 0);
  Assert.IsTrue(Pos('Release', mReport) > 0);
  Assert.IsTrue(Pos('Win64', mReport) > 0);
  Assert.AreEqual(0, Pos('Marco', mReport));
  Assert.AreEqual(0, Pos('C:\', mReport));
end;

procedure TAtlasInternalErrorTests.ReportFolderNamesUnitAndTime;
begin
  Assert.AreEqual('InternalError-Main-20261209-143005',
    TAtlasInternalErrors.ReportFolder('Main', EncodeDate(2026, 12, 9) + EncodeTime(14, 30, 5, 0)));
  Assert.AreEqual('InternalError-project-20261209-143005',
    TAtlasInternalErrors.ReportFolder('', EncodeDate(2026, 12, 9) + EncodeTime(14, 30, 5, 0)));
end;

procedure TAtlasInternalErrorTests.RestartScriptWaitsForTheProcessAndStartsTheIde;
var
  mScript: string;
begin
  mScript := TAtlasInternalErrors.RestartScript(4711, 'C:\Delphi\bin\bds.exe', 'C:\P\App.dproj');
  Assert.IsTrue(Pos('tasklist /fi "PID eq 4711"', mScript) > 0);
  Assert.IsTrue(Pos('find """4711"""', mScript) > 0);
  Assert.IsTrue(Pos('start "" "C:\Delphi\bin\bds.exe" "C:\P\App.dproj"', mScript) > 0);
  Assert.IsTrue(Pos('del "%~f0"', mScript) > 0);
  // Pfade mit Umlauten: Die Batchdatei liegt als UTF-8 vor und stellt die Codepage vor allem anderen um.
  Assert.IsTrue(Pos('chcp 65001', mScript) > 0);
  Assert.IsTrue(Pos('chcp 65001', mScript) < Pos(':wait', mScript));
  // Die Schleife wartet am Anfang, der Start steht erst nach dem Warten.
  Assert.IsTrue(Pos(':wait', mScript) < Pos(':start', mScript));
end;

procedure TAtlasInternalErrorTests.RestartScriptEscapesPercentAndQuotes;
var
  mScript: string;
begin
  mScript := TAtlasInternalErrors.RestartScript(1, 'C:\100%\bds.exe', 'C:\P"x\App.dproj');
  Assert.IsTrue(Pos('"C:\100%%\bds.exe"', mScript) > 0);
  Assert.IsTrue(Pos('"C:\Px\App.dproj"', mScript) > 0);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasInternalErrorTests);

end.
