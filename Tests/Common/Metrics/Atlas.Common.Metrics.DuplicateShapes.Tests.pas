unit Atlas.Common.Metrics.DuplicateShapes.Tests;

// Tests der strukturgleichen Rümpfe (#3922): lokale Namen und Parameter als Platzhalter je erster Verwendung,
// Literale als ihr Typ, fremde Routinen und Mitglieder bleiben; Tokenzahl und Zuordnung der Namen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDuplicateShapesTests = class
  public
    [Test]
    procedure RenamedLocalsAndLiteralsGiveSameShape;
    /// <summary>Auch die Variable aus "on E: Exception do" ist ein lokaler Name; der Typ dahinter zählt.</summary>
    [Test]
    procedure RenamedExceptionVariableGivesSameShape;
    [Test]
    procedure NamesInOrderOfFirstUse;
    [Test]
    procedure ForeignCallsAndMembersCount;
    [Test]
    procedure PlaceholdersKeepTheirRoles;
    [Test]
    procedure TokensWithoutComments;
    [Test]
    procedure AdjacentStringLiteralsMerge;
    [Test]
    procedure ShapesOnlyWhenAsked;
    [Test]
    procedure RenamingsListOnlyChangedNames;
    /// <summary>Eine Routine aus nur einer Literal-Liste ist keine Kopie (#3989).</summary>
    [Test]
    procedure LiteralListHasNoShape;
    /// <summary>Liste mit Aufruf, Bedingung oder Deklaration behält ihre Form (#3989).</summary>
    [Test]
    procedure ListWithLogicKeepsShape;
    /// <summary>Die Formen kosten höchstens 20 % mehr als die wortgleichen Fingerabdrücke samt Parsen.</summary>
    [Test]
    [Category('Benchmark')]
    procedure ShapesCostAtMostFifthMore;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  System.Math,
  Atlas.Common.Metrics.DuplicateBodies,
  Atlas.Common.Metrics.DuplicateShapes;

const
  cReadA = 'function ReadAllBytes(const AFileName: string): TBytes;'#10'var'#10'  mStream: TFileStream;'#10 +
    'begin'#10'  mStream := TFileStream.Create(AFileName, fmOpenRead);'#10'  try'#10 +
    '    SetLength(Result, mStream.Size);'#10'    Log(''gelesen'', 1);'#10'  finally'#10'    mStream.Free;'#10 +
    '  end;'#10'end;'#10;

function UnitText(const ARoutines: string): string;
begin
  Result := 'unit A;'#10'interface'#10'implementation'#10 + ARoutines + 'end.'#10;
end;

function Shaped(const ARoutine: string): TRoutineBody;
var
  mBodies: TArray<TRoutineBody>;
begin
  mBodies := TDuplicateBodies.ForText(UnitText(ARoutine), True);
  Assert.AreEqual(1, Integer(Length(mBodies)), 'genau eine Routine');
  Result := mBodies[0];
end;

function Renamed(const AText: string; const APairs: array of string): string;
var
  mIndex: Integer;
begin
  Result := AText;
  mIndex := 0;
  while mIndex < High(APairs) do
  begin
    Result := StringReplace(Result, APairs[mIndex], APairs[mIndex + 1], [rfReplaceAll]);
    Inc(mIndex, 2);
  end;
end;

{ TDuplicateShapesTests }

procedure TDuplicateShapesTests.RenamedLocalsAndLiteralsGiveSameShape;
var
  mLeft, mRight: TRoutineBody;
begin
  mLeft := Shaped(cReadA);
  mRight := Shaped(Renamed(cReadA, ['ReadAllBytes', 'LoadFileBytes', 'AFileName', 'APath', 'mStream', 'mFile',
    '''gelesen''', '''read''', ', 1)', ', 2)']));
  Assert.AreNotEqual(mLeft.Hash, mRight.Hash, 'nicht wortgleich');
  Assert.AreEqual(mLeft.Shape, mRight.Shape);
  Assert.StartsWith('s', mLeft.Shape);
end;

procedure TDuplicateShapesTests.RenamedExceptionVariableGivesSameShape;
const
  cBody = 'procedure P;'#10'begin'#10'  try'#10'    Run;'#10'  except'#10'    on E: EAbort do'#10 +
    '      Log(E.Message);'#10'  end;'#10'end;'#10;
var
  mShape: string;
begin
  mShape := Shaped(cBody).Shape;
  Assert.AreEqual(mShape, Shaped(Renamed(cBody, ['on E:', 'on mError:', '(E.', '(mError.'])).Shape, 'nur umbenannt');
  Assert.AreNotEqual(mShape, Shaped(Renamed(cBody, ['EAbort', 'EConvertError'])).Shape, 'andere Ausnahme');
end;

procedure TDuplicateShapesTests.NamesInOrderOfFirstUse;
begin
  Assert.AreEqual('mStream|AFileName', string.Join('|', Shaped(cReadA).Names));
end;

procedure TDuplicateShapesTests.ForeignCallsAndMembersCount;
const
  cMember = 'procedure P(List: TList);'#10'var'#10'  Count: Integer;'#10'begin'#10'  Count := List.Count;'#10'end;'#10;
var
  mShape: string;
begin
  mShape := Shaped(cReadA).Shape;
  Assert.AreNotEqual(mShape, Shaped(Renamed(cReadA, ['Log(', 'Trace('])).Shape, 'andere Routine');
  Assert.AreNotEqual(mShape, Shaped(Renamed(cReadA, ['.Size', '.Length'])).Shape, 'anderes Feld');
  Assert.AreNotEqual(Shaped(cMember).Shape, Shaped(Renamed(cMember, ['Count', 'N'])).Shape,
    'das Mitglied hinter dem Punkt bleibt');
  Assert.AreEqual(Shaped(cMember).Shape, Shaped(Renamed(cMember, ['Count:', 'N:', 'Count :=', 'N :='])).Shape);
end;

procedure TDuplicateShapesTests.PlaceholdersKeepTheirRoles;
const
  cBody = 'procedure P(A, B: Integer);'#10'begin'#10'  A := A + B;'#10'end;'#10;
begin
  Assert.AreEqual(Shaped(cBody).Shape, Shaped(Renamed(cBody, ['A', 'X', 'B', 'Y'])).Shape, 'nur umbenannt');
  Assert.AreNotEqual(Shaped(cBody).Shape, Shaped(Renamed(cBody, ['A := A', 'A := B'])).Shape, 'andere Rollen');
end;

procedure TDuplicateShapesTests.TokensWithoutComments;
var
  mBody: TRoutineBody;
begin
  mBody := Shaped('procedure P;'#10'begin'#10'  X := 1; // Kommentar'#10'end;'#10);
  // begin X := 1 ; end ;
  Assert.AreEqual(7, mBody.Tokens);
end;

procedure TDuplicateShapesTests.AdjacentStringLiteralsMerge;
begin
  Assert.AreEqual(Shaped('procedure P;'#10'begin'#10'  S := ''a''#13''b'';'#10'end;'#10).Shape,
    Shaped('procedure P;'#10'begin'#10'  S := ''xyz'';'#10'end;'#10).Shape);
end;

procedure TDuplicateShapesTests.ShapesOnlyWhenAsked;
var
  mBodies: TArray<TRoutineBody>;
begin
  mBodies := TDuplicateBodies.ForText(UnitText(cReadA));
  Assert.AreEqual('', mBodies[0].Shape);
  Assert.AreEqual(0, mBodies[0].Tokens);
end;

procedure TDuplicateShapesTests.RenamingsListOnlyChangedNames;
begin
  Assert.AreEqual('AFileName -> APath, mStream -> mFile', TDuplicateShapes.Renamings(
    TArray<string>.Create('AFileName', 'mStream', 'Index'), TArray<string>.Create('APath', 'mFile', 'INDEX')));
  Assert.AreEqual('', TDuplicateShapes.Renamings(nil, TArray<string>.Create('A')));
end;

procedure TDuplicateShapesTests.LiteralListHasNoShape;
begin
  Assert.AreEqual('', Shaped('function F: TArray<string>;'#10'begin'#10 +
    '  Result := TArray<string>.Create(''a'', ''b'', ''c'');'#10'end;'#10).Shape, 'Array-Konstruktor');
  Assert.AreEqual('', Shaped('function F: TArray<Integer>;'#10'begin'#10'  Result := [1, -2, 3];'#10'end;'#10).Shape,
    'Mengen-Literal');
  Assert.AreEqual('', Shaped('function F: string;'#10'begin'#10'  Result := ''a'' + ''b''#13#10 + ''c'';'#10 +
    'end;'#10).Shape, 'Verkettung');
end;

procedure TDuplicateShapesTests.ListWithLogicKeepsShape;
begin
  Assert.AreNotEqual('', Shaped('function F: TArray<string>;'#10'begin'#10 +
    '  Result := TArray<string>.Create(''a'', Name(1), ''c'');'#10'end;'#10).Shape, 'Aufruf in der Liste');
  Assert.AreNotEqual('', Shaped('function F(A: Boolean): TArray<Integer>;'#10'begin'#10'  if A then'#10 +
    '    Result := [1, 2];'#10'end;'#10).Shape, 'Bedingung');
  Assert.AreNotEqual('', Shaped('function F: TArray<Integer>;'#10'begin'#10'  Result := [1, 2];'#10 +
    '  Log(''x'');'#10'end;'#10).Shape, 'weitere Anweisung');
  Assert.AreNotEqual('', Shaped('function F: TArray<Integer>;'#10'const'#10'  cA = 1;'#10'begin'#10 +
    '  Result := [cA, 2];'#10'end;'#10).Shape, 'Deklaration');
  Assert.AreNotEqual('', Shaped('function F: TArray<Integer>;'#10'begin'#10'  Result := Make([1, 2]);'#10 +
    'end;'#10).Shape, 'Aufruf um die Liste');
end;

/// <summary>Unit mit ACount Routinen nach dem Muster von cReadA, je mit eigenen Namen.</summary>
function LargeUnit(ACount: Integer): string;
var
  mBuilder: TStringBuilder;
  mIndex: Integer;
begin
  mBuilder := TStringBuilder.Create;
  try
    for mIndex := 1 to ACount do
    begin
      mBuilder.Append(Renamed(cReadA, ['ReadAllBytes', 'Read' + IntToStr(mIndex), 'mStream',
        'mStream' + IntToStr(mIndex)]));
    end;
    Result := UnitText(mBuilder.ToString);
  finally
    mBuilder.Free;
  end;
end;

/// <summary>Kürzeste von drei Laufzeiten von ForText in Millisekunden.</summary>
function FastestRun(const AText: string; AShapes: Boolean): Double;
var
  mRun: Integer;
  mWatch: TStopwatch;
begin
  Result := MaxDouble;
  for mRun := 1 to 3 do
  begin
    mWatch := TStopwatch.StartNew;
    TDuplicateBodies.ForText(AText, AShapes);
    mWatch.Stop;
    Result := Min(Result, mWatch.Elapsed.TotalMilliseconds);
  end;
end;

procedure TDuplicateShapesTests.ShapesCostAtMostFifthMore;
var
  mText: string;
  mIdentical, mStructure: Double;
begin
  mText := LargeUnit(400);
  mIdentical := FastestRun(mText, False);
  mStructure := FastestRun(mText, True);
  Assert.IsTrue(mStructure <= 1.2 * mIdentical, Format('%.1f ms statt höchstens %.1f ms', [mStructure,
    1.2 * mIdentical]));
end;

end.
