unit Editing.Internals.MethodOrder.Parts.Tests;

// Die Teile von Editing.Internals.MethodOrder (#3096): Rümpfe sammeln (Blocks), neuer Text mit Herkunft (Headers),
// Neuordnung (Arrangement), Einfügestelle (Placement) und Prüfung je Typ (Review). Das Zusammenspiel prüft
// Editing.Internals.MethodOrder.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMethodOrderPartsTests = class
  public
    [Test]
    procedure CollectsBodiesWithDeclarationOrder;
    [Test]
    procedure FindsBlockIndexAndMovable;
    [Test]
    procedure KeepsBlockInConditionalFixed;
    [Test]
    procedure SortsByDeclaration;
    [Test]
    procedure OrderTextKeepsOrigins;
    [Test]
    procedure FindsHeaderOfType;
    [Test]
    procedure ArrangementMovesBodiesIntoOrder;
    [Test]
    procedure PlacementSplitsNewBodies;
    [Test]
    procedure ReviewReportsMisplacedBodies;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Lines,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Pascal.TypeComments,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Semantics.ClassBodies,
  Editing.Internals.MethodOrder,
  Editing.Internals.MethodOrder.Blocks,
  Editing.Internals.MethodOrder.Headers,
  Editing.Internals.MethodOrder.Arrangement,
  Editing.Internals.MethodOrder.Placement,
  Editing.Internals.MethodOrder.Review;

const
  cHead =
    'unit U;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TFoo = class'#10 +
    '    procedure A;'#10 +
    '    procedure B;'#10 +
    '    procedure C;'#10 +
    '  end;'#10 +
    'implementation'#10;
  cEnd = #10'end.';

function Body(const AName: string): string;
begin
  Result := #10'procedure TFoo.' + AName + ';'#10'begin'#10'end;'#10;
end;

function Blocks(const AText: string; out ALines: TArray<string>; out AHeaders: THeaders): TBlocks;
var
  mTree: TSyntaxTree;
begin
  ALines := TTextLines.SplitLines(AText);
  mTree := TPascalParser.Parse(AText);
  try
    Result := PreparedBlocks(mTree, AText, ALines, AHeaders);
  finally
    mTree.Free;
  end;
end;

{ TMethodOrderPartsTests }

procedure TMethodOrderPartsTests.CollectsBodiesWithDeclarationOrder;
var
  mLines: TArray<string>;
  mHeaders: THeaders;
  mBlocks: TBlocks;
begin
  mBlocks := Blocks(cHead + Body('C') + Body('A') + Body('B') + cEnd, mLines, mHeaders);
  Assert.AreEqual(3, Integer(Length(mBlocks)));
  Assert.AreEqual('C', mBlocks[0].Name);
  Assert.AreEqual(2, mBlocks[0].DeclarationOrder, 'C ist als dritte deklariert');
  Assert.AreEqual(0, mBlocks[1].DeclarationOrder);
  Assert.AreEqual('TFoo', mBlocks[0].TypeName);
  Assert.IsTrue(mBlocks[0].Header < mBlocks[1].Header, 'nach Zeilen geordnet');
end;

procedure TMethodOrderPartsTests.FindsBlockIndexAndMovable;
var
  mLines: TArray<string>;
  mHeaders: THeaders;
  mBlocks: TBlocks;
begin
  mBlocks := Blocks(cHead + Body('B') + Body('A') + cEnd, mLines, mHeaders);
  Assert.AreEqual(1, IndexOfBlock(mBlocks, mBlocks[1]));
  Assert.AreEqual(-1, IndexOfBlock(nil, mBlocks[1]));
  Assert.AreEqual(2, Integer(Length(MovableOf(mBlocks))));
end;

procedure TMethodOrderPartsTests.KeepsBlockInConditionalFixed;
var
  mLines: TArray<string>;
  mHeaders: THeaders;
  mBlocks: TBlocks;
begin
  mBlocks := Blocks(cHead + #10'{$IFDEF X}' + Body('B') + '{$ENDIF}' + Body('A') + cEnd, mLines, mHeaders);
  Assert.AreEqual(2, Integer(Length(mBlocks)));
  Assert.IsTrue(mBlocks[0].Fixed, 'Rumpf im {$IF}-Zweig bleibt');
  Assert.IsTrue(TMethodStayReason.Conditional = mBlocks[0].Reason);
  Assert.AreEqual(1, Integer(Length(MovableOf(mBlocks))));
end;

procedure TMethodOrderPartsTests.SortsByDeclaration;
var
  mLines: TArray<string>;
  mHeaders: THeaders;
  mSorted: TBlocks;
begin
  mSorted := Sorted(Blocks(cHead + Body('C') + Body('A') + Body('B') + cEnd, mLines, mHeaders),
    TMethodOrderOptions.Create(TMethodPlacement.Declaration));
  Assert.AreEqual('A', mSorted[0].Name);
  Assert.AreEqual('B', mSorted[1].Name);
  Assert.AreEqual('C', mSorted[2].Name);
end;

procedure TMethodOrderPartsTests.OrderTextKeepsOrigins;
var
  mText: TOrderText;
begin
  mText := Default(TOrderText);
  mText.Add('x', 4);
  mText.Add('y', 7);
  mText.Close;
  Assert.AreEqual(2, Integer(Length(mText.Lines)));
  Assert.AreEqual(1, mText.IndexOf(7));
  Assert.AreEqual(-1, mText.IndexOf(5));
  mText.Insert(1, TArray<string>.Create('neu'));
  Assert.AreEqual('neu', mText.Lines[1]);
  Assert.AreEqual(-1, mText.Origins[1], 'eingefügte Zeile hat keine alte');
  Assert.AreEqual(2, mText.IndexOf(7));
end;

procedure TMethodOrderPartsTests.FindsHeaderOfType;
var
  mHeaders: THeaders;
  mHeader: THeader;
begin
  mHeader := Default(THeader);
  mHeader.TypeName := 'TFoo';
  mHeaders := TArray<THeader>.Create(mHeader);
  Assert.AreEqual(0, IndexOfHeader(mHeaders, 'tfoo'), 'ohne Beachtung der Schreibweise');
  Assert.AreEqual(-1, IndexOfHeader(mHeaders, 'TBar'));
end;

procedure TMethodOrderPartsTests.ArrangementMovesBodiesIntoOrder;
var
  mText: string;
  mLines: TArray<string>;
  mHeaders: THeaders;
  mBlocks: TBlocks;
  mResult: TMethodOrderResult;
begin
  mText := cHead + Body('C') + Body('A') + Body('B') + cEnd;
  mBlocks := Blocks(mText, mLines, mHeaders);
  mResult := ArrangeBlocks(mLines, mBlocks, mHeaders, TMethodOrderOptions.Create(TMethodPlacement.Declaration), #10);
  Assert.AreEqual(cHead + Body('A') + Body('B') + Body('C') + cEnd, TTextChanges.Apply(mText, mResult.Edits));
  Assert.IsTrue(Length(mResult.Moves) > 0);
end;

procedure TMethodOrderPartsTests.PlacementSplitsNewBodies;
var
  mBefore, mText: string;
  mLines: TArray<string>;
  mHeaders: THeaders;
  mBlocks: TBlocks;
  mPlacement: TNewPlacement;
begin
  mBefore := cHead + Body('A') + Body('C') + cEnd;
  mText := cHead + Body('A') + Body('C') + Body('B') + cEnd;
  mBlocks := Blocks(mText, mLines, mHeaders);
  mPlacement := Default(TNewPlacement);
  mPlacement.Lines := mLines;
  mPlacement.Placement := TMethodOrderOptions.Create(TMethodPlacement.Declaration);
  mPlacement.Split(mBlocks, mBefore);
  Assert.AreEqual(2, Integer(Length(mPlacement.Existing)));
  Assert.AreEqual(1, Integer(Length(mPlacement.News)));
  Assert.AreEqual('B', mPlacement.News[0].Name);
end;

procedure TMethodOrderPartsTests.ReviewReportsMisplacedBodies;
var
  mText: string;
  mLines: TArray<string>;
  mReview: TOrderReview;
  mResult: TMethodTypeReview;
  mTree: TSyntaxTree;
begin
  mText := cHead + Body('B') + Body('A') + cEnd;
  mReview := Default(TOrderReview);
  mReview.Options := TMethodOrderOptions.Create(TMethodPlacement.Declaration);
  mReview.Lines := TTextLines.SplitLines(mText);
  mReview.LineBreak := #10;
  mReview.Blocks := Blocks(mText, mLines, mReview.Headers);
  mTree := TPascalParser.Parse(mText);
  try
    mReview.Shapes := TTypeShapes.Create(TIndexExtractor.Extract(mTree, ''), mReview.Lines);
    try
      mResult := mReview.ReviewOf('TFoo');
    finally
      mReview.Shapes.Free;
    end;
  finally
    mTree.Free;
  end;
  Assert.IsTrue(Length(mResult.OrderEdits) > 0, 'B vor A ist nicht in Ordnung');
  Assert.AreEqual('TFoo', mResult.TypeName);
end;

initialization
  TDUnitX.RegisterTestFixture(TMethodOrderPartsTests);

end.
