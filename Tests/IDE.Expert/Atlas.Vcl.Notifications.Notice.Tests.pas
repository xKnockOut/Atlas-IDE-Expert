unit Atlas.Vcl.Notifications.Notice.Tests;

// Nicht modaler Hinweis mit Aktionen (#512): Lage unten rechts im Bereich und
// ganz im Arbeitsbereich, Aktionen als Links, Klick meldet die Nummer und
// schließt, Zeitgeber zum Ausblenden. Dazu das Bild links: eingerückter Text, Mindesthöhe, ohne Bild wie zuvor.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasNoticeWindowTests = class
  public
    [Test]
    procedure SitsInLowerRightCornerInsideWorkArea;
    /// <summary>Füllt das Hauptfenster einen Monitor, bleibt der Hinweis dort, auch wenn rechts daneben noch einer
    /// steht; maximierte Fenster ragen dabei um ihren Rahmen hinaus.</summary>
    [Test]
    procedure StaysOnMonitorOfItsArea;
    [Test]
    procedure ActionsReportIndexAndHide;
    /// <summary>Das Bild steht oben links, der Text rückt um seine Breite; ohne Bild ist alles wieder wie zuvor.
    /// </summary>
    [Test]
    procedure PictureIndentsText;
    /// <summary>Auch ein einzeiliger Hinweis ist so hoch wie sein Bild samt Rand.</summary>
    [Test]
    procedure PictureFitsIntoShortNotice;
    /// <summary>Die Größe des Bildes folgt der Auflösung des Bildschirms.</summary>
    [Test]
    procedure PictureScales;
    /// <summary>Bild am offenen Hinweis weg und wieder da: Die Größe passt sich an, die Ecke unten rechts bleibt; am
    /// geschlossenen geschieht nichts.</summary>
    [Test]
    procedure PictureChangesWhileOpen;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Vcl.Forms,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Style.Palette,
  Atlas.Vcl.Notifications.Notice;

const
  /// <summary>Um so viele Pixel rückt das Bild den Text bei 96 dpi: 24 Bild, 8 Abstand.</summary>
  cIndent = 32;
  /// <summary>Höhe eines Bildes samt Rand oben und unten bei 96 dpi.</summary>
  cPictureHeight = 44;

type
  /// <summary>Zugang zum Zeichnen.</summary>
  TNoticeAccess = class(TAtlasNoticeWindow);

/// <summary>Neuer Hinweis für APPI dpi; der Aufrufer gibt ihn frei.</summary>
function NewNotice(APPI: Integer): TNoticeAccess;
begin
  Result := TNoticeAccess.Create(nil);
  Result.Colors := TAtlasColors.Light;
  Result.SetScaling(APPI, 1, 'Segoe UI', 9);
end;

/// <summary>Zeigt AWindow mit Überschrift, Text und einer Aktion.</summary>
procedure ShowFull(AWindow: TNoticeAccess);
begin
  AWindow.ShowNotice('ATL-1 geändert', 'Neuer Kommentar', TArray<string>.Create('Öffnen'), Rect(0, 0, 1200, 900));
end;

/// <summary>ARect als Text „links,oben,rechts,unten“; so nennt eine Abweichung beide Werte.</summary>
function RectText(const ARect: TRect): string;
begin
  Result := Format('%d,%d,%d,%d', [ARect.Left, ARect.Top, ARect.Right, ARect.Bottom]);
end;

{ TAtlasNoticeWindowTests }

procedure TAtlasNoticeWindowTests.SitsInLowerRightCornerInsideWorkArea;
var
  mBounds: TRect;
begin
  mBounds := TAtlasNoticeWindow.PlaceCorner(Rect(100, 50, 1100, 850), 300, 80, 16, Rect(0, 0, 1920, 1040));
  Assert.AreEqual(784, mBounds.Left);
  Assert.AreEqual(754, mBounds.Top);
  Assert.AreEqual(300, mBounds.Width);
  Assert.AreEqual(80, mBounds.Height);
  // IDE-Fenster ragt über den Bildschirm hinaus: Der Hinweis bleibt im Arbeitsbereich.
  mBounds := TAtlasNoticeWindow.PlaceCorner(Rect(1000, 500, 2500, 1500), 300, 80, 16, Rect(0, 0, 1920, 1040));
  Assert.AreEqual(1604, mBounds.Left);
  Assert.AreEqual(944, mBounds.Top);
end;

procedure TAtlasNoticeWindowTests.StaysOnMonitorOfItsArea;
const
  /// <summary>Rahmen eines maximierten Fensters.</summary>
  cFrame = 8;
var
  mWindow: TNoticeAccess;
  mIndex, mFrame: Integer;
  mWork, mArea: TRect;
begin
  mWindow := NewNotice(96);
  try
    for mIndex := 0 to Screen.MonitorCount - 1 do
    begin
      mWork := Screen.Monitors[mIndex].WorkareaRect;
      for mFrame := 0 to 1 do
      begin
        mArea := mWork;
        mArea.Inflate(mFrame * cFrame, mFrame * cFrame);
        mWindow.ShowNotice('Titel', 'Text', TArray<string>.Create('Öffnen'), mArea);
        Assert.IsTrue(mWork.Contains(mWindow.BoundsRect),
          Format('Monitor %d: %s in %s', [mIndex, RectText(mWindow.BoundsRect), RectText(mWork)]));
      end;
    end;
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasNoticeWindowTests.ActionsReportIndexAndHide;
var
  mWindow: TAtlasNoticeWindow;
  mChosen: Integer;
begin
  mChosen := -1;
  mWindow := TAtlasNoticeWindow.Create(nil);
  try
    mWindow.Colors := TAtlasColors.Light;
    mWindow.SetScaling(96, 1, 'Segoe UI', 9);
    mWindow.OnAction :=
      procedure(AIndex: Integer)
      begin
        mChosen := AIndex;
      end;
    mWindow.ShowNotice('7 Units verwenden noch Kunden. Anpassen?', 'In der Projektgruppe: 9 Units.',
      ['Im Projekt anpassen …', 'In der Projektgruppe anpassen …'], Rect(0, 0, 1200, 900));
    try
      Assert.IsTrue(mWindow.IsShown);
      Assert.IsTrue(mWindow.Timer.Enabled, 'verschwindet von selbst');
      Assert.AreEqual(TAtlasNoticeWindow.cVisibleMs, Integer(mWindow.Timer.Interval));
      Assert.IsFalse(mWindow.ActionRect(0).IsEmpty);
      Assert.IsFalse(mWindow.ActionRect(1).IsEmpty);
      Assert.IsTrue(mWindow.ActionRect(1).Left > mWindow.ActionRect(0).Right, 'nebeneinander');
      Assert.IsTrue(mWindow.ActionRect(2).IsEmpty);
      Assert.IsFalse(mWindow.CloseRect.IsEmpty, '„×“ ist da');
      mWindow.ClickAction(5);
      Assert.AreEqual(-1, mChosen, 'unbekannte Aktion ohne Wirkung');
      mWindow.ClickAction(1);
      Assert.AreEqual(1, mChosen);
      Assert.IsFalse(mWindow.IsShown, 'Klick blendet aus');
    finally
      mWindow.Dismiss;
    end;
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasNoticeWindowTests.PictureIndentsText;
var
  mWindow: TNoticeAccess;
  mPlain, mAction, mArea: TRect;
  mDrawn: Integer;
begin
  mDrawn := 0;
  mWindow := NewNotice(96);
  try
    ShowFull(mWindow);
    mPlain := mWindow.BoundsRect;
    mAction := mWindow.ActionRect(0);
    mWindow.Picture :=
      procedure(ADC: THandle; const AArea: TRect)
      begin
        Inc(mDrawn);
        mArea := AArea;
      end;
    ShowFull(mWindow);
    Assert.AreEqual(mAction.Left + cIndent, mWindow.ActionRect(0).Left);
    Assert.AreEqual(mAction.Top, mWindow.ActionRect(0).Top);
    Assert.AreEqual(mPlain.Width + cIndent, mWindow.Width);
    Assert.AreEqual(mPlain.Height, mWindow.Height, 'drei Zeilen sind höher als das Bild');
    Assert.AreEqual(0, mDrawn, 'beim Messen nicht');
    mWindow.Paint;
    Assert.AreEqual(1, mDrawn);
    Assert.AreEqual('10,10,34,34', RectText(mArea), 'oben links');
    mWindow.Picture := nil;
    ShowFull(mWindow);
    mWindow.Paint;
    Assert.AreEqual(1, mDrawn);
    Assert.AreEqual(RectText(mPlain), RectText(mWindow.BoundsRect));
    Assert.AreEqual(RectText(mAction), RectText(mWindow.ActionRect(0)));
  finally
    mWindow.Dismiss;
    mWindow.Free;
  end;
end;

procedure TAtlasNoticeWindowTests.PictureFitsIntoShortNotice;
var
  mWindow: TNoticeAccess;
begin
  mWindow := NewNotice(96);
  try
    mWindow.ShowNotice('ATL-1 geändert', '', nil, Rect(0, 0, 1200, 900));
    Assert.IsTrue(mWindow.Height < cPictureHeight);
    mWindow.Picture :=
      procedure(ADC: THandle; const AArea: TRect)
      begin
        // Nur die Größe zählt.
      end;
    mWindow.ShowNotice('ATL-1 geändert', '', nil, Rect(0, 0, 1200, 900));
    Assert.AreEqual(cPictureHeight, mWindow.Height);
  finally
    mWindow.Dismiss;
    mWindow.Free;
  end;
end;

procedure TAtlasNoticeWindowTests.PictureChangesWhileOpen;
var
  mWindow: TNoticeAccess;
  mPicture: TAtlasNotificationPicture;
  mWith, mWithout: TRect;
begin
  mPicture :=
    procedure(ADC: THandle; const AArea: TRect)
    begin
      // Nur die Größe zählt.
    end;
  mWindow := NewNotice(96);
  try
    mWindow.Picture := mPicture;
    ShowFull(mWindow);
    mWith := mWindow.BoundsRect;
    mWindow.ReplacePicture(nil);
    mWithout := mWindow.BoundsRect;
    Assert.AreEqual(mWith.Width - cIndent, mWithout.Width);
    Assert.AreEqual(mWith.Right, mWithout.Right);
    Assert.AreEqual(mWith.Bottom, mWithout.Bottom);
    mWindow.ReplacePicture(mPicture);
    Assert.AreEqual(RectText(mWith), RectText(mWindow.BoundsRect));
    mWindow.Dismiss;
    mWindow.ReplacePicture(nil);
    Assert.IsFalse(mWindow.IsShown, 'bleibt zu');
  finally
    mWindow.Dismiss;
    mWindow.Free;
  end;
end;

procedure TAtlasNoticeWindowTests.PictureScales;
var
  mWindow: TNoticeAccess;
  mArea: TRect;
begin
  mArea := TRect.Empty;
  mWindow := NewNotice(144);
  try
    mWindow.Picture :=
      procedure(ADC: THandle; const AArea: TRect)
      begin
        mArea := AArea;
      end;
    ShowFull(mWindow);
    mWindow.Paint;
    Assert.AreEqual('15,15,51,51', RectText(mArea));
  finally
    mWindow.Dismiss;
    mWindow.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNoticeWindowTests);

end.
