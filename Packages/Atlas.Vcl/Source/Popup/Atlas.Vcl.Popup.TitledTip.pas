/// <summary>Tooltip mit gedämpftem Titel und umbrochenem Text für Symbole in Rinne, Übersichtsleiste und Atlas-Spalte
/// (#545).</summary>
/// <remarks>
/// Tooltip mit Titel und Text für Symbole in Rinne, Übersichtsleiste und
/// Atlas-Spalte (etwa für persönliche Notizen, #545): oben gedämpft
/// „Notiz vom 15.10.2026“, darunter der Text, auch mehrzeilig, umbrochen auf
/// höchstens cMaxWidth logische Pixel (mit Codeausschnitt cMaxCodeWidth). Ohne Fokus wie alle Atlas-Fenster
/// (TAtlasPopupWindow), Schrift der Oberfläche.
/// Unter dem Text optional Links, je einer pro Zeile in der Akzentfarbe (etwa
/// die Methoden einer Rekursionskette, #623); ein Klick meldet ihre Nummer an
/// OnLink.
/// Mit Codeausschnitt (ShowCode, #2560: Vorschau von Lesezeichen und Notizen)
/// steht unter dem Text ein Codeblock in der Editorschrift (Font): optional
/// ein gedämpfter Hinweis („nicht gefunden“), dann die Zeilen mit Nummern und
/// Syntaxfarben (TAtlasSyntax.LineTokens), die Zielzeile hinterlegt; ohne Text
/// folgt der Code direkt auf den Titel. Mit Code ist der Tooltip bis
/// cMaxCodeWidth breit.</remarks>
unit Atlas.Vcl.Popup.TitledTip;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.Text.TestSeam,
  Atlas.Plugin.Style.Syntax,
  Atlas.Plugin.Editor.CodeSnippet,
  Atlas.Vcl.Popup.Window;

type
  TAtlasTitledTip = class(TAtlasPopupWindow)
  public const
    /// <summary>Höchstbreite des Textes in logischen Pixeln (96 dpi).</summary>
    cMaxWidth = 420;
    /// <summary>Höchstbreite mit Codeausschnitt in logischen Pixeln (96 dpi).</summary>
    cMaxCodeWidth = 760;
    cPadding = 9;
  private const
    /// <summary>Logische Bildpunkte bei 96 dpi: Abstand zwischen Überschrift und Text bzw. zwischen Text und
    /// Links.</summary>
    cTitleGap = 4;
    cLinksGap = 6;
    /// <summary>Abstand zwischen Zeilennummer und Code.</summary>
    cCodeGap = 8;
  private
    FTitle: string;
    FText: string;
    FLinks: TArray<string>;
    FLinkRects: TArray<TRect>;
    FOnLink: TProc<Integer>;
    FBodyHeight: Integer;
    FCode: TAtlasCodeSnippet;
    FTokens: TArray<TAtlasTokens>;
    /// <summary>DrawText-Schalter für den Text: links oben, Umbruch an Wortgrenzen, kein Kürzel-Zeichen, Tabulatoren
    /// ausgedehnt; gleich beim Messen und Zeichnen.</summary>
    class function TextFlags: Cardinal; static;
    /// <summary>True, wenn der Tooltip einen Codeausschnitt zeigt.</summary>
    function HasCode: Boolean;
    /// <summary>Oberkante des Codeblocks bzw. der Links unter dem Text; dieselbe beim Messen und Zeichnen.
    /// </summary>
    function BelowText(AClientWidth: Integer): Integer;
    /// <summary>Breite der Zeilennummern samt Abstand, in der Editorschrift.</summary>
    function CodeGutter: Integer;
    /// <summary>Größe des Codeblocks (Hinweis und Zeilen); 0 ohne Code.</summary>
    function CodeSize: TSize;
    /// <summary>Zeichnet den Codeblock ab der Oberkante ATop: kursiven, gedämpften Hinweis, dann die Zeilen mit
    /// Nummern.</summary>
    procedure PaintCode(ATop: Integer);
    /// <summary>Zeichnet Codezeile AIndex in ARow: Zeilennummer gedämpft rechtsbündig in der Breite AGutter, dahinter
    /// den eingefärbten Code.</summary>
    procedure PaintCodeRow(AIndex: Integer; const ARow: TRect; AGutter: Integer);
    /// <summary>Merkt Überschrift, Text, Links und Codeausschnitt und liefert die Größe des Tooltips in Pixeln,
    /// höchstens cMaxWidth, mit Codeausschnitt cMaxCodeWidth logische Pixel breit; zeigt nichts.</summary>
    function MeasureAll(const ATitle, AText: string; const ALinks: TArray<string>;
      const ACode: TAtlasCodeSnippet): TSize;
    /// <summary>Zeigt den Tooltip der Größe ASize mit der linken oberen Ecke an APoint, verkleinert und verschoben, bis
    /// er ganz im Arbeitsbereich des Monitors liegt.</summary>
    procedure ShowMeasured(const ASize: TSize; const APoint: TPoint);
    /// <summary>Fläche des auf AWidth Pixel umbrochenen Textes in der Beschriftung, linke obere Ecke (0, 0); auch
    /// leerer Text hat eine Zeile.</summary>
    function MeasureText(AWidth: Integer): TRect;
    /// <summary>Zeile der Überschrift; dieselbe Lage beim Messen und Zeichnen.</summary>
    function TitleArea(AClientWidth: Integer): TRect;
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Zeigt Überschrift und Text mit der linken oberen Ecke an APoint (Bildschirmkoordinaten).</summary>
    procedure ShowNote(const ATitle, AText: string; const APoint: TPoint); overload;
    /// <summary>Wie oben, darunter ALinks (je eine Zeile, anklickbar über OnLink).</summary>
    procedure ShowNote(const ATitle, AText: string; const ALinks: TArray<string>; const APoint: TPoint); overload;
    /// <summary>Größe für ATitle und AText, ohne zu zeigen.</summary>
    function Measure(const ATitle, AText: string): TSize; overload;
    /// <summary>Größe für ATitle, AText und darunter ALinks (ohne zu zeigen), für Tests; setzt Title, Text und
    /// Links.</summary>
    [TestSeam]
    function Measure(const ATitle, AText: string; const ALinks: TArray<string>): TSize; overload;
    /// <summary>Größe mit Codeausschnitt ACode unter dem Text (ohne zu zeigen), für Tests.</summary>
    [TestSeam]
    function Measure(const ATitle, AText: string; const ACode: TAtlasCodeSnippet): TSize; overload;
    /// <summary>Zeigt Überschrift, Text (darf leer sein) und darunter den Codeausschnitt ACode.</summary>
    procedure ShowCode(const ATitle, AText: string; const ACode: TAtlasCodeSnippet; const APoint: TPoint);
    /// <summary>Nummer des Links unter X/Y (Client-Koordinaten nach dem Zeichnen); -1 ohne.</summary>
    function LinkAt(AX, AY: Integer): Integer;
    /// <summary>Bereich des Textes in einem Tooltip der Größe ASize (#1281: Messen und Zeichnen teilen die Lage,
    /// sonst fehlten unten zwei Pixel und die letzte Zeile wurde abgeschnitten).</summary>
    function BodyArea(const ASize: TSize): TRect;
    /// <summary>ATip ausblenden, wenn er steht; nil erlaubt.</summary>
    class procedure HideShown(ATip: TAtlasTitledTip); static;
    /// <summary>Höhe des umbrochenen Textes aus dem letzten Measure.</summary>
    property BodyHeight: Integer read FBodyHeight;
    /// <summary>Gedämpfte Überschrift aus dem letzten Measure bzw. Show….</summary>
    property Title: string read FTitle;
    /// <summary>Umbrochener Text aus dem letzten Measure bzw. Show…; Zeilenumbrüche bleiben.</summary>
    property Text: string read FText;
    /// <summary>Anklickbare Zeilen unter dem Text aus dem letzten Measure bzw. ShowNote; leer ohne. Der Index ist der
    /// Wert für OnLink.</summary>
    property Links: TArray<string> read FLinks;
    /// <summary>Codeausschnitt aus dem letzten Measure; leer ohne.</summary>
    property Code: TAtlasCodeSnippet read FCode;
    /// <summary>Klick auf einen Link (Nummer ab 0).</summary>
    property OnLink: TProc<Integer> read FOnLink write FOnLink;
  end;

implementation

uses
  System.Math,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Vcl.Popup.Styled,
  Atlas.Vcl.Popup.Accessibility;

{ TAtlasTitledTip }

constructor TAtlasTitledTip.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  GuardFeature := TAtlasFeature.Notes;
end;

procedure TAtlasTitledTip.Paint;
var
  mArea, mLinkArea: TRect;
  mTitleHeight, mTop, mIndex: Integer;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(Colors.Surface);
  Canvas.FillRect(ClientRect);
  Canvas.Font := UIFont;
  Canvas.Brush.Style := bsClear;
  mTitleHeight := Canvas.TextHeight('Wg');
  mArea := TitleArea(ClientWidth);
  Canvas.Font.Color := ToColor(Colors.Muted);
  DrawText(Canvas.Handle, PChar(FTitle), -1, mArea, DT_LEFT or DT_SINGLELINE or DT_NOPREFIX or DT_END_ELLIPSIS);
  mArea := BodyArea(TSize.Create(ClientWidth, ClientHeight));
  mTop := BelowText(ClientWidth);
  // MeasureText setzt die Schrift neu: vor der Farbe messen.
  if HasCode then
  begin
    mArea.Bottom := mArea.Top + FBodyHeight;
  end
  else if Length(FLinks) > 0 then
  begin
    mArea.Bottom := mArea.Top + MeasureText(mArea.Width).Height;
    mTop := mArea.Bottom + Scale(cLinksGap);
  end;
  Canvas.Font := UIFont;
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Color := ToColor(Colors.Text);
  if FBodyHeight > 0 then
  begin
    DrawText(Canvas.Handle, PChar(FText), -1, mArea, TextFlags or DT_END_ELLIPSIS);
  end;
  if HasCode then
  begin
    PaintCode(mTop);
    mTop := mTop + CodeSize.cy + Scale(cLinksGap);
  end;
  // Links darunter, je eine Zeile, unterstrichen im Akzent.
  SetLength(FLinkRects, Length(FLinks));
  if Length(FLinks) > 0 then
  begin
    Canvas.Font := UIFont;
    Canvas.Brush.Style := bsClear;
    Canvas.Font.Color := ToColor(Colors.Accent);
    Canvas.Font.Style := [fsUnderline];
    for mIndex := 0 to High(FLinks) do
    begin
      mLinkArea := Rect(Scale(cPadding), mTop, Min(ClientWidth - Scale(cPadding), Scale(cPadding) +
        Canvas.TextWidth(FLinks[mIndex])), mTop + mTitleHeight);
      DrawText(Canvas.Handle, PChar(FLinks[mIndex]), -1, mLinkArea, DT_LEFT or DT_SINGLELINE or DT_NOPREFIX or
        DT_END_ELLIPSIS);
      FLinkRects[mIndex] := mLinkArea;
      Inc(mTop, mTitleHeight + Scale(2));
    end;
    Canvas.Font.Style := [];
  end;
  Canvas.Brush.Style := bsSolid;
  PaintBorder;
end;

function TAtlasTitledTip.HasCode: Boolean;
begin
  Result := not FCode.IsEmpty;
end;

function TAtlasTitledTip.BelowText(AClientWidth: Integer): Integer;
begin
  Result := TitleArea(AClientWidth).Bottom + Scale(cTitleGap) + FBodyHeight;
  if FBodyHeight > 0 then
  begin
    Inc(Result, Scale(cLinksGap));
  end;
end;

function TAtlasTitledTip.CodeGutter: Integer;
begin
  Canvas.Font := Font;
  Result := Canvas.TextWidth(IntToStr(FCode.FirstLine + High(FCode.Lines))) + Scale(cCodeGap);
end;

function TAtlasTitledTip.CodeSize: TSize;
var
  mLine: string;
  mRowHeight: Integer;
begin
  Result := TSize.Create(0, 0);
  if not HasCode then
  begin
    Exit;
  end;
  if FCode.Hint <> '' then
  begin
    Canvas.Font := UIFont;
    Result.cx := Canvas.TextWidth(FCode.Hint);
    Result.cy := Canvas.TextHeight('Wg') + Scale(cTitleGap);
  end;
  Canvas.Font := Font;
  mRowHeight := Canvas.TextHeight('Wg');
  for mLine in FCode.Lines do
  begin
    Result.cx := Max(Result.cx, Canvas.TextWidth(mLine));
  end;
  Result.cx := Result.cx + CodeGutter;
  Result.cy := Result.cy + Length(FCode.Lines) * mRowHeight;
end;

procedure TAtlasTitledTip.PaintCode(ATop: Integer);
var
  mRow: TRect;
  mIndex, mRowHeight, mGutter: Integer;
begin
  if FCode.Hint <> '' then
  begin
    Canvas.Font := UIFont;
    Canvas.Font.Color := ToColor(Colors.Muted);
    Canvas.Font.Style := [fsItalic];
    mRow := Rect(Scale(cPadding), ATop, ClientWidth - Scale(cPadding), ATop + Canvas.TextHeight('Wg'));
    DrawText(Canvas.Handle, PChar(FCode.Hint), -1, mRow, DT_LEFT or DT_SINGLELINE or DT_NOPREFIX or
      DT_END_ELLIPSIS);
    Canvas.Font.Style := [];
    ATop := mRow.Bottom + Scale(cTitleGap);
  end;
  mGutter := CodeGutter;
  mRowHeight := Canvas.TextHeight('Wg');
  for mIndex := 0 to High(FCode.Lines) do
  begin
    mRow := Rect(Scale(cPadding), ATop + mIndex * mRowHeight, ClientWidth - Scale(cPadding),
      ATop + (mIndex + 1) * mRowHeight);
    if mIndex = FCode.Marked then
    begin
      Canvas.Brush.Style := bsSolid;
      Canvas.Brush.Color := ToColor(Colors.Selection);
      Canvas.FillRect(Rect(1, mRow.Top, ClientWidth - 1, mRow.Bottom));
    end;
    Canvas.Brush.Style := bsClear;
    PaintCodeRow(mIndex, mRow, mGutter);
  end;
end;

procedure TAtlasTitledTip.PaintCodeRow(AIndex: Integer; const ARow: TRect; AGutter: Integer);
var
  mNumber: TRect;
  mValue: string;
  mStyled: TAtlasStyledText;
  mX: Integer;
begin
  Canvas.Font := Font;
  Canvas.Font.Color := ToColor(Colors.Muted);
  mNumber := Rect(ARow.Left, ARow.Top, ARow.Left + AGutter - Scale(cCodeGap), ARow.Bottom);
  mValue := IntToStr(FCode.FirstLine + AIndex);
  DrawText(Canvas.Handle, PChar(mValue), Length(mValue), mNumber, DT_RIGHT or DT_VCENTER or DT_SINGLELINE or
    DT_NOPREFIX);
  mStyled := TAtlasStyledText.Create(FCode.Lines[AIndex]);
  if AIndex <= High(FTokens) then
  begin
    mStyled.Tokens := FTokens[AIndex];
  end;
  mX := ARow.Left + AGutter;
  Canvas.Font := Font;
  Canvas.Font.Color := ToColor(Colors.Text);
  mStyled.Draw(TAtlasStyledTarget.Create(Canvas, Colors, Scale(TAtlasStyledTarget.cRadius)),
    Point(0, Length(mStyled.Text)), mX, ARow, False);
end;

procedure TAtlasTitledTip.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mIndex: Integer;
begin
  inherited MouseDown(Button, Shift, X, Y);
  mIndex := LinkAt(X, Y);
  if (Button = mbLeft) and (mIndex >= 0) and Assigned(FOnLink) then
  begin
    TAtlasGuard.Run(GuardFeature,
      procedure
      begin
        FOnLink(mIndex);
      end);
  end;
end;

procedure TAtlasTitledTip.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseMove(Shift, X, Y);
  if LinkAt(X, Y) >= 0 then
  begin
    Cursor := crHandPoint;
  end
  else
  begin
    Cursor := crDefault;
  end;
end;

class function TAtlasTitledTip.TextFlags: Cardinal;
begin
  Result := DT_LEFT or DT_TOP or DT_WORDBREAK or DT_NOPREFIX or DT_EXPANDTABS;
end;

function TAtlasTitledTip.MeasureText(AWidth: Integer): TRect;
var
  mShown: string;
begin
  mShown := FText;
  if mShown = '' then
  begin
    mShown := ' ';
  end;
  Result := Rect(0, 0, AWidth, 0);
  Canvas.Font := UIFont;
  DrawText(Canvas.Handle, PChar(mShown), -1, Result, TextFlags or DT_CALCRECT);
end;

function TAtlasTitledTip.TitleArea(AClientWidth: Integer): TRect;
begin
  Canvas.Font := UIFont;
  Result := Rect(Scale(cPadding), Scale(cPadding) - Scale(2), AClientWidth - Scale(cPadding),
    Scale(cPadding) - Scale(2) + Canvas.TextHeight('Wg'));
end;

procedure TAtlasTitledTip.ShowNote(const ATitle, AText: string; const APoint: TPoint);
begin
  ShowNote(ATitle, AText, nil, APoint);
end;

procedure TAtlasTitledTip.ShowNote(const ATitle, AText: string; const ALinks: TArray<string>; const APoint: TPoint);
begin
  ShowMeasured(Measure(ATitle, AText, ALinks), APoint);
  if Length(ALinks) > 0 then
  begin
    Announce(ATitle + '. ' + AText + '. ' + string.Join(', ', ALinks));
  end
  else
  begin
    Announce(ATitle + '. ' + AText);
  end;
end;

procedure TAtlasTitledTip.ShowCode(const ATitle, AText: string; const ACode: TAtlasCodeSnippet;
  const APoint: TPoint);
var
  mSpoken: string;
begin
  ShowMeasured(Measure(ATitle, AText, ACode), APoint);
  mSpoken := ATitle;
  if AText <> '' then
  begin
    mSpoken := mSpoken + '. ' + AText;
  end;
  if ACode.Hint <> '' then
  begin
    mSpoken := mSpoken + '. ' + ACode.Hint;
  end;
  if (ACode.Marked >= 0) and (ACode.Marked <= High(ACode.Lines)) then
  begin
    mSpoken := mSpoken + '. ' + ACode.Lines[ACode.Marked].Trim;
  end;
  Announce(mSpoken);
end;

procedure TAtlasTitledTip.ShowMeasured(const ASize: TSize; const APoint: TPoint);
var
  mArea, mBounds: TRect;
  mSize: TSize;
begin
  mSize := ASize;
  mArea := WorkAreaAt(APoint);
  mSize.cx := Min(mSize.cx, mArea.Width);
  mSize.cy := Min(mSize.cy, mArea.Height);
  mBounds := TRect.Create(APoint, mSize.cx, mSize.cy);
  if mBounds.Right > mArea.Right then
  begin
    mBounds.SetLocation(Max(mArea.Left, mArea.Right - mSize.cx), mBounds.Top);
  end;
  if mBounds.Bottom > mArea.Bottom then
  begin
    mBounds.SetLocation(mBounds.Left, Max(mArea.Top, mArea.Bottom - mSize.cy));
  end;
  SetAccessible(cUiaToolTipControlType, FTitle);
  ShowAt(mBounds);
  Invalidate;
end;

function TAtlasTitledTip.Measure(const ATitle, AText: string): TSize;
begin
  Result := Measure(ATitle, AText, nil);
end;

function TAtlasTitledTip.Measure(const ATitle, AText: string; const ALinks: TArray<string>): TSize;
begin
  Result := MeasureAll(ATitle, AText, ALinks, TAtlasCodeSnippet.None);
end;

function TAtlasTitledTip.Measure(const ATitle, AText: string; const ACode: TAtlasCodeSnippet): TSize;
begin
  Result := MeasureAll(ATitle, AText, nil, ACode);
end;

function TAtlasTitledTip.MeasureAll(const ATitle, AText: string; const ALinks: TArray<string>;
  const ACode: TAtlasCodeSnippet): TSize;
var
  mBody: TRect;
  mCode: TSize;
  mTitleWidth, mWidth, mLinkWidth, mLineHeight, mMaxWidth: Integer;
  mLink: string;
begin
  FTitle := ATitle;
  FLinks := ALinks;
  FLinkRects := nil;
  FCode := ACode;
  FTokens := TAtlasSyntax.LineTokens(FCode.Lines);
  // Zeilenumbrüche der Notiz als Windows-Umbrüche, damit DrawText sie einhält.
  FText := AText.Replace(#13#10, #10).Replace(#10, #13#10);
  Canvas.Font := UIFont;
  mTitleWidth := Canvas.TextWidth(FTitle);
  mLineHeight := Canvas.TextHeight('Wg');
  if HasCode and (FText = '') then
  begin
    mBody := Rect(0, 0, 0, 0);
  end
  else
  begin
    mBody := MeasureText(Scale(cMaxWidth));
  end;
  FBodyHeight := mBody.Height;
  mWidth := Max(mTitleWidth, mBody.Width);
  Canvas.Font := UIFont;
  for mLink in FLinks do
  begin
    mLinkWidth := Canvas.TextWidth(mLink);
    if mLinkWidth > mWidth then
    begin
      mWidth := mLinkWidth;
    end;
  end;
  mMaxWidth := Scale(cMaxWidth);
  mCode := CodeSize;
  if HasCode then
  begin
    mWidth := Max(mWidth, mCode.cx);
    mMaxWidth := Scale(cMaxCodeWidth);
  end;
  Result.cx := Min(mWidth, mMaxWidth) + 2 * Scale(cPadding);
  if HasCode then
  begin
    // Wie Paint: Code ab BelowText, darunter Padding.
    Result.cy := BelowText(Result.cx) + mCode.cy + Scale(cPadding);
  end
  else
  begin
    // Wie TitleArea und BodyArea: Überschrift ab Padding - 2, Abstand cTitleGap, Text, Padding unten.
    Result.cy := TitleArea(Result.cx).Bottom + Scale(cTitleGap) + mBody.Height + Scale(cPadding);
  end;
  if Length(FLinks) > 0 then
  begin
    Inc(Result.cy, Scale(cLinksGap) + Length(FLinks) * (mLineHeight + Scale(2)));
  end;
end;

function TAtlasTitledTip.LinkAt(AX, AY: Integer): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FLinkRects) do
  begin
    if PtInRect(FLinkRects[mIndex], Point(AX, AY)) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAtlasTitledTip.BodyArea(const ASize: TSize): TRect;
begin
  Result := Rect(Scale(cPadding), TitleArea(ASize.cx).Bottom + Scale(cTitleGap), ASize.cx - Scale(cPadding),
    ASize.cy - Scale(cPadding));
end;

class procedure TAtlasTitledTip.HideShown(ATip: TAtlasTitledTip);
begin
  if (ATip <> nil) and ATip.IsShown then
  begin
    ATip.HidePopup;
  end;
end;

end.
