/// <summary>Lage der Zeichen und Wellenlinien im Eingabefeld für Abfragen (#2438).</summary>
/// <remarks>
/// Windows nennt die Lage eines Zeichens (EM_POSFROMCHAR) und das Zeichen unter
/// einem Punkt (EM_CHARFROMPOS), auch wenn das Feld waagerecht verschoben ist.
/// Hinter dem letzten Zeichen antwortet es nicht: Der rechte Rand kommt dann
/// aus der Breite dieses Zeichens. Gezeichnet wird nach dem Feld selbst, in der
/// Fehlerfarbe des Themas.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.Drawing;

interface

uses
  System.Types,
  Vcl.StdCtrls,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist;

type
  /// <summary>Rechnet zwischen Text und Fläche des Felds und zeichnet die Fehlerstellen.</summary>
  TAtlasQueryEditDrawing = class
  public
    /// <summary>Fläche der Stelle ARange im Feld AEdit; leer ohne Fenster und außerhalb des Textes.</summary>
    class function RangeRect(AEdit: TEdit; const ARange: TAtlasQueryRange): TRect; static;
    /// <summary>Linker Rand des Zeichens AIndex von AEdit; hinter dem Text der rechte des letzten, ohne Fenster 0.
    /// </summary>
    class function CaretLeft(AEdit: TEdit; AIndex: Integer): Integer; static;
    /// <summary>Zeichen (ab 0) am Punkt APoint von AEdit; -1 ohne Fenster.</summary>
    class function CharAt(AEdit: TEdit; const APoint: TPoint): Integer; static;
    /// <summary>Wellenlinien unter AErrors auf AEdit zeichnen.</summary>
    class procedure DrawErrors(AEdit: TEdit; const AErrors: TArray<TAtlasQueryRange>); static;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.Messages,
  System.Math,
  Vcl.Graphics,
  Vcl.Controls,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.Plan;

const
  /// <summary>Weite und Höhe eines Strichs der Wellenlinie bei 96 dpi.</summary>
  cWaveStep96 = 2;

/// <summary>Obere linke Ecke des Zeichens AIndex; False, wenn Windows sie nicht nennt.</summary>
function CharPoint(AEdit: TEdit; AIndex: Integer; out APoint: TPoint): Boolean;
var
  mPos: LRESULT;
begin
  APoint := Point(0, 0);
  mPos := AEdit.Perform(EM_POSFROMCHAR, WPARAM(AIndex), 0);
  Result := mPos <> -1;
  if Result then
  begin
    // LRESULT ist unter Win64 64 Bit breit: erst auf Cardinal kürzen, sonst ERangeError im Debug-Build.
    APoint := Point(SmallInt(LoWord(Cardinal(mPos))), SmallInt(HiWord(Cardinal(mPos))));
  end;
end;

/// <summary>Zeichenfläche von AEdit in seiner Schrift; der Aufrufer gibt sie frei.</summary>
function NewCanvas(AEdit: TEdit): TControlCanvas;
begin
  Result := TControlCanvas.Create;
  Result.Control := AEdit;
  Result.Font := AEdit.Font;
end;

/// <summary>Fläche der Stelle ARange, gemessen mit ACanvas.</summary>
function MeasuredRect(AEdit: TEdit; ACanvas: TCanvas; const ARange: TAtlasQueryRange): TRect;
var
  mText: string;
  mFirst, mLast: TPoint;
begin
  Result := Rect(0, 0, 0, 0);
  mText := AEdit.Text;
  if (ARange.Start < 0) or (ARange.Length < 1) or (ARange.Finish > Length(mText)) or
    not CharPoint(AEdit, ARange.Start, mFirst) or not CharPoint(AEdit, ARange.Finish - 1, mLast) then
  begin
    Exit;
  end;
  Result := Rect(mFirst.X, 0, mLast.X + ACanvas.TextWidth(mText[ARange.Finish]),
    Min(AEdit.ClientHeight, mFirst.Y + ACanvas.TextHeight(mText) + AEdit.ScaleValue(1)));
end;

{ TAtlasQueryEditDrawing }

class function TAtlasQueryEditDrawing.RangeRect(AEdit: TEdit; const ARange: TAtlasQueryRange): TRect;
var
  mCanvas: TControlCanvas;
begin
  Result := Rect(0, 0, 0, 0);
  if AEdit.HandleAllocated then
  begin
    mCanvas := NewCanvas(AEdit);
    try
      Result := MeasuredRect(AEdit, mCanvas, ARange);
    finally
      mCanvas.Free;
    end;
  end;
end;

class function TAtlasQueryEditDrawing.CaretLeft(AEdit: TEdit; AIndex: Integer): Integer;
var
  mPoint: TPoint;
begin
  Result := 0;
  if AEdit.HandleAllocated then
  begin
    if CharPoint(AEdit, AIndex, mPoint) then
    begin
      Result := mPoint.X;
    end
    else
    begin
      Result := RangeRect(AEdit, TAtlasQueryRange.Create(AIndex - 1, 1)).Right;
    end;
  end;
end;

class function TAtlasQueryEditDrawing.CharAt(AEdit: TEdit; const APoint: TPoint): Integer;
begin
  Result := -1;
  if AEdit.HandleAllocated and AEdit.ClientRect.Contains(APoint) then
  begin
    Result := LoWord(Cardinal(AEdit.Perform(EM_CHARFROMPOS, 0, MakeLParam(Word(APoint.X), Word(APoint.Y)))));
  end;
end;

class procedure TAtlasQueryEditDrawing.DrawErrors(AEdit: TEdit; const AErrors: TArray<TAtlasQueryRange>);
var
  mCanvas: TControlCanvas;
  mRange: TAtlasQueryRange;
  mRect: TRect;
begin
  if (Length(AErrors) = 0) or not AEdit.HandleAllocated then
  begin
    Exit;
  end;
  mCanvas := NewCanvas(AEdit);
  try
    mCanvas.Pen.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Error);
    mCanvas.Pen.Width := Max(1, AEdit.ScaleValue(1));
    for mRange in AErrors do
    begin
      mRect := MeasuredRect(AEdit, mCanvas, mRange);
      mCanvas.Polyline(TAtlasQueryEditPlan.WavePoints(Max(0, mRect.Left), Min(AEdit.ClientWidth, mRect.Right),
        mRect.Bottom - mCanvas.Pen.Width, AEdit.ScaleValue(cWaveStep96)));
    end;
  finally
    mCanvas.Free;
  end;
end;

end.
