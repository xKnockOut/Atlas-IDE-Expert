unit Atlas.IDE.Editor.ExpressionType.Hosting.Tip;

// Typ des markierten Ausdrucks (#689), Fensterteil (nur VCL): kleiner Tooltip
// unter der Schreibmarke mit den Zeilen aus Atlas.IDE.Editor.ExpressionType.Answer.
//   Price * Count + Shipping                     (Editorschrift, gedämpft)
//   TPreis = Currency                            (Editorschrift, fett, Akzent)
//   = 48
//   Count: Integer wird zu Currency erweitert    (UI-Schrift)
//   Überladung: function Max(A, B: Double): Double;
//   Strg+Umschalt+T erneut: umschließender Ausdruck   (gedämpft)
// Hat der Typ einen Fundort, ist seine Zeile unterstrichen; ein Klick meldet
// OnNavigate (Sprung zur Deklaration). Ein Fehler steht statt des Typs in der
// Fehlerfarbe. Das Fenster bekommt nie den Fokus; Esc und das Schließen bei
// Bewegung der Schreibmarke regelt die IDE-Seite.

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
  TAtlasExpressionTypeTip = class(TAtlasLayoutPopupWindow)
  public const
    /// <summary>Abstand unter der Schreibmarke, logische Pixel.</summary>
    cGap = 4;
  private
    FRows: TArray<TAtlasExpressionTypeRow>;
    FRowRects: TArray<TRect>;
    FOnNavigate: TProc;
    function LinkIndex: Integer;
    procedure ApplyFont(AKind: TAtlasExpressionTypeRowKind);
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
    procedure Dismiss;
    /// <summary>Fläche der anklickbaren Typzeile; leer ohne.</summary>
    function LinkRect: TRect;
    /// <summary>Klick auf den Typ: OnNavigate, danach zu.</summary>
    procedure Navigate;
    property Rows: TArray<TAtlasExpressionTypeRow> read FRows;
    property OnNavigate: TProc read FOnNavigate write FOnNavigate;
  end;

implementation

uses
  System.UITypes,
  System.Math,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.ExpressionType.Hosting.Texts,
  Atlas.Vcl.Popup.Accessibility;

const
  cPad = 10;
  cRowGap = 3;

{ TAtlasExpressionTypeTip }

constructor TAtlasExpressionTypeTip.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  GuardFeature := TAtlasFeature.ExpressionType;
  SetAccessible(cUiaToolTipControlType, TAtlasStrings.Text(TAtlasTextId.ExpressionTypeCommand));
end;

procedure TAtlasExpressionTypeTip.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if (Button = mbLeft) and PtInRect(LinkRect, TPoint.Create(X, Y)) then
  begin
    Navigate;
  end;
end;

procedure TAtlasExpressionTypeTip.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  mHot: Boolean;
begin
  inherited;
  mHot := PtInRect(LinkRect, TPoint.Create(X, Y));
  if mHot then
  begin
    Cursor := crHandPoint;
  end
  else
  begin
    Cursor := crDefault;
  end;
end;

function TAtlasExpressionTypeTip.Layout(ADraw: Boolean): TSize;
var
  mIndex, Y, mWidth, mHeight: Integer;
  mItem: TAtlasExpressionTypeRow;
begin
  if ADraw then
  begin
    Canvas.Brush.Style := bsClear;
  end;
  Y := Scale(cPad);
  mWidth := 0;
  SetLength(FRowRects, Length(FRows));
  for mIndex := 0 to High(FRows) do
  begin
    mItem := FRows[mIndex];
    ApplyFont(mItem.Kind);
    if mItem.Link then
    begin
      Canvas.Font.Style := Canvas.Font.Style + [fsUnderline];
    end;
    // Die Erweitern-Zeile setzt sich mit etwas Abstand ab.
    if (mItem.Kind = TAtlasExpressionTypeRowKind.Hint) and (mIndex > 0) then
    begin
      Inc(Y, Scale(cRowGap));
    end;
    mHeight := Canvas.TextHeight('Wg');
    FRowRects[mIndex] := Rect(Scale(cPad), Y, Scale(cPad) + Canvas.TextWidth(mItem.Text), Y + mHeight);
    if ADraw then
    begin
      case mItem.Kind of
        TAtlasExpressionTypeRowKind.Expression, TAtlasExpressionTypeRowKind.Hint:
          Canvas.Font.Color := ToColor(Colors.Muted);
        TAtlasExpressionTypeRowKind.TypeName:
          Canvas.Font.Color := ToColor(Colors.Accent);
        TAtlasExpressionTypeRowKind.Error:
          Canvas.Font.Color := ToColor(Colors.Error);
      else
        Canvas.Font.Color := ToColor(Colors.Text);
      end;
      Canvas.TextOut(FRowRects[mIndex].Left, Y, mItem.Text);
    end;
    mWidth := Max(mWidth, FRowRects[mIndex].Right);
    Y := Y + mHeight + Scale(cRowGap);
  end;
  if ADraw then
  begin
    Canvas.Brush.Style := bsSolid;
  end;
  Result.cx := mWidth + Scale(cPad);
  Result.cy := Y - Scale(cRowGap) + Scale(cPad);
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
var
  mIndex: Integer;
begin
  Result := TRect.Empty;
  mIndex := LinkIndex;
  if (mIndex >= 0) and (mIndex <= High(FRowRects)) then
  begin
    Result := FRowRects[mIndex];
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
