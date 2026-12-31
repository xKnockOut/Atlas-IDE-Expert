unit Atlas.IDE.Build.Framework.MatrixRows.Matrix.Tests;

// Alle Konfigurationen und Plattformen bauen (#553): Einstellung, Auswahl und die Meldungen, die nur in einer
// Kombination vorkommen.

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Framework.MatrixRows.Matrix;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasBuildMatrixTests = class
  private
    function Combo(const AConfig, APlatform: string): TAtlasMatrixCombo;
    function All: TArray<TAtlasMatrixCombo>;
    function Msg(ASeverity: TAtlasCompilerSeverity; const ACode, AFile: string; ALine: Integer;
      const AText: string): TAtlasCompilerMessage;
  public
    [Test]
    procedure ParseReadsCommaSemicolonAndLines;
    [Test]
    procedure ParseSkipsMalformedAndDuplicateEntries;
    [Test]
    procedure FormatRoundTrips;
    [Test]
    procedure EmptySettingSelectsAllCombinations;
    [Test]
    procedure SettingSelectsOnlyKnownCombinationsInProjectOrder;
    [Test]
    procedure SettingWithOnlyUnknownCombinationsSelectsNothing;
    [Test]
    procedure BuiltCountsErrorsWarningsAndHints;
    [Test]
    procedure FatalCountsAsError;
    [Test]
    procedure BuiltKeepsFailedState;
    [Test]
    procedure MessageOnlyUnderOnePlatformIsMarked;
    [Test]
    procedure SameMessageInBothIsNotMarked;
    [Test]
    procedure CaptionNamesTheProjectOfAGroupCombination;
    [Test]
    procedure FilePathsAndCaseDoNotMakeMessagesDiffer;
    [Test]
    procedure RepeatedMessageInOneRowCountsOnce;
    [Test]
    procedure SingleBuiltRowMarksNothing;
    [Test]
    procedure RowsNotBuiltDoNotTakeMessagesAway;
    [Test]
    procedure InfoMessagesAreNeverMarked;
    [Test]
    procedure BuiltAndSucceededCounts;
  end;

implementation

function TAtlasBuildMatrixTests.Combo(const AConfig, APlatform: string): TAtlasMatrixCombo;
begin
  Result.Config := AConfig;
  Result.Platform := APlatform;
end;

function TAtlasBuildMatrixTests.All: TArray<TAtlasMatrixCombo>;
begin
  Result := TArray<TAtlasMatrixCombo>.Create(Combo('Debug', 'Win32'), Combo('Debug', 'Win64'),
    Combo('Release', 'Win32'), Combo('Release', 'Win64'));
end;

function TAtlasBuildMatrixTests.Msg(ASeverity: TAtlasCompilerSeverity; const ACode, AFile: string; ALine: Integer;
  const AText: string): TAtlasCompilerMessage;
begin
  Result := Default(TAtlasCompilerMessage);
  Result.Severity := ASeverity;
  Result.Code := ACode;
  Result.FileName := AFile;
  Result.Line := ALine;
  Result.Text := AText;
end;

procedure TAtlasBuildMatrixTests.ParseReadsCommaSemicolonAndLines;
var
  mCombos: TArray<TAtlasMatrixCombo>;
begin
  mCombos := TAtlasBuildMatrix.Parse('Debug|Win32, Release|Win64;Debug|Win64' + #13#10 + 'Release|Win32');
  Assert.AreEqual(4, Integer(Length(mCombos)));
  Assert.AreEqual('Release|Win64', TAtlasBuildMatrix.Name(mCombos[1]));
  Assert.AreEqual('Release|Win32', TAtlasBuildMatrix.Name(mCombos[3]));
end;

procedure TAtlasBuildMatrixTests.ParseSkipsMalformedAndDuplicateEntries;
var
  mCombos: TArray<TAtlasMatrixCombo>;
begin
  mCombos := TAtlasBuildMatrix.Parse('Debug|Win32,Release,|Win64,Debug|,debug|WIN32, ,Release|Win64');
  Assert.AreEqual(2, Integer(Length(mCombos)));
  Assert.AreEqual('Debug|Win32', TAtlasBuildMatrix.Name(mCombos[0]));
  Assert.AreEqual('Release|Win64', TAtlasBuildMatrix.Name(mCombos[1]));
end;

procedure TAtlasBuildMatrixTests.FormatRoundTrips;
begin
  Assert.AreEqual('Debug|Win32,Release|Win64',
    TAtlasBuildMatrix.Format(TAtlasBuildMatrix.Parse('Debug|Win32; Release|Win64')));
  Assert.AreEqual('', TAtlasBuildMatrix.Format(nil));
end;

procedure TAtlasBuildMatrixTests.EmptySettingSelectsAllCombinations;
begin
  Assert.AreEqual(4, Integer(Length(TAtlasBuildMatrix.Select('', All))));
  Assert.AreEqual(4, Integer(Length(TAtlasBuildMatrix.Select('  ', All))));
  Assert.AreEqual(4, Integer(Length(TAtlasBuildMatrix.Select('nonsense', All))), 'nichts Lesbares = Vorgabe');
end;

procedure TAtlasBuildMatrixTests.SettingSelectsOnlyKnownCombinationsInProjectOrder;
var
  mSelected: TArray<TAtlasMatrixCombo>;
begin
  mSelected := TAtlasBuildMatrix.Select('release|win64,Debug|Win32,Debug|Linux64', All);
  Assert.AreEqual(2, Integer(Length(mSelected)));
  Assert.AreEqual('Debug|Win32', TAtlasBuildMatrix.Name(mSelected[0]));
  Assert.AreEqual('Release|Win64', TAtlasBuildMatrix.Name(mSelected[1]), 'Schreibweise des Projekts');
end;

procedure TAtlasBuildMatrixTests.SettingWithOnlyUnknownCombinationsSelectsNothing;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasBuildMatrix.Select('Debug|Linux64', All))));
end;

procedure TAtlasBuildMatrixTests.BuiltCountsErrorsWarningsAndHints;
var
  mRow: TAtlasMatrixRow;
begin
  mRow := TAtlasBuildMatrix.Built(Combo('Debug', 'Win32'), True, 1500,
    TArray<TAtlasCompilerMessage>.Create(Msg(TAtlasCompilerSeverity.Warning, 'W1', 'A.pas', 1, 'a'),
      Msg(TAtlasCompilerSeverity.Warning, 'W2', 'A.pas', 2, 'b'), Msg(TAtlasCompilerSeverity.Hint, 'H1', 'A.pas', 3, 'c'),
      Msg(TAtlasCompilerSeverity.Info, '', '', 0, 'i')));
  Assert.AreEqual(0, mRow.Errors);
  Assert.AreEqual(2, mRow.Warnings);
  Assert.AreEqual(1, mRow.Hints);
  Assert.AreEqual(Int64(1500), mRow.DurationMs);
  Assert.AreEqual(Ord(TAtlasMatrixState.Succeeded), Ord(mRow.State));
end;

procedure TAtlasBuildMatrixTests.FatalCountsAsError;
var
  mRow: TAtlasMatrixRow;
begin
  mRow := TAtlasBuildMatrix.Built(Combo('Debug', 'Win32'), False, 10,
    TArray<TAtlasCompilerMessage>.Create(Msg(TAtlasCompilerSeverity.Fatal, 'F2084', 'A.pas', 1, 'x'),
      Msg(TAtlasCompilerSeverity.Error, 'E2003', 'A.pas', 2, 'y')));
  Assert.AreEqual(2, mRow.Errors);
end;

procedure TAtlasBuildMatrixTests.BuiltKeepsFailedState;
begin
  Assert.AreEqual(Ord(TAtlasMatrixState.Failed), Ord(TAtlasBuildMatrix.Built(Combo('Debug', 'Win32'), False, 1, nil).State));
end;

procedure TAtlasBuildMatrixTests.MessageOnlyUnderOnePlatformIsMarked;
var
  mRows: TArray<TAtlasMatrixRow>;
  mCast: TAtlasCompilerMessage;
  mCommon: TAtlasCompilerMessage;
begin
  mCast := Msg(TAtlasCompilerSeverity.Error, 'E2010', 'Unit1.pas', 12, 'Integer(Pointer)');
  mCommon := Msg(TAtlasCompilerSeverity.Warning, 'W1036', 'Unit1.pas', 30, 'Variable might not have been initialized');
  SetLength(mRows, 2);
  mRows[0] := TAtlasBuildMatrix.Built(Combo('Debug', 'Win32'), True, 100, TArray<TAtlasCompilerMessage>.Create(mCommon));
  mRows[1] := TAtlasBuildMatrix.Built(Combo('Debug', 'Win64'), False, 120,
    TArray<TAtlasCompilerMessage>.Create(mCommon, mCast));
  TAtlasBuildMatrix.MarkOnlyHere(mRows);
  Assert.AreEqual(0, mRows[0].OnlyHereCount);
  Assert.AreEqual(1, mRows[1].OnlyHereCount);
  Assert.IsFalse(mRows[1].OnlyHere[0], 'gemeinsame Warnung');
  Assert.IsTrue(mRows[1].OnlyHere[1], 'nur unter Win64');
end;

procedure TAtlasBuildMatrixTests.CaptionNamesTheProjectOfAGroupCombination;
var
  mCombo: TAtlasMatrixCombo;
begin
  mCombo := Combo('Debug', 'Win32');
  Assert.AreEqual('Debug|Win32', TAtlasBuildMatrix.Caption(mCombo));
  mCombo.Project := 'C:\P\App.dproj';
  Assert.AreEqual('App: Debug|Win32', TAtlasBuildMatrix.Caption(mCombo));
  Assert.AreEqual('Debug|Win32', TAtlasBuildMatrix.Name(mCombo), 'der Name bleibt für die Einstellung gleich');
end;

procedure TAtlasBuildMatrixTests.SameMessageInBothIsNotMarked;
var
  mRows: TArray<TAtlasMatrixRow>;
  mMessage: TAtlasCompilerMessage;
begin
  mMessage := Msg(TAtlasCompilerSeverity.Hint, 'H2443', 'A.pas', 5, 'Inline function');
  SetLength(mRows, 2);
  mRows[0] := TAtlasBuildMatrix.Built(Combo('Debug', 'Win32'), True, 1, TArray<TAtlasCompilerMessage>.Create(mMessage));
  mRows[1] := TAtlasBuildMatrix.Built(Combo('Release', 'Win32'), True, 1, TArray<TAtlasCompilerMessage>.Create(mMessage));
  TAtlasBuildMatrix.MarkOnlyHere(mRows);
  Assert.AreEqual(0, mRows[0].OnlyHereCount + mRows[1].OnlyHereCount);
end;

procedure TAtlasBuildMatrixTests.FilePathsAndCaseDoNotMakeMessagesDiffer;
var
  mRows: TArray<TAtlasMatrixRow>;
begin
  SetLength(mRows, 2);
  mRows[0] := TAtlasBuildMatrix.Built(Combo('Debug', 'Win32'), True, 1,
    TArray<TAtlasCompilerMessage>.Create(Msg(TAtlasCompilerSeverity.Warning, 'W1', 'C:\Src\Unit1.pas', 5, 'x')));
  mRows[1] := TAtlasBuildMatrix.Built(Combo('Debug', 'Win64'), True, 1,
    TArray<TAtlasCompilerMessage>.Create(Msg(TAtlasCompilerSeverity.Warning, 'W1', 'd:/Other/UNIT1.PAS', 5, 'x')));
  TAtlasBuildMatrix.MarkOnlyHere(mRows);
  Assert.AreEqual(0, mRows[0].OnlyHereCount);
  Assert.AreEqual(0, mRows[1].OnlyHereCount);
end;

procedure TAtlasBuildMatrixTests.RepeatedMessageInOneRowCountsOnce;
var
  mRows: TArray<TAtlasMatrixRow>;
  mMessage: TAtlasCompilerMessage;
begin
  mMessage := Msg(TAtlasCompilerSeverity.Warning, 'W1', 'A.pas', 5, 'x');
  SetLength(mRows, 2);
  // Zweimal in Win32, einmal in Win64: in beiden vorhanden, also nicht „nur hier“.
  mRows[0] := TAtlasBuildMatrix.Built(Combo('Debug', 'Win32'), True, 1,
    TArray<TAtlasCompilerMessage>.Create(mMessage, mMessage));
  mRows[1] := TAtlasBuildMatrix.Built(Combo('Debug', 'Win64'), True, 1, TArray<TAtlasCompilerMessage>.Create(mMessage));
  TAtlasBuildMatrix.MarkOnlyHere(mRows);
  Assert.AreEqual(0, mRows[0].OnlyHereCount);
  Assert.AreEqual(0, mRows[1].OnlyHereCount);
end;

procedure TAtlasBuildMatrixTests.SingleBuiltRowMarksNothing;
var
  mRows: TArray<TAtlasMatrixRow>;
begin
  SetLength(mRows, 2);
  mRows[0] := TAtlasBuildMatrix.Built(Combo('Debug', 'Win32'), False, 1,
    TArray<TAtlasCompilerMessage>.Create(Msg(TAtlasCompilerSeverity.Error, 'E1', 'A.pas', 5, 'x')));
  mRows[1] := TAtlasBuildMatrix.NewRow(Combo('Debug', 'Win64'));
  mRows[1].State := TAtlasMatrixState.Cancelled;
  TAtlasBuildMatrix.MarkOnlyHere(mRows);
  Assert.AreEqual(0, mRows[0].OnlyHereCount, 'ohne Vergleich keine Hervorhebung');
end;

procedure TAtlasBuildMatrixTests.RowsNotBuiltDoNotTakeMessagesAway;
var
  mRows: TArray<TAtlasMatrixRow>;
begin
  SetLength(mRows, 3);
  mRows[0] := TAtlasBuildMatrix.Built(Combo('Debug', 'Win32'), True, 1,
    TArray<TAtlasCompilerMessage>.Create(Msg(TAtlasCompilerSeverity.Warning, 'W1', 'A.pas', 5, 'x')));
  mRows[1] := TAtlasBuildMatrix.Built(Combo('Debug', 'Win64'), True, 1, nil);
  mRows[2] := TAtlasBuildMatrix.NewRow(Combo('Release', 'Win32'));
  mRows[2].State := TAtlasMatrixState.NotBuilt;
  TAtlasBuildMatrix.MarkOnlyHere(mRows);
  Assert.AreEqual(1, mRows[0].OnlyHereCount);
  Assert.AreEqual(0, mRows[2].OnlyHereCount);
end;

procedure TAtlasBuildMatrixTests.InfoMessagesAreNeverMarked;
var
  mRows: TArray<TAtlasMatrixRow>;
begin
  SetLength(mRows, 2);
  mRows[0] := TAtlasBuildMatrix.Built(Combo('Debug', 'Win32'), True, 1,
    TArray<TAtlasCompilerMessage>.Create(Msg(TAtlasCompilerSeverity.Info, '', 'A.pas', 5, 'Compiling')));
  mRows[1] := TAtlasBuildMatrix.Built(Combo('Debug', 'Win64'), True, 1, nil);
  TAtlasBuildMatrix.MarkOnlyHere(mRows);
  Assert.AreEqual(0, mRows[0].OnlyHereCount);
end;

procedure TAtlasBuildMatrixTests.BuiltAndSucceededCounts;
var
  mRows: TArray<TAtlasMatrixRow>;
begin
  SetLength(mRows, 4);
  mRows[0] := TAtlasBuildMatrix.Built(Combo('Debug', 'Win32'), True, 1, nil);
  mRows[1] := TAtlasBuildMatrix.Built(Combo('Debug', 'Win64'), False, 1, nil);
  mRows[2] := TAtlasBuildMatrix.NewRow(Combo('Release', 'Win32'));
  mRows[3] := TAtlasBuildMatrix.NewRow(Combo('Release', 'Win64'));
  mRows[3].State := TAtlasMatrixState.NotBuilt;
  Assert.AreEqual(2, TAtlasBuildMatrix.BuiltCount(mRows));
  Assert.AreEqual(1, TAtlasBuildMatrix.SucceededCount(mRows));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBuildMatrixTests);

end.
