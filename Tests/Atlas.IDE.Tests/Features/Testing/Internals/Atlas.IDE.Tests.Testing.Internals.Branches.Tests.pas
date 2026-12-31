unit Atlas.IDE.Tests.Testing.Internals.Branches.Tests;

// Tests der Zweigabdeckung (#2617): Antwort des Servers lesen, aus dem Zeilenbericht ableiten, welche Seite einer
// Bedingung nie lief (if, if/else, verschachtelt, case mit und ohne else, while, repeat), und die Suche der Lücken
// einer Zeile.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tests.Testing.Internals.Branches;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasBranchesTests = class
  private
    FHits: TArray<Integer>;
    function Hits: TAtlasBranchHits;
    procedure SetHits(const AHits: array of Integer);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ArgumentsAreTheUri;
    [Test]
    procedure ParsesPointsAndTargets;
    [Test]
    procedure ParseSkipsUnknownEntries;
    [Test]
    procedure ParseRefusesOtherAnswers;
    [Test]
    procedure ThenNeverReachedMarksTheCondition;
    [Test]
    procedure ElseNeverReachedMarksTheCondition;
    [Test]
    procedure BothSidesRunGiveNoGap;
    [Test]
    procedure SameLineTargetsGiveNoGap;
    [Test]
    procedure ConditionNeverRunGivesNoGap;
    [Test]
    procedure ImplicitElseKeepsItsFlag;
    [Test]
    procedure NestedIfsGiveOneGapEach;
    [Test]
    procedure CaseArmNeverReachedIsHollowAtTheArm;
    [Test]
    procedure CaseElseNeverReached;
    [Test]
    procedure CaseWithoutElseGivesNoElseGap;
    [Test]
    procedure WhileBodyNeverReached;
    [Test]
    procedure RepeatBodyRunsAtLeastOnce;
    [Test]
    procedure LinesWithoutCodeAreNoGap;
    [Test]
    procedure GapsAreSortedByLine;
    [Test]
    procedure FirstAtFindsTheFirstOfALine;
    [Test]
    procedure FirstAtWithoutGapsIsNone;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.JSON,
  Atlas.IDE.Tests.Testing.Contract.Marks;

{ Hilfen }

function Target(ASide: TAtlasBranchSide; ALine: Integer; AExclusive: Boolean = True;
  AImplicit: Boolean = False): TAtlasBranchTarget;
begin
  Result := Default(TAtlasBranchTarget);
  Result.Side := ASide;
  Result.Line := ALine;
  Result.Exclusive := AExclusive;
  Result.Implicit := AImplicit;
end;

function Point(AKind: TAtlasBranchKind; ALine: Integer; const ATargets: array of TAtlasBranchTarget):
  TAtlasBranchPoint;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasBranchPoint);
  Result.Kind := AKind;
  Result.Line := ALine;
  SetLength(Result.Targets, Length(ATargets));
  for mIndex := 0 to High(ATargets) do
  begin
    Result.Targets[mIndex] := ATargets[mIndex];
  end;
end;

{ TAtlasBranchesTests }

procedure TAtlasBranchesTests.Setup;
begin
  FHits := nil;
end;

procedure TAtlasBranchesTests.TearDown;
begin
  FHits := nil;
end;

procedure TAtlasBranchesTests.SetHits(const AHits: array of Integer);
var
  mIndex: Integer;
begin
  SetLength(FHits, Length(AHits));
  for mIndex := 0 to High(AHits) do
  begin
    FHits[mIndex] := AHits[mIndex];
  end;
end;

function TAtlasBranchesTests.Hits: TAtlasBranchHits;
var
  mHits: TArray<Integer>;
begin
  mHits := FHits;
  Result :=
    function(ALine: Integer): Integer
    begin
      Result := -1;
      if (ALine >= 0) and (ALine <= High(mHits)) then
      begin
        Result := mHits[ALine];
      end;
    end;
end;

procedure TAtlasBranchesTests.ArgumentsAreTheUri;
var
  mArguments: TJSONArray;
begin
  mArguments := TJSONObject.ParseJSONValue(TAtlasBranches.Arguments('file:///c%3A/p/U.pas')) as TJSONArray;
  try
    Assert.IsNotNull(mArguments);
    Assert.AreEqual(1, Integer(mArguments.Count));
    Assert.AreEqual('file:///c%3A/p/U.pas', mArguments.Items[0].Value);
  finally
    mArguments.Free;
  end;
end;

procedure TAtlasBranchesTests.ParsesPointsAndTargets;
const
  cJson = '{"uri":"file:///U.pas","count":2,"branches":[' +
    '{"kind":"if","line":3,"character":2,"targets":[' +
    '{"side":"then","line":4,"implicit":false,"exclusive":true},' +
    '{"side":"else","line":6,"implicit":true,"exclusive":false}]},' +
    '{"kind":"case","line":9,"character":2,"targets":[{"side":"case","line":10,"exclusive":true}]}]}';
var
  mPoints: TArray<TAtlasBranchPoint>;
begin
  Assert.IsTrue(TAtlasBranches.Parse(cJson, mPoints));
  Assert.AreEqual(2, Integer(Length(mPoints)));
  Assert.IsTrue(mPoints[0].Kind = TAtlasBranchKind.IfStatement);
  Assert.AreEqual(3, mPoints[0].Line);
  Assert.AreEqual(2, Integer(Length(mPoints[0].Targets)));
  Assert.IsTrue(mPoints[0].Targets[0].Side = TAtlasBranchSide.ThenPart);
  Assert.IsTrue(mPoints[0].Targets[0].Exclusive);
  Assert.IsFalse(mPoints[0].Targets[0].Implicit);
  Assert.IsTrue(mPoints[0].Targets[1].Implicit);
  Assert.IsFalse(mPoints[0].Targets[1].Exclusive);
  Assert.IsTrue(mPoints[1].Kind = TAtlasBranchKind.CaseStatement);
  Assert.AreEqual(10, mPoints[1].Targets[0].Line);
end;

procedure TAtlasBranchesTests.ParseSkipsUnknownEntries;
const
  cJson = '{"branches":[{"kind":"goto","line":1,"targets":[]},' +
    '{"kind":"while","line":-1,"targets":[]},' +
    '{"kind":"while","line":5,"targets":[{"side":"maybe","line":6},{"side":"body","line":-2},' +
    '{"side":"body","line":6,"exclusive":true}]}]}';
var
  mPoints: TArray<TAtlasBranchPoint>;
begin
  Assert.IsTrue(TAtlasBranches.Parse(cJson, mPoints));
  Assert.AreEqual(1, Integer(Length(mPoints)));
  Assert.IsTrue(mPoints[0].Kind = TAtlasBranchKind.WhileLoop);
  Assert.AreEqual(1, Integer(Length(mPoints[0].Targets)));
  Assert.AreEqual(6, mPoints[0].Targets[0].Line);
end;

procedure TAtlasBranchesTests.ParseRefusesOtherAnswers;
var
  mPoints: TArray<TAtlasBranchPoint>;
begin
  Assert.IsFalse(TAtlasBranches.Parse('', mPoints));
  Assert.IsFalse(TAtlasBranches.Parse('[1]', mPoints));
  Assert.IsFalse(TAtlasBranches.Parse('{"uri":"x"}', mPoints));
  Assert.AreEqual(0, Integer(Length(mPoints)));
end;

procedure TAtlasBranchesTests.ThenNeverReachedMarksTheCondition;
var
  mGaps: TArray<TAtlasBranchGap>;
begin
  // 0: if A then  (3 Durchläufe) – 1: Inc (0) – 2: else – 3: Dec (3)
  SetHits([3, 0, 3, 3]);
  mGaps := TAtlasBranches.Evaluate(
    [Point(TAtlasBranchKind.IfStatement, 0, [Target(TAtlasBranchSide.ThenPart, 1),
      Target(TAtlasBranchSide.ElsePart, 3)])], Hits());
  Assert.AreEqual(1, Integer(Length(mGaps)));
  Assert.AreEqual(0, mGaps[0].Line);
  Assert.IsTrue(mGaps[0].Side = TAtlasBranchSide.ThenPart);
  Assert.IsTrue(mGaps[0].Glyph = TAtlasTestBranchGlyph.Half);
end;

procedure TAtlasBranchesTests.ElseNeverReachedMarksTheCondition;
var
  mGaps: TArray<TAtlasBranchGap>;
begin
  SetHits([2, 2, -1, 0]);
  mGaps := TAtlasBranches.Evaluate(
    [Point(TAtlasBranchKind.IfStatement, 0, [Target(TAtlasBranchSide.ThenPart, 1),
      Target(TAtlasBranchSide.ElsePart, 3)])], Hits());
  Assert.AreEqual(1, Integer(Length(mGaps)));
  Assert.AreEqual(0, mGaps[0].Line);
  Assert.IsTrue(mGaps[0].Side = TAtlasBranchSide.ElsePart);
end;

procedure TAtlasBranchesTests.BothSidesRunGiveNoGap;
begin
  SetHits([2, 1, -1, 1]);
  Assert.AreEqual(0, Integer(Length(TAtlasBranches.Evaluate(
    [Point(TAtlasBranchKind.IfStatement, 0, [Target(TAtlasBranchSide.ThenPart, 1),
      Target(TAtlasBranchSide.ElsePart, 3)])], Hits()))));
end;

procedure TAtlasBranchesTests.SameLineTargetsGiveNoGap;
begin
  // if X then Exit; in einer Zeile: Ziel nicht exklusiv, also keine Aussage, auch wenn die Zeile Treffer hat.
  SetHits([0, 5]);
  Assert.AreEqual(0, Integer(Length(TAtlasBranches.Evaluate(
    [Point(TAtlasBranchKind.IfStatement, 0, [Target(TAtlasBranchSide.ThenPart, 0, False)])], Hits()))));
end;

procedure TAtlasBranchesTests.ConditionNeverRunGivesNoGap;
begin
  // Die ganze Verzweigung lief nie: die rote Zeile sagt es schon.
  SetHits([0, 0, 0]);
  Assert.AreEqual(0, Integer(Length(TAtlasBranches.Evaluate(
    [Point(TAtlasBranchKind.IfStatement, 0, [Target(TAtlasBranchSide.ThenPart, 1)])], Hits()))));
end;

procedure TAtlasBranchesTests.ImplicitElseKeepsItsFlag;
var
  mGaps: TArray<TAtlasBranchGap>;
begin
  // if A then Exit-Block (Zeilen 1–2); die Anweisung dahinter (Zeile 3) lief nie: A war immer wahr.
  SetHits([4, 4, 4, 0]);
  mGaps := TAtlasBranches.Evaluate(
    [Point(TAtlasBranchKind.IfStatement, 0, [Target(TAtlasBranchSide.ThenPart, 1),
      Target(TAtlasBranchSide.ElsePart, 3, True, True)])], Hits());
  Assert.AreEqual(1, Integer(Length(mGaps)));
  Assert.IsTrue(mGaps[0].Side = TAtlasBranchSide.ElsePart);
  Assert.IsTrue(mGaps[0].Implicit);
end;

procedure TAtlasBranchesTests.NestedIfsGiveOneGapEach;
var
  mGaps: TArray<TAtlasBranchGap>;
begin
  // Äußeres if (Zeile 0), inneres if im then (Zeile 1); beide dann-Zweige liefen nie.
  SetHits([1, 1, 0, -1, 0]);
  mGaps := TAtlasBranches.Evaluate(
    [Point(TAtlasBranchKind.IfStatement, 0, [Target(TAtlasBranchSide.ThenPart, 1, False)]),
     Point(TAtlasBranchKind.IfStatement, 1, [Target(TAtlasBranchSide.ThenPart, 2)])], Hits());
  Assert.AreEqual(1, Integer(Length(mGaps)));
  Assert.AreEqual(1, mGaps[0].Line);
end;

procedure TAtlasBranchesTests.CaseArmNeverReachedIsHollowAtTheArm;
var
  mGaps: TArray<TAtlasBranchGap>;
begin
  SetHits([3, 2, 0, 1]);
  mGaps := TAtlasBranches.Evaluate(
    [Point(TAtlasBranchKind.CaseStatement, 0, [Target(TAtlasBranchSide.CasePart, 1),
      Target(TAtlasBranchSide.CasePart, 2), Target(TAtlasBranchSide.CasePart, 3)])], Hits());
  Assert.AreEqual(1, Integer(Length(mGaps)));
  Assert.AreEqual(2, mGaps[0].Line);
  Assert.IsTrue(mGaps[0].Glyph = TAtlasTestBranchGlyph.Hollow);
  Assert.IsTrue(mGaps[0].Kind = TAtlasBranchKind.CaseStatement);
end;

procedure TAtlasBranchesTests.CaseElseNeverReached;
var
  mGaps: TArray<TAtlasBranchGap>;
begin
  SetHits([3, 3, 0]);
  mGaps := TAtlasBranches.Evaluate(
    [Point(TAtlasBranchKind.CaseStatement, 0, [Target(TAtlasBranchSide.CasePart, 1),
      Target(TAtlasBranchSide.CaseElsePart, 2)])], Hits());
  Assert.AreEqual(1, Integer(Length(mGaps)));
  Assert.IsTrue(mGaps[0].Side = TAtlasBranchSide.CaseElsePart);
  Assert.AreEqual(2, mGaps[0].Line);
end;

procedure TAtlasBranchesTests.CaseWithoutElseGivesNoElseGap;
begin
  // Ohne else nennt der Server kein Ziel für „kein Zweig passte“: kein Fehlalarm.
  SetHits([3, 3, 3]);
  Assert.AreEqual(0, Integer(Length(TAtlasBranches.Evaluate(
    [Point(TAtlasBranchKind.CaseStatement, 0, [Target(TAtlasBranchSide.CasePart, 1),
      Target(TAtlasBranchSide.CasePart, 2)])], Hits()))));
end;

procedure TAtlasBranchesTests.WhileBodyNeverReached;
var
  mGaps: TArray<TAtlasBranchGap>;
begin
  SetHits([5, 0, 0]);
  mGaps := TAtlasBranches.Evaluate(
    [Point(TAtlasBranchKind.WhileLoop, 0, [Target(TAtlasBranchSide.BodyPart, 1)])], Hits());
  Assert.AreEqual(1, Integer(Length(mGaps)));
  Assert.AreEqual(0, mGaps[0].Line);
  Assert.IsTrue(mGaps[0].Side = TAtlasBranchSide.BodyPart);
  Assert.IsTrue(mGaps[0].Glyph = TAtlasTestBranchGlyph.Half);
end;

procedure TAtlasBranchesTests.RepeatBodyRunsAtLeastOnce;
begin
  SetHits([2, 2, 2]);
  Assert.AreEqual(0, Integer(Length(TAtlasBranches.Evaluate(
    [Point(TAtlasBranchKind.RepeatLoop, 2, [Target(TAtlasBranchSide.BodyPart, 1)])], Hits()))));
end;

procedure TAtlasBranchesTests.LinesWithoutCodeAreNoGap;
begin
  // -1: keine Aussage des Berichts (Zeile ohne Code oder ohne Bericht).
  SetHits([2, -1]);
  Assert.AreEqual(0, Integer(Length(TAtlasBranches.Evaluate(
    [Point(TAtlasBranchKind.IfStatement, 0, [Target(TAtlasBranchSide.ThenPart, 1),
      Target(TAtlasBranchSide.ElsePart, 7)])], Hits()))));
end;

procedure TAtlasBranchesTests.GapsAreSortedByLine;
var
  mGaps: TArray<TAtlasBranchGap>;
begin
  SetHits([1, 0, 1, 0, 1, 0, 0]);
  mGaps := TAtlasBranches.Evaluate(
    [Point(TAtlasBranchKind.IfStatement, 2, [Target(TAtlasBranchSide.ThenPart, 3)]),
     Point(TAtlasBranchKind.IfStatement, 0, [Target(TAtlasBranchSide.ThenPart, 1)]),
     Point(TAtlasBranchKind.WhileLoop, 4, [Target(TAtlasBranchSide.BodyPart, 5)])], Hits());
  Assert.AreEqual(3, Integer(Length(mGaps)));
  Assert.AreEqual(0, mGaps[0].Line);
  Assert.AreEqual(2, mGaps[1].Line);
  Assert.AreEqual(4, mGaps[2].Line);
end;

procedure TAtlasBranchesTests.FirstAtFindsTheFirstOfALine;
var
  mGaps: TArray<TAtlasBranchGap>;
begin
  // Zwei Lücken derselben Zeile (beide Seiten): else-Seite zuerst nach then.
  SetHits([1, 0, -1, 0, 1, 0]);
  mGaps := TAtlasBranches.Evaluate(
    [Point(TAtlasBranchKind.IfStatement, 0, [Target(TAtlasBranchSide.ThenPart, 1),
      Target(TAtlasBranchSide.ElsePart, 3)]),
     Point(TAtlasBranchKind.IfStatement, 4, [Target(TAtlasBranchSide.ThenPart, 5)])], Hits());
  Assert.AreEqual(3, Integer(Length(mGaps)));
  Assert.AreEqual(0, TAtlasBranches.FirstAt(mGaps, 0));
  Assert.AreEqual(2, TAtlasBranches.FirstAt(mGaps, 4));
  Assert.AreEqual(-1, TAtlasBranches.FirstAt(mGaps, 1));
  Assert.AreEqual(-1, TAtlasBranches.FirstAt(mGaps, 9));
end;

procedure TAtlasBranchesTests.FirstAtWithoutGapsIsNone;
begin
  Assert.AreEqual(-1, TAtlasBranches.FirstAt(nil, 0));
end;

end.
