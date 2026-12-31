unit Atlas.IDE.Designer.Forms.Internals.Reparent.Tests;

// Tests für das Umhängen in einen vorhandenen Container (#2565): Ziele, Lage (bildschirmgleich bzw. links oben,
// nie außerhalb), Anker-Befunde, zweites alClient und TabOrder nach Lesereihenfolge.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasReparentTests = class
  public
    [Test]
    procedure TargetMustDiffer;
    [Test]
    procedure TargetNotInsideMoving;
    [Test]
    procedure KeepsScreenPositionWhenInside;
    [Test]
    procedure TopLeftWhenOutside;
    [Test]
    procedure GroupKeepsRelativePosition;
    [Test]
    procedure NeverRightOfTarget;
    [Test]
    procedure AnchorRightTooWide;
    [Test]
    procedure SecondClientBlocks;
    [Test]
    procedure FirstClientAllowed;
    [Test]
    procedure TabOrderByReadingOrder;
    [Test]
    procedure TabOrderKeepsExistingSequence;
    [Test]
    procedure UntabbedStaysOut;
    [Test]
    procedure AnchorBottomTooHigh;
    [Test]
    procedure PlansForHosting;
  end;

implementation

uses
  System.Types,
  Atlas.IDE.Designer.Forms.Contract.Anchors,
  Atlas.IDE.Designer.Forms.Contract.Reparent,
  Atlas.IDE.Designer.Forms.Internals.Reparent;

/// <summary>Prüfling als IAtlasReparent.</summary>
function ReparentLogic: IAtlasReparent;
begin
  Result := TAtlasReparent.Create;
end;

function Item(const AName: string; const ABounds: TRect; ATab: Integer): TAtlasReparentItem;
begin
  Result := TAtlasReparentItem.Create(AName, ABounds, [TAtlasAnchorSide.Left, TAtlasAnchorSide.Top],
    TAtlasReparentAlign.None, ATab);
end;

{ TAtlasReparentTests }

procedure TAtlasReparentTests.TargetMustDiffer;
begin
  Assert.IsFalse(ReparentLogic.CanTarget(['btnLeeren'], ['pnlKopf', 'frmKunden'], 'pnlKopf'), 'bisheriges Parent');
  Assert.IsTrue(ReparentLogic.CanTarget(['btnLeeren'], ['pnlWerkzeuge', 'frmKunden'], 'pnlKopf'));
  Assert.IsFalse(ReparentLogic.CanTarget(nil, ['pnlWerkzeuge'], 'pnlKopf'), 'nichts zu verschieben');
end;

procedure TAtlasReparentTests.TargetNotInsideMoving;
begin
  Assert.IsFalse(ReparentLogic.CanTarget(['pnlKopf'], ['pnlKopf', 'frmKunden'], 'frmKunden'), 'sich selbst');
  Assert.IsFalse(ReparentLogic.CanTarget(['pnlKopf'], ['gbxInnen', 'PNLKOPF', 'frmKunden'], 'frmKunden'),
    'eigenes Kind');
end;

procedure TAtlasReparentTests.KeepsScreenPositionWhenInside;
var
  mRects: TArray<TRect>;
begin
  mRects := TAtlasReparent.Placement([Bounds(120, 60, 75, 25)], Rect(100, 40, 400, 200), 8);
  Assert.AreEqual(20, mRects[0].Left);
  Assert.AreEqual(20, mRects[0].Top);
  Assert.AreEqual(75, mRects[0].Width);
end;

procedure TAtlasReparentTests.TopLeftWhenOutside;
var
  mRects: TArray<TRect>;
begin
  mRects := TAtlasReparent.Placement([Bounds(500, 300, 75, 25)], Rect(100, 40, 400, 200), 8);
  Assert.AreEqual(8, mRects[0].Left);
  Assert.AreEqual(8, mRects[0].Top);
end;

procedure TAtlasReparentTests.GroupKeepsRelativePosition;
var
  mRects: TArray<TRect>;
begin
  mRects := TAtlasReparent.Placement([Bounds(500, 300, 75, 25), Bounds(590, 340, 75, 25)], Rect(100, 40, 400, 200),
    8);
  Assert.AreEqual(8, mRects[0].Left);
  Assert.AreEqual(8, mRects[0].Top);
  Assert.AreEqual(98, mRects[1].Left);
  Assert.AreEqual(48, mRects[1].Top);
end;

procedure TAtlasReparentTests.NeverRightOfTarget;
var
  mRects: TArray<TRect>;
begin
  // Ziel 100 breit, Steuerelement 95: mit 8 Abstand stünde es 3 Pixel über, also weiter nach links.
  mRects := TAtlasReparent.Placement([Bounds(500, 300, 95, 20)], Rect(0, 0, 100, 100), 8);
  Assert.AreEqual(5, mRects[0].Left);
  Assert.AreEqual(100, mRects[0].Right);
  // Breiter als das Ziel: links bündig, nie links hinaus.
  mRects := TAtlasReparent.Placement([Bounds(500, 300, 150, 20)], Rect(0, 0, 100, 100), 8);
  Assert.AreEqual(0, mRects[0].Left);
end;

procedure TAtlasReparentTests.AnchorRightTooWide;
var
  mItem: TAtlasReparentItem;
  mPlan: TAtlasReparentPlan;
begin
  mItem := TAtlasReparentItem.Create('edtSuche', Bounds(500, 300, 150, 20), [TAtlasAnchorSide.Left,
    TAtlasAnchorSide.Top, TAtlasAnchorSide.Right], TAtlasReparentAlign.None, 0);
  mPlan := ReparentLogic.Plan([mItem], nil, Rect(0, 0, 100, 100), 8, False);
  Assert.IsFalse(mPlan.Blocked);
  Assert.AreEqual(1, Integer(Length(mPlan.Notes)));
  Assert.AreEqual('edtSuche', mPlan.Notes[0].Name);
  Assert.IsTrue(mPlan.Notes[0].Kind = TAtlasReparentNoteKind.AnchorRight);
  mItem.Anchors := [TAtlasAnchorSide.Left, TAtlasAnchorSide.Top];
  mPlan := ReparentLogic.Plan([mItem], nil, Rect(0, 0, 100, 100), 8, False);
  Assert.AreEqual(0, Integer(Length(mPlan.Notes)), 'links verankert: kein Befund');
end;

procedure TAtlasReparentTests.SecondClientBlocks;
var
  mMoving, mExisting: TAtlasReparentItem;
  mPlan: TAtlasReparentPlan;
begin
  mMoving := Item('memNotiz', Bounds(0, 0, 50, 50), 0);
  mMoving.Align := TAtlasReparentAlign.Client;
  mExisting := Item('grdDaten', Bounds(0, 0, 100, 100), 0);
  mExisting.Align := TAtlasReparentAlign.Client;
  mPlan := ReparentLogic.Plan([mMoving], [mExisting], Rect(0, 0, 100, 100), 8, False);
  Assert.IsTrue(mPlan.Blocked);
  Assert.AreEqual(1, Integer(Length(mPlan.Notes)));
  Assert.IsTrue(mPlan.Notes[0].Kind = TAtlasReparentNoteKind.SecondClient);
  Assert.AreEqual(0, Integer(Length(mPlan.Bounds)), 'nicht still gesetzt');
end;

procedure TAtlasReparentTests.FirstClientAllowed;
var
  mMoving: TAtlasReparentItem;
  mPlan: TAtlasReparentPlan;
begin
  mMoving := Item('memNotiz', Bounds(0, 0, 50, 50), 0);
  mMoving.Align := TAtlasReparentAlign.Client;
  mPlan := ReparentLogic.Plan([mMoving], [Item('btnOk', Bounds(0, 0, 20, 20), 0)], Rect(0, 0, 100, 100), 8,
    False);
  Assert.IsFalse(mPlan.Blocked);
  Assert.AreEqual(1, Integer(Length(mPlan.Bounds)));
end;

procedure TAtlasReparentTests.TabOrderByReadingOrder;
var
  mPlan: TAtlasReparentPlan;
begin
  // Im Ziel (Client 100,100 – 400,300): btnUebernehmen oben, btnSchliessen unten; btnLeeren landet dazwischen.
  mPlan := ReparentLogic.Plan([Item('btnLeeren', Bounds(120, 160, 75, 25), 3)],
    [Item('btnUebernehmen', Bounds(120, 110, 75, 25), 0), Item('btnSchliessen', Bounds(120, 220, 75, 25), 1)],
    Rect(100, 100, 400, 300), 8, False);
  Assert.AreEqual(3, Integer(Length(mPlan.TabOrders)));
  Assert.AreEqual('btnUebernehmen', mPlan.TabOrders[0].Name);
  Assert.AreEqual('btnLeeren', mPlan.TabOrders[1].Name);
  Assert.AreEqual(1, mPlan.TabOrders[1].Order);
  Assert.AreEqual('btnSchliessen', mPlan.TabOrders[2].Name);
  Assert.AreEqual(2, mPlan.TabOrders[2].Order);
end;

procedure TAtlasReparentTests.TabOrderKeepsExistingSequence;
var
  mPlan: TAtlasReparentPlan;
begin
  // Die Kinder des Ziels stehen gegen die Lesereihenfolge (unteres zuerst); das bleibt so.
  mPlan := ReparentLogic.Plan([Item('edtNeu', Bounds(0, 0, 50, 20), 0)],
    [Item('edtUnten', Bounds(0, 80, 50, 20), 0), Item('edtOben', Bounds(0, 40, 50, 20), 1)],
    Rect(0, 0, 200, 200), 8, False);
  Assert.AreEqual('edtNeu', mPlan.TabOrders[0].Name);
  Assert.AreEqual('edtUnten', mPlan.TabOrders[1].Name);
  Assert.AreEqual('edtOben', mPlan.TabOrders[2].Name);
end;

procedure TAtlasReparentTests.UntabbedStaysOut;
var
  mPlan: TAtlasReparentPlan;
begin
  mPlan := ReparentLogic.Plan([Item('lblName', Bounds(0, 0, 50, 20), -1), Item('edtName', Bounds(60, 0, 50, 20),
    5)], [Item('shpRahmen', Bounds(0, 40, 50, 20), -1)], Rect(0, 0, 200, 200), 8, False);
  Assert.AreEqual(1, Integer(Length(mPlan.TabOrders)));
  Assert.AreEqual('edtName', mPlan.TabOrders[0].Name);
  Assert.AreEqual(0, mPlan.TabOrders[0].Order);
end;

procedure TAtlasReparentTests.AnchorBottomTooHigh;
var
  mItem: TAtlasReparentItem;
  mPlan: TAtlasReparentPlan;
begin
  // Unten verankert und höher als das Ziel: der Abstand nach unten würde negativ.
  mItem := TAtlasReparentItem.Create('memNotiz', Bounds(10, 10, 60, 150), [TAtlasAnchorSide.Left,
    TAtlasAnchorSide.Top, TAtlasAnchorSide.Bottom], TAtlasReparentAlign.None, 0);
  mPlan := ReparentLogic.Plan([mItem], nil, Rect(0, 0, 100, 100), 8, False);
  Assert.AreEqual(1, Integer(Length(mPlan.Notes)));
  Assert.AreEqual('memNotiz', mPlan.Notes[0].Name);
  Assert.IsTrue(mPlan.Notes[0].Kind = TAtlasReparentNoteKind.AnchorBottom);
  mItem.Align := TAtlasReparentAlign.Client;
  mPlan := ReparentLogic.Plan([mItem], nil, Rect(0, 0, 100, 100), 8, False);
  Assert.AreEqual(0, Integer(Length(mPlan.Notes)), 'ausgerichtet: Anchors wirken nicht');
end;

procedure TAtlasReparentTests.PlansForHosting;
var
  mReparent: IAtlasReparent;
  mPlan: TAtlasReparentPlan;
begin
  mReparent := TAtlasReparent.Create;
  Assert.IsFalse(mReparent.CanTarget(['btnLeeren'], ['pnlKopf', 'frmKunden'], 'pnlKopf'), 'bisheriges Parent');
  Assert.IsTrue(mReparent.CanTarget(['btnLeeren'], ['pnlWerkzeuge', 'frmKunden'], 'pnlKopf'));
  Assert.IsFalse(mReparent.CanTarget(['pnlKopf'], ['gbxInnen', 'pnlKopf'], 'frmKunden'), 'eigenes Kind');
  mPlan := mReparent.Plan([Item('btnOk', Bounds(10, 10, 75, 25), 0)], nil, Rect(0, 0, 100, 100), 8, False);
  Assert.IsFalse(mPlan.Blocked);
  Assert.AreEqual(1, Integer(Length(mPlan.Bounds)));
  Assert.AreEqual(0, Integer(Length(mPlan.Notes)));
end;

end.
