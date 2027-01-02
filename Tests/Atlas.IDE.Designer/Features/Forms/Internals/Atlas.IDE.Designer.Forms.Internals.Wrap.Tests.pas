unit Atlas.IDE.Designer.Forms.Internals.Wrap.Tests;

// Tests für Einpacken und Auflösen (#733): Rechteck mit Innenrand und
// Beschriftung, Koordinaten hin und zurück, TabOrder, Anchors des
// Containers, GridPanel-Zellen und Verweise im Code.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasContainerWrapTests = class
  public
    [Test]
    procedure ContainerRect;
    [Test]
    procedure CoordinatesRoundTrip;
    [Test]
    procedure TabOrders;
    [Test]
    procedure Anchors;
    [Test]
    procedure GridOfSix;
    [Test]
    procedure CodeReferences;
    [Test]
    procedure Prefixes;
    [Test]
    procedure UniqueNameCounts;
    [Test]
    procedure SheetNameFromContainer;
    [Test]
    procedure ClassNamesWithoutDuplicates;
    [Test]
    procedure WrapStackPutsContainerAtTop;
    [Test]
    procedure UnwrapStackPutsChildrenInPlace;
    [Test]
    procedure ContainerTabOrderSmallest;
    [Test]
    procedure TabbedChildrenSkipsUntabbed;
    [Test]
    procedure ReferenceTextLimited;
    [Test]
    procedure EnclosingNothingIsEmpty;
    [Test]
    procedure ContainerForHosting;
    [Test]
    procedure OrderForHosting;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.IDE.Designer.Forms.Contract.Anchors,
  Atlas.IDE.Designer.Forms.Internals.Wrap,
  Atlas.IDE.Designer.Forms.Contract.Wrap,
  Atlas.Tests.RecordText;

/// <summary>Prüfling als IAtlasContainerWrap.</summary>
function ContainerWrapLogic: IAtlasContainerWrap;
begin
  Result := TAtlasContainerWrap.Create;
end;

/// <summary>Prüfling als IAtlasWrapOrder.</summary>
function WrapOrderLogic: IAtlasWrapOrder;
begin
  Result := TAtlasWrapOrder.Create;
end;

{ TAtlasContainerWrapTests }

procedure TAtlasContainerWrapTests.ContainerRect;
var
  mRect: TRect;
begin
  mRect := ContainerWrapLogic.ContainerBounds([Bounds(20, 30, 100, 17), Bounds(20, 55, 120, 17),
    Bounds(20, 80, 90, 17)], 8, 0);
  Assert.AreEqual(12, mRect.Left);
  Assert.AreEqual(22, mRect.Top);
  Assert.AreEqual(148, mRect.Right);
  Assert.AreEqual(105, mRect.Bottom);
  mRect := ContainerWrapLogic.ContainerBounds([Bounds(20, 30, 100, 17)], 8, 15);
  Assert.AreEqual(7, mRect.Top, 'GroupBox: Beschriftung oben');
end;

procedure TAtlasContainerWrapTests.CoordinatesRoundTrip;
var
  mInside, mBack: TRect;
begin
  mInside := ContainerWrapLogic.IntoContainer(Bounds(20, 30, 100, 17), Rect(12, 7, 148, 105), Point(2, 15));
  Assert.AreEqual(6, mInside.Left);
  Assert.AreEqual(8, mInside.Top);
  Assert.AreEqual(100, mInside.Width);
  mBack := ContainerWrapLogic.OutOfContainer(mInside, Rect(12, 7, 148, 105), Point(2, 15));
  Assert.AreEqual(TRecordText.Rect(Bounds(20, 30, 100, 17)), TRecordText.Rect(mBack));
end;

procedure TAtlasContainerWrapTests.TabOrders;
var
  mOrder: TArray<Integer>;
begin
  mOrder := ContainerWrapLogic.ByTabOrder([5, 2, 9]);
  Assert.AreEqual(1, mOrder[0]);
  Assert.AreEqual(0, mOrder[1]);
  Assert.AreEqual(2, mOrder[2]);
  mOrder := ContainerWrapLogic.UnwrapTabOrders(3, [2, 0, 1]);
  Assert.AreEqual(5, mOrder[0]);
  Assert.AreEqual(3, mOrder[1]);
  Assert.AreEqual(4, mOrder[2]);
end;

procedure TAtlasContainerWrapTests.Anchors;
const
  cL = TAtlasAnchorSide.Left;
  cT = TAtlasAnchorSide.Top;
  cR = TAtlasAnchorSide.Right;
  cB = TAtlasAnchorSide.Bottom;
begin
  Assert.AreEqual<TAtlasAnchorSet>([cL, cT], ContainerWrapLogic.ContainerAnchors([[cL, cT], [cL, cT, cR]]));
  Assert.AreEqual<TAtlasAnchorSet>([cR, cB],
    ContainerWrapLogic.ContainerAnchors([[cR, cB], [cR, cB]]), 'alle unten rechts');
  Assert.AreEqual<TAtlasAnchorSet>([cL, cT, cR], ContainerWrapLogic.ContainerAnchors([[cL, cT, cR], [cL, cT, cR]]));
  Assert.AreEqual<TAtlasAnchorSet>([cL, cT],
    ContainerWrapLogic.ContainerAnchors([[cR, cT], [cL, cB]]), 'nichts gemeinsam');
  Assert.AreEqual<TAtlasAnchorSet>([cL, cT], ContainerWrapLogic.ContainerAnchors([]));
end;

procedure TAtlasContainerWrapTests.GridOfSix;
var
  mCells: TAtlasGridCells;
begin
  mCells := ContainerWrapLogic.GridCells([Bounds(200, 10, 80, 23), Bounds(10, 12, 80, 23), Bounds(105, 9, 80, 23),
    Bounds(10, 45, 80, 23), Bounds(200, 44, 80, 23), Bounds(105, 46, 80, 23)]);
  Assert.AreEqual(3, mCells.Columns);
  Assert.AreEqual(2, mCells.Rows);
  Assert.AreEqual(1, mCells.Order[0]);
  Assert.AreEqual(2, mCells.Order[1]);
  Assert.AreEqual(0, mCells.Order[2]);
  Assert.AreEqual(3, mCells.Order[3]);
  Assert.AreEqual(5, mCells.Order[4]);
  Assert.AreEqual(4, mCells.Order[5]);
end;

procedure TAtlasContainerWrapTests.CodeReferences;
const
  cSource = 'type' + #13#10 + '  TForm1 = class(TForm)' + #13#10 + '    pnlAdresse: TPanel;' + #13#10 +
    '    pnlAdresseX: TPanel;' + #13#10 + '  end;' + #13#10 + 'begin' + #13#10 + '  // pnlAdresse ausblenden' +
    #13#10 + '  pnlAdresse.Visible := False;' + #13#10 + '  Show(pnlAdressen);' + #13#10 + '  X := PNLADRESSE;';
var
  mLines: TArray<Integer>;
begin
  mLines := ContainerWrapLogic.References(cSource, 'pnlAdresse');
  Assert.AreEqual(2, Integer(Length(mLines)));
  Assert.AreEqual(8, mLines[0]);
  Assert.AreEqual(10, mLines[1]);
end;

procedure TAtlasContainerWrapTests.Prefixes;
begin
  Assert.AreEqual('gbx', ContainerWrapLogic.PrefixFor('TGroupBox'));
  Assert.AreEqual('pnl', ContainerWrapLogic.PrefixFor('TPanel'));
  Assert.AreEqual('car', ContainerWrapLogic.PrefixFor('TCardPanel'));
end;

procedure TAtlasContainerWrapTests.UniqueNameCounts;
var
  mExists: TFunc<string, Boolean>;
begin
  mExists :=
    function(AName: string): Boolean
    begin
      Result := SameText(AName, 'pnl') or SameText(AName, 'pnl2');
    end;
  Assert.AreEqual('pnl3', WrapOrderLogic.UniqueName('pnl', mExists));
  Assert.AreEqual('gbx', WrapOrderLogic.UniqueName('gbx', mExists));
end;

procedure TAtlasContainerWrapTests.SheetNameFromContainer;
begin
  Assert.AreEqual('tshDaten', WrapOrderLogic.SheetName('pgcDaten', 'TPageControl'));
  Assert.AreEqual('tsh', WrapOrderLogic.SheetName('pgc', 'TPageControl'));
  // Ohne Präfix im Namen geht nichts verloren (#4607).
  Assert.AreEqual('tshDaten', WrapOrderLogic.SheetName('Daten', 'TPageControl'));
end;

procedure TAtlasContainerWrapTests.ClassNamesWithoutDuplicates;
var
  mNames: TArray<string>;
begin
  mNames := WrapOrderLogic.ClassNames(['TPanel', 'TGroupBox'], 'TMyPanel; tpanel, ,TMyPanel,TCard');
  Assert.AreEqual('TPanel|TGroupBox|TMyPanel|TCard', string.Join('|', mNames));
end;

procedure TAtlasContainerWrapTests.WrapStackPutsContainerAtTop;
var
  mStack: TArray<string>;
begin
  mStack := WrapOrderLogic.WrapStack(TArray<string>.Create('A', 'B', 'C', 'D'), TArray<string>.Create('b', 'C'),
    'pnl');
  Assert.AreEqual('A|pnl|D', string.Join('|', mStack));
end;

procedure TAtlasContainerWrapTests.UnwrapStackPutsChildrenInPlace;
var
  mStack: TArray<string>;
begin
  mStack := WrapOrderLogic.UnwrapStack(TArray<string>.Create('A', 'PNL', 'D'), TArray<string>.Create('B', 'C'),
    'pnl');
  Assert.AreEqual('A|B|C|D', string.Join('|', mStack));
end;

procedure TAtlasContainerWrapTests.ContainerTabOrderSmallest;
begin
  Assert.AreEqual(2, WrapOrderLogic.ContainerTabOrder(TArray<Integer>.Create(5, -1, 2, 7)));
  Assert.AreEqual(-1, WrapOrderLogic.ContainerTabOrder(TArray<Integer>.Create(-1, -1)));
  Assert.AreEqual(-1, WrapOrderLogic.ContainerTabOrder(nil));
end;

procedure TAtlasContainerWrapTests.TabbedChildrenSkipsUntabbed;
var
  mNames: TArray<string>;
  mTabs: TArray<Integer>;
begin
  WrapOrderLogic.TabbedChildren(TArray<string>.Create('Label1', 'Edit1', 'Edit2'),
    TArray<Integer>.Create(-1, 3, 1), mNames, mTabs);
  Assert.AreEqual('Edit1|Edit2', string.Join('|', mNames));
  Assert.AreEqual(2, Integer(Length(mTabs)));
  Assert.AreEqual(3, mTabs[0]);
  Assert.AreEqual(1, mTabs[1]);
end;

procedure TAtlasContainerWrapTests.ReferenceTextLimited;
var
  mText: string;
begin
  mText := WrapOrderLogic.ReferenceText('a'#13#10'  pnl.Visible := True;'#13#10'c'#13#10'pnl.Free;',
    TArray<Integer>.Create(2, 4, 9), 1);
  Assert.AreEqual(sLineBreak + '2: pnl.Visible := True;', mText);
  mText := WrapOrderLogic.ReferenceText('x'#10'y', TArray<Integer>.Create(2, 9), 10);
  Assert.AreEqual(sLineBreak + '2: y', mText);
end;

procedure TAtlasContainerWrapTests.EnclosingNothingIsEmpty;
begin
  Assert.IsTrue(TAtlasContainerWrap.Enclosing(nil).IsEmpty);
  Assert.AreEqual(TRecordText.Rect(Bounds(5, 6, 30, 40)),
    TRecordText.Rect(TAtlasContainerWrap.Enclosing([Bounds(5, 6, 30, 40)])));
end;

procedure TAtlasContainerWrapTests.ContainerForHosting;
var
  mWrap: IAtlasContainerWrap;
  mRect: TRect;
  mCells: TAtlasGridCells;
begin
  mWrap := TAtlasContainerWrap.Create;
  mRect := mWrap.ContainerBounds([Bounds(20, 30, 100, 17)], 4, 10);
  Assert.AreEqual(TRecordText.Rect(Rect(16, 16, 124, 51)), TRecordText.Rect(mRect), 'Abstand und Beschriftung');
  mRect := mWrap.IntoContainer(Bounds(20, 30, 10, 10), Rect(12, 7, 50, 50), Point(2, 3));
  Assert.AreEqual(TRecordText.Rect(Bounds(6, 20, 10, 10)), TRecordText.Rect(mRect));
  mRect := mWrap.OutOfContainer(mRect, Rect(12, 7, 50, 50), Point(2, 3));
  Assert.AreEqual(TRecordText.Rect(Bounds(20, 30, 10, 10)), TRecordText.Rect(mRect));
  Assert.AreEqual(2, mWrap.ByTabOrder([4, 6, 1])[0]);
  Assert.AreEqual(8, mWrap.UnwrapTabOrders(7, [1, 0])[0]);
  Assert.AreEqual<TAtlasAnchorSet>([TAtlasAnchorSide.Right, TAtlasAnchorSide.Top],
    mWrap.ContainerAnchors([[TAtlasAnchorSide.Right, TAtlasAnchorSide.Top]]));
  mCells := mWrap.GridCells([Bounds(100, 0, 50, 20), Bounds(0, 0, 50, 20)]);
  Assert.AreEqual(2, mCells.Columns);
  Assert.AreEqual(1, mCells.Rows);
  Assert.AreEqual(1, mCells.Order[0], 'links zuerst');
  Assert.AreEqual(1, Integer(Length(mWrap.References('a'#13#10'pnlX.Free;', 'pnlX'))));
  Assert.AreEqual('gbx', mWrap.PrefixFor('TGroupBox'));
end;

procedure TAtlasContainerWrapTests.OrderForHosting;
var
  mOrder: IAtlasWrapOrder;
  mNames: TArray<string>;
  mTabs: TArray<Integer>;
  mExists: TFunc<string, Boolean>;
begin
  mOrder := TAtlasWrapOrder.Create;
  mExists :=
    function(AName: string): Boolean
    begin
      Result := SameText(AName, 'pnl');
    end;
  Assert.AreEqual('pnl2', mOrder.UniqueName('pnl', mExists));
  Assert.AreEqual('tshKunde', mOrder.SheetName('pgcKunde', 'TPageControl'));
  Assert.AreEqual('TPanel|TMy', string.Join('|', mOrder.ClassNames(['TPanel'], 'TMy')));
  Assert.AreEqual('pnl|C', string.Join('|', mOrder.WrapStack(['A', 'B', 'C'], ['A', 'B'], 'pnl')));
  Assert.AreEqual('A|B|C', string.Join('|', mOrder.UnwrapStack(['pnl', 'C'], ['A', 'B'], 'pnl')));
  Assert.AreEqual(3, mOrder.ContainerTabOrder([9, 3]));
  mOrder.TabbedChildren(['Label1', 'Edit1'], [-1, 4], mNames, mTabs);
  Assert.AreEqual('Edit1', string.Join('|', mNames));
  Assert.AreEqual(4, mTabs[0]);
  Assert.AreEqual(sLineBreak + '1: x', mOrder.ReferenceText('x', [1], 5));
end;

end.
