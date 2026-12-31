/// <summary>Zeichenhilfen der Änderungsmarken: Balken, Dreieck, Zeilenhistorie hinter dem Zeilenende und
/// Neuzeichnen.</summary>
/// <remarks>
/// Hilfen der Änderungsmarken (#507) im Editor: Balken und Dreieck in der Rinne, Spalte hinter dem Zeilenende, alter
/// Stand einer Änderung für das Fenster, Neuzeichnen des oberen Editors und Sprung zur Zeile einer Änderung, alles ohne
/// eigenen Zustand; die Zeilenhistorie hält nur ihre Schrift. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.Paint;

interface

uses
  Winapi.Windows,
  System.Types,
  ToolsAPI.Editor,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Editor.LineChanges,
  Atlas.Vcl.Theme.EditorFont;

type
  /// <summary>Was TAtlasLineChangesPaint.PaintMarks in einer Rinnenzeile zeichnet.</summary>
  TAtlasLineMarkPaint = record
    Mark: TAtlasLineMark;
    /// <summary>Dreieck einer Löschung; AtEnd: am Dateiende unter der letzten Zeile.</summary>
    Deleted, AtEnd: Boolean;
    /// <summary>Schon im Staging-Bereich (#898): Balken gestrichelt, Dreieck nur als Umriss.</summary>
    Staged: Boolean;
    /// <summary>Breite des Balkens und Größe des Dreiecks in Pixeln (aus IAtlasLineChangesPlan).</summary>
    BarWidth, DeletedSize: Integer;
  end;

  TAtlasLineChangesPaint = class
  public const
    /// <summary>Deckkraft der Zeilenhistorie über dem Hintergrund.</summary>
    cBlameStrength = 0.55;
  public
    /// <summary>Balken ABar in der Farbe AColor.</summary>
    class procedure FillBar(ADC: HDC; const ABar: TRect; AColor: TAtlasColor); static;
    /// <summary>Dreieck nach rechts an ALeft: über der Zeile ARect, am Dateiende (AMarks.AtEnd) unter ihr; schon
    /// gestaged nur der Umriss.</summary>
    class procedure PaintDeleted(ADC: HDC; ALeft: Integer; const ARect: TRect; const AMarks: TAtlasLineMarkPaint;
      AColor: TAtlasColor); static;
    /// <summary>Marke und Dreieck aus AMarks rechts in der Rinnenzeile ARect; Farben passend zum Hintergrund
    /// ABack. Liefert die bemalte Fläche.</summary>
    class function PaintMarks(ADC: HDC; const ARect: TRect; ABack: TAtlasColor;
      const AMarks: TAtlasLineMarkPaint): TRect; static;
    /// <summary>Zeilenhistorie ACaption ab AX, senkrecht in ARect mittig, mit der Schrift AFont in gedämpfter
    /// Farbe über dem Hintergrund ABack; liefert das beschriebene Rechteck.</summary>
    class function PaintCaption(ADC: HDC; const ARect: TRect; AX: Integer; const ACaption: string; AFont: HFONT;
      ABack: TAtlasColor): TRect; static;
    /// <summary>Editorspalte (1-basiert) hinter dem letzten Zeichen von ALine (TAtlasLineChangesCaptions).</summary>
    class function EndColumn(const ALine: string; ATabWidth: Integer): Integer; static;
    /// <summary>Alter Stand einer Änderung für den Hinweis (TAtlasLineChangesCaptions).</summary>
    class function OldText(const AChange: TAtlasLineChange): string; static;
    /// <summary>Den oberen Editor neu zeichnen.</summary>
    class procedure Invalidate; static;
    /// <summary>Cursor in AFileName auf die Zeile ALine (0-basiert), begrenzt auf ALineCount Zeilen.</summary>
    class procedure GoToLine(const AFileName: string; ALine, ALineCount: Integer); static;
  end;

  /// <summary>Schreibt die Zeilenhistorie gedimmt hinter das Zeilenende, kursiv in der Schrift des Editors. Den Platz
  /// dort teilt sie mit Inlay-Hints, Blockende-Beschriftungen und Fehlertext (TAtlasLineTail).</summary>
  TAtlasBlamePaint = class
  private
    FFont: TAtlasEditorFont;
  public
    /// <summary>Legt die kursive Schrift an.</summary>
    constructor Create;
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>ACaption hinter das Zeilenende von ALineText schreiben; liefert die belegte Fläche.</summary>
    function Paint(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
      const ACaption, ALineText: string): TRect;
  end;

implementation

uses
  System.Math,
  Vcl.Graphics,
  ToolsAPI,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Captions,
  Atlas.Plugin.EditorLines.Tail,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Navigation;

const
  /// <summary>Abstand der Randanzeige hinter dem Zeilenende, in Spalten.</summary>
  cColumnGap = 3;
  /// <summary>Lücke im Balken einer gestagten Zeile, in Prozent der Zeilenhöhe.</summary>
  cStagedGapPercent = 40;
  cFullPercent = 100;

{ TAtlasLineChangesPaint }

class procedure TAtlasLineChangesPaint.FillBar(ADC: HDC; const ABar: TRect; AColor: TAtlasColor);
var
  mBrush: HGDIOBJ;
begin
  mBrush := CreateSolidBrush(ColorToRGB(TColor(AColor)));
  try
    FillRect(ADC, ABar, mBrush);
  finally
    DeleteObject(mBrush);
  end;
end;

class procedure TAtlasLineChangesPaint.PaintDeleted(ADC: HDC; ALeft: Integer; const ARect: TRect;
  const AMarks: TAtlasLineMarkPaint; AColor: TAtlasColor);
var
  mPoints: array[0..2] of TPoint;
  mTop, mSize: Integer;
  mBrush, mPen, mOldBrush, mOldPen: HGDIOBJ;
begin
  mSize := AMarks.DeletedSize;
  mTop := ARect.Top;
  if AMarks.AtEnd then
  begin
    mTop := ARect.Bottom - 2 * mSize;
  end;
  mPoints[0] := Point(ALeft, mTop);
  mPoints[1] := Point(ALeft, mTop + 2 * mSize);
  mPoints[2] := Point(ALeft + mSize, mTop + mSize);
  if AMarks.Staged then
  begin
    mBrush := GetStockObject(NULL_BRUSH);
  end
  else
  begin
    mBrush := CreateSolidBrush(ColorToRGB(TColor(AColor)));
  end;
  mPen := CreatePen(PS_SOLID, 1, ColorToRGB(TColor(AColor)));
  mOldBrush := SelectObject(ADC, mBrush);
  mOldPen := SelectObject(ADC, mPen);
  try
    Polygon(ADC, mPoints, Length(mPoints));
  finally
    SelectObject(ADC, mOldPen);
    SelectObject(ADC, mOldBrush);
    DeleteObject(mPen);
    DeleteObject(mBrush);
  end;
end;

class function TAtlasLineChangesPaint.PaintMarks(ADC: HDC; const ARect: TRect; ABack: TAtlasColor;
  const AMarks: TAtlasLineMarkPaint): TRect;
var
  mColors: TAtlasColors;
  mLeft, mSaved: Integer;
  mBar: TRect;
begin
  mColors := TAtlasColors.ForBackground(ABack);
  // Rechts in der Rinne, mit einem Pixel Abstand zum Code.
  mLeft := ARect.Right - AMarks.BarWidth - 2;
  Result := TRect.Create(mLeft, ARect.Top, mLeft + AMarks.BarWidth, ARect.Bottom);
  mBar := Result;
  if AMarks.Staged then
  begin
    // Je Zeile ein Strich mit Lücke: über mehrere Zeilen eine gestrichelte Linie.
    mBar.Bottom := mBar.Bottom - MulDiv(mBar.Height, cStagedGapPercent, cFullPercent);
  end;
  mSaved := SaveDC(ADC);
  try
    if AMarks.Mark = TAtlasLineMark.Added then
    begin
      FillBar(ADC, mBar, mColors.Add);
    end
    else if AMarks.Mark <> TAtlasLineMark.None then
    begin
      FillBar(ADC, mBar, mColors.Accent);
    end;
    if AMarks.Deleted then
    begin
      // Über der Zeile, am Dateiende unter der letzten Zeile.
      PaintDeleted(ADC, mLeft, ARect, AMarks, mColors.Error);
      Result.Right := Max(Result.Right, mLeft + AMarks.DeletedSize);
    end;
  finally
    RestoreDC(ADC, mSaved);
  end;
end;

class function TAtlasLineChangesPaint.PaintCaption(ADC: HDC; const ARect: TRect; AX: Integer;
  const ACaption: string; AFont: HFONT; ABack: TAtlasColor): TRect;
var
  mFront: TAtlasColor;
  mSize: TSize;
  mTop, mSaved: Integer;
begin
  mFront := TAtlasColorMath.Mix(TAtlasColors.ForBackground(ABack).Muted, ABack, cBlameStrength);
  mSaved := SaveDC(ADC);
  try
    SelectObject(ADC, AFont);
    SetTextColor(ADC, COLORREF(ColorToRGB(TColor(mFront))));
    SetBkMode(ADC, TRANSPARENT);
    GetTextExtentPoint32W(ADC, PChar(ACaption), Length(ACaption), mSize);
    mTop := ARect.Top + Max(0, (ARect.Bottom - ARect.Top - mSize.cy) div 2);
    TextOutW(ADC, AX, mTop, PChar(ACaption), Length(ACaption));
  finally
    RestoreDC(ADC, mSaved);
  end;
  Result := TRect.Create(AX, mTop, AX + mSize.cx, mTop + mSize.cy);
end;

class function TAtlasLineChangesPaint.EndColumn(const ALine: string; ATabWidth: Integer): Integer;
begin
  Result := TAtlasLineChangesCaptions.EndColumn(ALine, ATabWidth);
end;

class function TAtlasLineChangesPaint.OldText(const AChange: TAtlasLineChange): string;
begin
  Result := TAtlasLineChangesCaptions.OldText(AChange);
end;

class procedure TAtlasLineChangesPaint.Invalidate;
begin
  TAtlasIdeEditorRefresh.RepaintTop;
end;

class procedure TAtlasLineChangesPaint.GoToLine(const AFileName: string; ALine, ALineCount: Integer);
begin
  TAtlasIdeNavigation.GoToLocation(AFileName, Min(ALine, Max(0, ALineCount - 1)), 0);
end;

{ TAtlasBlamePaint }

constructor TAtlasBlamePaint.Create;
begin
  inherited Create;
  FFont := TAtlasEditorFont.Create([fsItalic]);
end;

destructor TAtlasBlamePaint.Destroy;
begin
  FFont.Free;
  inherited Destroy;
end;

function TAtlasBlamePaint.Paint(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
  const ACaption, ALineText: string): TRect;
var
  mCell: TRect;
  mKey: string;
  mX: Integer;
  mClip: TAtlasEditorCodeClip;
begin
  mCell := AContext.EditorState.GetCharacterPosPx(
    TAtlasLineChangesPaint.EndColumn(ALineText, TAtlasEditorBuffer.TabWidth(AContext.EditView.Buffer)) + cColumnGap,
    AContext.EditorLineNum);
  mKey := TAtlasLineTail.KeyOf(AContext.FileName, AContext.LogicalLineNum, AContext.EditorLineNum, ARect.Top);
  mX := TAtlasLineTail.Start(Self, mKey, mCell.Left);
  FFont.Follow(AContext.Canvas.Font);
  // Nach waagrechtem Bildlauf nicht über Zeilennummern und Rinnenspalten.
  mClip := TAtlasEditorCodeClip.Enter(AContext, ARect);
  try
    // Hintergrund des Editor-Farbschemas am rechten Rand (dort steht nichts).
    Result := TAtlasLineChangesPaint.PaintCaption(AContext.Canvas.Handle, ARect, mX, ACaption, FFont.Font.Handle,
      TAtlasIdeStyle.SampleBack(AContext.Canvas, ARect.Right - 2, ARect.Top + 1));
  finally
    mClip.Leave;
  end;
  TAtlasLineTail.Finish(Self, mKey, Result.Right);
end;

end.
