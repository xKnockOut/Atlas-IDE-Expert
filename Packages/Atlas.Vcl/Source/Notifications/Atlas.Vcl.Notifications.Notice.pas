/// <summary>Nicht modaler Hinweis unten rechts im IDE-Fenster mit Überschrift, Text und einer Zeile Aktionen als
/// Links.</summary>
/// <remarks>
/// Nicht modaler Hinweis mit Aktionen (zuerst für #512 „uses nachziehen“): ein
/// kleines Fenster unten rechts im IDE-Fenster mit Überschrift (fett), Text
/// (gedämpft, auch mehrzeilig) und einer Zeile Aktionen als Links, getrennt
/// durch „ · “. Links davon steht auf Wunsch ein kleines Bild (Picture). Es
/// nimmt dem Editor nie den Fokus (TAtlasPopupWindow) und
/// verschwindet nach cVisibleMs von selbst, solange die Maus nicht darüber
/// steht; „×“ schließt sofort. Ein Klick auf eine Aktion schließt den Hinweis
/// und meldet ihre Nummer an OnAction. Die Benachrichtigungszentrale (#601)
/// bleibt der Ort zum Nachlesen; dieser Hinweis ist ihre eigene Einblendung
/// für Quellen im Verhalten Show.</remarks>
unit Atlas.Vcl.Notifications.Notice;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Graphics,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Atlas.Text.TestSeam,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Vcl.Popup.Window;

type
  TAtlasNoticeWindow = class(TAtlasLayoutPopupWindow)
  public const
    cVisibleMs = 20000;
    /// <summary>Abstand zum Rand des Bereichs, logische Pixel.</summary>
    cMargin = 16;
  private
    FTitle: string;
    FText: string;
    FActions: TArray<string>;
    FActionRects: TArray<TRect>;
    FCloseRect: TRect;
    FHot: Integer;
    FTimer: TTimer;
    FOnAction: TProc<Integer>;
    /// <summary>Bild links; nil = keins.</summary>
    FPicture: TAtlasNotificationPicture;
    /// <summary>Bereich aus dem letzten ShowNotice.</summary>
    FArea: TRect;
    /// <summary>Hinweis neu messen und unten rechts in FArea zeigen.</summary>
    procedure Place;
    /// <summary>Nach cVisibleMs ohne Zutun schließt der Hinweis; steht die Maus darüber, bleibt er eine weitere Runde.
    /// Fehler gehen an TAtlasGuard statt in die VCL.</summary>
    procedure TimerTick(Sender: TObject);
    /// <summary>Linker Rand von Überschrift, Text und Aktionen: hinter dem Bild, falls es eins gibt.</summary>
    function TextLeft: Integer;
    /// <summary>Breite des Fensters: Überschrift mit „×“, längste Textzeile, Zeile der Aktionen.</summary>
    function MeasureWidth: Integer;
    /// <summary>Zeile der Aktionen ab AX, AY; legt FActionRects an.</summary>
    procedure LayoutActions(ADraw: Boolean; AX, AY, ATextHeight: Integer);
    /// <summary>Teil unter APoint (Client): cHitClose für „×“, Index der Aktion oder cHitNone (-1).</summary>
    function HitTest(const APoint: TPoint): Integer;
    /// <summary>Maus verlässt das Fenster: Hervorhebung von Aktion bzw. „×“ aufheben.</summary>
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
  protected
    function Layout(ADraw: Boolean): TSize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Zeigt den Hinweis unten rechts in AArea (Bildschirm, etwa das IDE-Fenster).</summary>
    procedure ShowNotice(const ATitle, AText: string; const AActions: TArray<string>; const AArea: TRect);
    /// <summary>Anderes Bild (nil = keins) am offenen Hinweis: Mit bzw. ohne Bild ändert sich seine Größe, die Ecke
    /// unten rechts bleibt. Seine Zeit läuft weiter; ein geschlossener bleibt zu.</summary>
    procedure ReplacePicture(const APicture: TAtlasNotificationPicture);
    /// <summary>Schließt den Hinweis ohne Aktion und hält den Zeitgeber an; OnAction wird nicht gerufen.</summary>
    procedure Dismiss;
    /// <summary>Wie ein Klick auf Aktion AIndex; außerhalb der Aktionen ohne Wirkung.</summary>
    procedure ClickAction(AIndex: Integer);
    /// <summary>Fläche der Aktion AIndex im Fenster (für Tests); leer, wenn es sie nicht gibt.</summary>
    [TestSeam]
    function ActionRect(AIndex: Integer): TRect;
    /// <summary>Fläche des „×“ im Fenster (Client; für Tests); leer, solange nichts gezeigt wurde.</summary>
    [TestSeam]
    function CloseRect: TRect;
    /// <summary>Lage für AWidth × AHeight unten rechts in AArea mit AMargin Abstand, ganz in AWorkArea.</summary>
    class function PlaceCorner(const AArea: TRect; AWidth, AHeight, AMargin: Integer;
      const AWorkArea: TRect): TRect; static;
    /// <summary>Fett gezeigte Überschrift aus dem letzten ShowNotice.</summary>
    property Title: string read FTitle;
    /// <summary>Gedämpfter, auch mehrzeiliger Text aus dem letzten ShowNotice.</summary>
    property Text: string read FText;
    /// <summary>Beschriftungen der Aktionen aus dem letzten ShowNotice in Anzeigereihenfolge; der Index ist der Wert
    /// für OnAction.</summary>
    property Actions: TArray<string> read FActions;
    /// <summary>Quadratisches Bild links von Überschrift, Text und Aktionen, 24 logische Pixel, oben ausgerichtet; nil
    /// (Vorgabe) = keins, dann bleibt auch kein Platz frei. Vor ShowNotice setzen; am offenen Hinweis gilt
    /// ReplacePicture.</summary>
    property Picture: TAtlasNotificationPicture read FPicture write FPicture;
    /// <summary>Zeitgeber, der den Hinweis nach cVisibleMs schließt; gehört dem Fenster (für Tests sichtbar).</summary>
    [TestSeam]
    property Timer: TTimer read FTimer;
    /// <summary>Gerufen mit dem Index der geklickten Aktion, nachdem der Hinweis geschlossen ist; nil = keine
    /// Reaktion.</summary>
    property OnAction: TProc<Integer> read FOnAction write FOnAction;
  end;

implementation

uses
  System.Math,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Vcl.Popup.Accessibility,
  Atlas.Vcl.Popup.Draw;

const
  cPad = 10;
  cRowGap = 4;
  /// <summary>Kantenlänge des Bildes und sein Abstand zum Text, logische Pixel.</summary>
  cPictureSize = 24;
  cPictureGap = 8;
  cSeparator = '  ·  ';
  cCloseText = '×';
  /// <summary>HitTest: Schließen.</summary>
  cHitClose = -2;
  /// <summary>HitTest: nichts.</summary>
  cHitNone = -1;

{ TAtlasNoticeWindow }

constructor TAtlasNoticeWindow.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  GuardFeature := TAtlasFeature.Files;
  SetAccessible(cUiaToolTipControlType, 'Atlas');
  FHot := cHitNone;
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := cVisibleMs;
  FTimer.OnTimer := TimerTick;
end;

procedure TAtlasNoticeWindow.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mHit: Integer;
begin
  inherited;
  if Button <> mbLeft then
  begin
    Exit;
  end;
  mHit := HitTest(Point(X, Y));
  if mHit = cHitClose then
  begin
    Dismiss;
  end
  else if mHit >= 0 then
  begin
    ClickAction(mHit);
  end;
end;

procedure TAtlasNoticeWindow.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  mHit: Integer;
begin
  inherited;
  mHit := HitTest(Point(X, Y));
  if mHit = cHitNone then
  begin
    Cursor := crDefault;
  end
  else
  begin
    Cursor := crHandPoint;
  end;
  if mHit <> FHot then
  begin
    FHot := mHit;
    Invalidate;
  end;
end;

procedure TAtlasNoticeWindow.TimerTick(Sender: TObject);
begin
  try
    // Wer auf den Hinweis zeigt, liest noch: noch einmal so lange.
    if IsShown and PtInRect(BoundsRect, Mouse.CursorPos) then
    begin
      Exit;
    end;
    Dismiss;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Files, E);
  end;
end;

function TAtlasNoticeWindow.Layout(ADraw: Boolean): TSize;
var
  mX, mY, mTextHeight, mWidth: Integer;
  mLine: string;
  mCloseColor: TAtlasColor;
begin
  Canvas.Font := UIFont;
  mTextHeight := Canvas.TextHeight('Wg');
  if ADraw then
  begin
    Canvas.Brush.Style := bsClear;
  end;
  mX := TextLeft;
  mY := Scale(cPad);
  mWidth := MeasureWidth;
  Canvas.Font.Style := [fsBold];
  PutText(ADraw, mX, mY, FTitle, Colors.Text);
  Canvas.Font.Style := [];
  FCloseRect := Rect(mWidth - Scale(cPad) - Canvas.TextWidth(cCloseText), mY, mWidth - Scale(cPad), mY + mTextHeight);
  mCloseColor := Colors.Muted;
  if FHot = cHitClose then
  begin
    mCloseColor := Colors.Text;
  end;
  PutText(ADraw, FCloseRect.Left, FCloseRect.Top, cCloseText, mCloseColor);
  if FText <> '' then
  begin
    for mLine in FText.Split([sLineBreak]) do
    begin
      mY := mY + mTextHeight + Scale(cRowGap);
      PutText(ADraw, mX, mY, mLine, Colors.Muted);
    end;
  end;
  SetLength(FActionRects, Length(FActions));
  if Length(FActions) > 0 then
  begin
    mY := mY + mTextHeight + Scale(cRowGap) * 2;
    LayoutActions(ADraw, mX, mY, mTextHeight);
  end;
  if ADraw then
  begin
    TAtlasDraw.Picture(Canvas, FPicture, Bounds(Scale(cPad), Scale(cPad), Scale(cPictureSize), Scale(cPictureSize)));
    Canvas.Brush.Style := bsSolid;
  end;
  Result.cx := mWidth;
  Result.cy := mY + mTextHeight + Scale(cPad);
  if Assigned(FPicture) then
  begin
    Result.cy := Max(Result.cy, Scale(cPad) * 2 + Scale(cPictureSize));
  end;
end;

function TAtlasNoticeWindow.TextLeft: Integer;
begin
  Result := Scale(cPad);
  if Assigned(FPicture) then
  begin
    Inc(Result, Scale(cPictureSize) + Scale(cPictureGap));
  end;
end;

function TAtlasNoticeWindow.MeasureWidth: Integer;
var
  mLine: string;
begin
  Canvas.Font.Style := [fsBold];
  Result := TextLeft + Canvas.TextWidth(FTitle);
  Canvas.Font.Style := [];
  // „×“ rechts neben der Überschrift; die endgültige Lage folgt der Breite.
  Result := Result + Scale(cPad) * 2 + Canvas.TextWidth(cCloseText);
  for mLine in FText.Split([sLineBreak]) do
  begin
    Result := Max(Result, TextLeft + Canvas.TextWidth(mLine));
  end;
  if Length(FActions) > 0 then
  begin
    Result := Max(Result, TextLeft + Canvas.TextWidth(string.Join(cSeparator, FActions)));
  end;
  Result := Result + Scale(cPad);
end;

procedure TAtlasNoticeWindow.LayoutActions(ADraw: Boolean; AX, AY, ATextHeight: Integer);
var
  mIndex, mX: Integer;
begin
  mX := AX;
  for mIndex := 0 to High(FActions) do
  begin
    if mIndex > 0 then
    begin
      PutText(ADraw, mX, AY, cSeparator, Colors.Muted);
      Inc(mX, Canvas.TextWidth(cSeparator));
    end;
    FActionRects[mIndex] := Rect(mX, AY, mX + Canvas.TextWidth(FActions[mIndex]), AY + ATextHeight);
    if ADraw and (FHot = mIndex) then
    begin
      Canvas.Font.Style := [fsUnderline];
    end;
    PutText(ADraw, mX, AY, FActions[mIndex], Colors.Accent);
    Canvas.Font.Style := [];
    Inc(mX, Canvas.TextWidth(FActions[mIndex]));
  end;
end;

function TAtlasNoticeWindow.HitTest(const APoint: TPoint): Integer;
var
  mIndex: Integer;
begin
  Result := cHitNone;
  if not FCloseRect.IsEmpty and PtInRect(FCloseRect, APoint) then
  begin
    Exit(cHitClose);
  end;
  for mIndex := 0 to High(FActionRects) do
  begin
    if PtInRect(FActionRects[mIndex], APoint) then
    begin
      Exit(mIndex);
    end;
  end;
end;

procedure TAtlasNoticeWindow.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  if FHot <> cHitNone then
  begin
    FHot := cHitNone;
    Invalidate;
  end;
end;

procedure TAtlasNoticeWindow.ShowNotice(const ATitle, AText: string; const AActions: TArray<string>;
  const AArea: TRect);
begin
  FTitle := ATitle;
  FText := AText;
  FActions := AActions;
  FArea := AArea;
  Place;
  Announce(Trim(ATitle + ' ' + AText));
  FTimer.Enabled := False;
  FTimer.Interval := cVisibleMs;
  FTimer.Enabled := True;
end;

procedure TAtlasNoticeWindow.Place;
var
  mSize: TSize;
begin
  FHot := cHitNone;
  HandleNeeded;
  mSize := Layout(False);
  ShowAt(PlaceCorner(FArea, mSize.cx, mSize.cy, Scale(cMargin), TAtlasAreaMonitor.WorkArea(FArea)));
end;

procedure TAtlasNoticeWindow.ReplacePicture(const APicture: TAtlasNotificationPicture);
var
  mResizes: Boolean;
begin
  mResizes := Assigned(FPicture) <> Assigned(APicture);
  FPicture := APicture;
  if not IsShown then
  begin
    Exit;
  end;
  if mResizes then
  begin
    Place;
  end
  else
  begin
    Invalidate;
  end;
end;

procedure TAtlasNoticeWindow.Dismiss;
begin
  FTimer.Enabled := False;
  FHot := cHitNone;
  HidePopup;
end;

procedure TAtlasNoticeWindow.ClickAction(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex > High(FActions)) then
  begin
    Exit;
  end;
  Dismiss;
  if Assigned(FOnAction) then
  begin
    FOnAction(AIndex);
  end;
end;

function TAtlasNoticeWindow.ActionRect(AIndex: Integer): TRect;
begin
  Result := TRect.Empty;
  if (AIndex >= 0) and (AIndex <= High(FActionRects)) then
  begin
    Result := FActionRects[AIndex];
  end;
end;

function TAtlasNoticeWindow.CloseRect: TRect;
begin
  Result := FCloseRect;
end;

class function TAtlasNoticeWindow.PlaceCorner(const AArea: TRect; AWidth, AHeight, AMargin: Integer;
  const AWorkArea: TRect): TRect;
var
  mLeft, mTop, mRight, mBottom: Integer;
begin
  mRight := Min(AArea.Right, AWorkArea.Right) - AMargin;
  mBottom := Min(AArea.Bottom, AWorkArea.Bottom) - AMargin;
  mLeft := Max(mRight - AWidth, AWorkArea.Left);
  mTop := Max(mBottom - AHeight, AWorkArea.Top);
  Result := Rect(mLeft, mTop, mLeft + AWidth, mTop + AHeight);
end;

end.
