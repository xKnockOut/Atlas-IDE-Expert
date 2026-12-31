/// <summary>Codezeilen zeichnen, gemeinsam für das Fenster „Definition einblenden“ und die Leiste
/// „Gegenstück“.</summary>
/// <remarks>
/// Codezeilen zeichnen, gemeinsam für das Fenster „Definition einblenden“
/// (#505, TAtlasPeekWindow) und die Leiste „Gegenstück“ (#2564,
/// TAtlasCounterpartBar), damit es nur eine Darstellung gibt:
/// - Zeilennummern (1-basiert wie im Editor), Syntaxfarben
///   (TAtlasSyntax.LineTokens), Editorschrift; die Zielzeile ist hinterlegt,
///   der Name darin hervorgehoben.
/// - Trennzeile „Implementierung · Datei:Zeile“ vor einer Implementierung.
/// - Lage im Ausschnitt als Daumen am rechten Rand, wenn nicht alle Zeilen
///   passen.
/// - Muted zeichnet alle Zeilen einfarbig gedämpft (Gegenstück außerhalb
///   einer Methode).
/// Nur VCL; Schrift, Farben und Pixeldichte gibt der Aufrufer.</remarks>
unit Atlas.IDE.Base.Peek.Hosting.Painter;

interface

uses
  System.Types,
  Vcl.Graphics,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Style.Syntax,
  Atlas.IDE.Base.Peek.Hosting.Model;

type
  TAtlasPeekPainter = record
  private
    FCanvas: TCanvas;
    FColors: TAtlasColors;
    FCodeFont: TFont;
    FUIFont: TFont;
    FPPI: Integer;
    FMuted: Boolean;
    /// <summary>Zeichnet die Trennlinie ARow zwischen zwei Abschnitten in ARect.</summary>
    procedure PaintSeparator(const ARow: TAtlasPeekRow; const ARect: TRect; AGutter: Integer);
    /// <summary>Zeichnet die Codezeile ARow mit Zeilennummer und den farbigen Tokens ATokens in ARect.</summary>
    procedure PaintCodeRow(const ARow: TAtlasPeekRow; const ATokens: TAtlasTokens; const ARect: TRect;
      AGutter: Integer);
    /// <summary>Zeichnet den Schieber für ARowCount Zeilen ab ATop in AArea; passt alles auf eine Seite,
    /// nichts.</summary>
    procedure PaintThumb(const AArea: TRect; ARowCount, ATop, APageRows: Integer);
  public
    /// <summary>Zeichnet auf ACanvas mit den Farben AColors, Code in ACodeFont, Beschriftungen in AUIFont, Maße
    /// bei APPI.</summary>
    class function Create(ACanvas: TCanvas; const AColors: TAtlasColors; ACodeFont, AUIFont: TFont;
      APPI: Integer): TAtlasPeekPainter; static;
    /// <summary>Tokens je Zeile von ARows (Trennzeilen leer).</summary>
    class function Tokens(const ARows: TArray<TAtlasPeekRow>): TArray<TAtlasTokens>; static;
    /// <summary>Wert bei 96 dpi auf die Pixeldichte umgerechnet.</summary>
    function Scale(AValue: Integer): Integer;
    /// <summary>Höhe einer Codezeile in der Codeschrift.</summary>
    function RowHeight: Integer;
    /// <summary>Zeilen ab ATop, APageRows sichtbar, in AArea; ATokens aus Tokens (darf kürzer sein).</summary>
    procedure PaintRows(const AArea: TRect; const ARows: TArray<TAtlasPeekRow>; const ATokens: TArray<TAtlasTokens>;
      ATop, APageRows: Integer);
    /// <summary>Alles in der gedämpften Farbe, ohne Syntaxfarben und Hervorhebung.</summary>
    property Muted: Boolean read FMuted write FMuted;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Math,
  Atlas.Plugin.Style.Color,
  Atlas.IDE.Base.Peek.Hosting.Strings,
  Atlas.Vcl.Popup.Draw,
  Atlas.Vcl.Popup.Styled;

const
  cPad = 8;
  cDefaultPpi = 96;
  /// <summary>Maße bei 96 dpi: Rundung markierter Stellen, kleinste Höhe und Abstand des Daumens vom Rand.
  /// </summary>
  cMarkRadius = 3;
  cMinThumb = 12;
  cThumbOffset = 4;

{ TAtlasPeekPainter }

class function TAtlasPeekPainter.Create(ACanvas: TCanvas; const AColors: TAtlasColors; ACodeFont, AUIFont: TFont;
  APPI: Integer): TAtlasPeekPainter;
begin
  Result := Default(TAtlasPeekPainter);
  Result.FCanvas := ACanvas;
  Result.FColors := AColors;
  Result.FCodeFont := ACodeFont;
  Result.FUIFont := AUIFont;
  Result.FPPI := APPI;
end;

class function TAtlasPeekPainter.Tokens(const ARows: TArray<TAtlasPeekRow>): TArray<TAtlasTokens>;
var
  mLines: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mLines, Length(ARows));
  for mIndex := 0 to High(ARows) do
  begin
    mLines[mIndex] := ARows[mIndex].Text;
  end;
  Result := TAtlasSyntax.LineTokens(mLines);
end;

function TAtlasPeekPainter.Scale(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, FPPI, cDefaultPpi);
end;

function TAtlasPeekPainter.RowHeight: Integer;
begin
  FCanvas.Font.Assign(FCodeFont);
  Result := FCanvas.TextHeight('Wg') + Scale(2);
end;

procedure TAtlasPeekPainter.PaintRows(const AArea: TRect; const ARows: TArray<TAtlasPeekRow>;
  const ATokens: TArray<TAtlasTokens>; ATop, APageRows: Integer);
var
  mRow: TRect;
  mHeight, mIndex, mGutter: Integer;
begin
  FCanvas.Brush.Style := bsSolid;
  FCanvas.Brush.Color := ToColor(FColors.Surface);
  FCanvas.FillRect(AArea);
  mHeight := RowHeight;
  FCanvas.Font.Assign(FCodeFont);
  mGutter := FCanvas.TextWidth('99999') + Scale(cPad);
  for mIndex := Max(0, ATop) to Min(High(ARows), ATop + APageRows - 1) do
  begin
    mRow := Rect(AArea.Left, AArea.Top + (mIndex - ATop) * mHeight, AArea.Right,
      AArea.Top + (mIndex - ATop + 1) * mHeight);
    if ARows[mIndex].Target and not FMuted then
    begin
      FCanvas.Brush.Style := bsSolid;
      FCanvas.Brush.Color := ToColor(FColors.Selection);
      FCanvas.FillRect(mRow);
    end;
    FCanvas.Brush.Style := bsClear;
    if ARows[mIndex].Kind = TAtlasPeekRowKind.Separator then
    begin
      PaintSeparator(ARows[mIndex], mRow, mGutter);
    end
    else if mIndex <= High(ATokens) then
    begin
      PaintCodeRow(ARows[mIndex], ATokens[mIndex], mRow, mGutter);
    end
    else
    begin
      PaintCodeRow(ARows[mIndex], nil, mRow, mGutter);
    end;
  end;
  PaintThumb(AArea, Length(ARows), ATop, APageRows);
end;

procedure TAtlasPeekPainter.PaintSeparator(const ARow: TAtlasPeekRow; const ARect: TRect; AGutter: Integer);
var
  mValue: string;
  mNumber: TRect;
begin
  FCanvas.Pen.Color := ToColor(FColors.Line);
  FCanvas.MoveTo(ARect.Left + Scale(cPad), ARect.CenterPoint.Y);
  FCanvas.LineTo(ARect.Right - Scale(cPad), ARect.CenterPoint.Y);
  FCanvas.Font.Assign(FUIFont);
  FCanvas.Font.Color := ToColor(FColors.Muted);
  mValue := ' ' + TAtlasPeekStrings.Fmt(TAtlasPeekTextId.ImplementationAt,
    [ExtractFileName(ARow.FileName), ARow.Line + 1]) + ' ';
  FCanvas.Brush.Style := bsSolid;
  FCanvas.Brush.Color := ToColor(FColors.Surface);
  mNumber := Rect(ARect.Left + AGutter, ARect.Top, ARect.Left + AGutter + FCanvas.TextWidth(mValue), ARect.Bottom);
  DrawText(FCanvas.Handle, PChar(mValue), Length(mValue), mNumber, DT_LEFT or DT_VCENTER or DT_SINGLELINE or
    DT_NOPREFIX);
  FCanvas.Brush.Style := bsClear;
  FCanvas.Font.Assign(FCodeFont);
end;

procedure TAtlasPeekPainter.PaintCodeRow(const ARow: TAtlasPeekRow; const ATokens: TAtlasTokens;
  const ARect: TRect; AGutter: Integer);
var
  mNumber: TRect;
  mValue: string;
  mStyled: TAtlasStyledText;
  mX: Integer;
begin
  // Zeilennummer, 1-basiert wie im Editor.
  FCanvas.Font.Assign(FCodeFont);
  FCanvas.Font.Color := ToColor(FColors.Muted);
  mNumber := Rect(ARect.Left, ARect.Top, ARect.Left + AGutter - Scale(cPad div 2), ARect.Bottom);
  mValue := IntToStr(ARow.Line + 1);
  DrawText(FCanvas.Handle, PChar(mValue), Length(mValue), mNumber, DT_RIGHT or DT_VCENTER or DT_SINGLELINE or
    DT_NOPREFIX);
  if FMuted then
  begin
    // Gedämpft: einfarbig, ohne Hervorhebung.
    mNumber := Rect(ARect.Left + AGutter, ARect.Top, ARect.Right, ARect.Bottom);
    DrawText(FCanvas.Handle, PChar(ARow.Text), Length(ARow.Text), mNumber, DT_LEFT or DT_VCENTER or DT_SINGLELINE or
      DT_NOPREFIX);
    Exit;
  end;
  mStyled := TAtlasStyledText.Create(ARow.Text);
  mStyled.Tokens := ATokens;
  mStyled.MutedRanges := nil;
  mStyled.ActiveStart := ARow.NameStart;
  mStyled.ActiveStop := ARow.NameStop;
  mStyled.ActiveFill := True;
  mX := ARect.Left + AGutter;
  FCanvas.Font.Color := ToColor(FColors.Text);
  mStyled.Draw(TAtlasStyledTarget.Create(FCanvas, FColors, Scale(cMarkRadius)), Point(0, Length(mStyled.Text)), mX,
    ARect, False);
end;

procedure TAtlasPeekPainter.PaintThumb(const AArea: TRect; ARowCount, ATop, APageRows: Integer);
var
  mThumb, mThumbTop, mMaxTop: Integer;
begin
  if (APageRows <= 0) or (ARowCount <= APageRows) then
  begin
    Exit;
  end;
  mMaxTop := Max(1, ARowCount - APageRows);
  mThumb := Max(Scale(cMinThumb), AArea.Height * APageRows div ARowCount);
  mThumbTop := AArea.Top + (AArea.Height - mThumb) * Min(ATop, mMaxTop) div mMaxTop;
  FCanvas.Brush.Style := bsSolid;
  FCanvas.Brush.Color := ToColor(TAtlasColorMath.Mix(FColors.Muted, FColors.Surface, cAtlasMixThumb));
  FCanvas.FillRect(Rect(AArea.Right - Scale(cThumbOffset), mThumbTop, AArea.Right - Scale(1), mThumbTop + mThumb));
end;

end.
