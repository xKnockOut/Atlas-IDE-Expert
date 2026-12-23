/// <summary>Tests des Kopfs über einem Kommentar (#2455): Kreis der Person, Text und Höhe.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.CommentHead.Tests;

interface

uses
  Vcl.Graphics,
  Vcl.Forms,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Avatars,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars.Tests,
  Atlas.IDE.Tracker.Issues.Hosting.CommentHead;

type
  /// <summary>Tests von TAtlasIssueCommentHead auf einem Fenster.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueCommentHeadTests = class
  private
    /// <summary>Fenster, auf dem der Kopf liegt.</summary>
    FHost: TForm;
    /// <summary>Der Kopf; gehört FHost.</summary>
    FHead: TAtlasIssueCommentHead;
    /// <summary>Fläche zum Zeichnen.</summary>
    FTarget: TBitmap;
    /// <summary>Bilder aus dem Test.</summary>
    FAvatars: TAtlasFakeAvatars;
    /// <summary>Hält FAvatars.</summary>
    FAvatarsRef: IAtlasAvatars;
    /// <summary>Kopf zu Annas Kommentar zeigen.</summary>
    procedure ShowAnna(AMarked: Boolean);
    /// <summary>Farbe des Punkts über den Initialen im Kreis, nachdem der Kopf gezeichnet ist.</summary>
    function MarkColor: TColor;
  public
    /// <summary>Kopf auf einem Fenster, Bilder eingeschaltet, noch keins da.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Zeichner zurücksetzen, Fenster freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Text und Tooltip, der Text auch für Vorleseprogramme.</summary>
    [Test]
    procedure ShowsTextAndHint;
    /// <summary>Kreis links in der Mitte, der Text daneben bis zum Rand.</summary>
    [Test]
    procedure MarkStandsLeftOfText;
    /// <summary>Einstellung aus: kein Kreis, kein freier Platz.</summary>
    [Test]
    procedure WithoutAvatarsNoRoom;
    /// <summary>Hoch genug für den Kreis; umgeschaltet folgt die Höhe sofort, ein Bild ändert sie nicht.</summary>
    [Test]
    procedure HeightFollowsTheSetting;
    /// <summary>Kreis in der Farbe der Person, danach ihr Bild.</summary>
    [Test]
    procedure DrawsInitialsThenImage;
    /// <summary>Gedämpft, der hervorgehobene Kommentar in der Akzentfarbe; immer fett.</summary>
    [Test]
    procedure MarkedHeadIsAccented;
  end;

implementation

uses
  System.Types,
  System.UITypes, // Inline-Funktion TFont.GetStyle (H2443)
  System.SysUtils,
  System.NetEncoding,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars,
  Atlas.IDE.Tracker.Issues.Hosting.AvatarLook;

const
  cUrl = 'https://firma.youtrack.cloud/hub/anna.png';
  /// <summary>PNG, 8 × 8 Pixel, ganz rot.</summary>
  cRedPng = 'iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAIAAABLbSncAAAAEUlEQVR42mP4z8CAFTEMLQkAKP8/wc53yE8AAAAASUVORK5CYII=';
  cWidth = 300;
  cText = 'Anna Berger · vor 3 Tg.';

/// <summary>Person mit dem Bild cUrl.</summary>
function Anna: TAtlasTrackerUser;
begin
  Result := TAtlasTrackerUser.Create('anna', 'Anna Berger');
  Result.Avatar := cUrl;
end;

{ TAtlasIssueCommentHeadTests }

procedure TAtlasIssueCommentHeadTests.Setup;
begin
  FAvatars := TAtlasFakeAvatars.Create;
  FAvatarsRef := FAvatars;
  TAtlasAvatarPainter.Source := FAvatarsRef;
  FTarget := TBitmap.Create;
  FTarget.PixelFormat := pf32bit;
  FTarget.SetSize(cWidth, 100);
  FHost := TForm.CreateNew(nil);
  FHead := TAtlasIssueCommentHead.Create(FHost);
  FHead.Width := cWidth;
  FHead.Parent := FHost;
end;

procedure TAtlasIssueCommentHeadTests.TearDown;
begin
  TAtlasAvatarPainter.Source := nil;
  FAvatars := nil;
  FAvatarsRef := nil;
  FreeAndNil(FHost);
  FHead := nil;
  FreeAndNil(FTarget);
end;

procedure TAtlasIssueCommentHeadTests.ShowAnna(AMarked: Boolean);
begin
  FHead.SetHead(Anna, cText, '19.12.2026 08:15', TAtlasColors.Light, AMarked);
end;

function TAtlasIssueCommentHeadTests.MarkColor: TColor;
var
  mMark: TRect;
begin
  FHead.DrawHead(FTarget.Canvas);
  mMark := FHead.MarkArea;
  Result := ColorToRGB(FTarget.Canvas.Pixels[mMark.Left + mMark.Width div 2, mMark.Top + 2]);
end;

procedure TAtlasIssueCommentHeadTests.ShowsTextAndHint;
begin
  ShowAnna(False);
  Assert.AreEqual(cText, FHead.Text);
  Assert.AreEqual(cText, FHead.Caption, 'für Vorleseprogramme');
  Assert.AreEqual('19.12.2026 08:15', FHead.Hint);
  Assert.IsTrue(FHead.ShowHint);
end;

procedure TAtlasIssueCommentHeadTests.MarkStandsLeftOfText;
var
  mMark, mText: TRect;
begin
  FHead.HandleNeeded;
  ShowAnna(False);
  mMark := FHead.MarkArea;
  mText := FHead.TextArea;
  Assert.AreEqual(FHead.ScaleValue(TAtlasIssueCommentHead.cMarkSize), mMark.Width);
  Assert.AreEqual(mMark.Width, mMark.Height, 'Kreis');
  Assert.AreEqual(0, mMark.Left, 'bündig mit dem Text des Kommentars');
  Assert.IsTrue((mMark.Top >= 0) and (mMark.Bottom <= FHead.Height), 'nicht abgeschnitten');
  Assert.IsTrue(mText.Left > mMark.Right, 'Text daneben');
  Assert.AreEqual(cWidth, mText.Right, 'bis zum Rand, dann mit „…“');
  Assert.AreEqual(FHead.Height, mText.Height);
end;

procedure TAtlasIssueCommentHeadTests.WithoutAvatarsNoRoom;
begin
  TAtlasAvatarPainter.Source := nil;
  FHead.HandleNeeded;
  ShowAnna(False);
  Assert.IsTrue(FHead.MarkArea.IsEmpty);
  Assert.AreEqual(0, FHead.TextArea.Left);
  FHead.DrawHead(FTarget.Canvas);
  Assert.AreEqual(0, FAvatars.Asked, 'kein Bild gefragt');
end;

procedure TAtlasIssueCommentHeadTests.HeightFollowsTheSetting;
var
  mHeight: Integer;
begin
  FHead.HandleNeeded;
  ShowAnna(False);
  mHeight := FHead.Height;
  Assert.IsTrue(mHeight >= FHead.ScaleValue(TAtlasIssueCommentHead.cMarkSize));
  FAvatars.Arrive(cUrl, TNetEncoding.Base64.DecodeStringToBytes(cRedPng));
  Assert.AreEqual(mHeight, FHead.Height, 'Bild da');
  TAtlasAvatarPainter.Source := nil;
  Assert.IsTrue(FHead.Height < mHeight, 'nur noch die Schrift');
  TAtlasAvatarPainter.Source := FAvatarsRef;
  Assert.AreEqual(mHeight, FHead.Height, 'wieder eingeschaltet');
end;

procedure TAtlasIssueCommentHeadTests.DrawsInitialsThenImage;
var
  mDisc: TColor;
begin
  FHead.HandleNeeded;
  ShowAnna(False);
  mDisc := TColor(TAtlasAvatarLook.ColorsAt(TAtlasAvatarLook.ColorIndex(Anna, TAtlasAvatarLook.cColorCount),
    TAtlasColors.Light).Background);
  Assert.AreEqual(Integer(ColorToRGB(mDisc)), Integer(MarkColor), 'Kreis mit Initialen');
  FAvatars.Arrive(cUrl, TNetEncoding.Base64.DecodeStringToBytes(cRedPng));
  Assert.AreEqual(Integer(clRed), Integer(MarkColor), 'Bild');
end;

procedure TAtlasIssueCommentHeadTests.MarkedHeadIsAccented;
var
  mColors: TAtlasColors;
begin
  mColors := TAtlasColors.Light;
  FHead.HandleNeeded;
  ShowAnna(False);
  FHead.DrawHead(FTarget.Canvas);
  Assert.AreEqual(Integer(mColors.Muted), Integer(FTarget.Canvas.Font.Color));
  Assert.IsTrue(fsBold in FTarget.Canvas.Font.Style, 'fett');
  ShowAnna(True);
  FHead.DrawHead(FTarget.Canvas);
  Assert.AreEqual(Integer(mColors.Accent), Integer(FTarget.Canvas.Font.Color), 'hervorgehoben');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueCommentHeadTests);

end.
