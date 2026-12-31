unit Editing.Internals.MutantCases.Tests;

// Testwerte zu einer überlebenden Mutante (#2406): je Operator der Wert, bei dem Original und Mutante verschieden
// entscheiden, und das Gerüst mit Hinweis, wo sich kein Wert bestimmen lässt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMutantCasesTests = class
  public
    [Test]
    procedure BoundaryBetweenParametersGivesEqualValues;
    [Test]
    procedure BoundaryAgainstConstantGivesTheBound;
    [Test]
    procedure BoundaryOfFloatAndLengthGivesTheBound;
    [Test]
    procedure EqualityGivesHitAndMiss;
    [Test]
    procedure EqualityBetweenParametersGivesEqualAndDifferent;
    [Test]
    procedure LogicalGivesOneSideEachWay;
    [Test]
    procedure LogicalWithFieldGivesScaffold;
    [Test]
    procedure RemovedNotGivesBothSides;
    [Test]
    procedure ArithmeticGivesNonZeroOperand;
    [Test]
    procedure IncrementGivesTwo;
    [Test]
    procedure StatementGivesScaffoldWithNeutralCase;
    [Test]
    procedure NumberLiteralGivesScaffold;
    [Test]
    procedure NoParametersGivesOnlyTheHint;
    [Test]
    procedure UnknownMutantIsNotFound;
    [Test]
    procedure DescriptionShowsBeforeAndAfter;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Mutation.Contract,
  Atlas.Common.Mutation.Generator,
  Atlas.Common.Mutation.Operators,
  Editing.Internals.BoundaryCases,
  Editing.Internals.MutantCases;

const
  cUnit =
    'unit U;' + sLineBreak +
    'interface' + sLineBreak +
    'implementation' + sLineBreak +
    'function IsSlow(AMs, ASlowMs: Integer): Boolean;' + sLineBreak +
    'begin' + sLineBreak +
    '  Result := AMs < ASlowMs; // slow' + sLineBreak +
    'end;' + sLineBreak +
    'function Rabatt(AMenge: Integer): Integer;' + sLineBreak +
    'begin' + sLineBreak +
    '  if AMenge >= 100 then Result := 5 else Result := 7; // rabatt' + sLineBreak +
    'end;' + sLineBreak +
    'function Mix(AWert: Double; const AText: string): Boolean;' + sLineBreak +
    'begin' + sLineBreak +
    '  Result := (AWert > 0.5) or (Length(AText) < 3); // mix' + sLineBreak +
    'end;' + sLineBreak +
    'function SameName(const AName: string): Boolean;' + sLineBreak +
    'begin' + sLineBreak +
    '  Result := AName = ''abc''; // name' + sLineBreak +
    'end;' + sLineBreak +
    'function Gleich(A, B: Integer): Boolean;' + sLineBreak +
    'begin' + sLineBreak +
    '  Result := A = B; // gleich' + sLineBreak +
    'end;' + sLineBreak +
    'function Beide(AFlag: Boolean; AMenge: Integer): Boolean;' + sLineBreak +
    'begin' + sLineBreak +
    '  Result := AFlag and (AMenge > 10); // beide' + sLineBreak +
    'end;' + sLineBreak +
    'function Feld(AFlag: Boolean): Boolean;' + sLineBreak +
    'begin' + sLineBreak +
    '  Result := AFlag and FReady; // feld' + sLineBreak +
    'end;' + sLineBreak +
    'function Negiert(AFlag: Boolean): Integer;' + sLineBreak +
    'begin' + sLineBreak +
    '  if not AFlag then Result := 1 else Result := 2; // negiert' + sLineBreak +
    'end;' + sLineBreak +
    'function Summe(A, B: Integer): Integer;' + sLineBreak +
    'begin' + sLineBreak +
    '  Result := A + B; // summe' + sLineBreak +
    'end;' + sLineBreak +
    'function Naechste(AZahl: Integer): Integer;' + sLineBreak +
    'begin' + sLineBreak +
    '  Result := AZahl + 1; // naechste' + sLineBreak +
    'end;' + sLineBreak +
    'procedure Setze(AWert: Integer);' + sLineBreak +
    'begin' + sLineBreak +
    '  FZaehler := AWert; // setze' + sLineBreak +
    'end;' + sLineBreak +
    'function Leer(AFlag: Boolean): Integer;' + sLineBreak +
    'begin' + sLineBreak +
    '  Result := 0; // leer' + sLineBreak +
    'end;' + sLineBreak +
    'procedure OhneParameter;' + sLineBreak +
    'begin' + sLineBreak +
    '  Starte; // ohne' + sLineBreak +
    'end;' + sLineBreak +
    'end.';

/// <summary>Zeile (ab 0) mit dem Kommentar AMarker.</summary>
function LineOf(const AMarker: string): Integer;
var
  mLines: TArray<string>;
  mIndex: Integer;
begin
  mLines := cUnit.Split([sLineBreak]);
  for mIndex := 0 to High(mLines) do
  begin
    if mLines[mIndex].EndsWith('// ' + AMarker) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

/// <summary>Anfrage zur ersten Mutante des Operators AOperator in der Zeile mit dem Kommentar AMarker; mit
/// AIndex die wievielte dieser Zeile.</summary>
function QueryOf(const AOperator, AMarker: string; AIndex: Integer): TMutantQuery;
var
  mMutants: TArray<TMutant>;
  mMutant: TMutant;
  mSeen: Integer;
begin
  Result := Default(TMutantQuery);
  Result.Line := -1;
  mSeen := 0;
  mMutants := TMutationGenerator.ForText(cUnit, TMutationOptions.Default);
  for mMutant in mMutants do
  begin
    if (TMutation.OperatorId(mMutant.Operator) = AOperator) and (mMutant.Range.StartPos.Line = LineOf(AMarker)) then
    begin
      if mSeen = AIndex then
      begin
        Result.OperatorId := AOperator;
        Result.Original := mMutant.Original;
        Result.Replacement := mMutant.Replacement;
        Result.Line := mMutant.Range.StartPos.Line;
        Exit;
      end;
      Inc(mSeen);
    end;
  end;
end;

function FindFor(const AQuery: TMutantQuery): TMutantCasesResult;
var
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(cUnit);
  try
    Result := TMutantCases.Find(mTree, cUnit, AQuery);
  finally
    mTree.Free;
  end;
end;

function Joined(const AValues: TArray<string>): string;
begin
  Result := string.Join('|', AValues);
end;

{ TMutantCasesTests }

procedure TMutantCasesTests.BoundaryBetweenParametersGivesEqualValues;
var
  mResult: TMutantCasesResult;
begin
  mResult := FindFor(QueryOf('boundary', 'slow', 0));
  Assert.AreEqual(Ord(TMutantCasesKind.Exact), Ord(mResult.Kind));
  Assert.AreEqual('IsSlow', mResult.Found.Routine);
  Assert.AreEqual(1, Integer(Length(mResult.Found.Cases)));
  Assert.AreEqual('1|1', Joined(mResult.Found.Values(0)));
  Assert.Contains(mResult.Found.Cases[0].Reason, 'AMs < ASlowMs');
  Assert.AreEqual('', mResult.Hint);
end;

procedure TMutantCasesTests.BoundaryAgainstConstantGivesTheBound;
var
  mResult: TMutantCasesResult;
begin
  mResult := FindFor(QueryOf('boundary', 'rabatt', 0));
  Assert.AreEqual(Ord(TMutantCasesKind.Exact), Ord(mResult.Kind));
  Assert.AreEqual(1, Integer(Length(mResult.Found.Cases)));
  Assert.AreEqual('100', Joined(mResult.Found.Values(0)));
  Assert.AreEqual(LineOf('rabatt'), mResult.Found.Cases[0].Line);
end;

procedure TMutantCasesTests.BoundaryOfFloatAndLengthGivesTheBound;
var
  mFloat, mLength: TMutantCasesResult;
begin
  mFloat := FindFor(QueryOf('boundary', 'mix', 0));
  mLength := FindFor(QueryOf('boundary', 'mix', 1));
  Assert.AreEqual('0.5', mFloat.Found.Values(0)[0]);
  Assert.AreEqual(1, Integer(Length(mFloat.Found.Cases)), 'nur die Bedingung der Mutante');
  Assert.AreEqual('aaa', mLength.Found.Values(0)[1]);
  Assert.AreEqual(1, Integer(Length(mLength.Found.Cases)));
end;

procedure TMutantCasesTests.EqualityGivesHitAndMiss;
var
  mResult: TMutantCasesResult;
begin
  mResult := FindFor(QueryOf('equality', 'name', 0));
  Assert.AreEqual(Ord(TMutantCasesKind.Exact), Ord(mResult.Kind));
  Assert.AreEqual(2, Integer(Length(mResult.Found.Cases)));
  Assert.AreEqual('abc', Joined(mResult.Found.Values(0)));
  Assert.AreEqual('abcx', Joined(mResult.Found.Values(1)));
end;

procedure TMutantCasesTests.EqualityBetweenParametersGivesEqualAndDifferent;
var
  mResult: TMutantCasesResult;
begin
  mResult := FindFor(QueryOf('equality', 'gleich', 0));
  Assert.AreEqual(2, Integer(Length(mResult.Found.Cases)));
  Assert.AreEqual('1|1', Joined(mResult.Found.Values(0)));
  Assert.AreEqual('1|2', Joined(mResult.Found.Values(1)));
end;

procedure TMutantCasesTests.LogicalGivesOneSideEachWay;
var
  mResult: TMutantCasesResult;
begin
  mResult := FindFor(QueryOf('logical', 'beide', 0));
  Assert.AreEqual(Ord(TMutantCasesKind.Exact), Ord(mResult.Kind));
  Assert.AreEqual(2, Integer(Length(mResult.Found.Cases)));
  Assert.AreEqual('True|10', Joined(mResult.Found.Values(0)));
  Assert.AreEqual('False|11', Joined(mResult.Found.Values(1)));
end;

procedure TMutantCasesTests.LogicalWithFieldGivesScaffold;
var
  mResult: TMutantCasesResult;
begin
  // FReady ist ein Feld: keine Eingabe steuert es an, also kein geratener Wert.
  mResult := FindFor(QueryOf('logical', 'feld', 0));
  Assert.AreEqual(Ord(TMutantCasesKind.Scaffold), Ord(mResult.Kind));
  Assert.AreNotEqual('', mResult.Hint);
  Assert.AreEqual(1, Integer(Length(mResult.Found.Cases)));
  Assert.AreEqual('False', Joined(mResult.Found.Values(0)), 'neutraler Wert');
end;

procedure TMutantCasesTests.RemovedNotGivesBothSides;
var
  mResult: TMutantCasesResult;
begin
  mResult := FindFor(QueryOf('not', 'negiert', 0));
  Assert.AreEqual(Ord(TMutantCasesKind.Exact), Ord(mResult.Kind));
  Assert.AreEqual(2, Integer(Length(mResult.Found.Cases)));
  Assert.AreEqual('True', Joined(mResult.Found.Values(0)));
  Assert.AreEqual('False', Joined(mResult.Found.Values(1)));
end;

procedure TMutantCasesTests.ArithmeticGivesNonZeroOperand;
var
  mResult: TMutantCasesResult;
begin
  mResult := FindFor(QueryOf('arithmetic', 'summe', 0));
  Assert.AreEqual(Ord(TMutantCasesKind.Exact), Ord(mResult.Kind));
  Assert.AreEqual('2|1', Joined(mResult.Found.Values(0)));
end;

procedure TMutantCasesTests.IncrementGivesTwo;
var
  mResult: TMutantCasesResult;
begin
  mResult := FindFor(QueryOf('increment', 'naechste', 0));
  Assert.AreEqual(Ord(TMutantCasesKind.Exact), Ord(mResult.Kind));
  Assert.AreEqual('2', Joined(mResult.Found.Values(0)));
end;

procedure TMutantCasesTests.StatementGivesScaffoldWithNeutralCase;
var
  mResult: TMutantCasesResult;
begin
  mResult := FindFor(QueryOf('statement', 'setze', 0));
  Assert.AreEqual(Ord(TMutantCasesKind.Scaffold), Ord(mResult.Kind));
  Assert.AreNotEqual('', mResult.Hint);
  Assert.AreEqual(1, Integer(Length(mResult.Found.Cases)));
  Assert.AreEqual('0', Joined(mResult.Found.Values(0)), 'neutraler Wert');
  Assert.AreEqual(mResult.Hint, mResult.Found.Cases[0].Reason);
end;

procedure TMutantCasesTests.NumberLiteralGivesScaffold;
var
  mResult: TMutantCasesResult;
begin
  mResult := FindFor(QueryOf('number', 'leer', 0));
  Assert.AreEqual(Ord(TMutantCasesKind.Scaffold), Ord(mResult.Kind));
  Assert.AreEqual('False', Joined(mResult.Found.Values(0)));
end;

procedure TMutantCasesTests.NoParametersGivesOnlyTheHint;
var
  mResult: TMutantCasesResult;
begin
  mResult := FindFor(QueryOf('statement', 'ohne', 0));
  Assert.AreEqual(Ord(TMutantCasesKind.Scaffold), Ord(mResult.Kind));
  Assert.AreEqual(0, Integer(Length(mResult.Found.Cases)));
  Assert.AreNotEqual('', mResult.Hint);
end;

procedure TMutantCasesTests.UnknownMutantIsNotFound;
var
  mQuery: TMutantQuery;
begin
  mQuery := QueryOf('boundary', 'slow', 0);
  mQuery.Replacement := '>=';
  Assert.AreEqual(Ord(TMutantCasesKind.NotFound), Ord(FindFor(mQuery).Kind), 'anderer Ersatz');
  mQuery := QueryOf('boundary', 'slow', 0);
  mQuery.Line := mQuery.Line + 1;
  Assert.AreEqual(Ord(TMutantCasesKind.NotFound), Ord(FindFor(mQuery).Kind), 'andere Zeile');
  mQuery := QueryOf('boundary', 'slow', 0);
  mQuery.OperatorId := 'unbekannt';
  Assert.AreEqual(Ord(TMutantCasesKind.NotFound), Ord(FindFor(mQuery).Kind), 'anderer Operator');
end;

procedure TMutantCasesTests.DescriptionShowsBeforeAndAfter;
var
  mResult: TMutantCasesResult;
begin
  mResult := FindFor(QueryOf('boundary', 'slow', 0));
  Assert.Contains(mResult.Description, 'AMs < ASlowMs');
  Assert.Contains(mResult.Description, 'AMs <= ASlowMs');
  Assert.AreEqual(LineOf('slow'), mResult.Line);
  Assert.AreEqual(LineOf('slow') - 2, mResult.RoutineLine);
end;

end.
