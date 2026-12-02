unit Atlas.IDE.VersionControl.LineChanges.Hosting.Paint;

// Hilfen der Änderungsmarken (#507) im Editor ohne eigenen Zustand: Balken
// und Dreieck in der Rinne, Spalte hinter dem Zeilenende, alter Stand einer
// Änderung für das Fenster, Neuzeichnen des oberen Editors und Sprung zur
// Zeile einer Änderung. Nur im Hauptthread.

interface

uses
  Winapi.Windows,
  System.Types,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Editor.LineChanges;

type
  /// <summary>Was TAtlasLineChangesPaint.PaintMarks in einer Rinnenzeile zeichnet.</summary>
  TAtlasLineMarkPaint = record
    Mark: TAtlasLineMark;
    /// <summary>Dreieck einer Löschung; AtEnd: am Dateiende unter der letzten Zeile.</summary>
    Deleted, AtEnd: Boolean;
    /// <summary>Breite des Balkens und Größe des Dreiecks in Pixeln (aus IAtlasLineChangesPlan).</summary>
    BarWidth, DeletedSize: Integer;
  end;

  TAtlasLineChangesPaint = class
  public const
    /// <summary>Höchstens so viele alte Zeilen im Fenster.</summary>
    cMaxOldLines = 15;
    /// <summary>Deckkraft der Zeilenhistorie über dem Hintergrund.</summary>
    cBlameStrength = 0.55;
  public
    /// <summary>Balken ABar in der Farbe AColor.</summary>
    class procedure FillBar(ADC: HDC; const ABar: TRect; AColor: TAtlasColor); static;
    /// <summary>Dreieck nach rechts an ALeft: über der Zeile ARect, mit AAtEnd (Dateiende) unter ihr.</summary>
    class procedure PaintDeleted(ADC: HDC; ALeft, ASize: Integer; const ARect: TRect; AAtEnd: Boolean;
      AColor: TAtlasColor); static;
    /// <summary>Marke und Dreieck aus AMarks rechts in der Rinnenzeile ARect; Farben passend zum Hintergrund
    /// ABack. Liefert die bemalte Fläche.</summary>
    class function PaintMarks(ADC: HDC; const ARect: TRect; ABack: TAtlasColor;
      const AMarks: TAtlasLineMarkPaint): TRect; static;
    /// <summary>Zeilenhistorie ACaption ab AX, senkrecht in ARect mittig, mit der Schrift AFont in gedämpfter
    /// Farbe über dem Hintergrund ABack; liefert das beschriebene Rechteck.</summary>
    class function PaintCaption(ADC: HDC; const ARect: TRect; AX: Integer; const ACaption: string; AFont: HFONT;
      ABack: TAtlasColor): TRect; static;
    /// <summary>Editorspalte (1-basiert) hinter dem letzten Zeichen von ALine; Tabs aufgelöst.</summary>
    class function EndColumn(const ALine: string; ATabWidth: Integer): Integer; static;
    /// <summary>Alter Stand einer Änderung, höchstens cMaxOldLines Zeilen; leere Zeilen bleiben sichtbar.</summary>
    class function OldText(const AChange: TAtlasLineChange): string; static;
    /// <summary>Den oberen Editor neu zeichnen.</summary>
    class procedure Invalidate; static;
    /// <summary>Cursor in AFileName auf die Zeile ALine (0-basiert), begrenzt auf ALineCount Zeilen.</summary>
    class procedure GoToLine(const AFileName: string; ALine, ALineCount: Integer); static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Vcl.Graphics,
  ToolsAPI,
  ToolsAPI.Editor,
  Atlas.Text.Columns,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Texts,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.ToolsApi.Editor.Navigation;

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

class procedure TAtlasLineChangesPaint.PaintDeleted(ADC: HDC; ALeft, ASize: Integer; const ARect: TRect;
  AAtEnd: Boolean; AColor: TAtlasColor);
var
  mPoints: array[0..2] of TPoint;
  mBrush, mPen, mOldBrush, mOldPen: HGDIOBJ;
begin
  if AAtEnd then
  begin
    mPoints[0] := Point(ALeft, ARect.Bottom - 2 * ASize);
    mPoints[1] := Point(ALeft, ARect.Bottom);
    mPoints[2] := Point(ALeft + ASize, ARect.Bottom - ASize);
  end
  else
  begin
    mPoints[0] := Point(ALeft, ARect.Top);
    mPoints[1] := Point(ALeft, ARect.Top + 2 * ASize);
    mPoints[2] := Point(ALeft + ASize, ARect.Top + ASize);
  end;
  mBrush := CreateSolidBrush(ColorToRGB(TColor(AColor)));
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
begin
  mColors := TAtlasColors.ForBackground(ABack);
  // Rechts in der Rinne, mit einem Pixel Abstand zum Code.
  mLeft := ARect.Right - AMarks.BarWidth - 2;
  Result := TRect.Create(mLeft, ARect.Top, mLeft + AMarks.BarWidth, ARect.Bottom);
  mSaved := SaveDC(ADC);
  try
    if AMarks.Mark = TAtlasLineMark.Added then
    begin
      FillBar(ADC, Result, mColors.Add);
    end
    else if AMarks.Mark <> TAtlasLineMark.None then
    begin
      FillBar(ADC, Result, mColors.Accent);
    end;
    if AMarks.Deleted then
    begin
      // Über der Zeile, am Dateiende unter der letzten Zeile.
      PaintDeleted(ADC, mLeft, AMarks.DeletedSize, ARect, AMarks.AtEnd, mColors.Error);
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
  Result := Length(TTextColumns.DisplayLine(TrimRight(ALine), ATabWidth)) + 1;
end;

class function TAtlasLineChangesPaint.OldText(const AChange: TAtlasLineChange): string;
var
  mIndex, mShown: Integer;
begin
  if AChange.Kind = TAtlasLineChangeKind.Added then
  begin
    Exit(TAtlasStrings.Text(TAtlasTextId.ChangeAddedTitle));
  end;
  mShown := Min(Length(AChange.OldLines), cMaxOldLines);
  Result := '';
  for mIndex := 0 to mShown - 1 do
  begin
    if mIndex > 0 then
    begin
      Result := Result + sLineBreak;
    end;
    Result := Result + AChange.OldLines[mIndex];
    if AChange.OldLines[mIndex] = '' then
    begin
      Result := Result + ' ';
    end;
  end;
  if Length(AChange.OldLines) > mShown then
  begin
    Result := Result + sLineBreak + TAtlasVcsLineChangesTexts.Fmt(TAtlasVcsLineChangesTextId.ChangeMoreLines,
      [Length(AChange.OldLines) - mShown]);
  end;
end;

class procedure TAtlasLineChangesPaint.Invalidate;
begin
  TAtlasIdeEditorRefresh.RepaintTop;
end;

class procedure TAtlasLineChangesPaint.GoToLine(const AFileName: string; ALine, ALineCount: Integer);
begin
  TAtlasIdeNavigation.GoToLocation(AFileName, Min(ALine, Max(0, ALineCount - 1)), 0);
end;

end.
