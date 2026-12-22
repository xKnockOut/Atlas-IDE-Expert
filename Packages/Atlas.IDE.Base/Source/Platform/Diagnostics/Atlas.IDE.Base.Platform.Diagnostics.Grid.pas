/// <summary>Gezeichnete Tabelle der Reiter im Diagnose-Fenster mit Warn- und Fehlerfarben und Anteilsbalken.</summary>
/// <remarks>
/// Gezeichnete Tabelle der Reiter im Diagnose-Fenster (Hauptthread, Server,
/// Hintergrund, Hänger), reine VCL: Kopfzeile, Zeilen mit Warn- und
/// Fehlerfarbe je Zelle, auf Wunsch ein Anteilsbalken in der letzten Spalte und
/// eine gewählte Zeile (Klick, Rechtsklick, Doppelklick). Die erste Spalte
/// nimmt die übrige Breite, die anderen haben feste Breiten (bei 96 dpi); ist
/// das Fenster dafür zu schmal, werden sie anteilig schmaler (TAtlasGridLayout).
/// Die Zeichenfläche ist so hoch wie alle Zeilen und liegt in einem Rollbereich;
/// so braucht nichts davon ein Fenster, bevor es gezeigt wird.</remarks>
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
    /// <summary>Breite bei 96 dpi; die erste Spalte nimmt den Rest.</summary>
    Width: Integer;
    Right: Boolean;
    /// <summary>Spalte mit Überschrift ACaption, Breite AWidth und rechtsbündig bei ARight.</summary>
    class function Make(const ACaption: string; AWidth: Integer; ARight: Boolean): TAtlasGridColumn; static;
  end;

  /// <summary>Spaltenkanten: Die erste Spalte nimmt den Rest, mindestens AFirstMin. Reicht die Breite dafür nicht,
  /// werden die übrigen Spalten anteilig schmaler, jede höchstens bis AFixedMin; ihre Texte enden dann mit „…“.
  /// Vorher behielten sie ihre Breite und ragten in der Startgröße des Fensters über den Rand, oder die erste
  /// Spalte (etwa die Anfrage im Reiter „Server“) war nur 80 Pixel breit.</summary>
  TAtlasGridLayout = record
    /// <summary>Linke und rechte Kante je Spalte; AWidths[0] wird nicht gelesen.</summary>
    class function Spans(const AWidths: TArray<Integer>; AWidth, AFirstMin, AFixedMin: Integer): TArray<TPoint>;
      static;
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

  TAtlasDiagnosticGrid = class(TScrollBox)
  private
    FBox: TPaintBox;
    FColumns: TArray<TAtlasGridColumn>;
    FRows: TArray<TAtlasGridRow>;
    FColors: TAtlasColors;
    FSelected: Integer;
    FEmptyText: string;
    FOnSelect: TNotifyEvent;
    FOnOpen: TNotifyEvent;
    FOnHeader: TAtlasGridHeaderEvent;
    /// <summary>Der letzte Klick traf die Kopfzeile: Ein Doppelklick dort öffnet keine Zeile.</summary>
    FHeaderDown: Boolean;
    /// <summary>AValue in Pixeln für die aktuelle Bildschirmauflösung.</summary>
    function Scale(AValue: Integer): Integer;
    /// <summary>Setzt die Höhe der Fläche auf Kopfzeile und Zeilen; ohne Zeilen eine Zeile für den leeren
    /// Text.</summary>
    procedure UpdateHeight;
    /// <summary>Zeichnet Kopfzeile und Zeilen.</summary>
    procedure BoxPaint(Sender: TObject);
    /// <summary>Mausklick: wählt die Zeile unter der Maus bzw. meldet die Spalte der Kopfzeile (OnHeader).
    /// </summary>
    procedure BoxMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    /// <summary>Doppelklick: öffnet die gewählte Zeile über OnOpen.</summary>
    procedure BoxDblClick(Sender: TObject);
    /// <summary>Zeichnet die Zeile ARow ab ATop, hervorgehoben bei ASelected.</summary>
    procedure PaintRow(ACanvas: TCanvas; const ARow: TAtlasGridRow; ATop: Integer; ASelected: Boolean);
    /// <summary>Zeichnet die Zelle AText in ARect in der Farbe zu AMark, rechtsbündig bei ARight, gedämpft bei
    /// AMuted.</summary>
    procedure PaintCell(ACanvas: TCanvas; const ARect: TRect; const AText: string; AMark: TAtlasGridMark;
      ARight, AMuted: Boolean);
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Setzt die Spalten und zeichnet neu.</summary>
    procedure SetColumns(const AColumns: TArray<TAtlasGridColumn>);
    /// <summary>Neue Zeilen; die Wahl bleibt auf derselben Nummer, wenn es sie noch gibt.</summary>
    procedure SetRows(const ARows: TArray<TAtlasGridRow>);
    /// <summary>Setzt die Farben und zeichnet neu.</summary>
    procedure SetColors(const AColors: TAtlasColors);
    /// <summary>Zeile wählen (-1 = keine) und OnSelect melden.</summary>
    procedure SelectRow(AIndex: Integer);
    /// <summary>Höhe einer Zeile.</summary>
    function RowHeight: Integer;
    /// <summary>Zeile an der Höhe AY der Zeichenfläche; -1 auf der Kopfzeile oder darunter.</summary>
    function RowAt(AY: Integer): Integer;
    /// <summary>Linke und rechte Kante der Spalte AIndex bei der Breite AWidth.</summary>
    function ColumnSpan(AIndex, AWidth: Integer): TPoint;
    /// <summary>Spalte an der Stelle AX der Zeichenfläche; -1 daneben.</summary>
    function ColumnAt(AX: Integer): Integer;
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
  Atlas.Vcl.Controls.PaintSurface,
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

{ TAtlasGridColumn }

class function TAtlasGridColumn.Make(const ACaption: string; AWidth: Integer; ARight: Boolean): TAtlasGridColumn;
begin
  Result.Caption := ACaption;
  Result.Width := AWidth;
  Result.Right := ARight;
end;

{ TAtlasGridLayout }

class function TAtlasGridLayout.Spans(const AWidths: TArray<Integer>; AWidth, AFirstMin,
  AFixedMin: Integer): TArray<TPoint>;
var
  mFixed, mAvailable, mIndex, mLeft, mWidth: Integer;
begin
  SetLength(Result, Length(AWidths));
  if Length(AWidths) = 0 then
  begin
    Exit;
  end;
  mFixed := 0;
  for mIndex := 1 to High(AWidths) do
  begin
    Inc(mFixed, AWidths[mIndex]);
  end;
  mAvailable := Max(0, AWidth - AFirstMin);
  mLeft := Max(AFirstMin, AWidth - mFixed);
  Result[0] := Point(0, mLeft);
  for mIndex := 1 to High(AWidths) do
  begin
    mWidth := AWidths[mIndex];
    if (mAvailable < mFixed) and (mFixed > 0) then
    begin
      mWidth := Max(Min(AFixedMin, AWidths[mIndex]), MulDiv(AWidths[mIndex], mAvailable, mFixed));
    end;
    Result[mIndex] := Point(mLeft, mLeft + mWidth);
    Inc(mLeft, mWidth);
  end;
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

{ TAtlasDiagnosticGrid }

constructor TAtlasDiagnosticGrid.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BorderStyle := bsNone;
  HorzScrollBar.Visible := False;
  VertScrollBar.Tracking := True;
  FColors := TAtlasColors.Light;
  FSelected := -1;
  FBox := TAtlasPaintSurface.Create(Self);
  FBox.Parent := Self;
  FBox.Align := alTop;
  FBox.OnPaint := BoxPaint;
  FBox.OnMouseDown := BoxMouseDown;
  FBox.OnDblClick := BoxDblClick;
  UpdateHeight;
end;

function TAtlasDiagnosticGrid.Scale(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, CurrentPPI, 96);
end;

procedure TAtlasDiagnosticGrid.UpdateHeight;
begin
  // Kopfzeile plus Zeilen; ohne Zeilen eine Zeile für EmptyText.
  FBox.Height := RowHeight * (1 + Max(1, Length(FRows)));
end;

procedure TAtlasDiagnosticGrid.BoxPaint(Sender: TObject);
var
  mCanvas: TCanvas;
  mColumn, mIndex, mTop: Integer;
  mSpan: TPoint;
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
  mTop := RowHeight;
  for mIndex := 0 to High(FRows) do
  begin
    PaintRow(mCanvas, FRows[mIndex], mTop, mIndex = FSelected);
    Inc(mTop, RowHeight);
  end;
end;

procedure TAtlasDiagnosticGrid.BoxMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
var
  mRow, mColumn: Integer;
begin
  FHeaderDown := Y < RowHeight;
  mRow := RowAt(Y);
  if mRow >= 0 then
  begin
    SelectRow(mRow);
  end;
  mColumn := ColumnAt(X);
  if FHeaderDown and (Button = mbLeft) and (mColumn >= 0) and Assigned(FOnHeader) then
  begin
    FOnHeader(Self, mColumn);
  end;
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
      mBar := Rect(mCell.Left + Scale(cCellPadding), ATop + Scale(cBarInset), mCell.Left + Scale(cCellPadding) +
        Round(Min(1, ARow.Bar) * Scale(cBarLength)), ATop + RowHeight - Scale(cBarInset));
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
  InflateRect(mRect, -Scale(cCellPadding), 0);
  mFlags := cTextFlags or DT_LEFT;
  if ARight then
  begin
    mFlags := cTextFlags or DT_RIGHT;
  end;
  DrawText(ACanvas.Handle, PChar(AText), Length(AText), mRect, mFlags);
end;

procedure TAtlasDiagnosticGrid.SetColumns(const AColumns: TArray<TAtlasGridColumn>);
begin
  FColumns := AColumns;
  FBox.Invalidate;
end;

procedure TAtlasDiagnosticGrid.SetRows(const ARows: TArray<TAtlasGridRow>);
begin
  FRows := ARows;
  if FSelected > High(FRows) then
  begin
    FSelected := -1;
  end;
  UpdateHeight;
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
  Result := Scale(cRowHeight);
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
var
  mWidths: TArray<Integer>;
  mIndex: Integer;
begin
  SetLength(mWidths, Length(FColumns));
  for mIndex := 0 to High(FColumns) do
  begin
    mWidths[mIndex] := Scale(FColumns[mIndex].Width);
  end;
  Result := TAtlasGridLayout.Spans(mWidths, AWidth, Scale(cFirstMinWidth), Scale(cFixedMinWidth))[AIndex];
end;

function TAtlasDiagnosticGrid.ColumnAt(AX: Integer): Integer;
var
  mColumn: Integer;
  mSpan: TPoint;
begin
  Result := -1;
  for mColumn := 0 to High(FColumns) do
  begin
    mSpan := ColumnSpan(mColumn, FBox.Width);
    if (AX >= mSpan.X) and (AX < mSpan.Y) then
    begin
      Result := mColumn;
    end;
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
