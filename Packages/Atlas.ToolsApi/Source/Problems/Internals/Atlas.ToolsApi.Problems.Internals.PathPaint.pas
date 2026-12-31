/// <summary>Marken des Wegs zu einem Datenflussbefund in einer Editorzeile: Linien und Nummern der Schritte.</summary>
/// <remarks>
/// Marken des Wegs zu einem Datenflussbefund (#2574) in einer Editorzeile: unter dem Bereich jedes Schritts eine
/// durchgezogene Linie in der Farbe seiner Art (der gezeigte Schritt kräftiger), hinter dem Zeilenende die Nummer
/// ①②③ mit der Beschriftung. Gezeichnet wird im DC des Editors zwischen SaveDC und RestoreDC, im Zeichner der
/// Befunde (TAtlasProblemsPainter, nach dem Fehlertext), und den Platz hinter dem Zeilenende teilt die Beschriftung
/// mit Inlay-Hints, Blockende-Beschriftungen und dem Fehlertext (TAtlasLineTail). Nur im Hauptthread.</remarks>
unit Atlas.ToolsApi.Problems.Internals.PathPaint;

interface

uses
  System.Types,
  ToolsAPI.Editor,
  Atlas.Vcl.Theme.EditorFont,
  Atlas.Plugin.Problems.PathTrace;

type
  TAtlasPathPaint = class
  private
    FFont: TAtlasEditorFont;
    /// <summary>Linien unter den Bereichen der Schritte.</summary>
    procedure PaintUnderlines(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
      const AMarks: TArray<TAtlasPathMark>; const AText: string; ATabWidth: Integer);
    /// <summary>Nummern und Beschriftungen hinter dem Zeilenende.</summary>
    procedure PaintCaption(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
      const AMarks: TArray<TAtlasPathMark>; const AText: string; ATabWidth: Integer);
  public
    /// <summary>Zeichner mit kursiver Schrift des Editors.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Marken AMarks der Zeile ARect: AText ist ihr Text im Speicher, ATabWidth die Tabulatorweite.
    /// </summary>
    procedure Paint(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
      const AMarks: TArray<TAtlasPathMark>; const AText: string; ATabWidth: Integer);
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  System.Math,
  Winapi.Windows,
  Vcl.Graphics,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Problems.Marks,
  Atlas.Plugin.Problems.Places,
  Atlas.Plugin.EditorLines.Tail,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Refresh;

const
  /// <summary>Strichstärke der Linie unter dem Bereich: gezeigter Schritt, übrige.</summary>
  cCurrentWidth = 2;
  cOtherWidth = 1;
  /// <summary>Mindestbreite der Unterstreichung in Pixeln, wenn der Bereich leer ist.</summary>
  cMinUnderline = 4;
  /// <summary>Deckkraft der Beschriftung über dem Hintergrund: gedimmt, aber lesbar.</summary>
  cStrength = 0.85;
  /// <summary>Abstand zwischen den Beschriftungen mehrerer Schritte einer Zeile (Leerzeichen).</summary>
  cSeparator = '   ';

/// <summary>Farbe des Schritts nach seiner Art: die Freigabe rot, der Zugriff gelb, die übrigen im Akzent.</summary>
function KindColor(const AColors: TAtlasColors; AKind: TAtlasProblemStepKind): TAtlasColor;
begin
  case AKind of
    TAtlasProblemStepKind.Freeing:
      Result := AColors.Error;
    TAtlasProblemStepKind.Access:
      Result := AColors.Warn;
  else
    Result := AColors.Accent;
  end;
end;

/// <summary>Unter dem Bereich von AMark: Zeichen von … bis (0-basiert) in AText, begrenzt auf den Text.</summary>
procedure MarkRange(const AMark: TAtlasPathMark; const AText: string; out AFrom, ATill: Integer);
var
  mLast: Integer;
begin
  mLast := Length(TrimRight(AText));
  AFrom := Min(Max(0, AMark.Character), mLast);
  ATill := Min(AMark.EndCharacter, mLast);
  if ATill <= AFrom then
  begin
    ATill := Min(AFrom + 1, Length(AText));
  end;
end;

/// <summary>Durchgezogene Linie von ALeft bis ARight in AY.</summary>
procedure DrawUnderline(ADC: HDC; AColor: TColor; AWidth, ALeft, ARight, AY: Integer);
var
  mPen, mOld: HGDIOBJ;
begin
  mPen := CreatePen(PS_SOLID, AWidth, ColorToRGB(AColor));
  mOld := SelectObject(ADC, mPen);
  try
    MoveToEx(ADC, ALeft, AY, nil);
    LineTo(ADC, ARight, AY);
  finally
    SelectObject(ADC, mOld);
    DeleteObject(mPen);
  end;
end;

/// <summary>Beschriftung der Marken einer Zeile: „② L freigegeben   ③ Schleife 0× durchlaufen“.</summary>
function CaptionOf(const AMarks: TArray<TAtlasPathMark>): string;
var
  mMark: TAtlasPathMark;
begin
  Result := '';
  for mMark in AMarks do
  begin
    if Result <> '' then
    begin
      Result := Result + cSeparator;
    end;
    Result := Result + TAtlasFindingPlaces.StepMark(mMark.Number) + ' ' + mMark.Message;
  end;
end;

/// <summary>Ist einer der Schritte der Zeile der gezeigte?</summary>
function HasCurrent(const AMarks: TArray<TAtlasPathMark>): Boolean;
var
  mMark: TAtlasPathMark;
begin
  for mMark in AMarks do
  begin
    if mMark.Current then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TAtlasPathPaint }

constructor TAtlasPathPaint.Create;
begin
  inherited Create;
  FFont := TAtlasEditorFont.Create([fsItalic]);
end;

destructor TAtlasPathPaint.Destroy;
begin
  FreeAndNil(FFont);
  inherited Destroy;
end;

procedure TAtlasPathPaint.PaintUnderlines(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
  const AMarks: TArray<TAtlasPathMark>; const AText: string; ATabWidth: Integer);
var
  mMark: TAtlasPathMark;
  mFrom, mTill, mWidth: Integer;
  mFirst, mLast: TRect;
  mDC: HDC;
  mSaved: Integer;
  mColors: TAtlasColors;
begin
  mColors := TAtlasIdeStyle.Colors;
  mDC := AContext.Canvas.Handle;
  mSaved := SaveDC(mDC);
  try
    TAtlasEditorCodeClip.Apply(mDC, AContext, ARect);
    for mMark in AMarks do
    begin
      MarkRange(mMark, AText, mFrom, mTill);
      mFirst := AContext.EditorState.GetCharacterPosPx(TAtlasProblemMarks.Column(AText, mFrom, ATabWidth),
        AContext.EditorLineNum);
      mLast := AContext.EditorState.GetCharacterPosPx(TAtlasProblemMarks.Column(AText, mTill, ATabWidth),
        AContext.EditorLineNum);
      mWidth := cOtherWidth;
      if mMark.Current then
      begin
        mWidth := cCurrentWidth;
      end;
      DrawUnderline(mDC, TColor(KindColor(mColors, mMark.Kind)), mWidth, mFirst.Left,
        Max(mLast.Left, mFirst.Left + Max(mFirst.Width, cMinUnderline)), ARect.Bottom - 1 - mWidth div 2);
    end;
  finally
    RestoreDC(mDC, mSaved);
  end;
end;

procedure TAtlasPathPaint.PaintCaption(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
  const AMarks: TArray<TAtlasPathMark>; const AText: string; ATabWidth: Integer);
var
  mCaption, mKey: string;
  mCell: TRect;
  mDC: HDC;
  mSaved, X, mTop: Integer;
  mSample: COLORREF;
  mFront: TAtlasColor;
  mSize: TSize;
begin
  mDC := AContext.Canvas.Handle;
  mCaption := CaptionOf(AMarks);
  // Hinter dem letzten Zeichen, hinter Inlay-Hints, Blockende-Beschriftungen und dem Fehlertext derselben Zeile.
  mCell := AContext.EditorState.GetCharacterPosPx(
    TAtlasProblemMarks.Column(AText, Length(TrimRight(AText)), ATabWidth) + 2, AContext.EditorLineNum);
  mKey := TAtlasLineTail.KeyOf(AContext.FileName, AContext.LogicalLineNum, AContext.EditorLineNum, ARect.Top);
  X := TAtlasLineTail.Start(Self, mKey, mCell.Left);
  mSample := GetPixel(mDC, ARect.Right - 2, ARect.Top + 1);
  if mSample = CLR_INVALID then
  begin
    mSample := COLORREF(ColorToRGB(AContext.Canvas.Brush.Color));
  end;
  mFront := TAtlasIdeStyle.Colors.Muted;
  if HasCurrent(AMarks) then
  begin
    mFront := TAtlasIdeStyle.Colors.Accent;
  end;
  mFront := TAtlasColorMath.Mix(mFront, TAtlasColor(mSample), cStrength);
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
end;

procedure TAtlasPathPaint.Paint(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
  const AMarks: TArray<TAtlasPathMark>; const AText: string; ATabWidth: Integer);
begin
  PaintUnderlines(ARect, AContext, AMarks, AText, ATabWidth);
  PaintCaption(ARect, AContext, AMarks, AText, ATabWidth);
end;

end.
