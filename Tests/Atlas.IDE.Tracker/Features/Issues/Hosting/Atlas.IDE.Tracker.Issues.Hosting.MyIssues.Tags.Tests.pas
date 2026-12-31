unit Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Tags.Tests;

// Tag-Chips der Zeilen von „Meine Issues“ (#3803): nebeneinander in ihrer
// Fläche, zu breite entfallen, der nächste passende rückt nach; Treffer nennt
// Zeile und Tag; ohne issues.tags zeigt eine Zeile keine. Die Farben prüft
// Atlas.IDE.Tracker.Issues.Hosting.TagChips.Tests, Klick und Hinweis
// Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Tests.

interface

uses
  Vcl.Forms,
  Vcl.Graphics,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Tags;

type
  /// <summary>Prüft TAtlasIssuesTagChips ohne die Ansicht.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssuesTagChipsTests = class
  private
    /// <summary>Liefert Auflösung und Farben.</summary>
    FHost: TForm;
    /// <summary>Zeichenfläche.</summary>
    FBitmap: TBitmap;
    /// <summary>Kurzes, sehr langes, kurzes Tag.</summary>
    FTags: TArray<TAtlasIssueTag>;
    /// <summary>Prüfling.</summary>
    FChips: TAtlasIssuesTagChips;
  public
    /// <summary>Drei Zeilen, noch nichts gezeichnet.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Alles freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Chips stehen in ihrer Reihenfolge mit Abstand in der Fläche.</summary>
    [Test]
    procedure ChipsStandSideBySide;
    /// <summary>Ein zu breiter Chip hat keine Fläche, der nächste steht an seiner Stelle.</summary>
    [Test]
    procedure WideChipIsLeftOut;
    /// <summary>Danach zeichnen die anderen Teile weiter Text ohne Hintergrund.</summary>
    [Test]
    procedure CanvasKeepsClearBrush;
    /// <summary>Treffer: Tag und Zeile, sonst die Zeile.</summary>
    [Test]
    procedure HitNamesRowAndTag;
    /// <summary>Neu gefüllt gelten die alten Stellen nicht mehr.</summary>
    [Test]
    procedure ResetForgetsPlaces;
    /// <summary>Tags nur mit issues.tags.</summary>
    [Test]
    procedure ShownFollowsSetting;
    /// <summary>Der Treffer liefert sein Tag nur, wenn es Zeile und Tag gibt.</summary>
    [Test]
    procedure HitFindsItsTag;
  end;

implementation

uses
  System.Types,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Clicks,
  Atlas.IDE.Tracker.Issues.TestSupport;

const
  /// <summary>Fläche der Chips: links, oben, unten und breit genug für alle.</summary>
  cLeft = 100;
  cTop = 30;
  cBottom = 48;
  cWide = 2000;
  /// <summary>Zeilen des Prüflings und die gezeichnete.</summary>
  cRows = 3;
  cRow = 1;

{ TAtlasIssuesTagChipsTests }

procedure TAtlasIssuesTagChipsTests.Setup;
begin
  FHost := TForm.CreateNew(nil);
  FBitmap := TBitmap.Create;
  FTags := TArray<TAtlasIssueTag>.Create(TAtlasIssueTag.Create('6-1', 'Star', '#e30000', '#fff'),
    TAtlasIssueTag.Create('6-2', 'Ein sehr langer Name, der in keine schmale Zeile passt', '', ''),
    TAtlasIssueTag.Create('6-3', 'UI', '#fff', '#000'));
  FChips := Default(TAtlasIssuesTagChips);
  FChips.Reset(cRows);
end;

procedure TAtlasIssuesTagChipsTests.TearDown;
begin
  FChips := Default(TAtlasIssuesTagChips);
  FTags := nil;
  FBitmap.Free;
  FHost.Free;
end;

procedure TAtlasIssuesTagChipsTests.ChipsStandSideBySide;
var
  mIndex, mLeft, mEnd: Integer;
  mPlace: TRect;
begin
  mEnd := FChips.Paint(FHost, FBitmap.Canvas, cRow, Rect(cLeft, cTop, cWide, cBottom), FTags);
  mLeft := cLeft;
  for mIndex := 0 to High(FTags) do
  begin
    mPlace := FChips.PlaceOf(cRow, mIndex);
    Assert.AreEqual(mLeft, Integer(mPlace.Left), FTags[mIndex].Name);
    Assert.AreEqual(cTop, Integer(mPlace.Top));
    Assert.AreEqual(cBottom, Integer(mPlace.Bottom));
    Assert.IsTrue(mPlace.Width > FBitmap.Canvas.TextWidth(FTags[mIndex].Name), 'Platz am Rand');
    mLeft := mPlace.Right + FHost.ScaleValue(TAtlasIssuesTagChips.cGap);
  end;
  Assert.AreEqual(mLeft, mEnd, 'hier geht es weiter');
  Assert.IsTrue(FChips.PlaceOf(cRow, Length(FTags)).IsEmpty);
  Assert.IsTrue(FChips.PlaceOf(cRow - 1, 0).IsEmpty, 'andere Zeile');
end;

procedure TAtlasIssuesTagChipsTests.WideChipIsLeftOut;
var
  mFirst, mLast: TRect;
  mGap, mEnd: Integer;
begin
  FChips.Paint(FHost, FBitmap.Canvas, cRow, Rect(cLeft, cTop, cWide, cBottom), FTags);
  mFirst := FChips.PlaceOf(cRow, 0);
  mLast := FChips.PlaceOf(cRow, 2);
  mGap := FHost.ScaleValue(TAtlasIssuesTagChips.cGap);
  // Genau Platz für den ersten und den letzten.
  mEnd := mFirst.Right + mGap + mLast.Width;
  Assert.AreEqual(mEnd + mGap, FChips.Paint(FHost, FBitmap.Canvas, cRow, Rect(cLeft, cTop, mEnd, cBottom), FTags));
  Assert.IsTrue(FChips.PlaceOf(cRow, 1).IsEmpty, 'zu lang');
  Assert.AreEqual(Integer(mFirst.Right + mGap), Integer(FChips.PlaceOf(cRow, 2).Left), 'rückt nach');
  FChips.Paint(FHost, FBitmap.Canvas, cRow, Rect(cLeft, cTop, mEnd - 1, cBottom), FTags);
  Assert.IsTrue(FChips.PlaceOf(cRow, 2).IsEmpty, 'ein Pixel zu wenig');
end;

procedure TAtlasIssuesTagChipsTests.CanvasKeepsClearBrush;
begin
  FBitmap.Canvas.Brush.Style := bsSolid;
  FChips.Paint(FHost, FBitmap.Canvas, cRow, Rect(cLeft, cTop, cWide, cBottom), FTags);
  Assert.IsTrue(FBitmap.Canvas.Brush.Style = bsClear);
end;

procedure TAtlasIssuesTagChipsTests.HitNamesRowAndTag;
var
  mHit: TAtlasIssuesHit;
  mSecond: TRect;
begin
  FChips.Paint(FHost, FBitmap.Canvas, cRow, Rect(cLeft, cTop, cWide, cBottom), FTags);
  mSecond := FChips.PlaceOf(cRow, 1);
  mHit := FChips.HitAt(cRow, mSecond.CenterPoint);
  Assert.AreEqual<TAtlasIssuesHitKind>(TAtlasIssuesHitKind.Tag, mHit.Kind);
  Assert.AreEqual(cRow, mHit.Index);
  Assert.AreEqual(1, mHit.Tag);
  mHit := FChips.HitAt(cRow, Point(mSecond.Left - 1, mSecond.Top));
  Assert.AreEqual<TAtlasIssuesHitKind>(TAtlasIssuesHitKind.Row, mHit.Kind, 'zwischen zwei Chips');
  Assert.AreEqual(cRow, mHit.Index);
  Assert.AreEqual(-1, mHit.Tag);
  Assert.AreEqual<TAtlasIssuesHitKind>(TAtlasIssuesHitKind.Row, FChips.HitAt(cRow + 1, mSecond.CenterPoint).Kind,
    'nicht gezeichnet');
  Assert.AreEqual<TAtlasIssuesHitKind>(TAtlasIssuesHitKind.Row, FChips.HitAt(cRows, mSecond.CenterPoint).Kind,
    'keine Zeile');
end;

procedure TAtlasIssuesTagChipsTests.ResetForgetsPlaces;
var
  mPlace: TRect;
begin
  FChips.Paint(FHost, FBitmap.Canvas, cRow, Rect(cLeft, cTop, cWide, cBottom), FTags);
  mPlace := FChips.PlaceOf(cRow, 0);
  Assert.IsFalse(mPlace.IsEmpty);
  FChips.Reset(cRows);
  Assert.AreEqual<TAtlasIssuesHitKind>(TAtlasIssuesHitKind.Row, FChips.HitAt(cRow, mPlace.CenterPoint).Kind);
end;

procedure TAtlasIssuesTagChipsTests.ShownFollowsSetting;
var
  mView: TAtlasIssuesView;
  mIssue: TAtlasTrackerIssue;
begin
  mView := Default(TAtlasIssuesView);
  mIssue := Issue('ATL-1', 1, 'x');
  mIssue.Tags := FTags;
  Assert.AreEqual(0, Integer(Length(TAtlasIssuesTagChips.Shown(mView, mIssue))));
  mView.Options.Tags := True;
  Assert.AreEqual(3, Integer(Length(TAtlasIssuesTagChips.Shown(mView, mIssue))));
end;

procedure TAtlasIssuesTagChipsTests.HitFindsItsTag;
var
  mView: TAtlasIssuesView;
  mTag: TAtlasIssueTag;
begin
  mView := Default(TAtlasIssuesView);
  mView.Items := TArray<TAtlasTrackerIssue>.Create(Issue('ATL-1', 1, 'x'), Issue('ATL-2', 2, 'y'));
  mView.Items[1].Tags := FTags;
  Assert.IsTrue(TAtlasIssuesHit.OfTag(1, 2).TagIn(mView, mTag));
  Assert.AreEqual('UI', mTag.Name);
  Assert.IsFalse(TAtlasIssuesHit.OfTag(1, 3).TagIn(mView, mTag), 'kein viertes Tag');
  Assert.IsFalse(TAtlasIssuesHit.OfTag(0, 0).TagIn(mView, mTag), 'ohne Tags');
  Assert.IsFalse(TAtlasIssuesHit.OfTag(2, 0).TagIn(mView, mTag), 'keine Zeile');
  Assert.IsFalse(TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Row, 1).TagIn(mView, mTag), 'kein Tag getroffen');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssuesTagChipsTests);

end.
