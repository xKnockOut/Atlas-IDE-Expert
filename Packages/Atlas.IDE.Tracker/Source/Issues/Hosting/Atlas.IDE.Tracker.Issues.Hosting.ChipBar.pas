/// <summary>Leiste aus kleinen Schildern im Fenster „Atlas-Issue“ (#2457): umgebrochen auf die Breite, mit Tooltip,
/// Klick und Tasten.</summary>
/// <remarks>
/// Gemeinsame Leiste der Abzeichen im Kopf (TAtlasIssueBadgeBar) und der Reaktionen unter einem Kommentar
/// (TAtlasIssueReactionBar), reine VCL ohne Open Tools API:
///   (In Progress) (Sprint 7) (▲ 7 Stimmen)
/// - Anordnung, Farben und Tastenreihenfolge rechnet Atlas.IDE.Tracker.Issues.Hosting.ChipLook.
/// - Hand, Klick und Tasten gibt es nur an anklickbaren Schildern. Ist keins anklickbar, überspringt Tab die Leiste.
/// - Mit dem Fokus nennt der Name für Vorleseprogramme das Schild der Tasten samt Tooltip, und der Tooltip steht kurz
///   daneben: Ohne Maus käme man sonst nicht an ihn heran.
/// - Ein Klick holt den Fokus nicht: Wer im Kommentarfeld tippt, reagiert und tippt weiter.
/// - Die Höhe folgt der Breite; ohne Fenster lässt sich Text nicht messen, dann steht sie erst mit CreateWnd fest.
/// Was die Schilder bedeuten, wissen nur die abgeleiteten Leisten.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.ChipBar;

interface

uses
  Winapi.Messages,
  System.Types,
  System.Classes,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Hosting.ChipLook;

type
  /// <summary>Tooltip zum Schild der Tasten: Den der Maus zeigt die VCL, für die Tastatur gibt es dort keinen. Schließt
  /// sich nach einer Weile.</summary>
  TAtlasIssueChipTip = class(TComponent)
  private
    /// <summary>Fenster des Tooltips; entsteht beim ersten Zeigen.</summary>
    FWindow: THintWindow;
    /// <summary>Schließt ihn nach einer Weile.</summary>
    FTimer: TTimer;
    /// <summary>Gezeigter Text; '' = zu.</summary>
    FText: string;
    /// <summary>Er stand lange genug.</summary>
    procedure Elapsed(Sender: TObject);
  public
    /// <summary>AText mit der linken oberen Ecke AFrom (Bildschirm) zeigen, höchstens AWidth breit; '' schließt.
    /// </summary>
    procedure Show(const AText: string; const AFrom: TPoint; AWidth: Integer);
    /// <summary>Schließen.</summary>
    procedure Hide;
    /// <summary>Gezeigter Text; '' = zu.</summary>
    property Text: string read FText;
  end;

  /// <summary>Leiste aus Schildern; die Ableitung setzt sie mit ShowChips und erfährt Klicks über ChipClick.</summary>
  TAtlasIssueChipBar = class(TCustomControl)
  private
    /// <summary>Gezeigte Schilder.</summary>
    FChips: TArray<TAtlasIssueChip>;
    /// <summary>Fläche je Schild; leer ohne Fenster.</summary>
    FRects: TArray<TRect>;
    /// <summary>Farben; Surface ist die Fläche unter der Leiste.</summary>
    FColors: TAtlasColors;
    /// <summary>Schilder ganz rund statt mit abgerundeten Ecken.</summary>
    FPill: Boolean;
    /// <summary>Schild, dem die Tasten gelten; -1, wenn keins anklickbar ist.</summary>
    FCurrent: Integer;
    /// <summary>Schild, auf dem die linke Maustaste gedrückt wurde; -1 ohne.</summary>
    FPressed: Integer;
    /// <summary>Die Leiste hat den Fokus von Windows.</summary>
    FHasFocus: Boolean;
    /// <summary>Tooltip zum Schild der Tasten.</summary>
    FTip: TAtlasIssueChipTip;
    /// <summary>Schreibzugriff für Current.</summary>
    procedure SetCurrent(AValue: Integer);
    /// <summary>Schilder auf die Breite verteilen und die Höhe der Leiste setzen.</summary>
    procedure Arrange;
    /// <summary>Breite des Schilds mit AText; die Schrift ist auf Canvas gesetzt.</summary>
    function ChipWidth(const AText: string; AHeight: Integer): Integer;
    /// <summary>Schild AIndex zeichnen.</summary>
    procedure PaintChip(AIndex: Integer);
    /// <summary>Anklickbares Schild an der Stelle AX, AY; -1 ohne.</summary>
    function ClickableAt(AX, AY: Integer): Integer;
    /// <summary>Name für Vorleseprogramme: ohne Fokus alle Schilder, mit ihm das Schild der Tasten; eine Änderung
    /// melden.</summary>
    procedure UpdateName;
    /// <summary>Tooltip des Schilds der Tasten zeigen, wenn die Leiste den Fokus hat; sonst schließen.</summary>
    procedure ShowTip;
    /// <summary>Den Bildlauf darüber so rollen, dass die ganze Leiste zu sehen ist.</summary>
    procedure ScrollIntoView;
    /// <summary>Pfeiltasten wechseln das Schild, nicht das Steuerelement.</summary>
    procedure WMGetDlgCode(var AMessage: TWMGetDlgCode); message WM_GETDLGCODE;
    /// <summary>Tooltip des Schilds unter der Maus; ohne Text keiner.</summary>
    procedure CMHintShow(var AMessage: TCMHintShow); message CM_HINTSHOW;
    /// <summary>Fokus bekommen: Name und Tooltip gelten dem Schild der Tasten.</summary>
    procedure WMSetFocus(var AMessage: TWMSetFocus); message WM_SETFOCUS;
    /// <summary>Fokus verloren, auch an ein anderes Programm: Tooltip schließen.</summary>
    procedure WMKillFocus(var AMessage: TWMKillFocus); message WM_KILLFOCUS;
    /// <summary>Andere Schrift, andere Breiten.</summary>
    procedure CMFontChanged(var AMessage: TMessage); message CM_FONTCHANGED;
  protected
    /// <inheritdoc/>
    procedure CreateWnd; override;
    /// <inheritdoc/>
    procedure Paint; override;
    /// <inheritdoc/>
    procedure Resize; override;
    /// <inheritdoc/>
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    /// <inheritdoc/>
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    /// <inheritdoc/>
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    /// <inheritdoc/>
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    /// <inheritdoc/>
    procedure KeyPress(var Key: Char); override;
    /// <inheritdoc/>
    procedure DoEnter; override;
    /// <inheritdoc/>
    procedure DoExit; override;
    /// <summary>Schilder AChips auf der Fläche AColors.Surface zeigen; Current bleibt, soweit es geht.</summary>
    procedure ShowChips(const AChips: TArray<TAtlasIssueChip>; const AColors: TAtlasColors);
    /// <summary>Anklickbares Schild AIndex ausgelöst (Maus, Enter, Leertaste). Die Leiste greift danach nicht mehr auf
    /// ihre Schilder zu: Die Ableitung darf sie dabei ersetzen.</summary>
    procedure ChipClick(AIndex: Integer); virtual; abstract;
    /// <summary>Schilder ganz rund statt mit abgerundeten Ecken.</summary>
    property Pill: Boolean read FPill write FPill;
    /// <summary>Schild, dem die Tasten gelten; -1, wenn keins anklickbar ist. Setzen nimmt das nächste anklickbare.
    /// </summary>
    property Current: Integer read FCurrent write SetCurrent;
  public
    /// <summary>Leere Leiste; AOwner gibt sie frei.</summary>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Gezeigte Schilder.</summary>
    property Chips: TArray<TAtlasIssueChip> read FChips;
    /// <summary>Fläche je Schild; leer, solange die Leiste kein Fenster hat.</summary>
    property Rects: TArray<TRect> read FRects;
    /// <summary>Farben.</summary>
    property Colors: TAtlasColors read FColors;
    /// <summary>Tooltip zum Schild der Tasten.</summary>
    property Tip: TAtlasIssueChipTip read FTip;
    /// <summary>Name für Vorleseprogramme; gezeichnet wird aus Chips.</summary>
    property Caption;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  System.SysUtils,
  System.UITypes,
  Vcl.Graphics,
  Vcl.Forms,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

const
  // Maße bei 96 dpi.
  /// <summary>Höhe der Leiste ohne Schilder.</summary>
  cEmptyHeight = 4;
  /// <summary>Durchmesser der abgerundeten Ecken.</summary>
  cCorner = 8;
  /// <summary>Rand links und rechts neben dem Text; bei runden Schildern mehr, weil dort die Rundung beginnt.
  /// </summary>
  cPadding = 6;
  cPillPadding = 8;
  /// <summary>Abstand der Schilder.</summary>
  cGap = 4;
  /// <summary>Höhe eines Schilds über der des Texts.</summary>
  cExtraHeight = 4;
  /// <summary>Breite des Fokusrahmens.</summary>
  cFocusWidth = 2;
  /// <summary>Größte Breite des Tooltips zum Schild der Tasten und sein Abstand darunter.</summary>
  cTipWidth = 320;
  cTipGap = 2;
  /// <summary>So lange steht er, in Millisekunden.</summary>
  cTipMs = 8000;
  /// <summary>Trennt die Texte in Caption.</summary>
  cCaptionSeparator = ', ';

/// <summary>Name für Vorleseprogramme: das Schild ACurrent von AChips mit eigener Reaktion und Tooltip; ohne (-1) alle
/// Schilder.</summary>
function NameOf(const AChips: TArray<TAtlasIssueChip>; ACurrent: Integer): string;
var
  mTexts: TArray<string>;
  mIndex: Integer;
begin
  mTexts := nil;
  if ACurrent >= 0 then
  begin
    mTexts := TArray<string>.Create(AChips[ACurrent].Text);
    if AChips[ACurrent].Active then
    begin
      mTexts := mTexts + [TAtlasIssueReactionStrings.Text(TAtlasIssueReactionTextId.OwnMark)];
    end;
    if AChips[ACurrent].Hint <> '' then
    begin
      mTexts := mTexts + [AChips[ACurrent].Hint];
    end;
  end
  else
  begin
    SetLength(mTexts, Length(AChips));
    for mIndex := 0 to High(AChips) do
    begin
      mTexts[mIndex] := AChips[mIndex].Text;
    end;
  end;
  Result := string.Join(cCaptionSeparator, mTexts);
end;

{ TAtlasIssueChipTip }

procedure TAtlasIssueChipTip.Show(const AText: string; const AFrom: TPoint; AWidth: Integer);
var
  mRect: TRect;
begin
  Hide;
  if AText = '' then
  begin
    Exit;
  end;
  if FWindow = nil then
  begin
    FWindow := THintWindow.Create(Self);
    FTimer := TTimer.Create(Self);
    FTimer.Interval := cTipMs;
    FTimer.OnTimer := Elapsed;
  end;
  mRect := FWindow.CalcHintRect(AWidth, AText, nil);
  mRect.Offset(AFrom.X, AFrom.Y);
  FText := AText;
  FWindow.ActivateHint(mRect, AText);
  FTimer.Enabled := True;
end;

procedure TAtlasIssueChipTip.Hide;
begin
  if FText <> '' then
  begin
    FText := '';
    FTimer.Enabled := False;
    FWindow.ReleaseHandle;
  end;
end;

procedure TAtlasIssueChipTip.Elapsed(Sender: TObject);
begin
  Hide;
end;

{ TAtlasIssueChipBar }

constructor TAtlasIssueChipBar.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FTip := TAtlasIssueChipTip.Create(Self);
  ControlStyle := ControlStyle + [csOpaque] - [csAcceptsControls, csDoubleClicks];
  FColors := TAtlasColors.Light;
  FCurrent := -1;
  FPressed := -1;
  DoubleBuffered := True;
  // Den Text liefert CMHintShow.
  ShowHint := True;
  Height := ScaleValue(cEmptyHeight);
end;

procedure TAtlasIssueChipBar.CreateWnd;
begin
  inherited CreateWnd;
  Arrange;
end;

procedure TAtlasIssueChipBar.Resize;
begin
  inherited Resize;
  Arrange;
end;

procedure TAtlasIssueChipBar.CMFontChanged(var AMessage: TMessage);
begin
  inherited;
  Arrange;
  Invalidate;
end;

procedure TAtlasIssueChipBar.ShowChips(const AChips: TArray<TAtlasIssueChip>; const AColors: TAtlasColors);
begin
  FTip.Hide;
  FChips := AChips;
  FColors := AColors;
  FPressed := -1;
  SetCurrent(FCurrent);
  Arrange;
  Invalidate;
end;

procedure TAtlasIssueChipBar.UpdateName;
var
  mName: string;
  mCurrent: Integer;
begin
  mCurrent := -1;
  if FHasFocus then
  begin
    mCurrent := FCurrent;
  end;
  mName := NameOf(FChips, mCurrent);
  if Caption = mName then
  begin
    Exit;
  end;
  Caption := mName;
  if HandleAllocated then
  begin
    // Der Fokus bleibt am Steuerelement: Ohne die Meldung liest niemand das neue Schild vor.
    NotifyWinEvent(EVENT_OBJECT_NAMECHANGE, Handle, Integer(OBJID_CLIENT), 0);
  end;
end;

procedure TAtlasIssueChipBar.ShowTip;
begin
  if FHasFocus and (FCurrent >= 0) and (FCurrent <= High(FRects)) then
  begin
    FTip.Show(FChips[FCurrent].Hint, ClientToScreen(TPoint.Create(FRects[FCurrent].Left,
      FRects[FCurrent].Bottom + ScaleValue(cTipGap))), ScaleValue(cTipWidth));
  end
  else
  begin
    FTip.Hide;
  end;
end;

procedure TAtlasIssueChipBar.WMSetFocus(var AMessage: TWMSetFocus);
begin
  inherited;
  FHasFocus := True;
  UpdateName;
  ShowTip;
end;

procedure TAtlasIssueChipBar.WMKillFocus(var AMessage: TWMKillFocus);
begin
  inherited;
  FHasFocus := False;
  FTip.Hide;
  UpdateName;
end;

procedure TAtlasIssueChipBar.SetCurrent(AValue: Integer);
begin
  FCurrent := TAtlasIssueChipLook.Nearest(FChips, AValue);
  TabStop := FCurrent >= 0;
  UpdateName;
  Invalidate;
end;

function TAtlasIssueChipBar.ChipWidth(const AText: string; AHeight: Integer): Integer;
begin
  if FPill then
  begin
    // Nie schmaler als hoch: „＋“ wird ein Kreis.
    Result := Max(AHeight, Canvas.TextWidth(AText) + 2 * ScaleValue(cPillPadding));
  end
  else
  begin
    Result := Canvas.TextWidth(AText) + 2 * ScaleValue(cPadding);
  end;
end;

procedure TAtlasIssueChipBar.Arrange;
var
  mWidths: TArray<Integer>;
  mIndex, mHeight, mGap: Integer;
begin
  FRects := nil;
  mHeight := ScaleValue(cEmptyHeight);
  if HandleAllocated and (Length(FChips) > 0) then
  begin
    Canvas.Font := Font;
    mGap := ScaleValue(cGap);
    mHeight := Canvas.TextHeight('Wg') + ScaleValue(cExtraHeight);
    mWidths := nil;
    SetLength(mWidths, Length(FChips));
    for mIndex := 0 to High(FChips) do
    begin
      mWidths[mIndex] := ChipWidth(FChips[mIndex].Text, mHeight);
    end;
    FRects := TAtlasIssueChipFlow.Rects(mWidths, ClientWidth, mHeight, mGap);
    mHeight := FRects[High(FRects)].Bottom + mGap;
  end;
  // Setzt über Resize noch einmal dieselben Flächen.
  if Height <> mHeight then
  begin
    Height := mHeight;
  end;
end;

procedure TAtlasIssueChipBar.PaintChip(AIndex: Integer);
var
  mColors: TAtlasIssueChipColors;
  mRect: TRect;
  mCorner: Integer;
begin
  mColors := TAtlasIssueChipLook.ColorsOf(FChips[AIndex].Active, FColors);
  mRect := FRects[AIndex];
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := TColor(mColors.Fill);
  // Innen, damit auch der breite Fokusrahmen auf der Fläche des Schilds bleibt.
  Canvas.Pen.Style := psInsideFrame;
  Canvas.Pen.Width := 1;
  Canvas.Pen.Color := TColor(mColors.Border);
  if Focused and (AIndex = FCurrent) then
  begin
    // In Schriftfarbe: Im Akzent sähe er aus wie der Rand eines hervorgehobenen Schilds.
    Canvas.Pen.Width := ScaleValue(cFocusWidth);
    Canvas.Pen.Color := TColor(FColors.Text);
  end;
  mCorner := ScaleValue(cCorner);
  if FPill then
  begin
    mCorner := mRect.Height;
  end;
  Canvas.RoundRect(mRect.Left, mRect.Top, mRect.Right, mRect.Bottom, mCorner, mCorner);
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Color := TColor(mColors.Text);
  // Halber Rand als Reserve: Nur ein Schild so breit wie die Leiste kürzt seinen Text.
  mRect.Inflate(-(ScaleValue(cPadding) div 2), 0);
  DrawText(Canvas.Handle, PChar(FChips[AIndex].Text), Length(FChips[AIndex].Text), mRect,
    DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX or DT_END_ELLIPSIS);
end;

procedure TAtlasIssueChipBar.Paint;
var
  mIndex: Integer;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := TColor(FColors.Surface);
  Canvas.FillRect(ClientRect);
  Canvas.Font := Font;
  for mIndex := 0 to High(FRects) do
  begin
    PaintChip(mIndex);
  end;
end;

function TAtlasIssueChipBar.ClickableAt(AX, AY: Integer): Integer;
begin
  Result := TAtlasIssueChipFlow.IndexAt(FRects, TPoint.Create(AX, AY));
  if (Result >= 0) and not FChips[Result].Clickable then
  begin
    Result := -1;
  end;
end;

procedure TAtlasIssueChipBar.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  FTip.Hide;
  FPressed := -1;
  if Button = TMouseButton.mbLeft then
  begin
    FPressed := ClickableAt(X, Y);
  end;
end;

procedure TAtlasIssueChipBar.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseMove(Shift, X, Y);
  if ClickableAt(X, Y) >= 0 then
  begin
    Cursor := crHandPoint;
  end
  else
  begin
    Cursor := crDefault;
  end;
end;

procedure TAtlasIssueChipBar.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mPressed: Integer;
begin
  inherited MouseUp(Button, Shift, X, Y);
  if Button <> TMouseButton.mbLeft then
  begin
    Exit;
  end;
  mPressed := FPressed;
  FPressed := -1;
  if (mPressed >= 0) and (ClickableAt(X, Y) = mPressed) then
  begin
    SetCurrent(mPressed);
    ChipClick(mPressed);
  end;
end;

procedure TAtlasIssueChipBar.KeyDown(var Key: Word; Shift: TShiftState);
var
  mStep: Integer;
begin
  inherited KeyDown(Key, Shift);
  if (FCurrent < 0) or (Shift <> []) or not (Key in [VK_LEFT, VK_RIGHT]) then
  begin
    Exit;
  end;
  mStep := 1;
  if Key = VK_LEFT then
  begin
    mStep := -1;
  end;
  Key := 0;
  SetCurrent(TAtlasIssueChipLook.Next(FChips, FCurrent, mStep));
  ShowTip;
end;

procedure TAtlasIssueChipBar.KeyPress(var Key: Char);
begin
  inherited KeyPress(Key);
  // Hier statt in KeyDown: Öffnet der Klick ein Menü, bekäme das sonst das Zeichen zur Taste noch hinterher.
  if (FCurrent >= 0) and ((Key = #13) or (Key = ' ')) then
  begin
    Key := #0;
    FTip.Hide;
    ChipClick(FCurrent);
  end;
end;

procedure TAtlasIssueChipBar.ScrollIntoView;
var
  mOuter: TWinControl;
begin
  mOuter := Parent;
  while mOuter <> nil do
  begin
    if mOuter is TScrollBox then
    begin
      TScrollBox(mOuter).ScrollInView(Self);
      Break;
    end;
    mOuter := mOuter.Parent;
  end;
end;

procedure TAtlasIssueChipBar.DoEnter;
begin
  inherited DoEnter;
  Invalidate;
  // Mit Tab kann die nächste Leiste außerhalb des sichtbaren Teils liegen.
  ScrollIntoView;
end;

procedure TAtlasIssueChipBar.DoExit;
begin
  inherited DoExit;
  Invalidate;
end;

procedure TAtlasIssueChipBar.WMGetDlgCode(var AMessage: TWMGetDlgCode);
begin
  inherited;
  AMessage.Result := AMessage.Result or DLGC_WANTARROWS;
end;

procedure TAtlasIssueChipBar.CMHintShow(var AMessage: TCMHintShow);
var
  mIndex: Integer;
begin
  AMessage.Result := 1;
  mIndex := TAtlasIssueChipFlow.IndexAt(FRects, AMessage.HintInfo.CursorPos);
  if (mIndex >= 0) and (FChips[mIndex].Hint <> '') then
  begin
    AMessage.HintInfo.HintStr := FChips[mIndex].Hint;
    AMessage.HintInfo.CursorRect := FRects[mIndex];
    AMessage.Result := 0;
  end;
end;

end.
