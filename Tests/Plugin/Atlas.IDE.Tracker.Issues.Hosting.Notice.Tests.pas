unit Atlas.IDE.Tracker.Issues.Hosting.Notice.Tests;

// Einblendung des Trackers in der IDE (Atlas.IDE.Tracker.Issues.Hosting.Notice, #1271, #3536): Die Ansicht legt das
// Fenster beim ersten Anzeigen an, nimmt es mit CloseNotice und beim Freigeben zurück und meldet „minimiert“ aus
// Anwendung und Hauptfenster. Das Testprogramm läuft ohne IDE (kein Thema der IDE: die Farben liefert TAtlasIdeStyle
// dann selbst) und ohne Hauptfenster. Dazu die Person am Hinweis: ihr Bild in der Einblendung und für die Zentrale.

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Avatars,
  Atlas.IDE.Tracker.Issues.Contract.Notice,
  Atlas.IDE.Tracker.Issues.Hosting.Notice;

type
  /// <summary>Quelle ohne Bilder, die ihre Fragen zählt: Jedes Zeichnen einer Person mit Bildadresse fragt einmal.
  /// </summary>
  TNoticeAvatars = class(TInterfacedObject, IAtlasAvatars)
  private
    /// <summary>Empfänger; nil ohne.</summary>
    FChanged: TProc<string>;
  public
    /// <summary>Zahl der Fragen.</summary>
    Asked: Integer;
    /// <inheritdoc/>
    function TryGet(const AUrl: string; out AData: TBytes): Boolean;
    /// <inheritdoc/>
    function Subscribe(const AChanged: TProc<string>): Integer;
    /// <inheritdoc/>
    procedure Unsubscribe(AHandle: Integer);
    /// <summary>Meldet ein eingetroffenes Bild.</summary>
    procedure Arrive;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TIdeNoticeViewTests = class
  private
    /// <summary>Bilder der Personen, eingeschaltet mit PicturesOn.</summary>
    FAvatars: TNoticeAvatars;
    /// <summary>Prüfling mit Person.</summary>
    FView: TAtlasNoticeView;
    /// <summary>Hält FView.</summary>
    FViewRef: IAtlasNoticeView;
    /// <summary>Meldungen von WatchPictures.</summary>
    FReports: Integer;
    /// <summary>Bilder einschalten (issues.avatars) und die Ansicht anlegen.</summary>
    procedure PicturesOn;
  public
    [Test]
    procedure CloseWithoutNoticeIsHarmless;
    [Test]
    procedure NotMinimizedWithoutMinimizedWindows;
    [Test]
    procedure ShowThenCloseIsHarmless;
    [Test]
    procedure ShowTwiceReusesTheWindow;
    [Test]
    procedure CloseTwiceIsHarmless;
    [Test]
    procedure ShowAfterCloseWorks;
    [Test]
    procedure FreeingTheViewClosesTheNotice;
    /// <summary>Ein Bild gibt es nur mit issues.avatars und nur für eine bekannte Person.</summary>
    [Test]
    procedure PictureNeedsPersonAndSetting;
    /// <summary>Die Einblendung zeigt die Person dieses Hinweises, beim nächsten ohne Person keine mehr.</summary>
    [Test]
    procedure ToastShowsPersonOfItsNotice;
    /// <summary>Trifft das Bild ein, zeichnet sich die offene Einblendung neu.</summary>
    [Test]
    procedure ArrivedPictureRedrawsToast;
    /// <summary>Bilder umgeschaltet, während die Einblendung offen ist: Der Kreis geht samt seinem Platz und kommt
    /// wieder; die Ecke unten rechts bleibt, wo sie ist. Eine schon verschwundene kommt nicht zurück.</summary>
    [Test]
    procedure OpenToastFollowsTheSetting;
    /// <summary>Das Bild für die Zentrale zeichnet in den fremden Gerätekontext, genau in seinen Bereich.</summary>
    [Test]
    procedure PictureDrawsIntoForeignContext;
    /// <summary>Gemeldet wird nur, was seit der letzten Meldung gezeichnet wurde, und das Umschalten.</summary>
    [Test]
    procedure WatchReportsWhatWasDrawn;
    /// <summary>Nach dem Freigeben der Ansicht meldet niemand mehr.</summary>
    [Test]
    procedure WatchEndsWithView;
    /// <summary>Bilder aus und alles freigeben.</summary>
    [TearDown]
    procedure TearDown;
  end;

implementation

uses
  System.Types,
  Vcl.Forms,
  Vcl.Graphics,
  Atlas.Plugin.Notifications.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars;

/// <summary>Keine Person.</summary>
function Nobody: TAtlasTrackerUser;
begin
  Result := Default(TAtlasTrackerUser);
end;

/// <summary>Person mit Bildadresse.</summary>
function Anna: TAtlasTrackerUser;
begin
  Result := TAtlasTrackerUser.Create('anna', 'Anna Berger');
  Result.Avatar := 'https://firma.example/hub/anna.png';
end;

{ TNoticeAvatars }

function TNoticeAvatars.TryGet(const AUrl: string; out AData: TBytes): Boolean;
begin
  AData := nil;
  Inc(Asked);
  Result := False;
end;

function TNoticeAvatars.Subscribe(const AChanged: TProc<string>): Integer;
begin
  FChanged := AChanged;
  Result := 1;
end;

procedure TNoticeAvatars.Unsubscribe(AHandle: Integer);
begin
  FChanged := nil;
end;

procedure TNoticeAvatars.Arrive;
begin
  FChanged(Anna.Avatar);
end;

{ TIdeNoticeViewTests }

procedure TIdeNoticeViewTests.PicturesOn;
begin
  FReports := 0;
  FAvatars := TNoticeAvatars.Create;
  TAtlasAvatarPainter.Source := FAvatars;
  FView := TAtlasNoticeView.Create;
  FViewRef := FView;
end;

procedure TIdeNoticeViewTests.TearDown;
begin
  if FViewRef <> nil then
  begin
    FViewRef.CloseNotice;
  end;
  FView := nil;
  FViewRef := nil;
  FAvatars := nil;
  TAtlasAvatarPainter.Source := nil;
end;

procedure TIdeNoticeViewTests.CloseWithoutNoticeIsHarmless;
var
  mView: IAtlasNoticeView;
begin
  mView := TAtlasNoticeView.Create;
  Assert.WillNotRaise(
    procedure
    begin
      mView.CloseNotice;
    end);
end;

procedure TIdeNoticeViewTests.NotMinimizedWithoutMinimizedWindows;
var
  mView: IAtlasNoticeView;
begin
  mView := TAtlasNoticeView.Create;
  Assert.IsFalse(mView.Minimized);
end;

procedure TIdeNoticeViewTests.ShowThenCloseIsHarmless;
var
  mView: IAtlasNoticeView;
begin
  mView := TAtlasNoticeView.Create;
  Assert.WillNotRaise(
    procedure
    begin
      mView.ShowNotice('Titel', 'Text des Hinweises', 'Öffnen', Nobody, nil);
      mView.CloseNotice;
    end);
end;

procedure TIdeNoticeViewTests.ShowTwiceReusesTheWindow;
var
  mView: IAtlasNoticeView;
begin
  mView := TAtlasNoticeView.Create;
  try
    Assert.WillNotRaise(
      procedure
      begin
        mView.ShowNotice('Erster', 'Text', 'Öffnen', Nobody, nil);
        mView.ShowNotice('Zweiter', 'Anderer Text', 'Öffnen', Nobody, nil);
      end);
  finally
    mView.CloseNotice;
  end;
end;

procedure TIdeNoticeViewTests.CloseTwiceIsHarmless;
var
  mView: IAtlasNoticeView;
begin
  mView := TAtlasNoticeView.Create;
  mView.ShowNotice('Titel', 'Text', 'Öffnen', Nobody, nil);
  Assert.WillNotRaise(
    procedure
    begin
      mView.CloseNotice;
      mView.CloseNotice;
    end);
end;

procedure TIdeNoticeViewTests.ShowAfterCloseWorks;
var
  mView: IAtlasNoticeView;
begin
  mView := TAtlasNoticeView.Create;
  mView.ShowNotice('Erster', 'Text', 'Öffnen', Nobody, nil);
  mView.CloseNotice;
  try
    Assert.WillNotRaise(
      procedure
      begin
        mView.ShowNotice('Zweiter', 'Text', 'Öffnen', Nobody, nil);
      end);
  finally
    mView.CloseNotice;
  end;
end;

procedure TIdeNoticeViewTests.FreeingTheViewClosesTheNotice;
var
  mView: IAtlasNoticeView;
begin
  mView := TAtlasNoticeView.Create;
  mView.ShowNotice('Titel', 'Text', 'Öffnen', Nobody, nil);
  mView := nil;
  Assert.IsNull(mView, 'Die Ansicht ist freigegeben, ohne dass etwas auffällt');
end;

procedure TIdeNoticeViewTests.PictureNeedsPersonAndSetting;
var
  mPicture: TAtlasNotificationPicture;
begin
  PicturesOn;
  mPicture := FViewRef.PictureOf(Anna);
  Assert.IsTrue(Assigned(mPicture));
  mPicture := FViewRef.PictureOf(Nobody);
  Assert.IsFalse(Assigned(mPicture), 'ohne Person');
  TAtlasAvatarPainter.Source := nil;
  mPicture := FViewRef.PictureOf(Anna);
  Assert.IsFalse(Assigned(mPicture), 'Einstellung aus');
end;

procedure TIdeNoticeViewTests.ToastShowsPersonOfItsNotice;
var
  mPicture: TAtlasNotificationPicture;
begin
  PicturesOn;
  FViewRef.ShowNotice('ATL-1 geändert', 'Titel', 'Öffnen', Anna, nil);
  mPicture := FView.Toast.Picture;
  Assert.IsTrue(Assigned(mPicture));
  FViewRef.ShowNotice('2 weitere Issues geändert', 'Titel', 'Öffnen', Nobody, nil);
  mPicture := FView.Toast.Picture;
  Assert.IsFalse(Assigned(mPicture), 'die Person des vorigen Hinweises');
  FViewRef.CloseNotice;
  Assert.IsNull(FView.Toast);
end;

procedure TIdeNoticeViewTests.ArrivedPictureRedrawsToast;
var
  mAsked: Integer;
begin
  PicturesOn;
  FViewRef.ShowNotice('ATL-1 geändert', 'Titel', 'Öffnen', Anna, nil);
  Application.ProcessMessages;
  mAsked := FAvatars.Asked;
  Assert.IsTrue(mAsked > 0, 'gezeigt');
  FAvatars.Arrive;
  Application.ProcessMessages;
  Assert.IsTrue(FAvatars.Asked > mAsked, 'neu gezeichnet');
  FViewRef.CloseNotice;
  mAsked := FAvatars.Asked;
  FAvatars.Arrive;
  Application.ProcessMessages;
  Assert.AreEqual(mAsked, FAvatars.Asked, 'geschlossen');
end;

procedure TIdeNoticeViewTests.OpenToastFollowsTheSetting;
var
  mShown: TRect;
  mPicture: TAtlasNotificationPicture;
  mKeep: IAtlasAvatars;
begin
  PicturesOn;
  mKeep := FAvatars;
  FViewRef.ShowNotice('ATL-1 geändert', 'Titel', 'Öffnen', Anna, nil);
  mShown := FView.Toast.BoundsRect;
  TAtlasAvatarPainter.Source := nil;
  mPicture := FView.Toast.Picture;
  Assert.IsFalse(Assigned(mPicture), 'ausgeschaltet');
  Assert.IsTrue(FView.Toast.Width < mShown.Width, 'kein Platz frei');
  Assert.AreEqual(mShown.Right, FView.Toast.BoundsRect.Right);
  Assert.AreEqual(mShown.Bottom, FView.Toast.BoundsRect.Bottom);
  TAtlasAvatarPainter.Source := mKeep;
  Assert.AreEqual(mShown.Width, FView.Toast.Width, 'wieder an');
  FView.Toast.Dismiss;
  TAtlasAvatarPainter.Source := nil;
  Assert.IsFalse(FView.Toast.IsShown, 'verschwunden bleibt verschwunden');
end;

procedure TIdeNoticeViewTests.PictureDrawsIntoForeignContext;
const
  cEdge = 60;
var
  mTarget: TBitmap;
  mPicture: TAtlasNotificationPicture;
begin
  PicturesOn;
  mPicture := FViewRef.PictureOf(Anna);
  mTarget := TBitmap.Create;
  try
    mTarget.PixelFormat := pf32bit;
    mTarget.SetSize(cEdge, cEdge);
    mTarget.Canvas.Brush.Color := clWhite;
    mTarget.Canvas.FillRect(TRect.Create(0, 0, cEdge, cEdge));
    mPicture(mTarget.Canvas.Handle, TRect.Create(20, 20, 40, 40));
    Assert.AreNotEqual(Integer(clWhite), Integer(mTarget.Canvas.Pixels[30, 22]), 'Kreis über den Initialen');
    Assert.AreEqual(Integer(clWhite), Integer(mTarget.Canvas.Pixels[30, 18]), 'darüber');
    Assert.AreEqual(Integer(clWhite), Integer(mTarget.Canvas.Pixels[42, 30]), 'daneben');
  finally
    mTarget.Free;
  end;
end;

procedure TIdeNoticeViewTests.WatchReportsWhatWasDrawn;
var
  mTarget: TBitmap;
  mPicture: TAtlasNotificationPicture;
begin
  PicturesOn;
  FViewRef.WatchPictures(
    procedure
    begin
      Inc(FReports);
    end);
  FAvatars.Arrive;
  Assert.AreEqual(0, FReports, 'nichts gezeichnet, nichts zu erneuern');
  mPicture := FViewRef.PictureOf(Anna);
  mTarget := TBitmap.Create;
  try
    mTarget.SetSize(20, 20);
    mPicture(mTarget.Canvas.Handle, TRect.Create(0, 0, 20, 20));
  finally
    mTarget.Free;
  end;
  FAvatars.Arrive;
  Assert.AreEqual(1, FReports);
  FAvatars.Arrive;
  Assert.AreEqual(1, FReports, 'seitdem nicht gezeichnet');
  TAtlasAvatarPainter.Source := nil;
  Assert.AreEqual(2, FReports, 'ausgeschaltet');
  FViewRef.WatchPictures(nil);
  FAvatars := TNoticeAvatars.Create;
  TAtlasAvatarPainter.Source := FAvatars;
  Assert.AreEqual(2, FReports, 'abgemeldet');
end;

procedure TIdeNoticeViewTests.WatchEndsWithView;
begin
  PicturesOn;
  FViewRef.WatchPictures(
    procedure
    begin
      Inc(FReports);
    end);
  FView := nil;
  FViewRef := nil;
  TAtlasAvatarPainter.Source := nil;
  Assert.AreEqual(0, FReports);
end;

end.
