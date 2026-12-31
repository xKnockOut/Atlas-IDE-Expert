unit Atlas.IDE.Designer.Forms.Internals.NearAlign.Tests;

// Tests für fast bündige Kanten (#746): linke, rechte, obere und untere Kante,
// Grundlinie, Mehrheit und Gleichstand, Toleranz, Abstand quer zur Kante,
// Ausnahmen, Skip, Beheben und die Ausnahmen als JSON.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasNearAlignTests = class
  public
    [Test]
    procedure LeftMajorityWins;
    [Test]
    procedure RightOneOff;
    [Test]
    procedure OutsideTolerance;
    [Test]
    procedure ExactIsNotReported;
    [Test]
    procedure TieTakesOlder;
    [Test]
    procedure FarApartIgnored;
    [Test]
    procedure TopAndBottomInRow;
    [Test]
    procedure BaselineOnlyWhenOn;
    [Test]
    procedure ExceptionsAndSkip;
    [Test]
    procedure FixMovesAndResizes;
    [Test]
    procedure FixBaselineYieldsToTop;
    [Test]
    procedure ExceptionsJson;
    [Test]
    procedure ExceptionsRemoveNames;
    [Test]
    procedure PlainNamesAreRemoved;
    [Test]
    procedure RenamedNameKeepsItsKeys;
    [Test]
    procedure BaselineAloneMovesControl;
    [Test]
    procedure FindsAndFixesForHosting;
    [Test]
    procedure StoredExceptionsServeHosting;
  end;

implementation

uses
  System.Types,
  System.SysUtils,
  Atlas.IDE.Designer.Forms.Internals.NearAlign,
  Atlas.IDE.Designer.Forms.Contract.NearAlign,
  Atlas.Tests.RecordText;

/// <summary>Prüfling als IAtlasNearAlign.</summary>
function NearAlignLogic: IAtlasNearAlign;
begin
  Result := TAtlasNearAlign.Create;
end;

function Item(const AName: string; ALeft, ATop, AWidth, AHeight: Integer): TAtlasAlignItem;
begin
  Result := TAtlasAlignItem.Create(AName, Bounds(ALeft, ATop, AWidth, AHeight), -1, False);
end;

function Count(const AFindings: TArray<TAtlasNearFinding>; AEdge: TAtlasEdge): Integer;
var
  mFinding: TAtlasNearFinding;
begin
  Result := 0;
  for mFinding in AFindings do
  begin
    if mFinding.Edge = AEdge then
    begin
      Inc(Result);
    end;
  end;
end;

function FindingOf(const AFindings: TArray<TAtlasNearFinding>; AItem: Integer; AEdge: TAtlasEdge;
  out AFinding: TAtlasNearFinding): Boolean;
var
  mFinding: TAtlasNearFinding;
begin
  for mFinding in AFindings do
  begin
    if (mFinding.Item = AItem) and (mFinding.Edge = AEdge) then
    begin
      AFinding := mFinding;
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Drei Edits untereinander, Breite 200.</summary>
function Column(ALeft1, ALeft2, ALeft3: Integer): TArray<TAtlasAlignItem>;
begin
  Result := [Item('edtName', ALeft1, 10, 200, 21), Item('edtFax', ALeft2, 40, 200, 21),
    Item('edtMail', ALeft3, 70, 200, 21)];
end;

{ TAtlasNearAlignTests }

procedure TAtlasNearAlignTests.LeftMajorityWins;
var
  mFindings: TArray<TAtlasNearFinding>;
  mFinding: TAtlasNearFinding;
begin
  mFindings := NearAlignLogic.Find(Column(90, 92, 90), 3, True, nil);
  Assert.AreEqual(1, Count(mFindings, TAtlasEdge.Left));
  Assert.IsTrue(FindingOf(mFindings, 1, TAtlasEdge.Left, mFinding));
  Assert.AreEqual(92, mFinding.Value);
  Assert.AreEqual(90, mFinding.Target);
  Assert.AreEqual(-2, mFinding.Offset);
end;

procedure TAtlasNearAlignTests.RightOneOff;
var
  mItems: TArray<TAtlasAlignItem>;
  mFindings: TArray<TAtlasNearFinding>;
  mFinding: TAtlasNearFinding;
begin
  mItems := Column(90, 90, 90);
  mItems[2].Bounds.Right := 289;
  mFindings := NearAlignLogic.Find(mItems, 3, True, nil);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.IsTrue(FindingOf(mFindings, 2, TAtlasEdge.Right, mFinding));
  Assert.AreEqual(290, mFinding.Target);
end;

procedure TAtlasNearAlignTests.OutsideTolerance;
begin
  Assert.AreEqual(0, Integer(Length(NearAlignLogic.Find(Column(90, 94, 90), 3, True, nil))));
  Assert.AreEqual(2, Integer(Length(NearAlignLogic.Find(Column(90, 94, 90), 4, True, nil))));
end;

procedure TAtlasNearAlignTests.ExactIsNotReported;
begin
  Assert.AreEqual(0, Integer(Length(NearAlignLogic.Find(Column(90, 90, 90), 3, True, nil))));
end;

procedure TAtlasNearAlignTests.TieTakesOlder;
var
  mFindings: TArray<TAtlasNearFinding>;
  mFinding: TAtlasNearFinding;
begin
  // Zwei Edits mit 90 und 92: das ältere (Index 0) gibt die Flucht vor.
  mFindings := NearAlignLogic.Find([Item('a', 90, 10, 100, 21), Item('b', 92, 40, 98, 21)], 3, True, nil);
  Assert.AreEqual(1, Count(mFindings, TAtlasEdge.Left));
  Assert.IsTrue(FindingOf(mFindings, 1, TAtlasEdge.Left, mFinding));
  Assert.AreEqual(90, mFinding.Target);
end;

procedure TAtlasNearAlignTests.FarApartIgnored;
begin
  Assert.AreEqual(0, Integer(Length(NearAlignLogic.Find([Item('a', 90, 10, 100, 21), Item('b', 92, 400, 98, 21)], 3,
    True, nil))));
end;

procedure TAtlasNearAlignTests.TopAndBottomInRow;
var
  mFindings: TArray<TAtlasNearFinding>;
  mFinding: TAtlasNearFinding;
begin
  // Drei Knöpfe nebeneinander, der mittlere 1 Pixel tiefer.
  mFindings := NearAlignLogic.Find([Item('b1', 10, 100, 75, 25), Item('b2', 90, 101, 75, 25),
    Item('b3', 170, 100, 75, 25)], 3, True, nil);
  Assert.IsTrue(FindingOf(mFindings, 1, TAtlasEdge.Top, mFinding));
  Assert.AreEqual(-1, mFinding.Offset);
  Assert.IsTrue(FindingOf(mFindings, 1, TAtlasEdge.Bottom, mFinding));
  Assert.AreEqual(125, mFinding.Target);
  Assert.AreEqual(2, Integer(Length(mFindings)));
end;

procedure TAtlasNearAlignTests.BaselineOnlyWhenOn;
var
  mItems: TArray<TAtlasAlignItem>;
  mFinding: TAtlasNearFinding;
begin
  // Label und Edit nebeneinander: Ober- und Unterkanten weit auseinander, Grundlinie 1 daneben.
  mItems := [TAtlasAlignItem.Create('lblName', Bounds(10, 15, 40, 11), 25, False),
    TAtlasAlignItem.Create('edtName', Bounds(60, 10, 100, 21), 26, False)];
  Assert.AreEqual(0, Integer(Length(NearAlignLogic.Find(mItems, 3, False, nil))));
  Assert.IsTrue(FindingOf(NearAlignLogic.Find(mItems, 3, True, nil), 1, TAtlasEdge.Baseline, mFinding));
  Assert.AreEqual(25, mFinding.Target);
end;

procedure TAtlasNearAlignTests.ExceptionsAndSkip;
var
  mItems: TArray<TAtlasAlignItem>;
begin
  mItems := Column(90, 92, 90);
  Assert.AreEqual(0, Integer(Length(NearAlignLogic.Find(mItems, 3, True, ['EDTFAX.left', 'edtFax.right']))));
  mItems[1].Skip := True;
  Assert.AreEqual(0, Integer(Length(NearAlignLogic.Find(mItems, 3, True, nil))));
  Assert.AreEqual('edtFax.left', NearAlignLogic.KeyOf('edtFax', TAtlasEdge.Left));
end;

procedure TAtlasNearAlignTests.FixMovesAndResizes;
var
  mItems: TArray<TAtlasAlignItem>;
  mRects: TArray<TRect>;
begin
  // edtFax 2 zu weit rechts und dabei rechts bündig: verschieben, dann die Breite auf die Flucht.
  mItems := Column(90, 92, 90);
  mItems[1].Bounds.Right := 289;
  mRects := NearAlignLogic.FixAll(mItems, NearAlignLogic.Find(mItems, 3, True, nil));
  Assert.AreEqual(90, mRects[1].Left);
  Assert.AreEqual(290, mRects[1].Right);
  Assert.AreEqual(40, mRects[1].Top);
  Assert.AreEqual(TRecordText.Rect(mItems[0].Bounds), TRecordText.Rect(mRects[0]));
end;

procedure TAtlasNearAlignTests.FixBaselineYieldsToTop;
var
  mItems: TArray<TAtlasAlignItem>;
  mRects: TArray<TRect>;
begin
  mItems := [TAtlasAlignItem.Create('a', Bounds(10, 10, 60, 21), 26, False),
    TAtlasAlignItem.Create('b', Bounds(80, 11, 60, 21), 28, False),
    TAtlasAlignItem.Create('c', Bounds(150, 10, 60, 21), 26, False)];
  mRects := NearAlignLogic.FixAll(mItems, NearAlignLogic.Find(mItems, 3, True, nil));
  Assert.AreEqual(10, mRects[1].Top);
  Assert.AreEqual(31, mRects[1].Bottom);
end;

procedure TAtlasNearAlignTests.ExceptionsJson;
var
  mExceptions, mLoaded: TAtlasNearExceptions;
begin
  mExceptions := nil;
  mLoaded := nil;
  try
    mExceptions := TAtlasNearExceptions.Create;
    mLoaded := TAtlasNearExceptions.Create;
    mExceptions.Add('Form1.dfm', ['edtFax.left', 'edtFax.left', 'btnOk.top']);
    Assert.IsTrue(mExceptions.Changed);
    Assert.AreEqual(2, Integer(Length(mExceptions.Keys('FORM1.DFM'))));
    Assert.IsTrue(mLoaded.LoadJson(mExceptions.ToJson));
    Assert.AreEqual(2, Integer(Length(mLoaded.Keys('form1.dfm'))));
    Assert.AreEqual('btnOk.top', mLoaded.Keys('Form1.dfm')[1]);
    Assert.IsFalse(mLoaded.Changed);
    Assert.IsFalse(mLoaded.LoadJson('kein json'));
    Assert.AreEqual(0, Integer(Length(mLoaded.Keys('Form1.dfm'))));
  finally
    mLoaded.Free;
    mExceptions.Free;
  end;
end;

procedure TAtlasNearAlignTests.ExceptionsRemoveNames;
var
  mExceptions: TAtlasNearExceptions;
begin
  mExceptions := TAtlasNearExceptions.Create;
  try
    mExceptions.Add('Form1.dfm', ['edtFax.left', 'edtFax.right', 'edtFaxNr.top', 'btnOk.top']);
    mExceptions.Changed := False;
    Assert.AreEqual(2, mExceptions.RemoveNames('Form1.dfm', ['edtFax']));
    Assert.IsTrue(mExceptions.Changed);
    Assert.AreEqual(2, Integer(Length(mExceptions.Keys('Form1.dfm'))));
    Assert.AreEqual(0, mExceptions.RemoveNames('Form2.dfm', ['edtFax']));
  finally
    mExceptions.Free;
  end;
end;

procedure TAtlasNearAlignTests.BaselineAloneMovesControl;
var
  mFinding: TAtlasNearFinding;
  mRects: TArray<TRect>;
begin
  // Ohne Fund für die Oberkante gilt die Grundlinie: das Steuerelement wandert um den Versatz.
  mFinding.Item := 0;
  mFinding.Edge := TAtlasEdge.Baseline;
  mFinding.Value := 28;
  mFinding.Target := 26;
  mRects := NearAlignLogic.FixAll([Item('lblName', 10, 12, 60, 21)], [mFinding]);
  Assert.AreEqual(10, mRects[0].Top);
  Assert.AreEqual(31, mRects[0].Bottom);
  Assert.AreEqual(10, mRects[0].Left);
end;

procedure TAtlasNearAlignTests.FindsAndFixesForHosting;
var
  mAlign: IAtlasNearAlign;
  mItems: TArray<TAtlasAlignItem>;
  mFindings: TArray<TAtlasNearFinding>;
  mRects: TArray<TRect>;
begin
  mAlign := TAtlasNearAlign.Create;
  Assert.AreEqual('baseline', mAlign.EdgeName(TAtlasEdge.Baseline));
  Assert.AreEqual('right', mAlign.EdgeName(TAtlasEdge.Right));
  Assert.AreEqual('edtFax.bottom', mAlign.KeyOf('edtFax', TAtlasEdge.Bottom));
  mItems := Column(90, 92, 90);
  mFindings := mAlign.Find(mItems, 3, True, nil);
  Assert.AreEqual(1, Count(mFindings, TAtlasEdge.Left));
  Assert.AreEqual(0, Integer(Length(mAlign.Find(mItems, 1, True, nil))));
  Assert.AreEqual(0, Count(mAlign.Find(mItems, 3, True, ['edtFax.left']), TAtlasEdge.Left));
  mRects := mAlign.FixAll(mItems, mFindings);
  Assert.AreEqual(90, mRects[1].Left);
  Assert.AreEqual(290, mRects[1].Right);
end;

procedure TAtlasNearAlignTests.StoredExceptionsServeHosting;
var
  mExceptions, mLoaded: IAtlasNearExceptions;
  mStores: IAtlasNearExceptionStores;
begin
  mStores := TAtlasNearExceptionStores.Create;
  mExceptions := mStores.New;
  mLoaded := mStores.New;
  mExceptions.Add('Form1.dfm', ['edtFax.left', 'edtFaxNr.top', 'btnOk.top']);
  Assert.IsTrue(mExceptions.Changed);
  mExceptions.Changed := False;
  Assert.IsFalse(mExceptions.Changed);
  Assert.AreEqual(1, mExceptions.RemoveNames('form1.dfm', ['edtFax']));
  Assert.IsTrue(mExceptions.Changed);
  Assert.AreEqual('edtFaxNr.top,btnOk.top', string.Join(',', mExceptions.Keys('Form1.dfm')));
  Assert.IsTrue(mLoaded.LoadJson(mExceptions.ToJson));
  Assert.AreEqual('edtFaxNr.top,btnOk.top', string.Join(',', mLoaded.Keys('FORM1.DFM')));
  Assert.IsFalse(mLoaded.Changed);
  Assert.IsFalse(mLoaded.LoadJson('[]'));
  Assert.AreEqual(0, Integer(Length(mLoaded.Keys('Form1.dfm'))));
end;

procedure TAtlasNearAlignTests.PlainNamesAreRemoved;
var
  mExceptions: IAtlasNearExceptions;
begin
  // Gelöste Label-Paare stehen als reiner Name in derselben Liste.
  mExceptions := TAtlasNearExceptions.Create;
  mExceptions.Add('Form1.dfm', ['lblFax', 'lblFaxNr']);
  Assert.AreEqual(1, mExceptions.RemoveNames('Form1.dfm', ['LBLFAX']));
  Assert.AreEqual('lblFaxNr', string.Join(',', mExceptions.Keys('Form1.dfm')));
end;

procedure TAtlasNearAlignTests.RenamedNameKeepsItsKeys;
var
  mExceptions: IAtlasNearExceptions;
begin
  mExceptions := TAtlasNearExceptions.Create;
  mExceptions.Add('Form1.dfm', ['lblFax', 'lblFax.left', 'lblFaxNr']);
  mExceptions.Changed := False;
  mExceptions.RenameName('Form1.dfm', 'btnOk', 'btnSave');
  Assert.IsFalse(mExceptions.Changed);
  mExceptions.RenameName('Form1.dfm', 'lblFax', 'lblTelefax');
  Assert.IsTrue(mExceptions.Changed);
  Assert.AreEqual('lblTelefax,lblTelefax.left,lblFaxNr', string.Join(',', mExceptions.Keys('Form1.dfm')));
end;

end.
