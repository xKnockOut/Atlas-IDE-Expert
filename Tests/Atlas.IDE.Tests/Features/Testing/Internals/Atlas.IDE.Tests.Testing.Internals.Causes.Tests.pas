unit Atlas.IDE.Tests.Testing.Internals.Causes.Tests;

// Tests der Gruppierung von Fehlschlägen nach Ursache (#2402) ohne IDE: Ausnahmeklasse, oberste eigene Stapelzeile,
// bereinigte Meldung, Einzelfälle und die Sortierung.

interface

uses
  DUnitX.TestFramework,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Internals.Explorer;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestCausesTests = class
  private
    FRefs: TArray<TAtlasTestUnitRef>;
    function Failure(const AFixture, AMethod, AMessage, AStack: string; const ACase: string = ''): TTestCaseResult;
    function IndexStack(ALine: Integer): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ClassOfFindsExceptionClass;
    [Test]
    procedure ClassOfIgnoresOrdinaryWords;
    [Test]
    procedure CleanReplacesNumbersAddressesPathsAndNames;
    [Test]
    procedure CleanKeepsApostrophesInWords;
    [Test]
    procedure CleanKeepsFirstLineOnlyAndShortens;
    [Test]
    procedure SameClassAndLineMakeOneCause;
    [Test]
    procedure CauseNamesPlaceAndRoutine;
    [Test]
    procedure DifferentLinesStaySeparate;
    [Test]
    procedure DifferentClassesOnSameLineStaySeparate;
    [Test]
    procedure WithoutStackTheCleanedMessageGroups;
    [Test]
    procedure WithoutStackDifferentMessagesStaySeparate;
    [Test]
    procedure PassedAndSkippedAreNoCause;
    [Test]
    procedure SeveralCasesOfOneTestCountOnce;
    [Test]
    procedure BiggestCauseComesFirst;
    [Test]
    procedure MadExceptStackFindsRoutine;
    [Test]
    procedure NoFailuresNoCauses;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Internals.Causes;

procedure TAtlasTestCausesTests.Setup;
begin
  SetLength(FRefs, 1);
  FRefs[0].UnitName := 'Atlas.Common.Index';
  FRefs[0].FileName := 'C:\Src\Atlas.Common.Index.pas';
end;

procedure TAtlasTestCausesTests.TearDown;
begin
  FRefs := nil;
end;

function TAtlasTestCausesTests.Failure(const AFixture, AMethod, AMessage, AStack, ACase: string): TTestCaseResult;
begin
  Result := Default(TTestCaseResult);
  Result.UnitName := 'Index.Tests';
  Result.Fixture := AFixture;
  Result.Method := AMethod;
  Result.CaseName := ACase;
  Result.FullName := 'Index.Tests.' + AFixture + '.' + AMethod;
  Result.Outcome := TTestOutcome.Failed;
  Result.Message := AMessage;
  Result.StackTrace := AStack;
end;

function TAtlasTestCausesTests.IndexStack(ALine: Integer): string;
begin
  Result := '[004B2C35] Atlas.Common.Index.TSymbolIndex.Lookup (Line ' + IntToStr(ALine) +
    ', "Atlas.Common.Index.pas" + 3)' + #10 + 'Index.Tests.TFindTests.ByName (Line 40, "Index.Tests.pas" + 2)';
end;

procedure TAtlasTestCausesTests.ClassOfFindsExceptionClass;
begin
  Assert.AreEqual('EAccessViolation', TAtlasTestCauses.ClassOf('EAccessViolation: Access violation at address 004B2C35'));
  Assert.AreEqual('EInvalidOp', TAtlasTestCauses.ClassOf('[EInvalidOp] Invalid floating point operation'));
  Assert.AreEqual('EListError', TAtlasTestCauses.ClassOf('EListError'));
end;

procedure TAtlasTestCausesTests.ClassOfIgnoresOrdinaryWords;
begin
  Assert.AreEqual('', TAtlasTestCauses.ClassOf('Expected 3 but was 4'));
  Assert.AreEqual('', TAtlasTestCauses.ClassOf('Error in file'));
  Assert.AreEqual('', TAtlasTestCauses.ClassOf('E'));
  Assert.AreEqual('', TAtlasTestCauses.ClassOf(''));
  Assert.AreEqual('', TAtlasTestCauses.ClassOf('Access violation at address 004B2C35'));
end;

procedure TAtlasTestCausesTests.CleanReplacesNumbersAddressesPathsAndNames;
begin
  Assert.AreEqual('Expected # but was #', TAtlasTestCauses.Clean('Expected 3 but was 4'));
  Assert.AreEqual('Access violation at address ? in module ?. Read of address ?',
    TAtlasTestCauses.Clean('Access violation at address 004B2C35 in module ''Rechner.exe''. Read of address 00000010'));
  Assert.AreEqual('Cannot open ?', TAtlasTestCauses.Clean('Cannot open C:\Temp\data.txt'));
  Assert.AreEqual('File ? missing', TAtlasTestCauses.Clean('File /tmp/x/y.dat missing'));
  Assert.AreEqual('Key ? not found', TAtlasTestCauses.Clean('Key „abc“ not found'));
  Assert.AreEqual('Key ? not found', TAtlasTestCauses.Clean('Key "abc" not found'));
  Assert.AreEqual('Pointer ? invalid', TAtlasTestCauses.Clean('Pointer $004B2C35 invalid'));
end;

procedure TAtlasTestCausesTests.CleanKeepsApostrophesInWords;
begin
  Assert.AreEqual('Can''t find ?', TAtlasTestCauses.Clean('Can''t find ''x'''));
  Assert.AreEqual('Decade of facade', TAtlasTestCauses.Clean('Decade of facade'));
end;

procedure TAtlasTestCausesTests.CleanKeepsFirstLineOnlyAndShortens;
begin
  Assert.AreEqual('first', TAtlasTestCauses.Clean('first' + #13#10 + 'second'));
  Assert.AreEqual(80 + 1, Integer(Length(TAtlasTestCauses.Clean(StringOfChar('a', 200)))));
  Assert.IsTrue(TAtlasTestCauses.Clean(StringOfChar('a', 200)).EndsWith('…'));
end;

procedure TAtlasTestCausesTests.SameClassAndLineMakeOneCause;
var
  mCauses: TArray<TAtlasTestCause>;
begin
  mCauses := TAtlasTestCauses.Group([
    Failure('TFindTests', 'ByName', 'EAccessViolation: Access violation at address 004B2C35', IndexStack(413)),
    Failure('THoverTests', 'Shows', 'EAccessViolation: Access violation at address 004B2D00', IndexStack(413))], FRefs);
  Assert.AreEqual(1, Integer(Length(mCauses)));
  Assert.AreEqual(2, Integer(Length(mCauses[0].Tests)));
  Assert.AreEqual('Index.Tests.TFindTests.ByName', mCauses[0].Tests[0]);
  Assert.AreEqual('Index.Tests.THoverTests.Shows', mCauses[0].Tests[1]);
end;

procedure TAtlasTestCausesTests.CauseNamesPlaceAndRoutine;
var
  mCauses: TArray<TAtlasTestCause>;
begin
  mCauses := TAtlasTestCauses.Group([
    Failure('TFindTests', 'ByName', 'EAccessViolation: Access violation at address 004B2C35', IndexStack(413))], FRefs);
  Assert.AreEqual('EAccessViolation in TSymbolIndex.Lookup', mCauses[0].Title);
  Assert.AreEqual('C:\Src\Atlas.Common.Index.pas', mCauses[0].FileName);
  Assert.AreEqual(412, mCauses[0].Line);
end;

procedure TAtlasTestCausesTests.DifferentLinesStaySeparate;
var
  mCauses: TArray<TAtlasTestCause>;
begin
  mCauses := TAtlasTestCauses.Group([
    Failure('TFindTests', 'A', 'Expected 1 but was 2', IndexStack(413)),
    Failure('TFindTests', 'B', 'Expected 1 but was 2', IndexStack(420))], FRefs);
  Assert.AreEqual(2, Integer(Length(mCauses)));
end;

procedure TAtlasTestCausesTests.DifferentClassesOnSameLineStaySeparate;
var
  mCauses: TArray<TAtlasTestCause>;
begin
  mCauses := TAtlasTestCauses.Group([
    Failure('TFindTests', 'A', 'EAccessViolation: Access violation', IndexStack(413)),
    Failure('TFindTests', 'B', 'EInvalidPointer: Invalid pointer operation', IndexStack(413))], FRefs);
  Assert.AreEqual(2, Integer(Length(mCauses)));
end;

procedure TAtlasTestCausesTests.WithoutStackTheCleanedMessageGroups;
var
  mCauses: TArray<TAtlasTestCause>;
begin
  mCauses := TAtlasTestCauses.Group([
    Failure('TFindTests', 'A', 'Expected 3 but was 4', ''),
    Failure('TFindTests', 'B', 'Expected 5 but was 6', '')], FRefs);
  Assert.AreEqual(1, Integer(Length(mCauses)));
  Assert.AreEqual('Expected # but was #', mCauses[0].Title);
  Assert.AreEqual('', mCauses[0].FileName);
  Assert.AreEqual(-1, mCauses[0].Line);
end;

procedure TAtlasTestCausesTests.WithoutStackDifferentMessagesStaySeparate;
var
  mCauses: TArray<TAtlasTestCause>;
begin
  mCauses := TAtlasTestCauses.Group([
    Failure('TFindTests', 'A', 'Expected 3 but was 4', ''),
    Failure('TFindTests', 'B', 'Item not found', '')], FRefs);
  Assert.AreEqual(2, Integer(Length(mCauses)));
end;

procedure TAtlasTestCausesTests.PassedAndSkippedAreNoCause;
var
  mPassed, mSkipped: TTestCaseResult;
begin
  mPassed := Failure('TFindTests', 'A', '', '');
  mPassed.Outcome := TTestOutcome.Passed;
  mSkipped := Failure('TFindTests', 'B', 'ignored', '');
  mSkipped.Outcome := TTestOutcome.Skipped;
  Assert.AreEqual(0, Integer(Length(TAtlasTestCauses.Group([mPassed, mSkipped], FRefs))));
end;

procedure TAtlasTestCausesTests.SeveralCasesOfOneTestCountOnce;
var
  mCauses: TArray<TAtlasTestCause>;
begin
  mCauses := TAtlasTestCauses.Group([
    Failure('TFindTests', 'Table', 'EListError: List index out of bounds (3)', IndexStack(413), 'A'),
    Failure('TFindTests', 'Table', 'EListError: List index out of bounds (4)', IndexStack(413), 'B')], FRefs);
  Assert.AreEqual(1, Integer(Length(mCauses)));
  Assert.AreEqual(1, Integer(Length(mCauses[0].Tests)));
end;

procedure TAtlasTestCausesTests.BiggestCauseComesFirst;
var
  mCauses: TArray<TAtlasTestCause>;
begin
  mCauses := TAtlasTestCauses.Group([
    Failure('TFindTests', 'A', 'Item not found', ''),
    Failure('TFindTests', 'B', 'Expected 1 but was 2', ''),
    Failure('TFindTests', 'C', 'Expected 3 but was 4', ''),
    Failure('TFindTests', 'D', 'Expected 5 but was 6', '')], FRefs);
  Assert.AreEqual(2, Integer(Length(mCauses)));
  Assert.AreEqual(3, Integer(Length(mCauses[0].Tests)));
  Assert.AreEqual(1, Integer(Length(mCauses[1].Tests)));
end;

procedure TAtlasTestCausesTests.MadExceptStackFindsRoutine;
var
  mCauses: TArray<TAtlasTestCause>;
begin
  mCauses := TAtlasTestCauses.Group([
    Failure('TFindTests', 'A', 'EAccessViolation: Access violation', 'Atlas.Common.Index 413 +3 TSymbolIndex.Lookup')],
    FRefs);
  Assert.AreEqual('EAccessViolation in TSymbolIndex.Lookup', mCauses[0].Title);
  Assert.AreEqual(412, mCauses[0].Line);
end;

procedure TAtlasTestCausesTests.NoFailuresNoCauses;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasTestCauses.Group(nil, FRefs))));
end;

end.
