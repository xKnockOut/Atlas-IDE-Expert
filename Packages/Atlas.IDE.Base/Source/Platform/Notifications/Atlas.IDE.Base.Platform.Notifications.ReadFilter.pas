/// <summary>Filter „Alle | Ungelesen | Gelesen“ der Benachrichtigungsliste.</summary>
/// <remarks>
/// Steuerelement in der zweiten Kopfzeile von TAtlasNotificationsWindow (#3743): „Filter:“ und drei Wahlen als Text,
/// die gewählte fett, die übrigen in Akzentfarbe und unterstrichen unter dem Zeiger wie die Aktionen der Einblendungen.
/// Die Breiten sind immer fett gemessen, damit eine andere Wahl nichts verschiebt.
/// - Pfeil links und rechts schalten um; das Fenster ruft MoveKey auch, wenn die Liste die Tastatur hat.
/// - Der Filter bekommt den Fokus nur über Tab, nicht durch einen Klick: Danach gelten die Pfeile weiter der Liste.
/// - Er sagt selbst, welche Einträge er zeigt und was bei leerer Liste steht; nach der Quelle filtert das Fenster.
/// </remarks>
unit Atlas.IDE.Base.Platform.Notifications.ReadFilter;

interface

uses
  Winapi.Messages,
  System.Types,
  System.Classes,
  Vcl.Controls,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Vcl.Forms.Dialog;

type
{$SCOPEDENUMS ON}
  /// <summary>Welche Einträge die Liste zeigt.</summary>
  TAtlasNotificationReadState = (All, Unread, Read);
{$SCOPEDENUMS OFF}

  /// <summary>Drei Wahlen nebeneinander in den Farben eines TAtlasPopupForm.</summary>
  TAtlasNotificationReadFilter = class(TCustomControl)
  private
    /// <summary>Fenster, dessen Farben gelten; besitzt den Filter.</summary>
    FPopup: TAtlasPopupForm;
    /// <summary>Gewählt.</summary>
    FState: TAtlasNotificationReadState;
    /// <summary>Wahl unter der Maus als Ordnungszahl; -1 ohne.</summary>
    FHot: Integer;
    /// <summary>Handler von OnChange.</summary>
    FOnChange: TNotifyEvent;
    /// <summary>Wahl ändern, neu zeichnen und melden; gleicher Wert tut nichts.</summary>
    procedure SetState(AValue: TAtlasNotificationReadState);
    /// <summary>Wahl unter der Maus und Mauszeiger setzen.</summary>
    procedure SetHot(AValue: Integer);
    /// <summary>Ordnungszahl der Wahl bei AX; -1 daneben.</summary>
    function OptionAt(AX: Integer): Integer;
    /// <summary>Wahl AState zeichnen, dahinter die Trennlinie zur nächsten.</summary>
    procedure PaintOption(AState: TAtlasNotificationReadState);
    /// <summary>Pfeiltasten an den Filter statt zum Nachbarn wechseln.</summary>
    procedure WMGetDlgCode(var Message: TWMGetDlgCode); message WM_GETDLGCODE;
    /// <summary>Maus hat den Filter verlassen: nichts mehr hervorgehoben.</summary>
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
  protected
    /// <inheritdoc/>
    procedure Paint; override;
    /// <inheritdoc/>
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    /// <inheritdoc/>
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    /// <inheritdoc/>
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    /// <inheritdoc/>
    procedure DoEnter; override;
    /// <inheritdoc/>
    procedure DoExit; override;
  public
    /// <summary>Filter im Besitz und in den Farben von APopup, auf „Alle“; Parent setzt der Aufrufer.</summary>
    constructor CreateFor(APopup: TAtlasPopupForm);
    /// <summary>Zeigt die Wahl den Eintrag AItem?</summary>
    function Shows(const AItem: IAtlasNotification): Boolean;
    /// <summary>Text der leeren Liste zur Wahl.</summary>
    function EmptyText: string;
    /// <summary>Fläche der Wahl AState in voller Höhe.</summary>
    function OptionRect(AState: TAtlasNotificationReadState): TRect;
    /// <summary>Breite mit Beschriftung und allen Wahlen.</summary>
    function FitWidth: Integer;
    /// <summary>Pfeil links bzw. rechts: vorige bzw. nächste Wahl, am Rand ohne Wirkung. False bei anderen Tasten.
    /// </summary>
    function MoveKey(AKey: Word): Boolean;
    /// <summary>Gewählt; Setzen löst OnChange aus.</summary>
    property State: TAtlasNotificationReadState read FState write SetState;
    /// <summary>Andere Wahl getroffen (Maus, Taste oder Programm).</summary>
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  System.UITypes,
  Vcl.Graphics,
  Atlas.Vcl.Popup.Draw,
  Atlas.Plugin.Notifications.Strings;

const
  /// <summary>Rand links und rechts neben jeder Wahl, logische Pixel.</summary>
  cOptionPad = 8;
  /// <summary>Beschriftung je Wahl.</summary>
  cOptionTexts: array[TAtlasNotificationReadState] of TAtlasNotificationsTextId = (
    TAtlasNotificationsTextId.NotificationsFilterAny,
    TAtlasNotificationsTextId.NotificationsFilterUnread,
    TAtlasNotificationsTextId.NotificationsFilterRead);
  /// <summary>Text der leeren Liste je Wahl.</summary>
  cEmptyTexts: array[TAtlasNotificationReadState] of TAtlasNotificationsTextId = (
    TAtlasNotificationsTextId.NotificationsEmpty,
    TAtlasNotificationsTextId.NotificationsEmptyUnread,
    TAtlasNotificationsTextId.NotificationsEmptyRead);

{ TAtlasNotificationReadFilter }

constructor TAtlasNotificationReadFilter.CreateFor(APopup: TAtlasPopupForm);
begin
  inherited Create(APopup);
  FPopup := APopup;
  FHot := -1;
  ControlStyle := ControlStyle + [csOpaque];
  TabStop := True;
  ParentFont := True;
  // Ein Themenwechsel setzt die Farbe des Fensters; mit ParentColor zeichnet sich dann auch der Filter neu.
  ParentColor := True;
  DoubleBuffered := True;
end;

procedure TAtlasNotificationReadFilter.SetState(AValue: TAtlasNotificationReadState);
begin
  if AValue = FState then
  begin
    Exit;
  end;
  FState := AValue;
  Invalidate;
  if Assigned(FOnChange) then
  begin
    FOnChange(Self);
  end;
end;

procedure TAtlasNotificationReadFilter.SetHot(AValue: Integer);
begin
  if AValue = FHot then
  begin
    Exit;
  end;
  FHot := AValue;
  Cursor := crDefault;
  if FHot >= 0 then
  begin
    Cursor := crHandPoint;
  end;
  Invalidate;
end;

function TAtlasNotificationReadFilter.Shows(const AItem: IAtlasNotification): Boolean;
begin
  Result := (FState = TAtlasNotificationReadState.All) or
    (AItem.Read = (FState = TAtlasNotificationReadState.Read));
end;

function TAtlasNotificationReadFilter.EmptyText: string;
begin
  Result := TAtlasNotificationsStrings.Text(cEmptyTexts[FState]);
end;

function TAtlasNotificationReadFilter.OptionRect(AState: TAtlasNotificationReadState): TRect;
var
  mState: TAtlasNotificationReadState;
  mLeft: Integer;
begin
  Canvas.Font := Font;
  mLeft := Canvas.TextWidth(TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsFilter));
  Canvas.Font.Style := [fsBold];
  Result := Rect(mLeft, 0, mLeft, Height);
  for mState := Low(TAtlasNotificationReadState) to AState do
  begin
    Result.Left := Result.Right;
    Result.Right := Result.Left + Canvas.TextWidth(TAtlasNotificationsStrings.Text(cOptionTexts[mState])) +
      2 * ScaleValue(cOptionPad);
  end;
end;

function TAtlasNotificationReadFilter.FitWidth: Integer;
begin
  Result := OptionRect(High(TAtlasNotificationReadState)).Right;
end;

function TAtlasNotificationReadFilter.OptionAt(AX: Integer): Integer;
var
  mState: TAtlasNotificationReadState;
  mRect: TRect;
begin
  Result := -1;
  for mState := Low(TAtlasNotificationReadState) to High(TAtlasNotificationReadState) do
  begin
    mRect := OptionRect(mState);
    if (AX >= mRect.Left) and (AX < mRect.Right) then
    begin
      Result := Ord(mState);
    end;
  end;
end;

function TAtlasNotificationReadFilter.MoveKey(AKey: Word): Boolean;
begin
  Result := True;
  case AKey of
    VK_LEFT:
      State := TAtlasNotificationReadState(Max(Ord(Low(TAtlasNotificationReadState)), Ord(FState) - 1));
    VK_RIGHT:
      State := TAtlasNotificationReadState(Min(Ord(High(TAtlasNotificationReadState)), Ord(FState) + 1));
  else
    Result := False;
  end;
end;

procedure TAtlasNotificationReadFilter.Paint;
var
  mPart: TRect;
  mText: string;
  mState: TAtlasNotificationReadState;
begin
  mPart := Rect(0, 0, Width, Height);
  Canvas.Font := Font;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(FPopup.Colors.Surface);
  Canvas.FillRect(mPart);
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Color := ToColor(FPopup.Colors.Muted);
  mText := TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsFilter);
  DrawText(Canvas.Handle, PChar(mText), -1, mPart, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX);
  for mState := Low(TAtlasNotificationReadState) to High(TAtlasNotificationReadState) do
  begin
    PaintOption(mState);
  end;
end;

procedure TAtlasNotificationReadFilter.PaintOption(AState: TAtlasNotificationReadState);
const
  /// <summary>Abstand der Trennlinie bzw. des Fokusrahmens zum oberen und unteren Rand, logische Pixel.</summary>
  cLineInset = 10;
  cFocusInset = 5;
var
  mPart: TRect;
  mText: string;
begin
  mPart := OptionRect(AState);
  Canvas.Font.Style := [];
  Canvas.Font.Color := ToColor(FPopup.Colors.Accent);
  if AState = FState then
  begin
    Canvas.Font.Style := [fsBold];
    Canvas.Font.Color := ToColor(FPopup.Colors.Text);
  end
  else if Ord(AState) = FHot then
  begin
    Canvas.Font.Style := [fsUnderline];
  end;
  mText := TAtlasNotificationsStrings.Text(cOptionTexts[AState]);
  DrawText(Canvas.Handle, PChar(mText), -1, mPart, DT_SINGLELINE or DT_CENTER or DT_VCENTER or DT_NOPREFIX);
  Canvas.Pen.Color := ToColor(FPopup.Colors.Line);
  if AState < High(TAtlasNotificationReadState) then
  begin
    Canvas.MoveTo(mPart.Right, mPart.Top + ScaleValue(cLineInset));
    Canvas.LineTo(mPart.Right, mPart.Bottom - ScaleValue(cLineInset));
  end;
  if Focused and (AState = FState) then
  begin
    Canvas.Pen.Color := ToColor(FPopup.Colors.Accent);
    Canvas.Rectangle(mPart.Left + 1, mPart.Top + ScaleValue(cFocusInset), mPart.Right,
      mPart.Bottom - ScaleValue(cFocusInset));
  end;
end;

procedure TAtlasNotificationReadFilter.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseMove(Shift, X, Y);
  SetHot(OptionAt(X));
end;

procedure TAtlasNotificationReadFilter.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mOption: Integer;
begin
  inherited MouseUp(Button, Shift, X, Y);
  mOption := OptionAt(X);
  // Losgelassen, wo auch immer die Maus inzwischen steht: Nur über dem Filter zählt es.
  if (Button = mbLeft) and (mOption >= 0) and (Y >= 0) and (Y < Height) then
  begin
    State := TAtlasNotificationReadState(mOption);
  end;
end;

procedure TAtlasNotificationReadFilter.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if (Shift = []) and MoveKey(Key) then
  begin
    Key := 0;
  end;
end;

procedure TAtlasNotificationReadFilter.DoEnter;
begin
  inherited DoEnter;
  Invalidate;
end;

procedure TAtlasNotificationReadFilter.DoExit;
begin
  inherited DoExit;
  Invalidate;
end;

procedure TAtlasNotificationReadFilter.WMGetDlgCode(var Message: TWMGetDlgCode);
begin
  inherited;
  Message.Result := Message.Result or DLGC_WANTARROWS;
end;

procedure TAtlasNotificationReadFilter.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  SetHot(-1);
end;

end.
