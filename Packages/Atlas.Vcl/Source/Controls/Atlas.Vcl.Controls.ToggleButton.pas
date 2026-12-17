/// <summary>Kompakter Umschalter mit Kurztext („Aa“, „.*“) für Leisten (#3552), der sich wie ein TCheckBox
/// verhält.</summary>
/// <remarks>
/// Kompakter Umschalter mit Kurztext („Aa“, „.*“) für Leisten (#3552), etwa die Optionen der Suchleiste im Editor
/// statt Kästchen mit langem Text. Verhält sich wie ein TCheckBox, damit Aufrufer nur den Typ tauschen:
/// - Checked setzen löst OnClick aus, auch per Programm (wie TCheckBox); ein Klick oder die Leertaste schaltet um.
/// - Er nimmt den Fokus über die Tab-Taste (Tab-Reihenfolge der Leiste bleibt), ein Mausklick holt ihn aber nicht:
///   Wer im Suchfeld tippt, schaltet eine Option um und tippt weiter.
/// - OnKeyDown, OnEnter und OnContextPopup stehen offen wie beim TCheckBox (Rechtsklick auf „.*“ öffnet die
///   Regex-Bausteine).
/// - Gezeichnet nach dem Thema des Fensters (TAtlasUiTheme.WindowColors): eingeschaltet mit Akzentrahmen auf der
///   Auswahlfarbe, beim Überfahren ein Rahmen in der Linienfarbe, gesperrt in Grau. Underline unterstreicht den
///   Kurztext („ab“ für „Ganzes Wort“).
/// - FitWidth: Breite für den Kurztext (Text plus Rand, mindestens quadratisch).</remarks>
unit Atlas.Vcl.Controls.ToggleButton;

interface

uses
  Winapi.Messages,
  System.Classes,
  Vcl.Controls;

type
  TAtlasToggleButton = class(TCustomControl)
  public const
    /// <summary>Vorgabe für Breite und Höhe vor dem Skalieren.</summary>
    cSize = 22;
  private
    FChecked: Boolean;
    FUnderline: Boolean;
    FHot: Boolean;
    /// <summary>Setzt den Zustand, zeichnet neu und löst wie beim TCheckBox OnClick aus; gleicher Wert ändert nichts
    /// und löst nichts aus.</summary>
    procedure SetChecked(AValue: Boolean);
    /// <summary>Schaltet das Unterstreichen des Kurztexts ein bzw. aus und zeichnet neu.</summary>
    procedure SetUnderline(AValue: Boolean);
    /// <summary>Maus über dem Knopf: Rahmen in der Linienfarbe zeigen.</summary>
    procedure CMMouseEnter(var Message: TMessage); message CM_MOUSEENTER;
    /// <summary>Maus verlässt den Knopf: Rahmen der Hervorhebung entfernen.</summary>
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
    /// <summary>Gesperrt bzw. frei: neu zeichnen (gesperrt in Grau).</summary>
    procedure CMEnabledChanged(var Message: TMessage); message CM_ENABLEDCHANGED;
    /// <summary>Neuer Kurztext: neu zeichnen; die Breite passt FitWidth an, nicht diese Nachricht.</summary>
    procedure CMTextChanged(var Message: TMessage); message CM_TEXTCHANGED;
  protected
    procedure Paint; override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure DoEnter; override;
    procedure DoExit; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Schaltet um wie ein Klick (löst OnClick aus).</summary>
    procedure Toggle;
    /// <summary>Breite für den Kurztext bei der DPI des Umschalters: Text plus ARoom an Rand (logische Pixel),
    /// mindestens so breit wie hoch.</summary>
    function FitWidth(ARoom: Integer): Integer;
    /// <summary>Eingeschaltet (Akzentrahmen auf der Auswahlfarbe); Setzen löst OnClick aus wie beim
    /// TCheckBox.</summary>
    property Checked: Boolean read FChecked write SetChecked;
    /// <summary>Kurztext unterstrichen zeichnen (etwa „ab“ für „Ganzes Wort“).</summary>
    property Underline: Boolean read FUnderline write SetUnderline;
    property Caption;
    property OnClick;
    property OnKeyDown;
    property OnEnter;
    property OnExit;
    property OnContextPopup;
  end;

implementation

uses
  Winapi.Windows,
  System.Types,
  System.UITypes,
  Vcl.Graphics,
  Atlas.Plugin.Style.Palette,
  Atlas.Vcl.Theme.Service;

{ TAtlasToggleButton }

constructor TAtlasToggleButton.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csCaptureMouse] - [csClickEvents, csDoubleClicks];
  TabStop := True;
  ParentFont := True;
  ParentShowHint := True;
  DoubleBuffered := True;
  Width := ScaleValue(cSize);
  Height := ScaleValue(cSize);
end;

procedure TAtlasToggleButton.SetChecked(AValue: Boolean);
begin
  if AValue = FChecked then
  begin
    Exit;
  end;
  FChecked := AValue;
  Invalidate;
  Click;
end;

procedure TAtlasToggleButton.SetUnderline(AValue: Boolean);
begin
  if AValue = FUnderline then
  begin
    Exit;
  end;
  FUnderline := AValue;
  Invalidate;
end;

procedure TAtlasToggleButton.Toggle;
begin
  Checked := not FChecked;
end;

function TAtlasToggleButton.FitWidth(ARoom: Integer): Integer;
begin
  Canvas.Font := Font;
  Result := Canvas.TextWidth(Caption) + ScaleValue(ARoom);
  if Result < Height then
  begin
    Result := Height;
  end;
end;

procedure TAtlasToggleButton.CMMouseEnter(var Message: TMessage);
begin
  inherited;
  FHot := True;
  Invalidate;
end;

procedure TAtlasToggleButton.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  FHot := False;
  Invalidate;
end;

procedure TAtlasToggleButton.CMEnabledChanged(var Message: TMessage);
begin
  inherited;
  Invalidate;
end;

procedure TAtlasToggleButton.CMTextChanged(var Message: TMessage);
begin
  inherited;
  Invalidate;
end;

procedure TAtlasToggleButton.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseUp(Button, Shift, X, Y);
  // Umschalten, wenn über dem Umschalter losgelassen (ohne csClickEvents, sonst käme OnClick doppelt).
  if (Button = mbLeft) and Enabled and PtInRect(ClientRect, Point(X, Y)) then
  begin
    Toggle;
  end;
end;

procedure TAtlasToggleButton.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if (Key = VK_SPACE) and (Shift = []) then
  begin
    Key := 0;
    Toggle;
  end;
end;

procedure TAtlasToggleButton.DoEnter;
begin
  inherited DoEnter;
  Invalidate;
end;

procedure TAtlasToggleButton.DoExit;
begin
  inherited DoExit;
  Invalidate;
end;

procedure TAtlasToggleButton.Paint;
var
  mColors: TAtlasColors;
  mRect: TRect;
  mText: string;
begin
  mColors := TAtlasUiTheme.WindowColors(Self);
  mRect := ClientRect;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := TAtlasUiTheme.SystemColor(Self, clBtnFace);
  Canvas.FillRect(mRect);
  if FChecked and Enabled then
  begin
    Canvas.Brush.Color := TColor(mColors.Selection);
    Canvas.Pen.Color := TColor(mColors.Accent);
    Canvas.Rectangle(mRect);
  end
  else if (FHot or Focused) and Enabled then
  begin
    Canvas.Brush.Style := bsClear;
    Canvas.Pen.Color := TColor(mColors.Line);
    Canvas.Rectangle(mRect);
  end;
  if Focused then
  begin
    Canvas.Brush.Style := bsClear;
    Canvas.Pen.Color := TColor(mColors.Accent);
    Canvas.Rectangle(mRect);
  end;
  Canvas.Brush.Style := bsClear;
  Canvas.Font := Font;
  Canvas.Font.Style := [fsBold];
  if FUnderline then
  begin
    Canvas.Font.Style := Canvas.Font.Style + [fsUnderline];
  end;
  if Enabled then
  begin
    Canvas.Font.Color := TAtlasUiTheme.SystemColor(Self, clBtnText);
  end
  else
  begin
    Canvas.Font.Color := TAtlasUiTheme.SystemColor(Self, clGrayText);
  end;
  mText := Caption;
  Canvas.TextRect(mRect, mText, [tfCenter, tfVerticalCenter, tfSingleLine, tfNoPrefix]);
end;

end.
