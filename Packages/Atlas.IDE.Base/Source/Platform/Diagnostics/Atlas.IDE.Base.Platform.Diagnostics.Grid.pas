/// <summary>Gezeichnete Tabelle der Reiter im Diagnose-Fenster mit Warn- und Fehlerfarben und Anteilsbalken.</summary>
/// <remarks>
/// Gezeichnete Tabelle der Reiter im Diagnose-Fenster (Hauptthread, Server,
/// Hintergrund, Hänger), reine VCL: Kopfzeile, Zeilen mit Warn- und
/// Fehlerfarbe je Zelle, auf Wunsch ein Anteilsbalken in der letzten Spalte und
/// eine gewählte Zeile (Klick, Rechtsklick, Doppelklick). Eine Spalte, sonst
/// die erste, nimmt die übrige Breite, die anderen haben feste Breiten (bei
/// 96 dpi); ist das Fenster dafür zu schmal, werden sie anteilig schmaler
/// (TAtlasGridLayout). Die Zeichenfläche ist so hoch wie alle Zeilen und liegt
/// in einem Rollbereich; so braucht nichts davon ein Fenster, bevor es gezeigt
/// wird. Gezeichnet werden nur die Zeilen im neu zu zeichnenden Ausschnitt.
/// Das Mausrad rollt sie (TAtlasBoxWheel); die VCL gibt es nur dem
/// Steuerelement mit dem Fokus, deshalb nimmt ihn die Tabelle mit einem Klick.
/// Mit der Tastatur bedienbar ist die Ableitung TAtlasKeyGrid.</remarks>
unit Atlas.IDE.Base.Platform.Diagnostics.Grid;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.ExtCtrls,
  Atlas.Plugin.Style.Palette;

type
{$SCOPEDENUMS ON}
  TAtlasGridMark = (None, Warn, Bad);
{$SCOPEDENUMS OFF}

  TAtlasGridColumn = record
    Caption: string;
    /// <summary>Breite bei 96 dpi; die Restspalte (SetColumns) nimmt, was übrig bleibt.</summary>
    Width: Integer;
    Right: Boolean;
    /// <summary>Spalte mit Überschrift ACaption, Breite AWidth und rechtsbündig bei ARight.</summary>
    class function Make(const ACaption: string; AWidth: Integer; ARight: Boolean): TAtlasGridColumn; static;
  end;

  TAtlasGridRow = record
    Cells: TArray<string>;
    /// <summary>Je Zelle; fehlende Einträge gelten als None.</summary>
    Marks: TArray<TAtlasGridMark>;
    /// <summary>Anteil 0 bis 1 als Balken vor dem Text der letzten Spalte; kleiner 0 ohne Balken.</summary>
    Bar: Double;
    /// <summary>Markierung der Zelle in Spalte AColumn; ohne Angabe keine.</summary>
    function Mark(AColumn: Integer): TAtlasGridMark;
  end;

  /// <summary>Klick auf die Überschrift der Spalte AColumn.</summary>
  TAtlasGridHeaderEvent = procedure(Sender: TObject; AColumn: Integer) of object;

  /// <summary>Verteilung der Breite einer Tabelle (96 dpi).</summary>
  TAtlasGridFill = record
    /// <summary>Spalte, die den Rest der Breite nimmt.</summary>
    Column: Integer;
    /// <summary>Mindestbreite dieser Spalte.</summary>
    Least: Integer;
    /// <summary>Mindestbreite der übrigen Spalten.</summary>
    FixedLeast: Integer;
  end;

  /// <summary>Mausrad einer Rollfläche; die VCL rollt eine TScrollBox nicht selbst.</summary>
  TAtlasBoxWheel = record
  private
    FRest: Integer;
  public
    /// <summary>Rollt ABox senkrecht um ADelta (DoMouseWheel) mit Zeilen der Höhe ALineHeight. False am Ende und ohne
    /// Fenster: Dann ist die Fläche darum an der Reihe.</summary>
    function Scroll(ABox: TScrollBox; ADelta, ALineHeight: Integer): Boolean;
    /// <summary>Rollt ABox an den Anfang; ohne Fenster steht sie dort schon.</summary>
    class procedure ToTop(ABox: TScrollBox); static;
  end;

  TAtlasDiagnosticGrid = class(TScrollBox)
  private
    FBox: TPaintBox;
    FColumns: TArray<TAtlasGridColumn>;
    /// <summary>Spalte, die den Rest der Breite nimmt, und die Mindestbreiten (96 dpi) dieser und der übrigen.
    /// </summary>
    FFill: TAtlasGridFill;
    FRows: TArray<TAtlasGridRow>;
    FColors: TAtlasColors;
    FSelected: Integer;
    FEmptyText: string;
    FOnSelect: TNotifyEvent;
    FOnOpen: TNotifyEvent;
    FOnHeader: TAtlasGridHeaderEvent;
    /// <summary>Der letzte Klick traf die Kopfzeile: Ein Doppelklick dort öffnet keine Zeile.</summary>
    FHeaderDown: Boolean;
    FWheel: TAtlasBoxWheel;
    /// <summary>Zeichnet Kopfzeile und Zeilen.</summary>
    procedure BoxPaint(Sender: TObject);
    /// <summary>Mausklick: nimmt den Fokus, wählt die Zeile unter der Maus bzw. meldet die Spalte der Kopfzeile
    /// (OnHeader).</summary>
    procedure BoxMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    /// <summary>Doppelklick: öffnet die gewählte Zeile über OnOpen.</summary>
    procedure BoxDblClick(Sender: TObject);
    /// <summary>Zeichnet die Zelle AText in ARect in der Farbe zu AMark, rechtsbündig bei ARight, gedämpft bei
    /// AMuted.</summary>
    procedure PaintCell(ACanvas: TCanvas; const ARect: TRect; const AText: string; AMark: TAtlasGridMark;
      ARight, AMuted: Boolean);
  protected
    /// <summary>Setzt die Größe der Fläche nach neuen Zeilen oder Spalten: so hoch wie Kopfzeile und Zeilen, ohne
    /// Zeilen eine Zeile für den leeren Text; die Breite folgt der Tabelle.</summary>
    procedure ArrangeBox; virtual;
    /// <summary>Rollt die Zeilen; am Ende bekommt die Fläche darum das Rad.</summary>
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
    /// <summary>Zeichnet die Zeile ARow ab ATop, hervorgehoben bei ASelected.</summary>
    procedure PaintRow(ACanvas: TCanvas; const ARow: TAtlasGridRow; ATop: Integer; ASelected: Boolean); virtual;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Setzt die Spalten und zeichnet neu; die erste nimmt den Rest der Breite.</summary>
    procedure SetColumns(const AColumns: TArray<TAtlasGridColumn>); overload;
    /// <summary>Wie oben; AFill nimmt den Rest, mindestens AFillMin, die übrigen werden bei Platzmangel höchstens bis
    /// AFixedMin schmaler (96 dpi).</summary>
    procedure SetColumns(const AColumns: TArray<TAtlasGridColumn>; AFill, AFillMin, AFixedMin: Integer); overload;
    /// <summary>Neue Zeilen; die Wahl bleibt auf derselben Nummer, wenn es sie noch gibt.</summary>
    procedure SetRows(const ARows: TArray<TAtlasGridRow>);
    /// <summary>Setzt die Farben und zeichnet neu.</summary>
    procedure SetColors(const AColors: TAtlasColors);
    /// <summary>Zeile wählen (-1 = keine) und OnSelect melden.</summary>
    procedure SelectRow(AIndex: Integer);
    /// <summary>Wählt die Zeile AIndex und rollt sie ins Bild.</summary>
    procedure RevealRow(AIndex: Integer);
    /// <summary>Höhe einer Zeile.</summary>
    function RowHeight: Integer;
    /// <summary>Zeile an der Höhe AY der Zeichenfläche; -1 auf der Kopfzeile oder darunter.</summary>
    function RowAt(AY: Integer): Integer;
    /// <summary>Linke und rechte Kante der Spalte AIndex bei der Breite AWidth.</summary>
    function ColumnSpan(AIndex, AWidth: Integer): TPoint;
    /// <summary>Kleinste Breite, in der alle Spalten ihre Mindestbreite haben.</summary>
    function LeastWidth: Integer;
    /// <summary>Text der Zeile AIndex, Zellen mit Tabulator getrennt (Zeile kopieren).</summary>
    function RowText(AIndex: Integer): string;
    /// <summary>Fläche, auf der die Tabelle gezeichnet wird.</summary>
    property Box: TPaintBox read FBox;
    /// <summary>Gezeigte Zeilen.</summary>
    property Rows: TArray<TAtlasGridRow> read FRows;
    /// <summary>Spalten der Tabelle.</summary>
    property Columns: TArray<TAtlasGridColumn> read FColumns;
    /// <summary>Index der gewählten Zeile; -1 ohne.</summary>
    property Selected: Integer read FSelected;
    /// <summary>Farben der Tabelle.</summary>
    property Colors: TAtlasColors read FColors;
    /// <summary>Text ohne Zeilen.</summary>
    property EmptyText: string read FEmptyText write FEmptyText;
    /// <summary>Eine Zeile wurde gewählt.</summary>
    property OnSelect: TNotifyEvent read FOnSelect write FOnSelect;
    /// <summary>Doppelklick auf eine Zeile.</summary>
    property OnOpen: TNotifyEvent read FOnOpen write FOnOpen;
    /// <summary>Linksklick auf eine Spaltenüberschrift (Sortieren).</summary>
    property OnHeader: TAtlasGridHeaderEvent read FOnHeader write FOnHeader;
  end;

implementation

uses
  Atlas.Vcl.Controls.Helpers,
  Atlas.Vcl.Controls.PaintSurface,
  Atlas.Plugin.Diagnostics.GridLayout,
  Atlas.Plugin.Style.Color,
  Winapi.Windows,
  System.Math;

const
  cTextFlags = DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or DT_END_ELLIPSIS;
  cFirstMinWidth = 160;
  cFixedMinWidth = 40;
  // Bei 96 dpi: Zeilenhöhe, Innenabstand der Zellen, Abstand des Anteilsbalkens oben und unten, volle Balkenlänge.
  cRowHeight = 20;
  cCellPadding = 4;
  cBarInset = 6;
  cBarLength = 40;

function ToColor(AColor: TAtlasColor): TColor;
begin
  Result := TColor(AColor);
end;

/// <summary>Breiten der Spalten AColumns in Pixeln bei APpi.</summary>
function ScaledWidths(const AColumns: TArray<TAtlasGridColumn>; APpi: Integer): TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AColumns));
  for mIndex := 0 to High(AColumns) do
  begin
    Result[mIndex] := MulDiv(AColumns[mIndex].Width, APpi, 96);
  end;
end;

/// <summary>AValue in 96 dpi als Gerätepixel von AControl.</summary>
function ToDevice(AControl: TControl; AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, AControl.CurrentPPI, 96);
end;

/// <summary>Linke und rechte Kanten der Spalten AColumns mit der Verteilung AFill bei APpi und der Breite AWidth.
/// </summary>
function SpansOf(const AColumns: TArray<TAtlasGridColumn>; const AFill: TAtlasGridFill;
  APpi, AWidth: Integer): TArray<TPoint>;
begin
  Result := TAtlasGridLayout.Spans(ScaledWidths(AColumns, APpi), AWidth, AFill.Column, MulDiv(AFill.Least, APpi, 96),
    MulDiv(AFill.FixedLeast, APpi, 96));
end;

{ TAtlasGridColumn }

class function TAtlasGridColumn.Make(const ACaption: string; AWidth: Integer; ARight: Boolean): TAtlasGridColumn;
begin
  Result.Caption := ACaption;
  Result.Width := AWidth;
  Result.Right := ARight;
end;

{ TAtlasGridRow }

function TAtlasGridRow.Mark(AColumn: Integer): TAtlasGridMark;
begin
  Result := TAtlasGridMark.None;
  if (AColumn >= 0) and (AColumn < Length(Marks)) then
  begin
    Result := Marks[AColumn];
  end;
end;

{ TAtlasBoxWheel }

function TAtlasBoxWheel.Scroll(ABox: TScrollBox; ADelta, ALineHeight: Integer): Boolean;
var
  mBefore: Integer;
begin
  Result := False;
  if ABox.HandleAllocated then
  begin
    mBefore := ABox.VertScrollBar.Position;
    ABox.VertScrollBar.Position := mBefore + TAtlasGridLayout.WheelPixels(FRest, ADelta, Mouse.WheelScrollLines,
      ALineHeight, ABox.ClientHeight);
    Result := ABox.VertScrollBar.Position <> mBefore;
  end;
end;

class procedure TAtlasBoxWheel.ToTop(ABox: TScrollBox);
begin
  if ABox.HandleAllocated then
  begin
    ABox.VertScrollBar.Position := 0;
  end;
end;

{ TAtlasDiagnosticGrid }

constructor TAtlasDiagnosticGrid.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BorderStyle := bsNone;
  HorzScrollBar.Visible := False;
  VertScrollBar.Tracking := True;
  FColors := TAtlasColors.Light;
  FSelected := -1;
  FFill.Least := cFirstMinWidth;
  FFill.FixedLeast := cFixedMinWidth;
  FBox := TAtlasPaintSurface.Create(Self);
  FBox.Parent := Self;
  FBox.Align := alTop;
  FBox.OnPaint := BoxPaint;
  FBox.OnMouseDown := BoxMouseDown;
  FBox.OnDblClick := BoxDblClick;
  ArrangeBox;
end;

procedure TAtlasDiagnosticGrid.ArrangeBox;
begin
  // Kopfzeile plus Zeilen; ohne Zeilen eine Zeile für EmptyText.
  FBox.Height := RowHeight * (1 + Max(1, Length(FRows)));
end;

procedure TAtlasDiagnosticGrid.BoxPaint(Sender: TObject);
var
  mCanvas: TCanvas;
  mColumn, mIndex: Integer;
  mSpan, mShown: TPoint;
begin
  mCanvas := FBox.Canvas;
  mCanvas.Font := Font;
  mCanvas.Brush.Style := bsSolid;
  mCanvas.Brush.Color := ToColor(FColors.Surface);
  mCanvas.FillRect(FBox.ClientRect);
  mCanvas.Brush.Color := ToColor(FColors.Gutter);
  mCanvas.FillRect(Rect(0, 0, FBox.Width, RowHeight));
  for mColumn := 0 to High(FColumns) do
  begin
    mSpan := ColumnSpan(mColumn, FBox.Width);
    PaintCell(mCanvas, Rect(mSpan.X, 0, mSpan.Y, RowHeight), FColumns[mColumn].Caption, TAtlasGridMark.None,
      FColumns[mColumn].Right, True);
  end;
  mCanvas.Pen.Color := ToColor(FColors.Line);
  mCanvas.MoveTo(0, RowHeight - 1);
  mCanvas.LineTo(FBox.Width, RowHeight - 1);
  if Length(FRows) = 0 then
  begin
    PaintCell(mCanvas, Rect(0, RowHeight, FBox.Width, 2 * RowHeight), FEmptyText, TAtlasGridMark.None, False, True);
    Exit;
  end;
  mShown := TAtlasGridLayout.RowsIn(mCanvas.ClipRect.Top, mCanvas.ClipRect.Bottom, RowHeight, Length(FRows));
  for mIndex := mShown.X to mShown.Y do
  begin
    PaintRow(mCanvas, FRows[mIndex], RowHeight * (mIndex + 1), mIndex = FSelected);
  end;
end;

procedure TAtlasDiagnosticGrid.BoxMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
var
  mRow, mColumn: Integer;
begin
  if TAtlasControls.CanFocusNow(Self) then
  begin
    SetFocus;
  end;
  FHeaderDown := Y < RowHeight;
  mRow := RowAt(Y);
  if mRow >= 0 then
  begin
    SelectRow(mRow);
  end;
  mColumn := TAtlasGridLayout.ColumnAt(SpansOf(FColumns, FFill, CurrentPPI, FBox.Width), X);
  if FHeaderDown and (Button = mbLeft) and (mColumn >= 0) and Assigned(FOnHeader) then
  begin
    FOnHeader(Self, mColumn);
  end;
end;

function TAtlasDiagnosticGrid.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  Result := inherited DoMouseWheel(Shift, WheelDelta, MousePos) or FWheel.Scroll(Self, WheelDelta, RowHeight);
end;

procedure TAtlasDiagnosticGrid.BoxDblClick(Sender: TObject);
begin
  if (FSelected >= 0) and not FHeaderDown and Assigned(FOnOpen) then
  begin
    FOnOpen(Self);
  end;
end;

procedure TAtlasDiagnosticGrid.PaintRow(ACanvas: TCanvas; const ARow: TAtlasGridRow; ATop: Integer;
  ASelected: Boolean);
var
  mColumn: Integer;
  mSpan: TPoint;
  mCell, mBar: TRect;
  mText: string;
begin
  if ASelected then
  begin
    ACanvas.Brush.Style := bsSolid;
    ACanvas.Brush.Color := ToColor(FColors.Selection);
    ACanvas.FillRect(Rect(0, ATop, FBox.Width, ATop + RowHeight));
  end;
  for mColumn := 0 to High(FColumns) do
  begin
    mSpan := ColumnSpan(mColumn, FBox.Width);
    mCell := Rect(mSpan.X, ATop, mSpan.Y, ATop + RowHeight);
    mText := '';
    if mColumn < Length(ARow.Cells) then
    begin
      mText := ARow.Cells[mColumn];
    end;
    if (mColumn = High(FColumns)) and (ARow.Bar >= 0) then
    begin
      // Balken links in der Zelle, Zahl rechts daneben.
      mBar := Rect(mCell.Left + ToDevice(Self, cCellPadding), ATop + ToDevice(Self, cBarInset), 0,
        ATop + RowHeight - ToDevice(Self, cBarInset));
      mBar.Right := mBar.Left + Round(Min(1, ARow.Bar) * ToDevice(Self, cBarLength));
      ACanvas.Brush.Style := bsSolid;
      ACanvas.Brush.Color := ToColor(FColors.Accent);
      ACanvas.FillRect(mBar);
    end;
    PaintCell(ACanvas, mCell, mText, ARow.Mark(mColumn), FColumns[mColumn].Right, False);
  end;
end;

procedure TAtlasDiagnosticGrid.PaintCell(ACanvas: TCanvas; const ARect: TRect; const AText: string;
  AMark: TAtlasGridMark; ARight, AMuted: Boolean);
var
  mRect: TRect;
  mFlags: Cardinal;
begin
  ACanvas.Font.Style := [];
  ACanvas.Font.Color := ToColor(FColors.Text);
  if AMuted then
  begin
    ACanvas.Font.Color := ToColor(FColors.Muted);
  end
  else if AMark = TAtlasGridMark.Warn then
  begin
    ACanvas.Font.Color := ToColor(FColors.Warn);
  end
  else if AMark = TAtlasGridMark.Bad then
  begin
    ACanvas.Font.Color := ToColor(FColors.Error);
    ACanvas.Font.Style := [fsBold];
  end;
  ACanvas.Brush.Style := bsClear;
  mRect := ARect;
  InflateRect(mRect, -ToDevice(Self, cCellPadding), 0);
  mFlags := cTextFlags or DT_LEFT;
  if ARight then
  begin
    mFlags := cTextFlags or DT_RIGHT;
  end;
  DrawText(ACanvas.Handle, PChar(AText), Length(AText), mRect, mFlags);
end;

procedure TAtlasDiagnosticGrid.SetColumns(const AColumns: TArray<TAtlasGridColumn>);
begin
  SetColumns(AColumns, 0, cFirstMinWidth, cFixedMinWidth);
end;

procedure TAtlasDiagnosticGrid.SetColumns(const AColumns: TArray<TAtlasGridColumn>; AFill, AFillMin,
  AFixedMin: Integer);
begin
  FColumns := AColumns;
  FFill.Column := AFill;
  FFill.Least := AFillMin;
  FFill.FixedLeast := AFixedMin;
  ArrangeBox;
  FBox.Invalidate;
end;

procedure TAtlasDiagnosticGrid.SetRows(const ARows: TArray<TAtlasGridRow>);
begin
  FRows := ARows;
  if FSelected > High(FRows) then
  begin
    FSelected := -1;
  end;
  ArrangeBox;
  FBox.Invalidate;
end;

procedure TAtlasDiagnosticGrid.SetColors(const AColors: TAtlasColors);
begin
  FColors := AColors;
  Color := ToColor(AColors.Surface);
  FBox.Invalidate;
end;

procedure TAtlasDiagnosticGrid.SelectRow(AIndex: Integer);
begin
  if (AIndex < -1) or (AIndex > High(FRows)) then
  begin
    AIndex := -1;
  end;
  FSelected := AIndex;
  FBox.Invalidate;
  if Assigned(FOnSelect) then
  begin
    FOnSelect(Self);
  end;
end;

function TAtlasDiagnosticGrid.RowHeight: Integer;
begin
  Result := ToDevice(Self, cRowHeight);
end;

function TAtlasDiagnosticGrid.RowAt(AY: Integer): Integer;
begin
  Result := AY div RowHeight - 1;
  if (AY < RowHeight) or (Result > High(FRows)) then
  begin
    Result := -1;
  end;
end;

function TAtlasDiagnosticGrid.ColumnSpan(AIndex, AWidth: Integer): TPoint;
begin
  Result := SpansOf(FColumns, FFill, CurrentPPI, AWidth)[AIndex];
end;

function TAtlasDiagnosticGrid.LeastWidth: Integer;
begin
  Result := TAtlasGridLayout.LeastWidth(ScaledWidths(FColumns, CurrentPPI), FFill.Column, ToDevice(Self, FFill.Least),
    ToDevice(Self, FFill.FixedLeast));
end;

procedure TAtlasDiagnosticGrid.RevealRow(AIndex: Integer);
begin
  SelectRow(AIndex);
  if (FSelected >= 0) and HandleAllocated then
  begin
    VertScrollBar.Position := TAtlasGridLayout.ScrollTo(FSelected, RowHeight, VertScrollBar.Position, ClientHeight);
  end;
end;

function TAtlasDiagnosticGrid.RowText(AIndex: Integer): string;
begin
  Result := '';
  if (AIndex >= 0) and (AIndex <= High(FRows)) then
  begin
    Result := string.Join(#9, FRows[AIndex].Cells);
  end;
end;

end.
