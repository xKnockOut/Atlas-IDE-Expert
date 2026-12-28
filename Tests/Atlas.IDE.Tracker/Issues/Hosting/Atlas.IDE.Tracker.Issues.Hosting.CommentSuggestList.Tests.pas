/// <summary>Tests der Vorschlagsliste im Kommentarfeld (#2455): Personen mit Bild bzw. Initialen, Issues und die
/// ausgeschaltete Einstellung ohne.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.CommentSuggestList.Tests;

interface

uses
  System.Types,
  Vcl.Graphics,
  Vcl.Forms,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Avatars,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars.Tests,
  Atlas.IDE.Tracker.Issues.Hosting.CommentSuggestList;

type
  /// <summary>Tests von TAtlasCommentSuggestList auf einem Fenster.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasCommentSuggestListTests = class
  private
    /// <summary>Fenster, auf dem die Liste liegt.</summary>
    FHost: TForm;
    /// <summary>Die Liste; gehört FHost.</summary>
    FList: TAtlasCommentSuggestList;
    /// <summary>Fläche zum Zeichnen.</summary>
    FTarget: TBitmap;
    /// <summary>Bilder aus dem Test.</summary>
    FAvatars: TAtlasFakeAvatars;
    /// <summary>Hält FAvatars.</summary>
    FAvatarsRef: IAtlasAvatars;
    /// <summary>Zeilen und Personen zu Anna und Andreas zeigen, gewählt ist ASelected.</summary>
    procedure ShowPeople(ASelected: Integer);
    /// <summary>Zeile AIndex auf FTarget zeichnen.</summary>
    procedure Draw(AIndex: Integer; ASelected: Boolean);
    /// <summary>Zeile, in die Draw zeichnet.</summary>
    function Row: TRect;
    /// <summary>Farbe des Punkts über den Initialen im Kreis der Zeile.</summary>
    function MarkColor: TColor;
    /// <summary>Farbe der Fläche rechts in der Zeile.</summary>
    function BackColor: TColor;
  public
    /// <summary>Liste auf einem Fenster, Bilder eingeschaltet, noch keins da.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Zeichner zurücksetzen, Fenster freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Personen: selbst gezeichnet, hoch genug für das Bild; der Text steht trotzdem in der Zeile.</summary>
    [Test]
    procedure PeopleAreDrawnWithMark;
    /// <summary>Einstellung aus: gewöhnliche Liste wie vor #2455, auch wenn vorher Bilder zu sehen waren.</summary>
    [Test]
    procedure WithoutAvatarsPlainList;
    /// <summary>Issues haben keine Person: gewöhnliche Liste.</summary>
    [Test]
    procedure IssuesStayPlain;
    /// <summary>Bild links in der Mitte der Zeile, der Text daneben bis zum Rand.</summary>
    [Test]
    procedure MarkStandsLeftOfText;
    /// <summary>Kreis in der Farbe der Person; eine gewählte Zeile ist hinterlegt.</summary>
    [Test]
    procedure RowShowsInitials;
    /// <summary>Trifft das Bild ein, bleibt die Auswahl, und die Zeile zeigt es.</summary>
    [Test]
    procedure ArrivedImageKeepsSelection;
    /// <summary>Eine Zeile, die es nicht mehr gibt, bleibt leer.</summary>
    [Test]
    procedure UnknownRowStaysEmpty;
  end;

implementation

uses
  System.SysUtils,
  System.NetEncoding,
  Vcl.StdCtrls,
  Atlas.Plugin.Style.Color,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars,
  Atlas.IDE.Tracker.Issues.Hosting.AvatarLook;

const
  cUrl = 'https://firma.youtrack.cloud/hub/anna.png';
  /// <summary>PNG, 8 × 8 Pixel, ganz rot.</summary>
  cRedPng = 'iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAIAAABLbSncAAAAEUlEQVR42mP4z8CAFTEMLQkAKP8/wc53yE8AAAAASUVORK5CYII=';
  /// <summary>Breite der gezeichneten Zeile.</summary>
  cRowWidth = 300;

/// <summary>Person mit dem Bild cUrl.</summary>
function Anna: TAtlasTrackerUser;
begin
  Result := TAtlasTrackerUser.Create('anna', 'Anna Berger');
  Result.Avatar := cUrl;
end;

/// <summary>Farbe des Kreises zu Anna.</summary>
function AnnaColor: TColor;
begin
  Result := TColor(TAtlasAvatarLook.ColorsAt(TAtlasAvatarLook.ColorIndex(Anna, TAtlasAvatarLook.cColorCount),
    TAtlasUiTheme.Colors).Background);
end;

{ TAtlasCommentSuggestListTests }

procedure TAtlasCommentSuggestListTests.Setup;
begin
  FAvatars := TAtlasFakeAvatars.Create;
  FAvatarsRef := FAvatars;
  TAtlasAvatarPainter.Source := FAvatarsRef;
  FTarget := TBitmap.Create;
  FTarget.PixelFormat := pf32bit;
  FTarget.SetSize(cRowWidth, 100);
  FHost := TForm.CreateNew(nil);
  FList := TAtlasCommentSuggestList.Create(FHost);
  FList.Parent := FHost;
end;

procedure TAtlasCommentSuggestListTests.TearDown;
begin
  TAtlasAvatarPainter.Source := nil;
  FAvatars := nil;
  FAvatarsRef := nil;
  FreeAndNil(FHost);
  FList := nil;
  FreeAndNil(FTarget);
end;

procedure TAtlasCommentSuggestListTests.ShowPeople(ASelected: Integer);
begin
  FList.ShowRows(TArray<string>.Create('@anna · Anna Berger', '@andreas · Andreas Koch'),
    TArray<TAtlasTrackerUser>.Create(Anna, TAtlasTrackerUser.Create('andreas', 'Andreas Koch')), ASelected);
end;

function TAtlasCommentSuggestListTests.Row: TRect;
begin
  Result := TRect.Create(0, 0, cRowWidth, FList.ItemHeight);
end;

procedure TAtlasCommentSuggestListTests.Draw(AIndex: Integer; ASelected: Boolean);
begin
  FList.DrawRow(FTarget.Canvas, Row, AIndex, ASelected);
end;

function TAtlasCommentSuggestListTests.MarkColor: TColor;
var
  mMark: TRect;
begin
  mMark := FList.MarkArea(Row);
  Result := ColorToRGB(FTarget.Canvas.Pixels[mMark.Left + mMark.Width div 2, mMark.Top + 2]);
end;

function TAtlasCommentSuggestListTests.BackColor: TColor;
begin
  Result := ColorToRGB(FTarget.Canvas.Pixels[cRowWidth - 1, 0]);
end;

procedure TAtlasCommentSuggestListTests.PeopleAreDrawnWithMark;
begin
  ShowPeople(1);
  Assert.AreEqual(Ord(lbOwnerDrawFixed), Ord(FList.Style));
  Assert.IsTrue(FList.ItemHeight > FList.ScaleValue(TAtlasCommentSuggestList.cMarkSize), 'Platz für das Bild');
  Assert.AreEqual(2, Integer(FList.Items.Count));
  Assert.AreEqual('@andreas · Andreas Koch', FList.Items[1], 'Text für Vorleseprogramme');
  Assert.AreEqual(1, FList.ItemIndex);
end;

procedure TAtlasCommentSuggestListTests.WithoutAvatarsPlainList;
begin
  ShowPeople(0);
  TAtlasAvatarPainter.Source := nil;
  ShowPeople(0);
  Assert.AreEqual(Ord(lbStandard), Ord(FList.Style));
  Assert.AreEqual(2, Integer(FList.Items.Count));
  Assert.AreEqual(0, FAvatars.Asked, 'kein Bild gefragt');
end;

procedure TAtlasCommentSuggestListTests.IssuesStayPlain;
begin
  ShowPeople(0);
  FList.ShowRows(TArray<string>.Create('ATL-7 · Zuletzt'), nil, 0);
  Assert.AreEqual(Ord(lbStandard), Ord(FList.Style));
  Assert.AreEqual(1, Integer(FList.Items.Count));
  Assert.AreEqual('ATL-7 · Zuletzt', FList.Items[0]);
  Assert.AreEqual(0, FList.ItemIndex);
end;

procedure TAtlasCommentSuggestListTests.MarkStandsLeftOfText;
var
  mRow, mMark, mText: TRect;
begin
  ShowPeople(0);
  mRow := TRect.Create(0, 48, cRowWidth, 48 + FList.ItemHeight);
  mMark := FList.MarkArea(mRow);
  mText := FList.TextArea(mRow);
  Assert.AreEqual(FList.ScaleValue(TAtlasCommentSuggestList.cMarkSize), mMark.Width);
  Assert.AreEqual(mMark.Width, mMark.Height, 'Kreis');
  Assert.IsTrue(mMark.Left > mRow.Left, 'Abstand zum Rand');
  Assert.AreEqual(mMark.Top - mRow.Top, mRow.Bottom - mMark.Bottom, 'mittig');
  Assert.IsTrue(mText.Left > mMark.Right, 'Text daneben');
  Assert.IsTrue((mText.Right > mText.Left) and (mText.Right <= mRow.Right), 'Text endet in der Zeile');
  Assert.AreEqual(mRow.Top, mText.Top);
  Assert.AreEqual(mRow.Bottom, mText.Bottom);
end;

procedure TAtlasCommentSuggestListTests.RowShowsInitials;
var
  mPlain: TColor;
begin
  ShowPeople(0);
  Draw(0, False);
  Assert.AreEqual(Integer(ColorToRGB(AnnaColor)), Integer(MarkColor), 'Kreis');
  mPlain := BackColor;
  Assert.AreEqual(Integer(ColorToRGB(TAtlasUiTheme.SystemColor(FList, FList.Color))), Integer(mPlain), 'Fläche');
  Draw(0, True);
  Assert.AreEqual(Integer(ColorToRGB(AnnaColor)), Integer(MarkColor), 'Kreis auf der gewählten Zeile');
  Assert.AreNotEqual(Integer(mPlain), Integer(BackColor), 'gewählt');
end;

procedure TAtlasCommentSuggestListTests.ArrivedImageKeepsSelection;
begin
  ShowPeople(1);
  Draw(0, False);
  Assert.AreEqual(Integer(ColorToRGB(AnnaColor)), Integer(MarkColor), 'noch kein Bild');
  FAvatars.Arrive(cUrl, TNetEncoding.Base64.DecodeStringToBytes(cRedPng));
  Assert.AreEqual(1, FList.ItemIndex);
  Assert.AreEqual(2, Integer(FList.Items.Count));
  Draw(0, False);
  Assert.AreEqual(Integer(clRed), Integer(MarkColor), 'Bild');
end;

procedure TAtlasCommentSuggestListTests.UnknownRowStaysEmpty;
begin
  ShowPeople(0);
  Draw(2, False);
  Assert.AreEqual(Integer(BackColor), Integer(MarkColor));
  Draw(-1, False);
  Assert.AreEqual(Integer(BackColor), Integer(MarkColor));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCommentSuggestListTests);

end.
