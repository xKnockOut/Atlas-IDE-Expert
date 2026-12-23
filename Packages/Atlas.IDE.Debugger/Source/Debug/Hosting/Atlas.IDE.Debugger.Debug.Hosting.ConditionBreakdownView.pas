/// <summary>Fenster mit der zerlegten Bedingung am Halt: Kopfzeile mit dem Ergebnis, darunter der Baum der Teile.
/// </summary>
/// <remarks>
/// Fenster zur Bedingung am Halt (#3927). Es steht im Editor unter der Bedingung, ohne ihm den Fokus zu nehmen
/// (TAtlasPopupWindow), und zeichnet nur fertige Zeilen:
///   ▾ Ergebnis: True                                      ✕
///   ├ mItem.Visible and (mItem.Count &gt; 0)  = False
///   │ ├ mItem.Visible  = True
///   │ └ mItem.Count &gt; 0  = False  mItem.Count = 0
///   └ not FFiltered  = True  FFiltered = False
/// Quelltext steht in der Editorschrift, alles andere in der Schrift der Oberfläche. Ein Klick auf die Kopfzeile
/// klappt den Baum ein und aus, ✕ schließt ihn; „auswerten“ und „weitere Teile zeigen“ sind Links, der Quelltext
/// einer Zeile öffnet sie in „Atlas: Auswerten“ (CanOpen). Passen nicht alle Zeilen auf den Bildschirm, rollt das
/// Mausrad sie. Was ein Klick bewirkt, entscheidet OnAction; wo das Fenster steht, rechnet TAtlasConditionPlan.
/// </remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ConditionBreakdownView;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Atlas.Plugin.Style.Color,
  Atlas.IDE.Debugger.Debug.Contract.ConditionBreakdown,
  Atlas.Vcl.Popup.Window;

{$SCOPEDENUMS ON}

type
  /// <summary>Was ein Klick auslöst: nichts, ein- und ausklappen, schließen, Ausdruck in „Atlas: Auswerten“ öffnen,
  /// Aufruf auswerten, alle Teile zeigen.</summary>
  TAtlasConditionAction = (None, Fold, Close, Open, Evaluate, ShowAll);

  /// <summary>Klick auf AAction in der Zeile ARow.</summary>
  TAtlasConditionActionEvent = reference to procedure(AAction: TAtlasConditionAction;
    const ARow: TAtlasConditionRow);

  /// <summary>Fenster mit der zerlegten Bedingung.</summary>
  TAtlasConditionWindow = class(TAtlasPopupWindow)
  public const
    /// <summary>Nummer der Kopfzeile.</summary>
    cHeadRow = -1;
    /// <summary>Keine Zeile.</summary>
    cNoRow = -2;
  private const
    /// <summary>Ränder, Abstände und Höchstbreite in logischen Pixeln.</summary>
    cPad = 8;
    cPieceGap = 8;
    cRowPadding = 2;
    cGap = 2;
    cMaxWidth = 900;
    cMinText = 60;
    cThumbWidth = 4;
    /// <summary>Rahmen in Gerätepixeln.</summary>
    cBorder = 1;
  private type
    /// <summary>Teile einer Zeile: Pfeil und ✕ der Kopfzeile, Titel, Astzeichen, Quelltext, Ergebnis, Zusatz,
    /// Link.</summary>
    TPieceRole = (Arrow, Cross, Caption, Branch, Source, Outcome, Extra, Link);
    /// <summary>Angeordneter Teil einer Zeile.</summary>
    TPiece = record
      /// <summary>Bedeutung des Teils.</summary>
      Role: TPieceRole;
      /// <summary>Text des Teils.</summary>
      Text: string;
      /// <summary>Linke Kante im Fenster.</summary>
      Left: Integer;
      /// <summary>Breite, höchstens die des Textes.</summary>
      Width: Integer;
    end;
    TPieces = TArray<TPiece>;
  private
    FTree: TAtlasConditionTree;
    FCollapsed: Boolean;
    FCanOpen: Boolean;
    /// <summary>Erste sichtbare Zeile.</summary>
    FTop: Integer;
    /// <summary>Anzahl der sichtbaren Zeilen.</summary>
    FShown: Integer;
    /// <summary>Höhe einer Zeile, auch der Kopfzeile.</summary>
    FRowHeight: Integer;
    /// <summary>Rest des Mausrads in Zeilen mal WHEEL_DELTA.</summary>
    FWheelRest: Integer;
    /// <summary>Zeile unter der Maus.</summary>
    FHot: Integer;
    FOnAction: TAtlasConditionActionEvent;
    /// <summary>Setzt die Zeile unter der Maus und zeichnet bei einem Wechsel neu.</summary>
    procedure SetHot(ARow: Integer);
    /// <summary>Hängt AText als Teil ARole an; ein leerer Text fällt weg.</summary>
    procedure AddPiece(var APieces: TPieces; ARole: TPieceRole; const AText: string);
    /// <summary>Teile der Zeile ARow in ihrer Reihenfolge, gemessen, ohne Lage.</summary>
    function PiecesOf(ARow: Integer): TPieces;
    /// <summary>Teile der Zeile ARow an ihrem Platz bei der Breite AWidth; zu lange Texte sind gekürzt.</summary>
    function Arranged(ARow, AWidth: Integer): TPieces;
    /// <summary>Breite, in der die Zeile ARow ganz steht.</summary>
    function WidthOf(ARow: Integer): Integer;
    /// <summary>Abstand vor einem Teil mit der Bedeutung ARole.</summary>
    function GapBefore(ARole: TPieceRole): Integer;
    /// <summary>Stellt Schriftart und Schnitt für ARole ein.</summary>
    procedure UseFont(ARole: TPieceRole);
    /// <summary>Farbe eines Teils von ARow mit der Bedeutung ARole.</summary>
    function ColorOf(ARole: TPieceRole; const ARow: TAtlasConditionRow): TAtlasColor;
    /// <summary>Gezeigte Zeilen unter der Kopfzeile; eingeklappt keine.</summary>
    function RowCount: Integer;
    /// <summary>Inhalt der Zeile ARow bzw. der Kopfzeile.</summary>
    function RowOf(ARow: Integer): TAtlasConditionRow;
    /// <summary>Oberkante der Zeile ARow bei der aktuellen Lage des Bildlaufs.</summary>
    function RowTop(ARow: Integer): Integer;
    /// <summary>Was ein Klick auf einen Teil mit der Bedeutung ARole in der Zeile ARow auslöst.</summary>
    function ActionOf(ARole: TPieceRole; ARow: Integer): TAtlasConditionAction;
    /// <summary>Zeile auf Höhe AY; cNoRow ohne.</summary>
    function RowAt(AY: Integer): Integer;
    /// <summary>Zeichnet die Zeile ARow.</summary>
    procedure PaintRow(ARow: Integer);
    /// <summary>Zeichnet den Daumen, wenn nicht alle Zeilen zu sehen sind.</summary>
    procedure PaintThumb;
    /// <summary>Die Maus hat das Fenster verlassen: keine Zeile mehr hervorheben.</summary>
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
  protected
    /// <summary>Farbe der Astlinien: deutlich zu sehen, aber blasser als der Text.</summary>
    function BranchColor: TAtlasColor;
    /// <inheritdoc/>
    procedure Paint; override;
    /// <inheritdoc/>
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    /// <inheritdoc/>
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    /// <inheritdoc/>
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
  public
    /// <summary>Leeres, verstecktes Fenster.</summary>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Übernimmt ATree; ACollapsed zeigt nur die Kopfzeile. Der Bildlauf bleibt stehen.</summary>
    procedure Load(const ATree: TAtlasConditionTree; ACollapsed: Boolean);
    /// <summary>Versteckt das Fenster und vergisst Zeilen und Bildlauf: Der Halt ist vorbei.</summary>
    procedure Clear;
    /// <summary>Zeigt das Fenster an der Bedingung ACondition (Bildschirmkoordinaten): unter ihr, ohne Platz über
    /// ihr.</summary>
    procedure ShowBelow(const ACondition: TRect);
    /// <summary>Bildlauf um AWheelDelta des Mausrads bei ALines Zeilen je Raste (WHEEL_PAGESCROLL: eine Seite). Kleine
    /// Schritte eines Touchpads sammeln sich.</summary>
    procedure ScrollWheel(AWheelDelta, ALines: Integer);
    /// <summary>Was ein Klick bei AX, AY auslöst; ARow ist die Zeile dort (cHeadRow, cNoRow oder ihr Index).</summary>
    function ActionAt(AX, AY: Integer; out ARow: Integer): TAtlasConditionAction;
    /// <summary>Öffnet ein Klick auf den Quelltext „Atlas: Auswerten“? Ohne ist er nur Text.</summary>
    property CanOpen: Boolean read FCanOpen write FCanOpen;
    /// <summary>Erste sichtbare Zeile.</summary>
    property TopRow: Integer read FTop;
    /// <summary>So viele Zeilen sind auf einmal zu sehen.</summary>
    property ShownRows: Integer read FShown;
    /// <summary>Klick auf einen anklickbaren Teil.</summary>
    property OnAction: TAtlasConditionActionEvent read FOnAction write FOnAction;
  end;

implementation

uses
  System.Math,
  System.UITypes,
  Vcl.Graphics,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Vcl.Popup.Accessibility,
  Atlas.Vcl.Popup.Draw,
  Atlas.IDE.Debugger.Debug.Hosting.ConditionBreakdownPlan,
  Atlas.IDE.Debugger.Debug.Hosting.ConditionBreakdownTexts;

const
  cArrowOpen = '▾';
  cArrowClosed = '▸';
  cCross = '✕';
  cEquals = '= ';

{ TAtlasConditionWindow }

constructor TAtlasConditionWindow.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  GuardFeature := TAtlasFeature.Debugger;
  FHot := cNoRow;
end;

procedure TAtlasConditionWindow.Load(const ATree: TAtlasConditionTree; ACollapsed: Boolean);
begin
  FTree := ATree;
  FCollapsed := ACollapsed;
  SetAccessible(cUiaToolTipControlType, TAtlasConditionStrings.Text(TAtlasConditionTextId.WindowName));
end;

procedure TAtlasConditionWindow.Clear;
begin
  HidePopup;
  FTree := Default(TAtlasConditionTree);
  FTop := 0;
  FShown := 0;
  FWheelRest := 0;
  FHot := cNoRow;
end;

procedure TAtlasConditionWindow.ShowBelow(const ACondition: TRect);
var
  mRoom: TAtlasConditionRoom;
  mPlace: TAtlasConditionPlace;
  mRow: Integer;
begin
  HandleNeeded;
  Canvas.Font := UIFont;
  FRowHeight := Canvas.TextHeight('Wg');
  Canvas.Font := Font;
  FRowHeight := Max(FRowHeight, Canvas.TextHeight('Wg')) + 2 * Scale(cRowPadding);
  mRoom.Area := WorkAreaAt(TPoint.Create(ACondition.Left, ACondition.Bottom));
  mRoom.Condition := ACondition;
  mRoom.Gap := Scale(cGap);
  mRoom.Frame := FRowHeight + 2 * cBorder;
  mRoom.RowHeight := FRowHeight;
  mRoom.Rows := RowCount;
  if mRoom.Rows > 0 then
  begin
    mRoom.Frame := mRoom.Frame + Scale(cRowPadding);
  end;
  mRoom.Width := WidthOf(cHeadRow);
  for mRow := 0 to RowCount - 1 do
  begin
    mRoom.Width := Max(mRoom.Width, WidthOf(mRow));
  end;
  mRoom.Width := Min(mRoom.Width, Scale(cMaxWidth));
  mPlace := TAtlasConditionPlan.Place(mRoom);
  FShown := mPlace.Rows;
  FTop := TAtlasConditionPlan.Scrolled(FTop, 0, RowCount, FShown);
  ShowAt(mPlace.Bounds);
  Announce(FTree.Head.Text);
end;

function TAtlasConditionWindow.RowCount: Integer;
begin
  Result := 0;
  if not FCollapsed then
  begin
    Result := Length(FTree.Rows);
  end;
end;

function TAtlasConditionWindow.RowOf(ARow: Integer): TAtlasConditionRow;
begin
  if ARow = cHeadRow then
  begin
    Result := FTree.Head;
  end
  else
  begin
    Result := FTree.Rows[ARow];
  end;
end;

function TAtlasConditionWindow.RowTop(ARow: Integer): Integer;
begin
  Result := cBorder;
  if ARow <> cHeadRow then
  begin
    Result := Result + FRowHeight * (ARow - FTop + 1);
  end;
end;

function TAtlasConditionWindow.RowAt(AY: Integer): Integer;
begin
  Result := cNoRow;
  if (AY < cBorder) or (FRowHeight <= 0) then
  begin
    Exit;
  end;
  // Die Kopfzeile steht fest, darunter rollen die Zeilen.
  Result := (AY - cBorder) div FRowHeight + cHeadRow;
  if Result >= FShown then
  begin
    Result := cNoRow;
  end
  else if Result >= 0 then
  begin
    Result := Result + FTop;
  end;
end;

procedure TAtlasConditionWindow.UseFont(ARole: TPieceRole);
begin
  if ARole in [TPieceRole.Branch, TPieceRole.Source] then
  begin
    Canvas.Font := Font;
  end
  else
  begin
    Canvas.Font := UIFont;
  end;
  case ARole of
    TPieceRole.Caption, TPieceRole.Outcome:
      Canvas.Font.Style := [TFontStyle.fsBold];
    TPieceRole.Link:
      Canvas.Font.Style := [TFontStyle.fsUnderline];
  else
    Canvas.Font.Style := [];
  end;
end;

function TAtlasConditionWindow.BranchColor: TAtlasColor;
begin
  Result := TAtlasDraw.ThumbColor(Colors);
end;

function TAtlasConditionWindow.ColorOf(ARole: TPieceRole; const ARow: TAtlasConditionRow): TAtlasColor;
begin
  case ARole of
    TPieceRole.Branch:
      Result := BranchColor;
    TPieceRole.Outcome, TPieceRole.Link:
      Result := Colors.Accent;
    TPieceRole.Extra:
      Result := Colors.Muted;
    TPieceRole.Source:
      begin
        Result := Colors.Text;
        if ARow.State = TAtlasConditionRowState.NotNeeded then
        begin
          Result := Colors.Muted;
        end;
      end;
  else
    Result := Colors.Text;
  end;
end;

function TAtlasConditionWindow.GapBefore(ARole: TPieceRole): Integer;
begin
  Result := Scale(cPieceGap);
  // Der Quelltext schließt an sein Astzeichen an.
  if ARole = TPieceRole.Source then
  begin
    Result := 0;
  end;
end;

procedure TAtlasConditionWindow.AddPiece(var APieces: TPieces; ARole: TPieceRole; const AText: string);
var
  mPiece: TPiece;
begin
  if AText = '' then
  begin
    Exit;
  end;
  UseFont(ARole);
  mPiece.Role := ARole;
  mPiece.Text := AText;
  mPiece.Left := 0;
  mPiece.Width := Canvas.TextWidth(AText);
  APieces := APieces + [mPiece];
end;

function TAtlasConditionWindow.PiecesOf(ARow: Integer): TPieces;
var
  mRow: TAtlasConditionRow;
begin
  Result := nil;
  mRow := RowOf(ARow);
  if ARow = cHeadRow then
  begin
    if Length(FTree.Rows) > 0 then
    begin
      if FCollapsed then
      begin
        AddPiece(Result, TPieceRole.Arrow, cArrowClosed);
      end
      else
      begin
        AddPiece(Result, TPieceRole.Arrow, cArrowOpen);
      end;
    end;
    AddPiece(Result, TPieceRole.Caption, mRow.Text);
  end
  else
  begin
    AddPiece(Result, TPieceRole.Branch, mRow.Branch);
    AddPiece(Result, TPieceRole.Source, mRow.Text);
    if mRow.Outcome <> '' then
    begin
      AddPiece(Result, TPieceRole.Outcome, cEquals + mRow.Outcome);
    end;
  end;
  AddPiece(Result, TPieceRole.Extra, mRow.Extra);
  AddPiece(Result, TPieceRole.Link, mRow.Link);
  // Eingeklappt bleibt nur die schmale Kopfzeile; ohne Zeilen gibt es nichts einzuklappen.
  if (ARow = cHeadRow) and ((Length(FTree.Rows) = 0) or not FCollapsed) then
  begin
    AddPiece(Result, TPieceRole.Cross, cCross);
  end;
end;

function TAtlasConditionWindow.WidthOf(ARow: Integer): Integer;
var
  mPiece: TPiece;
begin
  Result := 2 * Scale(cPad);
  for mPiece in PiecesOf(ARow) do
  begin
    Result := Result + GapBefore(mPiece.Role) + mPiece.Width;
  end;
end;

function TAtlasConditionWindow.Arranged(ARow, AWidth: Integer): TPieces;
var
  mWidths, mOrder: TArray<Integer>;
  mIndex, mLeft, mRoom: Integer;
begin
  Result := PiecesOf(ARow);
  mWidths := nil;
  mOrder := nil;
  SetLength(mWidths, Length(Result));
  mRoom := AWidth - 2 * Scale(cPad);
  for mIndex := 0 to High(Result) do
  begin
    mWidths[mIndex] := Result[mIndex].Width;
    mRoom := mRoom - GapBefore(Result[mIndex].Role);
    if Result[mIndex].Role in [TPieceRole.Source, TPieceRole.Caption, TPieceRole.Extra] then
    begin
      // Text gibt nach, Ergebnis und Links bleiben ganz.
      mOrder := mOrder + [mIndex];
    end;
  end;
  mWidths := TAtlasConditionPlan.Fit(mWidths, mRoom, mOrder, Scale(cMinText));
  mLeft := Scale(cPad);
  for mIndex := 0 to High(Result) do
  begin
    if mIndex > 0 then
    begin
      mLeft := mLeft + GapBefore(Result[mIndex].Role);
    end;
    Result[mIndex].Left := mLeft;
    Result[mIndex].Width := mWidths[mIndex];
    mLeft := mLeft + mWidths[mIndex];
    if Result[mIndex].Role = TPieceRole.Cross then
    begin
      Result[mIndex].Left := AWidth - Scale(cPad) - mWidths[mIndex];
    end;
  end;
end;

procedure TAtlasConditionWindow.Paint;
var
  mRow: Integer;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(Colors.Surface);
  Canvas.FillRect(ClientRect);
  PaintRow(cHeadRow);
  for mRow := FTop to Min(FTop + FShown, RowCount) - 1 do
  begin
    PaintRow(mRow);
  end;
  PaintThumb;
  Canvas.Brush.Style := bsSolid;
  PaintBorder;
end;

procedure TAtlasConditionWindow.PaintRow(ARow: Integer);
var
  mArea, mPart: TRect;
  mPiece: TPiece;
  mRow: TAtlasConditionRow;
begin
  mArea := Rect(0, RowTop(ARow), ClientWidth, RowTop(ARow) + FRowHeight);
  mRow := RowOf(ARow);
  if ARow = FHot then
  begin
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := ToColor(Colors.Selection);
    Canvas.FillRect(mArea);
  end
  else if ARow = cHeadRow then
  begin
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := ToColor(Colors.AccentSoft);
    Canvas.FillRect(mArea);
  end;
  Canvas.Brush.Style := bsClear;
  for mPiece in Arranged(ARow, ClientWidth) do
  begin
    UseFont(mPiece.Role);
    Canvas.Font.Color := ToColor(ColorOf(mPiece.Role, mRow));
    mPart := Rect(mPiece.Left, mArea.Top, mPiece.Left + mPiece.Width, mArea.Bottom);
    DrawText(Canvas.Handle, PChar(mPiece.Text), -1, mPart, DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX or
      DT_END_ELLIPSIS);
  end;
end;

procedure TAtlasConditionWindow.PaintThumb;
var
  mTrack: TRect;
  mHeight, mTop: Integer;
begin
  if (FShown <= 0) or (RowCount <= FShown) then
  begin
    Exit;
  end;
  mTrack := Rect(ClientWidth - Scale(cThumbWidth) - 2 * cBorder, cBorder + FRowHeight, ClientWidth - 2 * cBorder,
    cBorder + FRowHeight * (FShown + 1));
  mHeight := MulDiv(mTrack.Height, FShown, RowCount);
  mTop := mTrack.Top + MulDiv(mTrack.Height - mHeight, FTop, RowCount - FShown);
  TAtlasDraw.Thumb(Canvas, Rect(mTrack.Left, mTop, mTrack.Right, mTop + mHeight), Colors, 0);
end;

function TAtlasConditionWindow.ActionOf(ARole: TPieceRole; ARow: Integer): TAtlasConditionAction;
begin
  Result := TAtlasConditionAction.None;
  if ARole = TPieceRole.Cross then
  begin
    Result := TAtlasConditionAction.Close;
  end
  else if (ARole = TPieceRole.Source) and FCanOpen then
  begin
    Result := TAtlasConditionAction.Open;
  end
  else if ARole = TPieceRole.Link then
  begin
    Result := TAtlasConditionAction.Evaluate;
    if RowOf(ARow).State = TAtlasConditionRowState.More then
    begin
      Result := TAtlasConditionAction.ShowAll;
    end;
  end
  else if (ARow = cHeadRow) and (Length(FTree.Rows) > 0) then
  begin
    // Die ganze Kopfzeile klappt um, außer auf ihren Links.
    Result := TAtlasConditionAction.Fold;
  end;
end;

function TAtlasConditionWindow.ActionAt(AX, AY: Integer; out ARow: Integer): TAtlasConditionAction;
var
  mPiece: TPiece;
begin
  Result := TAtlasConditionAction.None;
  ARow := RowAt(AY);
  if ARow = cNoRow then
  begin
    Exit;
  end;
  // Zwischen den Teilen zählt die Zeile selbst.
  Result := ActionOf(TPieceRole.Caption, ARow);
  for mPiece in Arranged(ARow, Width) do
  begin
    if (AX >= mPiece.Left) and (AX < mPiece.Left + mPiece.Width) then
    begin
      Result := ActionOf(mPiece.Role, ARow);
    end;
  end;
end;

procedure TAtlasConditionWindow.SetHot(ARow: Integer);
begin
  if ARow <> FHot then
  begin
    FHot := ARow;
    Invalidate;
  end;
end;

procedure TAtlasConditionWindow.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  SetHot(cNoRow);
end;

procedure TAtlasConditionWindow.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mAction: TAtlasConditionAction;
  mRow: Integer;
begin
  inherited MouseDown(Button, Shift, X, Y);
  if Button <> TMouseButton.mbLeft then
  begin
    Exit;
  end;
  mAction := ActionAt(X, Y, mRow);
  if (mAction <> TAtlasConditionAction.None) and Assigned(FOnAction) then
  begin
    FOnAction(mAction, RowOf(mRow));
  end;
end;

procedure TAtlasConditionWindow.MouseMove(Shift: TShiftState; X, Y: Integer);
const
  cCursors: array[Boolean] of TCursor = (crHandPoint, crDefault);
var
  mAction: TAtlasConditionAction;
  mRow: Integer;
begin
  inherited MouseMove(Shift, X, Y);
  mAction := ActionAt(X, Y, mRow);
  SetHot(mRow);
  Cursor := cCursors[mAction = TAtlasConditionAction.None];
end;

procedure TAtlasConditionWindow.ScrollWheel(AWheelDelta, ALines: Integer);
var
  mLines, mTop: Integer;
begin
  mLines := ALines;
  if mLines < 0 then
  begin
    mLines := Max(1, FShown);
  end;
  FWheelRest := FWheelRest + AWheelDelta * mLines;
  mTop := TAtlasConditionPlan.Scrolled(FTop, -(FWheelRest div WHEEL_DELTA), RowCount, FShown);
  FWheelRest := FWheelRest mod WHEEL_DELTA;
  if mTop <> FTop then
  begin
    FTop := mTop;
    Invalidate;
  end;
end;

function TAtlasConditionWindow.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  // Auch ohne weitere Zeilen: Der Editor darunter soll nicht rollen.
  Result := True;
  ScrollWheel(WheelDelta, Mouse.WheelScrollLines);
end;

end.
