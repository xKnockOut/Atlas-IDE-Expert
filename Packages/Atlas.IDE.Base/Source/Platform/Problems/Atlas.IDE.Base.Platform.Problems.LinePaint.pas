/// <summary>Zeichnen einer Editorzeile: Wellenlinien unter Problemen und Fehlertext am Zeilenende.</summary>
/// <remarks>
/// Zeichnen einer Editorzeile für TAtlasProblemsPainter (#398): Wellenlinien, Punkte und Durchstreichungen unter
/// den Problemen (PaintMarks) und der Fehlertext am Zeilenende (#509, PaintInline), direkt im DC zwischen SaveDC und
/// RestoreDC. Jede gezeichnete Marke meldet sich zum Ausblenden am Element (#628, Elements); was in .atlas
/// ausgeblendet ist, zeichnet sie nicht. Den Platz hinter dem Zeilenende teilt der Fehlertext mit Inlay-Hints und
/// Blockende-Beschriftungen (TAtlasLineTail). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.Platform.Problems.LinePaint;

interface

uses
  System.Types,
  ToolsAPI.Editor,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Editor.Contract,
  Atlas.Vcl.Theme.EditorFont;

type
  /// <summary>Element AElement an AAnchor in AFileName per .atlas ausgeblendet (#628)?</summary>
  TAtlasProblemsElementHidden = reference to function(AElement: TAtlasDrawnElement;
    const AFileName, AAnchor: string): Boolean;
  /// <summary>Gezeichnetes Element melden, damit es sich ausblenden lässt (#628).</summary>
  TAtlasProblemsElementPainted = reference to procedure(const ATarget: TAtlasHideTarget; const ARect: TRect;
    ATopRow, ALineHeight: Integer);

  /// <summary>Ausblenden am Element (#628); setzt die Shell. Ohne gilt nichts als ausgeblendet.</summary>
  TAtlasProblemsElementHooks = record
    Hidden: TAtlasProblemsElementHidden;
    Painted: TAtlasProblemsElementPainted;
  end;

  /// <summary>Marken und Fehlertext einer Editorzeile.</summary>
  TAtlasProblemLinePaint = class
  private
    // Fehlertext am Zeilenende (#509).
    FFont: TAtlasEditorFont;
  public
    /// <summary>Zeichner mit kursiver Schrift des Editors.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Element AElement an AAnchor in AFileName per .atlas ausgeblendet (#628); False ohne Dienst.
    /// </summary>
    class function Hidden(AElement: TAtlasDrawnElement; const AFileName, AAnchor: string): Boolean; static;
    /// <summary>Gezeichnetes Element melden (#628); ohne Dienst nichts.</summary>
    class procedure Painted(const ATarget: TAtlasHideTarget; const ARect: TRect; ATopRow, ALineHeight: Integer);
      static;
    /// <summary>Wellen, Punkte und Durchstreichungen der Probleme AProblems.</summary>
    class procedure PaintMarks(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
      const AProblems: TArray<TAtlasProblem>; ALine: Integer; const AText: string; ATabWidth: Integer); static;
    /// <summary>Text der schwersten Diagnose, die in der Zeile beginnt, hinter dem letzten Zeichen.</summary>
    procedure PaintInline(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
      const AProblems: TArray<TAtlasProblem>; ALine: Integer; const AText: string; ATabWidth: Integer);
  public class var
    /// <summary>Ausblenden am Element (#628); setzt die Shell ab der Unit-Initialisierung.</summary>
    Elements: TAtlasProblemsElementHooks;
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  System.Math,
  Winapi.Windows,
  Vcl.Graphics,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Problems.Colors,
  Atlas.ToolsApi.Theme.Style,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Problems.Switches,
  Atlas.Plugin.EditorLines.Tail,
  Atlas.Plugin.Problems.InlineHints,
  Atlas.Plugin.Problems.Marks,
  Atlas.IDE.Base.Platform.Problems.Texts,
  Atlas.Plugin.Editor.Hide,
  Atlas.ToolsApi.Editor.Refresh;

{ TAtlasProblemLinePaint }

constructor TAtlasProblemLinePaint.Create;
begin
  inherited Create;
  FFont := TAtlasEditorFont.Create([fsItalic]);
end;

destructor TAtlasProblemLinePaint.Destroy;
begin
  FreeAndNil(FFont);
  inherited Destroy;
end;

class function TAtlasProblemLinePaint.Hidden(AElement: TAtlasDrawnElement; const AFileName, AAnchor: string): Boolean;
begin
  Result := Assigned(Elements.Hidden) and
    Elements.Hidden(AElement, AFileName, AAnchor);
end;

class procedure TAtlasProblemLinePaint.Painted(const ATarget: TAtlasHideTarget; const ARect: TRect;
  ATopRow, ALineHeight: Integer);
begin
  if Assigned(Elements.Painted) then
  begin
    Elements.Painted(ATarget, ARect, ATopRow, ALineHeight);
  end;
end;

/// <summary>Farbe des Fehlertexts zu AFound, gedimmt zum Hintergrund des Editors in der Zeile ARect.</summary>
function CaptionColor(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
  const AFound: TAtlasInlineDiagnostic): TAtlasColor;
const
  // Deckkraft der Farbe über dem Hintergrund: gedimmt, aber lesbar.
  cStrength = 0.7;
var
  mSample: COLORREF;
begin
  // Hintergrund des Editor-Farbschemas am rechten Rand (dort steht nichts), nicht das IDE-Thema.
  mSample := GetPixel(AContext.Canvas.Handle, ARect.Right - 2, ARect.Top + 1);
  if mSample = CLR_INVALID then
  begin
    mSample := COLORREF(ColorToRGB(AContext.Canvas.Brush.Color));
  end;
  Result := ProblemColor(TAtlasIdeStyle.Colors, AFound.Problem);
  if TAtlasInlineDiagnostics.IsShortTest(AFound.Problem) then
  begin
    // „erwartet 4, erhalten 3“ hinter der Assert-Zeile grau wie Inlay-Hinweise (#1771).
    Result := TAtlasIdeStyle.Colors.Muted;
  end;
  Result := TAtlasColorMath.Mix(Result, TAtlasColor(mSample), cStrength);
end;

procedure TAtlasProblemLinePaint.PaintInline(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
  const AProblems: TArray<TAtlasProblem>; ALine: Integer; const AText: string; ATabWidth: Integer);
var
  mMode: TAtlasInlineDiagnosticsMode;
  mFound: TAtlasInlineDiagnostic;
  mCaption, mKey: string;
  mCell: TRect;
  mDC: HDC;
  mSaved, X, mTop, mRelated: Integer;
  mFront: TAtlasColor;
  mSize: TSize;
begin
  mMode := TAtlasProblemSwitches.InlineDiagnostics(TAtlasSettings.CurrentRef^);
  if (mMode = TAtlasInlineDiagnosticsMode.Off) or
    not TAtlasInlineDiagnostics.Pick(AProblems, ALine, mMode, mFound) then
  begin
    Exit;
  end;
  mCaption := TAtlasInlineDiagnostics.Caption(mFound);
  // Genau eine weitere Stelle in derselben Datei (#2569): „→ Zeile n“ dahinter.
  mRelated := TAtlasInlineDiagnostics.RelatedLine(mFound.Problem, AContext.FileName);
  if (mCaption <> '') and (mRelated > 0) then
  begin
    mCaption := TAtlasInlineDiagnostics.Caption(mFound,
      TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.ProblemsRelatedLine, [mRelated]));
  end;
  // In .atlas ausgeblendet (#628): an dieser Codezeile oder in der Datei.
  if (mCaption = '') or Hidden(TAtlasDrawnElement.InlineDiagnostics, AContext.FileName, AText) then
  begin
    Exit;
  end;
  // Zwei Zeichen hinter dem letzten Zeichen, hinter Inlay-Hints und Beschriftungen derselben Zeile.
  mCell := AContext.EditorState.GetCharacterPosPx(
    TAtlasProblemMarks.Column(AText, Length(TrimRight(AText)), ATabWidth) + 2,
    AContext.EditorLineNum);
  mKey := TAtlasLineTail.KeyOf(AContext.FileName, AContext.LogicalLineNum, AContext.EditorLineNum, ARect.Top);
  X := TAtlasLineTail.Start(Self, mKey, mCell.Left);
  mDC := AContext.Canvas.Handle;
  mFront := CaptionColor(ARect, AContext, mFound);
  FFont.Follow(AContext.Canvas.Font);
  mSaved := SaveDC(mDC);
  try
    SelectObject(mDC, FFont.Font.Handle);
    SetTextColor(mDC, COLORREF(ColorToRGB(TColor(mFront))));
    SetBkMode(mDC, TRANSPARENT);
    GetTextExtentPoint32W(mDC, PChar(mCaption), Length(mCaption), mSize);
    mTop := ARect.Top + Max(0, (ARect.Bottom - ARect.Top - mSize.cy) div 2);
    // Nach waagrechtem Bildlauf nicht über Zeilennummern und Rinnenspalten.
    if TAtlasEditorCodeClip.Apply(mDC, AContext, ARect) then
    begin
      TextOutW(mDC, X, mTop, PChar(mCaption), Length(mCaption));
    end;
  finally
    RestoreDC(mDC, mSaved);
  end;
  TAtlasLineTail.Finish(Self, mKey, X + mSize.cx);
  Painted(
    TAtlasHideTarget.Create(TAtlasDrawnElement.InlineDiagnostics, AContext.FileName, AContext.LogicalLineNum - 1,
    AText), TRect.Create(X, mTop, X + mSize.cx, mTop + mSize.cy), AContext.EditView.TopRow, ARect.Height);
end;

const
  /// <summary>Punkte der Hinweislinie: Länge und Abstand in Pixeln.</summary>
  cDotLength = 2;
  cDotStep = 4;
  /// <summary>Mindestbreite einer Markierung in Pixeln.</summary>
  cMinMarkWidth = 4;

/// <summary>Gepunktete Linie (Hinweis).</summary>
procedure DrawDots(ADC: HDC; ALeft, ARight, AY: Integer);
var
  mX: Integer;
begin
  mX := ALeft;
  while mX < ARight do
  begin
    MoveToEx(ADC, mX, AY, nil);
    LineTo(ADC, mX + cDotLength, AY);
    Inc(mX, cDotStep);
  end;
end;

/// <summary>Welle: je 2 Pixel auf und ab.</summary>
procedure DrawWave(ADC: HDC; ALeft, ARight, AY: Integer);
var
  mX: Integer;
  mUp: Boolean;
begin
  mX := ALeft;
  mUp := False;
  MoveToEx(ADC, mX, AY, nil);
  while mX < ARight do
  begin
    Inc(mX, 2);
    mUp := not mUp;
    if mUp then
    begin
      LineTo(ADC, mX, AY - 2);
    end
    else
    begin
      LineTo(ADC, mX, AY);
    end;
  end;
end;

/// <summary>Markierung des Problems zwischen ALeft und ARight in der Zeile ARect.</summary>
procedure DrawMark(ADC: HDC; AColor: TColor; const AProblem: TAtlasProblem; ALeft, ARight: Integer;
  const ARect: TRect);
var
  mPen, mOld: HGDIOBJ;
begin
  mPen := CreatePen(PS_SOLID, 1, ColorToRGB(AColor));
  mOld := SelectObject(ADC, mPen);
  try
    if AProblem.Deprecated then
    begin
      // Veraltetes Symbol (#38): durchgestrichen.
      MoveToEx(ADC, ALeft, ARect.Top + ARect.Height div 2, nil);
      LineTo(ADC, ARight, ARect.Top + ARect.Height div 2);
    end
    else if AProblem.Severity = TAtlasProblemSeverity.Hint then
    begin
      DrawDots(ADC, ALeft, ARight, ARect.Bottom - 2);
    end
    else
    begin
      DrawWave(ADC, ALeft, ARight, ARect.Bottom - 2);
    end;
  finally
    SelectObject(ADC, mOld);
    DeleteObject(mPen);
  end;
end;

class procedure TAtlasProblemLinePaint.PaintMarks(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
  const AProblems: TArray<TAtlasProblem>; ALine: Integer; const AText: string; ATabWidth: Integer);
var
  mProblem: TAtlasProblem;
  mLine, mFrom, mTill, mLeft, mRight: Integer;
  mColors: TAtlasColors;
  mFirst, mLast: TRect;
  mDC: HDC;
  mSaved: Integer;
begin
  mLine := AContext.LogicalLineNum - 1;
  mColors := TAtlasIdeStyle.Colors;
  mDC := AContext.Canvas.Handle;
  mSaved := SaveDC(mDC);
  try
    TAtlasEditorCodeClip.Apply(mDC, AContext, ARect);
    for mProblem in AProblems do
    begin
      TAtlasProblemMarks.CharRange(mProblem, ALine, AText, mFrom, mTill);
      mFirst := AContext.EditorState.GetCharacterPosPx(TAtlasProblemMarks.Column(AText, mFrom, ATabWidth),
        AContext.EditorLineNum);
      mLast := AContext.EditorState.GetCharacterPosPx(TAtlasProblemMarks.Column(AText, mTill, ATabWidth),
        AContext.EditorLineNum);
      mLeft := mFirst.Left;
      mRight := Max(mLast.Left, mLeft + Max(cMinMarkWidth, mFirst.Width));
      DrawMark(mDC, TColor(ProblemColor(mColors, mProblem)), mProblem, mLeft, mRight, ARect);
      Painted(TAtlasHideTarget.ForProblem(AContext.FileName, mProblem, mLine, AText),
        TRect.Create(mLeft, ARect.Top, mRight, ARect.Bottom), AContext.EditView.TopRow, ARect.Height);
    end;
  finally
    RestoreDC(mDC, mSaved);
  end;
end;

end.
