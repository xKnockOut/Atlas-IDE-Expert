/// <summary>Tooltip zum Typ des markierten Ausdrucks unter der Schreibmarke, mit anklickbaren Zeilen.</summary>
/// <remarks>
/// Typ des markierten Ausdrucks (#689), Fensterteil (nur VCL): kleiner Tooltip
/// unter der Schreibmarke mit den Zeilen aus Atlas.IDE.Editor.ExpressionType.Internals.Answer.
///   Price * Count + Shipping                     (Editorschrift, gedämpft)
///   TPreis = Currency                            (Editorschrift, fett, Akzent)
///   = 48 · $30 · %0011_0000                      (je Schreibweise anklickbar: kopieren; #2561)
///   Wert einsetzen · Als Kommentar anhängen      (Aktionen, Akzent)
///   Count: Integer wird zu Currency erweitert    (UI-Schrift)
///   Überladung: function Max(A, B: Double): Double;
///   Strg+Umschalt+T erneut: umschließender Ausdruck   (gedämpft)
/// Hat der Typ einen Fundort, ist seine Zeile unterstrichen; ein Klick meldet
/// OnNavigate (Sprung zur Deklaration); ein Klick auf eine Schreibweise des
/// Werts kopiert sie, ein Klick auf eine andere Aktion (#2561) meldet OnAction
/// mit der Zeile. Zeilen mit Join stehen hinter der
/// Zeile davor, abgesetzt mit „ · “. Ein Fehler steht statt des Typs in der
/// Fehlerfarbe. Das Fenster bekommt nie den Fokus; Esc und das Schließen bei
/// Bewegung der Schreibmarke regelt die IDE-Seite.</remarks>
unit Atlas.IDE.Editor.ExpressionType.Hosting.Tip;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Graphics,
  Vcl.Controls,
  Atlas.IDE.Editor.ExpressionType.Contract,
  Atlas.Vcl.Popup.Window;

type
  /// <summary>Tooltip mit den Zeilen zum Typ des Ausdrucks.</summary>
  TAtlasExpressionTypeTip = class(TAtlasLayoutPopupWindow)
  public const
    /// <summary>Abstand unter der Schreibmarke, logische Pixel.</summary>
    cGap = 4;
  private
    FRows: TArray<TAtlasExpressionTypeRow>;
    FRowRects: TArray<TRect>;
    FOnNavigate: TProc;
    FOnAction: TProc<TAtlasExpressionTypeRow>;
    /// <summary>Index der Zeile mit dem Sprung zum Typ; -1 ohne.</summary>
    function LinkIndex: Integer;
    /// <summary>Setzt die Schrift für Zeilen der Art AKind: Editorschrift für Ausdruck, Typ und Wert, sonst die der
    /// Oberfläche.</summary>
    procedure ApplyFont(AKind: TAtlasExpressionTypeRowKind);
    /// <summary>Zeile AIndex ab AX, AY setzen (Join: hinter der Zeile davor) und mit ADraw zeichnen; AX, AY und
    /// AHeight (Höhe der Zeile davor) wandern mit.</summary>
    procedure PlaceRow(AIndex: Integer; ADraw: Boolean; var AX, AY, AHeight: Integer);
  protected
    function Layout(ADraw: Boolean): TSize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Texte des Tooltips aus Atlas.IDE.Editor.Shell.Texts; AKey ist das Kürzel als Text ('' = keine Zeile zum
    /// Erweitern).</summary>
    class function Texts(const AKey: string): TAtlasExpressionTypeTexts; static;
    /// <summary>Zeigt ARows unter APoint (Bildschirm).</summary>
    procedure ShowFor(const ARows: TArray<TAtlasExpressionTypeRow>; const APoint: TPoint);
    /// <summary>Blendet den Tooltip aus.</summary>
    procedure Dismiss;
    /// <summary>Fläche der anklickbaren Typzeile; leer ohne.</summary>
    function LinkRect: TRect;
    /// <summary>Index der anklickbaren Zeile unter APoint (Sprung oder Aktion); -1 ohne.</summary>
    function ClickableAt(const APoint: TPoint): Integer;
    /// <summary>Fläche der Zeile AIndex; leer ohne.</summary>
    function RowRect(AIndex: Integer): TRect;
    /// <summary>Klick auf den Typ: OnNavigate, danach zu.</summary>
    procedure Navigate;
    /// <summary>Klick auf Zeile AIndex: Sprung, Kopieren bzw. OnAction (#2561), danach zu.</summary>
    procedure ClickRow(AIndex: Integer);
    /// <summary>Gezeigte Zeilen.</summary>
    property Rows: TArray<TAtlasExpressionTypeRow> read FRows;
    /// <summary>Klick auf den Typ: zur Deklaration springen.</summary>
    property OnNavigate: TProc read FOnNavigate write FOnNavigate;
    /// <summary>Klick auf eine Aktionszeile (einsetzen, Kommentar anhängen).</summary>
    property OnAction: TProc<TAtlasExpressionTypeRow> read FOnAction write FOnAction;
  end;

implementation

uses
  System.UITypes,
  System.Math,
  Vcl.Clipbrd,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.ExpressionType.Hosting.Texts,
  Atlas.Vcl.Popup.Accessibility;

const
  cPad = 10;
  cRowGap = 3;
  /// <summary>Trenner vor einer Zeile mit Join.</summary>
  cJoinSeparator = ' · ';

{ TAtlasExpressionTypeTip }

constructor TAtlasExpressionTypeTip.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  GuardFeature := TAtlasFeature.ExpressionType;
  SetAccessible(cUiaToolTipControlType, TAtlasStrings.Text(TAtlasTextId.ExpressionTypeCommand));
end;

procedure TAtlasExpressionTypeTip.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mIndex: Integer;
begin
  inherited;
  mIndex := ClickableAt(TPoint.Create(X, Y));
  if (Button = mbLeft) and (mIndex >= 0) then
  begin
    ClickRow(mIndex);
  end;
end;

procedure TAtlasExpressionTypeTip.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  mHot: Boolean;
begin
  inherited;
  mHot := ClickableAt(TPoint.Create(X, Y)) >= 0;
  if mHot then
  begin
    Cursor := crHandPoint;
  end
  else
  begin
    Cursor := crDefault;
  end;
end;

/// <summary>Schriftfarbe einer Zeile.</summary>
function RowColor(const AColors: TAtlasColors; const ARow: TAtlasExpressionTypeRow): TColor;
begin
  case ARow.Kind of
    TAtlasExpressionTypeRowKind.Expression, TAtlasExpressionTypeRowKind.Hint:
      Result := ToColor(AColors.Muted);
    TAtlasExpressionTypeRowKind.TypeName, TAtlasExpressionTypeRowKind.Action:
      Result := ToColor(AColors.Accent);
    TAtlasExpressionTypeRowKind.Error:
      Result := ToColor(AColors.Error);
  else
    Result := ToColor(AColors.Text);
  end;
end;

procedure TAtlasExpressionTypeTip.PlaceRow(AIndex: Integer; ADraw: Boolean; var AX, AY, AHeight: Integer);
var
  mItem: TAtlasExpressionTypeRow;
begin
  mItem := FRows[AIndex];
  ApplyFont(mItem.Kind);
  if mItem.Join and (AIndex > 0) then
  begin
    // Hinter der Zeile davor, gedämpft abgesetzt (#2561).
    if ADraw then
    begin
      Canvas.Font.Color := ToColor(Colors.Muted);
      Canvas.TextOut(AX, AY, cJoinSeparator);
    end;
    Inc(AX, Canvas.TextWidth(cJoinSeparator));
  end
  else if AIndex > 0 then
  begin
    AY := AY + AHeight + Scale(cRowGap);
    AX := Scale(cPad);
    // Die Erweitern-Zeile setzt sich mit etwas Abstand ab.
    if mItem.Kind = TAtlasExpressionTypeRowKind.Hint then
    begin
      Inc(AY, Scale(cRowGap));
    end;
  end;
  if mItem.Link or (mItem.Kind = TAtlasExpressionTypeRowKind.Action) then
  begin
    Canvas.Font.Style := Canvas.Font.Style + [fsUnderline];
  end;
  AHeight := Canvas.TextHeight('Wg');
  FRowRects[AIndex] := Rect(AX, AY, AX + Canvas.TextWidth(mItem.Text), AY + AHeight);
  if ADraw then
  begin
    Canvas.Font.Color := RowColor(Colors, mItem);
    Canvas.TextOut(AX, AY, mItem.Text);
  end;
  AX := FRowRects[AIndex].Right;
end;

function TAtlasExpressionTypeTip.Layout(ADraw: Boolean): TSize;
var
  mIndex, Y, X, mWidth, mHeight: Integer;
begin
  if ADraw then
  begin
    Canvas.Brush.Style := bsClear;
  end;
  Y := Scale(cPad);
  X := Scale(cPad);
  mWidth := 0;
  mHeight := 0;
  SetLength(FRowRects, Length(FRows));
  for mIndex := 0 to High(FRows) do
  begin
    PlaceRow(mIndex, ADraw, X, Y, mHeight);
    mWidth := Max(mWidth, X);
  end;
  if ADraw then
  begin
    Canvas.Brush.Style := bsSolid;
  end;
  Result.cx := mWidth + Scale(cPad);
  Result.cy := Y + mHeight + Scale(cPad);
end;

function TAtlasExpressionTypeTip.LinkIndex: Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(FRows) do
  begin
    if FRows[mIndex].Link then
    begin
      Exit(mIndex);
    end;
  end;
end;

procedure TAtlasExpressionTypeTip.ApplyFont(AKind: TAtlasExpressionTypeRowKind);
begin
  case AKind of
    TAtlasExpressionTypeRowKind.Expression, TAtlasExpressionTypeRowKind.TypeName,
    TAtlasExpressionTypeRowKind.Value:
      Canvas.Font := Font;
  else
    Canvas.Font := UIFont;
  end;
  if AKind = TAtlasExpressionTypeRowKind.TypeName then
  begin
    Canvas.Font.Style := [fsBold];
  end
  else
  begin
    Canvas.Font.Style := [];
  end;
end;

class function TAtlasExpressionTypeTip.Texts(const AKey: string): TAtlasExpressionTypeTexts;
begin
  Result := Default(TAtlasExpressionTypeTexts);
  Result.Value := TAtlasExpressionTypeUiTexts.Text(TAtlasExpressionTypeUiTextId.ExpressionTypeValue);
  Result.Widen := TAtlasExpressionTypeUiTexts.Text(TAtlasExpressionTypeUiTextId.ExpressionTypeWiden);
  Result.Convert := TAtlasExpressionTypeUiTexts.Text(TAtlasExpressionTypeUiTextId.ExpressionTypeConvert);
  Result.Overload := TAtlasExpressionTypeUiTexts.Text(TAtlasExpressionTypeUiTextId.ExpressionTypeOverload);
  Result.NoExpression := TAtlasExpressionTypeUiTexts.Text(TAtlasExpressionTypeUiTextId.ExpressionTypeNoExpression);
  Result.UnknownName := TAtlasExpressionTypeUiTexts.Text(TAtlasExpressionTypeUiTextId.ExpressionTypeUnknownName);
  Result.OperatorMismatch := TAtlasExpressionTypeUiTexts.Text(TAtlasExpressionTypeUiTextId.ExpressionTypeOperator);
  Result.OperatorUnary := TAtlasExpressionTypeUiTexts.Text(TAtlasExpressionTypeUiTextId.ExpressionTypeOperatorUnary);
  Result.NoResult := TAtlasExpressionTypeUiTexts.Text(TAtlasExpressionTypeUiTextId.ExpressionTypeNoResult);
  Result.Unknown := TAtlasExpressionTypeUiTexts.Text(TAtlasExpressionTypeUiTextId.ExpressionTypeUnknown);
  Result.InsertValue := TAtlasExpressionTypeUiTexts.Text(TAtlasExpressionTypeUiTextId.ExpressionTypeInsertValue);
  Result.AppendComment := TAtlasExpressionTypeUiTexts.Text(TAtlasExpressionTypeUiTextId.ExpressionTypeAppendComment);
  Result.Expand := '';
  if AKey <> '' then
  begin
    Result.Expand := TAtlasExpressionTypeUiTexts.Fmt(TAtlasExpressionTypeUiTextId.ExpressionTypeExpand, [AKey]);
  end;
end;

/// <summary>Text für den Bildschirmleser: alle Zeilen außer Hinweisen, je mit Punkt.</summary>
function SpokenText(const ARows: TArray<TAtlasExpressionTypeRow>): string;
var
  mRow: TAtlasExpressionTypeRow;
  mBuilder: TStringBuilder;
begin
  mBuilder := TStringBuilder.Create;
  try
    for mRow in ARows do
    begin
      if mRow.Kind <> TAtlasExpressionTypeRowKind.Hint then
      begin
        mBuilder.Append(mRow.Text).Append('. ');
      end;
    end;
    Result := Trim(mBuilder.ToString);
  finally
    mBuilder.Free;
  end;
end;

procedure TAtlasExpressionTypeTip.ShowFor(const ARows: TArray<TAtlasExpressionTypeRow>; const APoint: TPoint);
var
  mSize: TSize;
  mArea: TRect;
  mLeft, mTop: Integer;
begin
  FRows := ARows;
  HandleNeeded;
  mSize := Layout(False);
  mArea := WorkAreaAt(APoint);
  mSize.cx := Min(mSize.cx, mArea.Width);
  mLeft := Min(APoint.X, mArea.Right - mSize.cx);
  mTop := APoint.Y + Scale(cGap);
  if mTop + mSize.cy > mArea.Bottom then
  begin
    mTop := APoint.Y - Scale(cGap) - mSize.cy;
  end;
  ShowAt(Rect(Max(mLeft, mArea.Left), Max(mTop, mArea.Top), Max(mLeft, mArea.Left) + mSize.cx,
    Max(mTop, mArea.Top) + mSize.cy));
  Invalidate;
  Announce(SpokenText(FRows));
end;

procedure TAtlasExpressionTypeTip.Dismiss;
begin
  HidePopup;
end;

function TAtlasExpressionTypeTip.LinkRect: TRect;
begin
  Result := RectAt(FRowRects, LinkIndex);
end;

function TAtlasExpressionTypeTip.ClickableAt(const APoint: TPoint): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to Min(High(FRows), High(FRowRects)) do
  begin
    if FRows[mIndex].Clickable and PtInRect(FRowRects[mIndex], APoint) then
    begin
      Exit(mIndex);
    end;
  end;
end;

function TAtlasExpressionTypeTip.RowRect(AIndex: Integer): TRect;
begin
  Result := RectAt(FRowRects, AIndex);
end;

procedure TAtlasExpressionTypeTip.ClickRow(AIndex: Integer);
var
  mRow: TAtlasExpressionTypeRow;
begin
  if (AIndex < 0) or (AIndex > High(FRows)) then
  begin
    Exit;
  end;
  mRow := FRows[AIndex];
  if mRow.Link then
  begin
    Navigate;
    Exit;
  end;
  if mRow.Action = TAtlasExpressionTypeAction.None then
  begin
    Exit;
  end;
  Dismiss;
  if mRow.Action = TAtlasExpressionTypeAction.Copy then
  begin
    Clipboard.AsText := mRow.Payload;
  end
  else if Assigned(FOnAction) then
  begin
    FOnAction(mRow);
  end;
end;

procedure TAtlasExpressionTypeTip.Navigate;
begin
  if LinkIndex < 0 then
  begin
    Exit;
  end;
  Dismiss;
  if Assigned(FOnNavigate) then
  begin
    FOnNavigate();
  end;
end;

end.
