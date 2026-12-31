unit Atlas.IDE.Designer.Forms.Internals.LabelPairs.Tests;

// Tests für Label und Eingabefeld als Paar (#729): Paar links, darüber, zu
// weit, ohne Überlappung, nächstes Feld; Grundlinie und Lage neuer Labels;
// Text und Name aus dem Feldnamen mit Abkürzungen; freies Tastenkürzel.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasLabelPairsTests = class
  public
    [Test]
    procedure LeftOfField;
    [Test]
    procedure AboveField;
    [Test]
    procedure TooFarOrBeside;
    [Test]
    procedure NearestAndLeftFirst;
    [Test]
    procedure Baseline;
    [Test]
    procedure PlaceNewLabel;
    [Test]
    procedure CaptionAndName;
    [Test]
    procedure Accelerator;
    [Test]
    procedure AcceleratorOfCaption;
    [Test]
    procedure SnappedAboveToTextEdge;
    [Test]
    procedure SnappedLeftToBaseline;
    [Test]
    procedure FollowKeepsOffset;
    [Test]
    procedure NewLabelSideAndGap;
    [Test]
    procedure UnderscoreSeparatesWords;
    [Test]
    procedure PairsForHosting;
    [Test]
    procedure TextsForHosting;
  end;

implementation

uses
  System.Types,
  Atlas.IDE.Designer.Forms.Internals.LabelPairs,
  Atlas.IDE.Designer.Forms.Contract.LabelPairs;

/// <summary>Prüfling als IAtlasLabelPairs.</summary>
function LabelPairsLogic: IAtlasLabelPairs;
begin
  Result := TAtlasLabelPairs.Create;
end;

{ TAtlasLabelPairsTests }

procedure TAtlasLabelPairsTests.LeftOfField;
var
  mMatch: TAtlasPairMatch;
begin
  mMatch := LabelPairsLogic.FindField(Bounds(8, 12, 60, 15), [Bounds(76, 8, 120, 23)], 16);
  Assert.AreEqual(0, mMatch.Field);
  Assert.AreEqual<TAtlasPairSide>(TAtlasPairSide.Left, mMatch.Side);
end;

procedure TAtlasLabelPairsTests.AboveField;
var
  mMatch: TAtlasPairMatch;
begin
  mMatch := LabelPairsLogic.FindField(Bounds(10, 8, 60, 15), [Bounds(8, 26, 120, 23)], 16);
  Assert.AreEqual(0, mMatch.Field);
  Assert.AreEqual<TAtlasPairSide>(TAtlasPairSide.Above, mMatch.Side);
end;

procedure TAtlasLabelPairsTests.TooFarOrBeside;
begin
  Assert.AreEqual(-1, LabelPairsLogic.FindField(Bounds(8, 12, 60, 15), [Bounds(90, 8, 120, 23)], 16).Field,
    'Lücke 22 > 16');
  Assert.AreEqual(-1, LabelPairsLogic.FindField(Bounds(8, 40, 60, 15), [Bounds(76, 8, 120, 23)], 16).Field,
    'unter dem Feld');
  Assert.AreEqual(-1, LabelPairsLogic.FindField(Bounds(8, 8, 60, 15), [Bounds(40, 30, 120, 23)], 16).Field,
    'darüber, aber linke Kante 32 entfernt');
  Assert.AreEqual(-1, LabelPairsLogic.FindField(Bounds(100, 12, 60, 15), [Bounds(76, 8, 120, 23)], 16).Field,
    'überlappt das Feld');
  Assert.AreEqual(-1, LabelPairsLogic.FindField(Bounds(8, 12, 60, 15), nil, 16).Field);
end;

procedure TAtlasLabelPairsTests.NearestAndLeftFirst;
var
  mMatch: TAtlasPairMatch;
begin
  mMatch := LabelPairsLogic.FindField(Bounds(8, 12, 60, 15), [Bounds(82, 8, 120, 23), Bounds(72, 8, 120, 23)], 16);
  Assert.AreEqual(1, mMatch.Field, 'näheres Feld');
  mMatch := LabelPairsLogic.FindField(Bounds(8, 12, 60, 15), [Bounds(8, 28, 120, 23), Bounds(80, 8, 120, 23)], 16);
  Assert.AreEqual(1, mMatch.Field, 'links vor darüber');
  Assert.AreEqual<TAtlasPairSide>(TAtlasPairSide.Left, mMatch.Side);
end;

procedure TAtlasLabelPairsTests.Baseline;
begin
  // Segoe UI 9: Feld 23 hoch, Text 15 hoch, Ascent 12 → Grundlinie 8 + 4 + 12 = 24; Label-Ascent 12 → Top 12.
  Assert.AreEqual(12, TAtlasLabelPairs.BaselineTop(24, 12));
  // Segoe UI 12: Ascent 16 im Label, Feld 27 hoch mit Text 21 → Grundlinie 8 + 3 + 16 = 27 → Top 11.
  Assert.AreEqual(11, TAtlasLabelPairs.BaselineTop(27, 16));
end;

procedure TAtlasLabelPairsTests.PlaceNewLabel;
var
  mPoint: TPoint;
begin
  mPoint := LabelPairsLogic.Place(Bounds(100, 40, 120, 23), TSize.Create(50, 15), TAtlasPairSide.Left, 8, 56, 12);
  Assert.AreEqual(42, mPoint.X);
  Assert.AreEqual(44, mPoint.Y);
  mPoint := LabelPairsLogic.Place(Bounds(100, 40, 120, 23), TSize.Create(50, 15), TAtlasPairSide.Above, 4, 56, 12);
  Assert.AreEqual(103, mPoint.X);
  Assert.AreEqual(21, mPoint.Y);
end;

procedure TAtlasLabelPairsTests.CaptionAndName;
const
  cAbbr = TAtlasLabelPairs.cDefaultAbbreviations;
begin
  Assert.AreEqual('PLZ:', LabelPairsLogic.CaptionFor('edtPlz', cAbbr));
  Assert.AreEqual('Zahlungsart:', LabelPairsLogic.CaptionFor('cbxZahlungsart', cAbbr));
  Assert.AreEqual('Kunden Nr:', LabelPairsLogic.CaptionFor('edtKundenNr', cAbbr));
  Assert.AreEqual('USt ID:', LabelPairsLogic.CaptionFor('edtUstId', cAbbr));
  Assert.AreEqual('IBAN:', LabelPairsLogic.CaptionFor('edtIBAN', cAbbr), 'Großbuchstaben am Stück bleiben ein Wort');
  Assert.AreEqual('Edit1:', LabelPairsLogic.CaptionFor('Edit1', cAbbr), 'ohne Präfix');
  Assert.AreEqual('Name:', LabelPairsLogic.CaptionFor('name', cAbbr), 'nur klein');
  Assert.AreEqual('lblPlz', LabelPairsLogic.NameFor('edtPlz'));
  Assert.AreEqual('lblZahlungsart', LabelPairsLogic.NameFor('cbxZahlungsart'));
  Assert.AreEqual('lblEdit1', LabelPairsLogic.NameFor('Edit1'));
end;

procedure TAtlasLabelPairsTests.Accelerator;
begin
  Assert.AreEqual('&PLZ:', LabelPairsLogic.FreeAccelerator('PLZ:', ''));
  Assert.AreEqual('P&LZ:', LabelPairsLogic.FreeAccelerator('PLZ:', 'sp'));
  Assert.AreEqual('', LabelPairsLogic.FreeAccelerator('&Name:', ''), 'hat schon eins');
  Assert.AreEqual('', LabelPairsLogic.FreeAccelerator('AB:', 'ab'), 'keiner frei');
end;

procedure TAtlasLabelPairsTests.AcceleratorOfCaption;
begin
  Assert.AreEqual('N', LabelPairsLogic.AcceleratorOf('&name:'));
  Assert.AreEqual('P', LabelPairsLogic.AcceleratorOf('Ort/&Plz'));
  Assert.AreEqual('', LabelPairsLogic.AcceleratorOf('Name:'));
  Assert.AreEqual('', LabelPairsLogic.AcceleratorOf('Name&'));
end;

procedure TAtlasLabelPairsTests.SnappedAboveToTextEdge;
var
  mPoint: TPoint;
begin
  mPoint := LabelPairsLogic.Snapped(Rect(10, 20, 60, 33), Rect(16, 36, 116, 57), TAtlasPairSide.Above, -1, -1);
  Assert.AreEqual(16 + TAtlasLabelPairs.cTextIndent, mPoint.X);
  Assert.AreEqual(20, mPoint.Y);
end;

procedure TAtlasLabelPairsTests.SnappedLeftToBaseline;
var
  mPoint: TPoint;
begin
  mPoint := LabelPairsLogic.Snapped(Rect(10, 20, 60, 33), Rect(70, 18, 170, 39), TAtlasPairSide.Left, 11, 34);
  Assert.AreEqual(10, mPoint.X);
  Assert.AreEqual(23, mPoint.Y);
  // Ohne Grundlinie bleibt das Label stehen.
  mPoint := LabelPairsLogic.Snapped(Rect(10, 20, 60, 33), Rect(70, 18, 170, 39), TAtlasPairSide.Left, -1, 34);
  Assert.AreEqual(20, mPoint.Y);
end;

procedure TAtlasLabelPairsTests.FollowKeepsOffset;
var
  mPoint: TPoint;
begin
  mPoint := LabelPairsLogic.Follow(Rect(10, 20, 60, 33), Rect(70, 18, 170, 39), Rect(90, 8, 190, 29));
  Assert.AreEqual(30, mPoint.X);
  Assert.AreEqual(10, mPoint.Y);
end;

procedure TAtlasLabelPairsTests.NewLabelSideAndGap;
begin
  Assert.AreEqual<TAtlasPairSide>(TAtlasPairSide.Above, LabelPairsLogic.NewSide(True));
  Assert.AreEqual<TAtlasPairSide>(TAtlasPairSide.Left, LabelPairsLogic.NewSide(False));
  Assert.AreEqual(TAtlasLabelPairs.cAboveGap, LabelPairsLogic.GapOf(TAtlasPairSide.Above));
  Assert.AreEqual(TAtlasLabelPairs.cLeftGap, LabelPairsLogic.GapOf(TAtlasPairSide.Left));
end;

procedure TAtlasLabelPairsTests.UnderscoreSeparatesWords;
begin
  Assert.AreEqual('Liefer Datum:', LabelPairsLogic.CaptionFor('edtLiefer_Datum',
    TAtlasLabelPairs.cDefaultAbbreviations));
end;

procedure TAtlasLabelPairsTests.PairsForHosting;
var
  mPairs: IAtlasLabelPairs;
  mMatch: TAtlasPairMatch;
  mPoint: TPoint;
begin
  mPairs := TAtlasLabelPairs.Create;
  mMatch := mPairs.FindField(Bounds(10, 8, 60, 15), [Bounds(8, 26, 120, 23)], 16);
  Assert.AreEqual(0, mMatch.Field);
  Assert.AreEqual<TAtlasPairSide>(TAtlasPairSide.Above, mMatch.Side);
  mPoint := mPairs.Place(Bounds(100, 40, 120, 23), TSize.Create(50, 15), TAtlasPairSide.Left, 8, 56, 12);
  Assert.AreEqual(42, mPoint.X);
  Assert.AreEqual(44, mPoint.Y);
  mPoint := mPairs.Snapped(Rect(10, 20, 60, 33), Rect(70, 18, 170, 39), TAtlasPairSide.Left, 11, 34);
  Assert.AreEqual(23, mPoint.Y);
  mPoint := mPairs.Follow(Rect(10, 20, 60, 33), Rect(70, 18, 170, 39), Rect(80, 18, 180, 39));
  Assert.AreEqual(20, mPoint.X);
  Assert.AreEqual(20, mPoint.Y);
end;

procedure TAtlasLabelPairsTests.TextsForHosting;
var
  mPairs: IAtlasLabelPairs;
begin
  mPairs := TAtlasLabelPairs.Create;
  Assert.AreEqual('PLZ:', mPairs.CaptionFor('edtPlz', TAtlasLabelPairs.cDefaultAbbreviations));
  Assert.AreEqual('lblOrt', mPairs.NameFor('edtOrt'));
  Assert.AreEqual('O&rt:', mPairs.FreeAccelerator('Ort:', 'o'));
  Assert.AreEqual('R', mPairs.AcceleratorOf('O&rt:'));
  Assert.AreEqual<TAtlasPairSide>(TAtlasPairSide.Left, mPairs.NewSide(False));
  Assert.AreEqual(TAtlasLabelPairs.cAboveGap, mPairs.GapOf(TAtlasPairSide.Above));
end;

end.
