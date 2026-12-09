unit Atlas.Plugin.Build.ErrorInsightCheck.Tests;

// Fehler der Error Insight, die der Compiler nicht bestätigt (#567): nach einem Compile ohne Fehler gilt jeder Fehler
// der Error Insight als unbestätigt (etwa ein Generics-Konstrukt, das die Error Insight nicht versteht), es sei denn,
// der Compiler meldet an derselben Stelle ebenfalls einen Fehler; bei Fehlern des Compilers urteilt Atlas nicht.

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.Insight,
  Atlas.Plugin.Build.ErrorInsightCheck;

type
  [TestFixture]
  TAtlasErrorInsightCheckTests = class
  private
    function Insight(const AFileName: string; ALine, AColumn: Integer; const AText: string): TAtlasInsightError;
    function Msg(ASeverity: TAtlasCompilerSeverity; const AFileName: string; ALine: Integer): TAtlasCompilerMessage;
  public
    [Test]
    procedure SuccessfulBuildLeavesEveryInsightErrorUnconfirmed;
    [Test]
    procedure KnownFalseAlarmOfAGenericsConstructIsUnconfirmed;
    [Test]
    procedure FailedBuildIsNotJudged;
    [Test]
    procedure CompilerErrorAtTheSamePlaceConfirms;
    [Test]
    procedure OtherLineOrFileDoesNotConfirm;
    [Test]
    procedure WarningsAndHintsDoNotConfirm;
    [Test]
    procedure FileNamesIgnoreCaseAndSlashes;
    [Test]
    procedure UnconfirmedAreSortedByFileLineAndColumn;
    [Test]
    procedure NoInsightErrorsMeansNothingUnconfirmed;
    [Test]
    procedure PlaceNamesFileAndLine;
    [Test]
    procedure SameFileNeedsAName;
  end;

implementation

const
  cUnitA = 'C:\P\Src\Main.pas';
  cUnitB = 'C:\P\Src\Util.pas';

{ TAtlasErrorInsightCheckTests }

function TAtlasErrorInsightCheckTests.Insight(const AFileName: string; ALine, AColumn: Integer;
  const AText: string): TAtlasInsightError;
begin
  Result := Default(TAtlasInsightError);
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Column := AColumn;
  Result.Text := AText;
end;

function TAtlasErrorInsightCheckTests.Msg(ASeverity: TAtlasCompilerSeverity; const AFileName: string;
  ALine: Integer): TAtlasCompilerMessage;
begin
  Result := Default(TAtlasCompilerMessage);
  Result.Severity := ASeverity;
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Column := 1;
  Result.Code := 'E2010';
  Result.Text := 'Meldung';
end;

procedure TAtlasErrorInsightCheckTests.SuccessfulBuildLeavesEveryInsightErrorUnconfirmed;
var
  mVerdict: TAtlasInsightVerdict;
begin
  mVerdict := TAtlasErrorInsightCheck.Compare(
    TArray<TAtlasInsightError>.Create(Insight(cUnitA, 12, 5, 'E2003'), Insight(cUnitB, 3, 1, 'E2010')),
    TArray<TAtlasCompilerMessage>.Create(Msg(TAtlasCompilerSeverity.Warning, cUnitA, 40)), True);
  Assert.IsTrue(mVerdict.Judged);
  Assert.AreEqual(2, Integer(Length(mVerdict.Unconfirmed)));
  Assert.AreEqual(0, mVerdict.Confirmed);
end;

procedure TAtlasErrorInsightCheckTests.KnownFalseAlarmOfAGenericsConstructIsUnconfirmed;
var
  mVerdict: TAtlasInsightVerdict;
begin
  // Error Insight versteht TList<TPair<string, Integer>>.Create nicht; der Compiler baut ohne Fehler.
  mVerdict := TAtlasErrorInsightCheck.Compare(
    TArray<TAtlasInsightError>.Create(Insight(cUnitA, 21, 9, 'Undeklarierter Bezeichner: ''TPair''')),
    nil, True);
  Assert.AreEqual(1, Integer(Length(mVerdict.Unconfirmed)));
  Assert.AreEqual(21, mVerdict.Unconfirmed[0].Line);
  Assert.AreEqual('Undeklarierter Bezeichner: ''TPair''', mVerdict.Unconfirmed[0].Text);
end;

procedure TAtlasErrorInsightCheckTests.FailedBuildIsNotJudged;
var
  mVerdict: TAtlasInsightVerdict;
begin
  mVerdict := TAtlasErrorInsightCheck.Compare(
    TArray<TAtlasInsightError>.Create(Insight(cUnitA, 12, 5, 'E2003')),
    TArray<TAtlasCompilerMessage>.Create(Msg(TAtlasCompilerSeverity.Error, cUnitB, 7)), False);
  Assert.IsFalse(mVerdict.Judged);
  Assert.AreEqual(0, Integer(Length(mVerdict.Unconfirmed)));
  Assert.AreEqual(0, mVerdict.Confirmed);
end;

procedure TAtlasErrorInsightCheckTests.CompilerErrorAtTheSamePlaceConfirms;
var
  mVerdict: TAtlasInsightVerdict;
begin
  mVerdict := TAtlasErrorInsightCheck.Compare(
    TArray<TAtlasInsightError>.Create(Insight(cUnitA, 12, 5, 'E2003'), Insight(cUnitA, 30, 1, 'E2010')),
    TArray<TAtlasCompilerMessage>.Create(Msg(TAtlasCompilerSeverity.Fatal, cUnitA, 12)), True);
  Assert.AreEqual(1, mVerdict.Confirmed);
  Assert.AreEqual(1, Integer(Length(mVerdict.Unconfirmed)));
  Assert.AreEqual(30, mVerdict.Unconfirmed[0].Line);
end;

procedure TAtlasErrorInsightCheckTests.OtherLineOrFileDoesNotConfirm;
var
  mVerdict: TAtlasInsightVerdict;
begin
  mVerdict := TAtlasErrorInsightCheck.Compare(
    TArray<TAtlasInsightError>.Create(Insight(cUnitA, 12, 5, 'E2003')),
    TArray<TAtlasCompilerMessage>.Create(Msg(TAtlasCompilerSeverity.Error, cUnitA, 13),
    Msg(TAtlasCompilerSeverity.Error, cUnitB, 12)), True);
  Assert.AreEqual(0, mVerdict.Confirmed);
  Assert.AreEqual(1, Integer(Length(mVerdict.Unconfirmed)));
end;

procedure TAtlasErrorInsightCheckTests.WarningsAndHintsDoNotConfirm;
var
  mVerdict: TAtlasInsightVerdict;
begin
  mVerdict := TAtlasErrorInsightCheck.Compare(
    TArray<TAtlasInsightError>.Create(Insight(cUnitA, 12, 5, 'E2003')),
    TArray<TAtlasCompilerMessage>.Create(Msg(TAtlasCompilerSeverity.Warning, cUnitA, 12),
    Msg(TAtlasCompilerSeverity.Hint, cUnitA, 12)), True);
  Assert.AreEqual(0, mVerdict.Confirmed);
  Assert.AreEqual(1, Integer(Length(mVerdict.Unconfirmed)));
end;

procedure TAtlasErrorInsightCheckTests.FileNamesIgnoreCaseAndSlashes;
var
  mVerdict: TAtlasInsightVerdict;
begin
  mVerdict := TAtlasErrorInsightCheck.Compare(
    TArray<TAtlasInsightError>.Create(Insight('c:/p/src/MAIN.pas', 12, 5, 'E2003')),
    TArray<TAtlasCompilerMessage>.Create(Msg(TAtlasCompilerSeverity.Error, cUnitA, 12)), True);
  Assert.AreEqual(1, mVerdict.Confirmed);
  Assert.AreEqual(0, Integer(Length(mVerdict.Unconfirmed)));
end;

procedure TAtlasErrorInsightCheckTests.UnconfirmedAreSortedByFileLineAndColumn;
var
  mVerdict: TAtlasInsightVerdict;
begin
  mVerdict := TAtlasErrorInsightCheck.Compare(
    TArray<TAtlasInsightError>.Create(Insight(cUnitB, 3, 1, 'b'), Insight(cUnitA, 30, 2, 'a30b'),
    Insight(cUnitA, 30, 1, 'a30a'), Insight(cUnitA, 4, 1, 'a4')), nil, True);
  Assert.AreEqual(4, Integer(Length(mVerdict.Unconfirmed)));
  Assert.AreEqual('a4', mVerdict.Unconfirmed[0].Text);
  Assert.AreEqual('a30a', mVerdict.Unconfirmed[1].Text);
  Assert.AreEqual('a30b', mVerdict.Unconfirmed[2].Text);
  Assert.AreEqual('b', mVerdict.Unconfirmed[3].Text);
end;

procedure TAtlasErrorInsightCheckTests.NoInsightErrorsMeansNothingUnconfirmed;
var
  mVerdict: TAtlasInsightVerdict;
begin
  mVerdict := TAtlasErrorInsightCheck.Compare(nil, nil, True);
  Assert.IsTrue(mVerdict.Judged);
  Assert.AreEqual(0, Integer(Length(mVerdict.Unconfirmed)));
end;

procedure TAtlasErrorInsightCheckTests.PlaceNamesFileAndLine;
begin
  Assert.AreEqual('Main.pas (12)', TAtlasErrorInsightCheck.Place(Insight(cUnitA, 12, 5, '')));
  Assert.AreEqual('Util.pas (3)', TAtlasErrorInsightCheck.Place(Insight('/home/x/Util.pas', 3, 1, '')));
  Assert.AreEqual('Solo.pas (1)', TAtlasErrorInsightCheck.Place(Insight('Solo.pas', 1, 1, '')));
end;

procedure TAtlasErrorInsightCheckTests.SameFileNeedsAName;
begin
  Assert.IsFalse(TAtlasErrorInsightCheck.SameFile('', ''));
  Assert.IsTrue(TAtlasErrorInsightCheck.SameFile(cUnitA, LowerCase(cUnitA)));
  Assert.IsFalse(TAtlasErrorInsightCheck.SameFile(cUnitA, cUnitB));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasErrorInsightCheckTests);

end.
