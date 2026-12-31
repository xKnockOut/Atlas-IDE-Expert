/// <summary>Fenster des Atlas-Statusfelds im Stil der Atlas-Popups: Gesamtzustand, Zeilen und Knöpfe.</summary>
/// <remarks>
/// Fenster des Atlas-Statusfelds (#591) im Stil der Atlas-Popups (#411):
/// oben „Atlas“ mit dem Punkt des Gesamtzustands, darunter je Zeile der
/// Registry ein farbiger Punkt und ihr Text, unten die Knöpfe „Protokoll
/// öffnen“ und „Server neu starten“. Zeilen mit Aktion sind anklickbar (Hand-
/// Cursor, Hervorhebung unter der Maus). Das Fenster öffnet über dem Feld in
/// der Statusleiste, nimmt den Fokus (eigene Knöpfe) und schließt mit Esc oder
/// einem Klick daneben. Es zeigt, was SetItems bekommt; neue Zeilen brauchen
/// hier keine Änderung.
/// Basis ist TAtlasPopupForm: ohne Rahmen, mit Schatten und Dialogschrift,
/// IDE-Thema an den Knöpfen (ThemedControls) und neue Farben bei jedem
/// Themenwechsel, solange das Fenster offen ist.</remarks>
unit Atlas.Vcl.Status.Window;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.StdCtrls,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Status.Contract,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Text.TestSeam;

type
  TAtlasStatusWindow = class(TAtlasPopupForm)
  private
    FItems: TArray<IAtlasStatusItem>;
    FHot: Integer;
    FLogButton: TButton;
    FRestartButton: TButton;
    FOnOpenLog: TProc;
    FOnRestart: TProc;
    FOnItem: TProc<IAtlasStatusItem>;
    FAnchor: TPoint;
    /// <summary>Höhe einer Zeile.</summary>
    function RowHeight: Integer;
    /// <summary>Höhe der Kopfzeile.</summary>
    function HeaderHeight: Integer;
    /// <summary>Höhe der Knopfleiste.</summary>
    function ButtonsHeight: Integer;
    /// <summary>Rechteck der Zeile AIndex.</summary>
    function RowRect(AIndex: Integer): TRect;
    /// <summary>Zeile am Punkt APoint oder -1.</summary>
    function RowAt(const APoint: TPoint): Integer;
    /// <summary>Rechnet Breite und Höhe nach dem Inhalt.</summary>
    procedure Layout;
    /// <summary>Zeichnet den Punkt des Zustands AState um ACenter.</summary>
    procedure DrawDot(const ACenter: TPoint; AState: TAtlasStatusState);
    /// <summary>Fenster verliert den Fokus: schließen.</summary>
    procedure FormDeactivate(Sender: TObject);
    /// <summary>Knopf: Protokoll öffnen.</summary>
    procedure LogClick(Sender: TObject);
    /// <summary>Knopf: Server neu starten.</summary>
    procedure RestartClick(Sender: TObject);
    /// <summary>Schließt das Fenster und führt danach AProc aus.</summary>
    procedure CloseAndRun(const AProc: TProc);
    /// <summary>Maus hat das Fenster verlassen: keine Zeile mehr hervorgehoben.</summary>
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
  protected
    procedure Paint; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    /// <summary>Fenster in den Farben AColors.</summary>
    constructor CreateStatus(AOwner: TComponent; const AColors: TAtlasColors);
    /// <summary>Zeilen neu setzen (auch bei offenem Fenster); Größe und Lage folgen.</summary>
    procedure SetItems(const AItems: TArray<IAtlasStatusItem>);
    /// <summary>Zeigt das Fenster mit der linken unteren Ecke an AAnchor (Bildschirm, Oberkante des Felds).</summary>
    procedure ShowAbove(const AAnchor: TPoint);
    /// <summary>Gezeigte Zeilen.</summary>
    property Items: TArray<IAtlasStatusItem> read FItems;
    /// <summary>Knopf „Protokoll öffnen“ (für Tests).</summary>
    [TestSeam]
    property LogButton: TButton read FLogButton;
    /// <summary>Knopf zum Neustart des Servers (für Tests).</summary>
    [TestSeam]
    property RestartButton: TButton read FRestartButton;
    /// <summary>Aktionen; laufen nach dem Schließen des Fensters.</summary>
    property OnOpenLog: TProc read FOnOpenLog write FOnOpenLog;
    /// <summary>Startet den Server neu.</summary>
    property OnRestart: TProc read FOnRestart write FOnRestart;
    /// <summary>Klick auf eine Zeile.</summary>
    property OnItem: TProc<IAtlasStatusItem> read FOnItem write FOnItem;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Guard,
  System.Math,
  Atlas.Plugin.Status.Registry,
  Atlas.Plugin.Status.Signal,
  Atlas.Vcl.Controls.StatusDot,
  Atlas.Vcl.Controls.Helpers,
  Atlas.Vcl.Popup.Draw,
  Atlas.Plugin.Localization.Strings;

const
  // Alle Maße bei 96 dpi. Kopf: Einzug links und rechts, Abstand des Texts hinter dem Punkt, Abstand der Trennlinie
  // vom unteren Rand, Zuschlag zur Zeilenhöhe.
  cHeaderIndent = 12;
  cHeaderRightIndent = 8;
  cHeaderTextOffset = 16;
  cHeaderLineOffset = 3;
  cHeaderExtra = 6;
  // Zeilen: Einzug, Mitte des Punkts und Textanfang, Zuschlag zur Schrifthöhe, Halbmesser des Punkts.
  cRowInset = 4;
  cRowDotCenter = 12;
  cRowTextLeft = 24;
  cRowPadding = 8;
  cDotRadius = 4;
  // Breite: kleinste, größte und Zuschlag zum längsten Text (Punkt und Ränder).
  cMinWidth = 280;
  cMaxWidth = 720;
  cTextExtra = 44;
  // Knopfleiste: Höhe, Abstand oben, Knopfhöhe, Innenabstand zur Beschriftung, Ränder.
  cButtonsHeight = 40;
  cButtonTop = 8;
  cButtonHeight = 25;
  cButtonPadding = 24;
  cButtonLeft = 10;
  // Links, zwischen den Knöpfen und rechts zusammen.
  cButtonMargins = 3 * cButtonLeft;

{ TAtlasStatusWindow }

constructor TAtlasStatusWindow.CreateStatus(AOwner: TComponent; const AColors: TAtlasColors);
begin
  // Größe setzt Layout nach dem Inhalt, die Lage ShowAbove über dem Feld.
  inherited CreatePopup(AOwner, AColors);
  PaintsAll := True;
  ThemedControls := True;
  FHot := -1;
  KeyPreview := True;
  OnDeactivate := FormDeactivate;
  FLogButton := TButton.Create(Self);
  FLogButton.Parent := Self;
  FLogButton.Caption := TAtlasStrings.Text(TAtlasTextId.StatusOpenLog);
  FLogButton.OnClick := LogClick;
  FRestartButton := TButton.Create(Self);
  FRestartButton.Parent := Self;
  FRestartButton.Caption := TAtlasStrings.Text(TAtlasTextId.StatusRestartServer);
  FRestartButton.OnClick := RestartClick;
  Layout;
end;

procedure TAtlasStatusWindow.Paint;
var
  mIndex: Integer;
  mRow, mPart: TRect;
  mItem: IAtlasStatusItem;
  mText: string;
begin
  Canvas.Font := Font;
  Canvas.Brush.Color := ToColor(Colors.Surface);
  Canvas.FillRect(ClientRect);
  // Kopf: Punkt des Gesamtzustands und „Atlas“.
  mPart := Rect(ScaleValue(cHeaderIndent), 0, ClientWidth - ScaleValue(cHeaderRightIndent), HeaderHeight);
  DrawDot(Point(mPart.Left + ScaleValue(cDotRadius), (mPart.Top + mPart.Bottom) div 2),
    TAtlasStatusSummary.Overall(FItems));
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Style := [fsBold];
  Canvas.Font.Color := ToColor(Colors.Text);
  mPart.Left := mPart.Left + ScaleValue(cHeaderTextOffset);
  mText := TAtlasStatusSummary.cFieldCaption;
  DrawText(Canvas.Handle, PChar(mText), -1, mPart, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX);
  Canvas.Font.Style := [];
  Canvas.Pen.Color := ToColor(Colors.Line);
  Canvas.MoveTo(0, HeaderHeight - ScaleValue(cHeaderLineOffset));
  Canvas.LineTo(ClientWidth, HeaderHeight - ScaleValue(cHeaderLineOffset));
  for mIndex := 0 to High(FItems) do
  begin
    mItem := FItems[mIndex];
    mRow := RowRect(mIndex);
    if mIndex = FHot then
    begin
      Canvas.Brush.Style := bsSolid;
      Canvas.Brush.Color := ToColor(Colors.Selection);
      Canvas.FillRect(mRow);
    end;
    DrawDot(Point(mRow.Left + ScaleValue(cRowDotCenter), (mRow.Top + mRow.Bottom) div 2), mItem.State);
    Canvas.Brush.Style := bsClear;
    mPart := Rect(mRow.Left + ScaleValue(cRowTextLeft), mRow.Top, mRow.Right - ScaleValue(cRowInset), mRow.Bottom);
    if mItem.HasAction then
    begin
      Canvas.Font.Color := ToColor(Colors.Accent);
    end
    else
    begin
      Canvas.Font.Color := ToColor(Colors.Text);
    end;
    mText := mItem.Text;
    DrawText(Canvas.Handle, PChar(mText), -1, mPart, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or DT_END_ELLIPSIS);
  end;
  Canvas.Pen.Color := ToColor(Colors.Line);
  Canvas.MoveTo(0, ClientHeight - ButtonsHeight);
  Canvas.LineTo(ClientWidth, ClientHeight - ButtonsHeight);
  // Rahmen des Fensters in Akzentfarbe.
  Canvas.Brush.Style := bsClear;
  Canvas.Pen.Color := ToColor(Colors.Accent);
  Canvas.Rectangle(ClientRect);
  Canvas.Brush.Style := bsSolid;
end;

procedure TAtlasStatusWindow.KeyDown(var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    Dismiss;
    Exit;
  end;
  inherited;
end;

procedure TAtlasStatusWindow.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  mRow: Integer;
begin
  inherited;
  mRow := RowAt(Point(X, Y));
  if (mRow >= 0) and not FItems[mRow].HasAction then
  begin
    mRow := -1;
  end;
  if mRow >= 0 then
  begin
    Cursor := crHandPoint;
  end
  else
  begin
    Cursor := crDefault;
  end;
  if mRow <> FHot then
  begin
    FHot := mRow;
    Invalidate;
  end;
end;

procedure TAtlasStatusWindow.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mRow: Integer;
  mItem: IAtlasStatusItem;
  mHandler: TProc<IAtlasStatusItem>;
begin
  inherited;
  mRow := RowAt(Point(X, Y));
  if (Button <> mbLeft) or (mRow < 0) or not FItems[mRow].HasAction then
  begin
    Exit;
  end;
  mItem := FItems[mRow];
  mHandler := FOnItem;
  CloseAndRun(
    procedure
    begin
      if Assigned(mHandler) then
      begin
        mHandler(mItem);
      end
      else
      begin
        mItem.Execute;
      end;
    end);
end;

function TAtlasStatusWindow.RowHeight: Integer;
begin
  Canvas.Font := Font;
  Result := Canvas.TextHeight('Wg') + ScaleValue(cRowPadding);
end;

function TAtlasStatusWindow.HeaderHeight: Integer;
begin
  Result := RowHeight + ScaleValue(cHeaderExtra);
end;

function TAtlasStatusWindow.ButtonsHeight: Integer;
begin
  Result := ScaleValue(cButtonsHeight);
end;

function TAtlasStatusWindow.RowRect(AIndex: Integer): TRect;
begin
  Result := Rect(ScaleValue(cRowInset), HeaderHeight + AIndex * RowHeight, ClientWidth - ScaleValue(cRowInset),
    HeaderHeight + (AIndex + 1) * RowHeight);
end;

function TAtlasStatusWindow.RowAt(const APoint: TPoint): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FItems) do
  begin
    if PtInRect(RowRect(mIndex), APoint) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

procedure TAtlasStatusWindow.Layout;
var
  mWidth_, mIndex, mButtonWidth: Integer;
  mItem: IAtlasStatusItem;
begin
  Canvas.Font := Font;
  mWidth_ := ScaleValue(cMinWidth);
  for mItem in FItems do
  begin
    mWidth_ := Max(mWidth_, Canvas.TextWidth(mItem.Text) + ScaleValue(cTextExtra));
  end;
  mWidth_ := Min(mWidth_, ScaleValue(cMaxWidth));
  mButtonWidth := Max(Canvas.TextWidth(FLogButton.Caption), Canvas.TextWidth(FRestartButton.Caption)) +
    ScaleValue(cButtonPadding);
  mWidth_ := Max(mWidth_, 2 * mButtonWidth + ScaleValue(cButtonMargins));
  ClientWidth := mWidth_;
  ClientHeight := HeaderHeight + Length(FItems) * RowHeight + ButtonsHeight;
  mIndex := ClientHeight - ButtonsHeight + ScaleValue(cButtonTop);
  FLogButton.SetBounds(ScaleValue(cButtonLeft), mIndex, mButtonWidth, ScaleValue(cButtonHeight));
  FRestartButton.SetBounds(ScaleValue(2 * cButtonLeft) + mButtonWidth, mIndex, mButtonWidth, ScaleValue(cButtonHeight));
end;

procedure TAtlasStatusWindow.DrawDot(const ACenter: TPoint; AState: TAtlasStatusState);
var
  mRadius: Integer;
begin
  mRadius := ScaleValue(cDotRadius);
  // Signalfarbe mit Rand (#1255), nicht die Textfarben Add/Warn/Error.
  TAtlasStatusDot.Paint(Canvas, TAtlasStatusDot.AroundCenter(ACenter, mRadius),
    TAtlasStatusSignal.ForState(Colors.Signals, AState));
end;

procedure TAtlasStatusWindow.FormDeactivate(Sender: TObject);
begin
  Dismiss;
end;

procedure TAtlasStatusWindow.LogClick(Sender: TObject);
begin
  CloseAndRun(FOnOpenLog);
end;

procedure TAtlasStatusWindow.RestartClick(Sender: TObject);
begin
  CloseAndRun(FOnRestart);
end;

procedure TAtlasStatusWindow.CloseAndRun(const AProc: TProc);
begin
  if Closing then
  begin
    Exit;
  end;
  Dismiss;
  // Erst nach dem Schließen ausführen: die Aktion öffnet evtl. ein Menü oder einen Dialog.
  if Assigned(AProc) then
  begin
    TAtlasMainThread.ForceQueue(TAtlasFeature.Status,
      procedure
      begin
        AProc();
      end);
  end;
end;

procedure TAtlasStatusWindow.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  TAtlasControls.ClearHot(Self, FHot);
end;

procedure TAtlasStatusWindow.SetItems(const AItems: TArray<IAtlasStatusItem>);
begin
  FItems := AItems;
  if FHot > High(FItems) then
  begin
    FHot := -1;
  end;
  Layout;
  if Visible then
  begin
    SetBounds(FAnchor.X, FAnchor.Y - Height, Width, Height);
  end;
  Invalidate;
end;

procedure TAtlasStatusWindow.ShowAbove(const AAnchor: TPoint);
var
  mArea: TRect;
  mLeft_, mTop_: Integer;
begin
  Layout;
  mArea := Screen.MonitorFromPoint(AAnchor).WorkareaRect;
  mLeft_ := EnsureRange(AAnchor.X, mArea.Left, Max(mArea.Left, mArea.Right - Width));
  mTop_ := Max(mArea.Top, AAnchor.Y - Height);
  FAnchor := Point(mLeft_, mTop_ + Height);
  SetBounds(mLeft_, mTop_, Width, Height);
  Show;
  SetFocus;
end;

end.
