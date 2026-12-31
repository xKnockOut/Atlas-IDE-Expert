unit Atlas.IDE.Designer.Forms.Internals.DuplicateRow.Tests;

// Tests für „In Reihe duplizieren“ (#736): Lage in beiden Richtungen,
// erkannter Abstand, Namen aus Liste und Zähler, Captions, TabOrder,
// FocusControl und Überlauf samt Verschieben.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasDuplicateRowTests = class
  public
    [Test]
    procedure ListGivesCount;
    [Test]
    procedure LayoutDown;
    [Test]
    procedure LayoutRight;
    [Test]
    procedure GapFromNeighbour;
    [Test]
    procedure NamesFromList;
    [Test]
    procedure NamesCounted;
    [Test]
    procedure NamesUnique;
    [Test]
    procedure Captions;
    [Test]
    procedure TabOrderBehindOriginal;
    [Test]
    procedure FocusControlPointsToCopy;
    [Test]
    procedure Overflow;
    [Test]
    procedure PushFollowers;
    [Test]
    procedure SkipsNameAndPosition;
    [Test]
    procedure TabSequenceStable;
    [Test]
    procedure GapScaledLikeMulDiv;
    [Test]
    procedure ShiftEntryAndPreview;
    [Test]
    procedure PlaceInMovesCopyIntoParentOfOriginal;
    [Test]
    procedure PlaceInKeepsCopyAlreadyInParent;
    [Test]
    procedure PlaceInIgnoresMissingParentAndComponent;
    [Test]
    procedure PlaceInLeavesComponentWithoutParentAlone;
    [Test]
    procedure IdentifierSpellsUmlauts;
    [Test]
    procedure GapToNeighbourOnTheLeft;
    [Test]
    procedure NamesCopiesForHosting;
    [Test]
    procedure PlacesCopiesForHosting;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  System.Types,
  Atlas.IDE.Designer.Forms.Internals.DuplicateRow,
  Atlas.IDE.Designer.Forms.Contract.DuplicateRow;

/// <summary>Prüfling als IAtlasDuplicateRow.</summary>
function DuplicateRowLogic: IAtlasDuplicateRow;
begin
  Result := TAtlasDuplicateRow.Create;
end;

type
  /// <summary>Komponente mit Elternelement, ohne VCL (wie ein Steuerelement für GetParentComponent).</summary>
  TAtlasPlaceChild = class(TComponent)
  private
    FParent: TComponent;
  protected
    procedure SetParentComponent(AParent: TComponent); override;
  public
    function GetParentComponent: TComponent; override;
    function HasParent: Boolean; override;
  end;

procedure TAtlasPlaceChild.SetParentComponent(AParent: TComponent);
begin
  FParent := AParent;
end;

function TAtlasPlaceChild.GetParentComponent: TComponent;
begin
  Result := FParent;
end;

function TAtlasPlaceChild.HasParent: Boolean;
begin
  Result := True;
end;

function Request(const AGroup, AClient: TRect; const AOthers: TArray<TRect>; ADirection: TAtlasDuplicateDirection;
  ACount: Integer): TAtlasDuplicateRequest;
begin
  Result.Group := AGroup;
  Result.Client := AClient;
  Result.Others := AOthers;
  Result.Direction := ADirection;
  Result.Gap := 8;
  Result.Count := ACount;
  Result.Push := False;
end;

{ TAtlasDuplicateRowTests }

procedure TAtlasDuplicateRowTests.ListGivesCount;
var
  mList: TArray<string>;
begin
  mList := DuplicateRowLogic.ParseList(' Fax, Mobil;Privat ,, ');
  Assert.AreEqual(3, Integer(Length(mList)));
  Assert.AreEqual('Mobil', mList[1]);
  Assert.AreEqual(3, DuplicateRowLogic.CopyCount(mList, 7), 'Liste geht vor');
  Assert.AreEqual(2, DuplicateRowLogic.CopyCount(nil, 2));
  Assert.AreEqual(1, DuplicateRowLogic.CopyCount(nil, 0), 'mindestens eine');
end;

procedure TAtlasDuplicateRowTests.LayoutDown;
var
  mLayout: TAtlasDuplicateLayout;
  mGroup: TRect;
begin
  mGroup := DuplicateRowLogic.UnionOf([Rect(8, 40, 80, 57), Rect(90, 37, 250, 60)]);
  Assert.AreEqual(37, mGroup.Top);
  Assert.AreEqual(250, mGroup.Right);
  mLayout := DuplicateRowLogic.Layout(Request(mGroup, Rect(0, 0, 400, 300), nil, TAtlasDuplicateDirection.Down, 3));
  Assert.AreEqual(3, Integer(Length(mLayout.Copies)));
  Assert.AreEqual(68, mLayout.Copies[0].Top, '37 + 23 + 8');
  Assert.AreEqual(130, mLayout.Copies[2].Top, 'gleicher Abstand');
  Assert.AreEqual(8, mLayout.Copies[2].Left);
  Assert.IsFalse(mLayout.AnyBad);
end;

procedure TAtlasDuplicateRowTests.LayoutRight;
var
  mOffset: TPoint;
begin
  mOffset := TAtlasDuplicateRow.Offset(Rect(10, 10, 110, 35), TAtlasDuplicateDirection.Right, 6, 1);
  Assert.AreEqual(212, mOffset.X, '2 * (100 + 6)');
  Assert.AreEqual(0, mOffset.Y);
end;

procedure TAtlasDuplicateRowTests.GapFromNeighbour;
begin
  Assert.AreEqual(6, DuplicateRowLogic.DetectGap(Rect(8, 40, 250, 60), [Rect(8, 10, 250, 34), Rect(8, 90, 250, 110),
    Rect(300, 61, 350, 70)], TAtlasDuplicateDirection.Down), 'darüber 6, darunter 30, daneben zählt nicht');
  Assert.AreEqual(12, DuplicateRowLogic.DetectGap(Rect(8, 40, 100, 60), [Rect(112, 40, 200, 60)],
    TAtlasDuplicateDirection.Right));
  Assert.AreEqual(-1, DuplicateRowLogic.DetectGap(Rect(8, 40, 100, 60), [Rect(200, 100, 300, 120)],
    TAtlasDuplicateDirection.Down), 'kein Nachbar');
end;

procedure TAtlasDuplicateRowTests.NamesFromList;
var
  mNames: TArray<TArray<string>>;
  mRow: TAtlasDuplicateRow;
begin
  mRow := TAtlasDuplicateRow.Create;
  try
    mNames := DuplicateRowLogic.Names(['lblTelefon', 'edtTelefon'], DuplicateRowLogic.ParseList('Fax, Mobil, Privat'),
      3, ['lblTelefon', 'edtTelefon']);
    Assert.AreEqual('lblFax', mNames[0][0]);
    Assert.AreEqual('edtFax', mNames[0][1]);
    Assert.AreEqual('edtPrivat', mNames[2][1]);
    Assert.AreEqual('LabelFax', mRow.NameFor('Label1', 'Fax', 0), 'ohne Präfix');
    Assert.AreEqual('edtAdresse2', mRow.NameFor('edtAdresse1', 'Adresse 2', 1));
    Assert.AreEqual('edtZurueck', mRow.NameFor('edtWeiter', 'zur' + #$00FC + 'ck', 0), 'Umlaut');
    Assert.AreEqual('', TAtlasDuplicateRow.PrefixOf('Edit1'));
    Assert.AreEqual('lbl', TAtlasDuplicateRow.PrefixOf('lblTelefon'));
  finally
    mRow.Free;
  end;
end;

procedure TAtlasDuplicateRowTests.NamesCounted;
var
  mRow: TAtlasDuplicateRow;
begin
  mRow := TAtlasDuplicateRow.Create;
  try
    Assert.AreEqual('edtTelefon2', mRow.NameFor('edtTelefon', '', 0));
    Assert.AreEqual('edtTelefon3', mRow.NameFor('edtTelefon', '', 1));
    Assert.AreEqual('Edit4', mRow.NameFor('Edit3', '', 0), 'Zahl am Ende wird hochgezählt');
  finally
    mRow.Free;
  end;
end;

procedure TAtlasDuplicateRowTests.NamesUnique;
var
  mNames: TArray<TArray<string>>;
begin
  Assert.AreEqual('edtFax2', DuplicateRowLogic.UniqueName('edtFax', ['EDTFAX']));
  Assert.AreEqual('Edit5', DuplicateRowLogic.UniqueName('Edit4', ['Edit4']));
  mNames := DuplicateRowLogic.Names(['Edit1'], nil, 2, ['Edit1', 'Edit2']);
  Assert.AreEqual('Edit3', mNames[0][0], 'Edit2 ist vergeben');
  Assert.AreEqual('Edit4', mNames[1][0], 'nicht doppelt');
end;

procedure TAtlasDuplicateRowTests.Captions;
begin
  Assert.AreEqual('Fax:', DuplicateRowLogic.CaptionFor('Telefon:', 'Fax'));
  Assert.AreEqual('Fax', DuplicateRowLogic.CaptionFor('Telefon', 'Fax'));
  Assert.AreEqual('Telefon:', DuplicateRowLogic.CaptionFor('Telefon:', ''), 'ohne Liste unverändert');
end;

procedure TAtlasDuplicateRowTests.TabOrderBehindOriginal;
var
  mOrders: TArray<TArray<Integer>>;
begin
  mOrders := DuplicateRowLogic.TabOrders(4, 2, 3);
  Assert.AreEqual(5, mOrders[0][0]);
  Assert.AreEqual(6, mOrders[0][1]);
  Assert.AreEqual(7, mOrders[1][0]);
  Assert.AreEqual(10, mOrders[2][1]);
end;

procedure TAtlasDuplicateRowTests.FocusControlPointsToCopy;
begin
  Assert.AreEqual('edtFax', DuplicateRowLogic.MapReference('edtTelefon', ['lblTelefon', 'edtTelefon'],
    ['lblFax', 'edtFax']));
  Assert.AreEqual('edtName', DuplicateRowLogic.MapReference('edtName', ['lblTelefon', 'edtTelefon'],
    ['lblFax', 'edtFax']), 'außerhalb der Auswahl bleibt');
end;

procedure TAtlasDuplicateRowTests.Overflow;
var
  mLayout: TAtlasDuplicateLayout;
begin
  mLayout := DuplicateRowLogic.Layout(Request(Rect(8, 200, 250, 223), Rect(0, 0, 400, 260), [Rect(8, 240, 80, 255)],
    TAtlasDuplicateDirection.Down, 2));
  Assert.IsTrue(mLayout.Bad[0], 'überdeckt ein Steuerelement');
  Assert.IsTrue(mLayout.Bad[1], 'ragt heraus');
  Assert.IsTrue(mLayout.AnyBad);
end;

procedure TAtlasDuplicateRowTests.PushFollowers;
var
  mRequest: TAtlasDuplicateRequest;
  mLayout: TAtlasDuplicateLayout;
begin
  mRequest := Request(Rect(8, 40, 250, 63), Rect(0, 0, 400, 300), [Rect(8, 10, 250, 33), Rect(8, 71, 250, 94)],
    TAtlasDuplicateDirection.Down, 2);
  mRequest.Push := True;
  mLayout := DuplicateRowLogic.Layout(mRequest);
  Assert.AreEqual(10, mLayout.Others[0].Top, 'davor bleibt');
  Assert.AreEqual(133, mLayout.Others[1].Top, '71 + 2 * (23 + 8)');
  Assert.IsFalse(mLayout.AnyBad);
  Assert.AreEqual(1, Integer(Length(TAtlasDuplicateRow.Followers(mRequest.Group, mRequest.Others,
    TAtlasDuplicateDirection.Down))));
end;

procedure TAtlasDuplicateRowTests.SkipsNameAndPosition;
begin
  Assert.IsTrue(DuplicateRowLogic.SkippedProperty('name'));
  Assert.IsTrue(DuplicateRowLogic.SkippedProperty('Left'));
  Assert.IsTrue(DuplicateRowLogic.SkippedProperty('Top'));
  Assert.IsTrue(DuplicateRowLogic.SkippedProperty('TabOrder'));
  Assert.IsTrue(DuplicateRowLogic.SkippedProperty('ControlCollection'));
  Assert.IsFalse(DuplicateRowLogic.SkippedProperty('Width'), 'Größe kommt mit');
  Assert.IsFalse(DuplicateRowLogic.SkippedProperty('Caption'));
end;

procedure TAtlasDuplicateRowTests.TabSequenceStable;
var
  mSequence: TArray<Integer>;
begin
  mSequence := DuplicateRowLogic.TabSequence(TArray<Integer>.Create(3, 1, 2, 1));
  Assert.AreEqual(4, Integer(Length(mSequence)));
  Assert.AreEqual(1, mSequence[0]);
  Assert.AreEqual(3, mSequence[1], 'Gleichstand in alter Folge');
  Assert.AreEqual(2, mSequence[2]);
  Assert.AreEqual(0, mSequence[3]);
  Assert.AreEqual(0, Integer(Length(DuplicateRowLogic.TabSequence(nil))));
end;

procedure TAtlasDuplicateRowTests.GapScaledLikeMulDiv;
begin
  Assert.AreEqual(8, DuplicateRowLogic.ScaledGap(8, 96));
  Assert.AreEqual(12, DuplicateRowLogic.ScaledGap(8, 144));
  Assert.AreEqual(8, DuplicateRowLogic.ScaledGap(8, 0), 'ohne Dichte 96 dpi');
  Assert.AreEqual(10, DuplicateRowLogic.ScaledGap(8, 120));
  Assert.AreEqual(2, DuplicateRowLogic.ScaledGap(1, 144), '1,5 aufgerundet');
  Assert.AreEqual(-2, DuplicateRowLogic.ScaledGap(-1, 144), 'weg von null');
end;

procedure TAtlasDuplicateRowTests.ShiftEntryAndPreview;
var
  mLayout: TAtlasDuplicateLayout;
  mShift: TPoint;
begin
  mLayout := Default(TAtlasDuplicateLayout);
  mLayout.Copies := TArray<TRect>.Create(Rect(10, 40, 50, 60));
  mShift := DuplicateRowLogic.ShiftOf(Rect(10, 10, 50, 30), mLayout, 0);
  Assert.AreEqual(0, mShift.X);
  Assert.AreEqual(30, mShift.Y);
  Assert.AreEqual('Fax', DuplicateRowLogic.EntryOf(TArray<string>.Create('Fax'), 0));
  Assert.AreEqual('', DuplicateRowLogic.EntryOf(TArray<string>.Create('Fax'), 1), 'hinter der Liste');
  Assert.AreEqual('lblFax, edtFax; lblMobil, edtMobil', DuplicateRowLogic.PreviewText(
    TArray<TArray<string>>.Create(TArray<string>.Create('lblFax', 'edtFax'),
    TArray<string>.Create('lblMobil', 'edtMobil'))));
  Assert.AreEqual('', DuplicateRowLogic.PreviewText(nil));
end;

procedure TAtlasDuplicateRowTests.PlaceInMovesCopyIntoParentOfOriginal;
var
  mRoot: TComponent;
  mPanel, mCopy: TAtlasPlaceChild;
begin
  // Regressionstest: Der Designer legte die Kopie auf dem Formular statt im Panel des Originals an.
  mRoot := TComponent.Create(nil);
  try
    mPanel := TAtlasPlaceChild.Create(mRoot);
    mCopy := TAtlasPlaceChild.Create(mRoot);
    mCopy.SetParentComponent(mRoot);
    DuplicateRowLogic.PlaceIn(mCopy, mPanel);
    Assert.AreSame(mPanel, mCopy.GetParentComponent);
  finally
    mRoot.Free;
  end;
end;

procedure TAtlasDuplicateRowTests.PlaceInKeepsCopyAlreadyInParent;
var
  mRoot: TComponent;
  mPanel, mCopy: TAtlasPlaceChild;
begin
  mRoot := TComponent.Create(nil);
  try
    mPanel := TAtlasPlaceChild.Create(mRoot);
    mCopy := TAtlasPlaceChild.Create(mRoot);
    mCopy.SetParentComponent(mPanel);
    DuplicateRowLogic.PlaceIn(mCopy, mPanel);
    Assert.AreSame(mPanel, mCopy.GetParentComponent);
  finally
    mRoot.Free;
  end;
end;

procedure TAtlasDuplicateRowTests.PlaceInIgnoresMissingParentAndComponent;
var
  mRoot: TComponent;
  mCopy: TAtlasPlaceChild;
begin
  mRoot := TComponent.Create(nil);
  try
    mCopy := TAtlasPlaceChild.Create(mRoot);
    mCopy.SetParentComponent(mRoot);
    DuplicateRowLogic.PlaceIn(mCopy, nil);
    DuplicateRowLogic.PlaceIn(nil, mRoot);
    Assert.AreSame(mRoot, mCopy.GetParentComponent);
  finally
    mRoot.Free;
  end;
end;

procedure TAtlasDuplicateRowTests.PlaceInLeavesComponentWithoutParentAlone;
var
  mRoot, mPlain: TComponent;
  mPanel: TAtlasPlaceChild;
begin
  mRoot := TComponent.Create(nil);
  try
    mPanel := TAtlasPlaceChild.Create(mRoot);
    mPlain := TComponent.Create(mRoot);
    DuplicateRowLogic.PlaceIn(mPlain, mPanel);
    Assert.IsFalse(mPlain.HasParent, 'nichtvisuelle Komponenten haben kein Elternelement');
  finally
    mRoot.Free;
  end;
end;

procedure TAtlasDuplicateRowTests.IdentifierSpellsUmlauts;
begin
  Assert.AreEqual('UeberOelAergerUebelGroesseMass', DuplicateRowLogic.Identifier(#$00FC'ber '#$00D6'l, '#$00C4'rger; '
    + #$00DC'bel gr'#$00F6#$00DF'e Ma'#$00DF));
  Assert.AreEqual('Fax2', DuplicateRowLogic.Identifier('fax-2'), 'Ziffer bleibt, Bindestrich trennt');
  Assert.AreEqual('', DuplicateRowLogic.Identifier('-- !'));
end;

procedure TAtlasDuplicateRowTests.GapToNeighbourOnTheLeft;
begin
  Assert.AreEqual(10, DuplicateRowLogic.DetectGap(Rect(100, 40, 200, 60), [Rect(10, 40, 90, 60)],
    TAtlasDuplicateDirection.Right));
end;

procedure TAtlasDuplicateRowTests.NamesCopiesForHosting;
var
  mRow: IAtlasDuplicateRow;
  mNames: TArray<TArray<string>>;
begin
  mRow := TAtlasDuplicateRow.Create;
  Assert.AreEqual('Mobil', string.Join('|', mRow.ParseList(' Mobil ;')));
  Assert.AreEqual(2, mRow.CopyCount(['Fax', 'Mobil'], 5), 'Liste geht vor');
  Assert.AreEqual('Zurueck', mRow.Identifier('zur'#$00FC'ck'));
  Assert.AreEqual('edtFax3', mRow.UniqueName('edtFax2', ['edtFax2']));
  mNames := mRow.Names(['lblOrt', 'edtOrt'], ['Land'], 1, ['lblOrt', 'edtOrt']);
  Assert.AreEqual('lblLand,edtLand', string.Join(',', mNames[0]));
  Assert.AreEqual('Land:', mRow.CaptionFor('Ort:', 'Land'));
  mNames := nil;
  Assert.AreEqual(8, mRow.TabOrders(6, 1, 2)[1][0], 'hinter der ersten Kopie');
  Assert.AreEqual('edtLand', mRow.MapReference('edtOrt', ['lblOrt', 'edtOrt'], ['lblLand', 'edtLand']));
  Assert.IsTrue(mRow.SkippedProperty('TabOrder'));
  Assert.IsFalse(mRow.SkippedProperty('Height'));
  Assert.AreEqual(1, mRow.TabSequence([7, 2])[0], 'kleinere Reihenfolge zuerst');
  Assert.AreEqual('Mobil', mRow.EntryOf(['Fax', 'Mobil'], 1));
  Assert.AreEqual('lblLand, edtLand', mRow.PreviewText(
    TArray<TArray<string>>.Create(TArray<string>.Create('lblLand', 'edtLand'))));
end;

procedure TAtlasDuplicateRowTests.PlacesCopiesForHosting;
var
  mRow: IAtlasDuplicateRow;
  mGroup: TRect;
  mLayout: TAtlasDuplicateLayout;
  mShift: TPoint;
begin
  mRow := TAtlasDuplicateRow.Create;
  mGroup := mRow.UnionOf([Rect(8, 40, 80, 60), Rect(90, 30, 200, 50)]);
  Assert.AreEqual(30, mGroup.Top);
  Assert.AreEqual(200, mGroup.Right);
  Assert.AreEqual(5, mRow.DetectGap(mGroup, [Rect(8, 65, 200, 80)], TAtlasDuplicateDirection.Down));
  mLayout := mRow.Layout(Request(mGroup, Rect(0, 0, 400, 300), nil, TAtlasDuplicateDirection.Down, 1));
  Assert.AreEqual(68, mLayout.Copies[0].Top, '60 + 8');
  mShift := mRow.ShiftOf(mGroup, mLayout, 0);
  Assert.AreEqual(38, mShift.Y);
  Assert.AreEqual(0, mShift.X);
  Assert.AreEqual(12, mRow.ScaledGap(8, 144));
end;

end.
