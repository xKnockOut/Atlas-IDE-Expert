unit Atlas.Vcl.Controls.ListView;

// Liste der im Code gebauten Atlas-Fenster (#2063). Spaltenbreiten gingen als
// Gerätepixel an eigene AddColumn-Helfer und blieben bei 150 % zu schmal
// (#1982, #2060); feste Farben an Listen brauchten in ApplyIdeTheme einen
// Notbehelf (ResetColors).
// - AddColumn nimmt die Breite in logischen Pixeln (96 dpi) und skaliert sie
//   über die Pixeldichte der Liste.
// - Bei einem DPI-Wechsel (anderer Monitor) setzt ChangeScale die Breiten aus
//   den Werten vor dem Wechsel neu, ob die VCL die Spalten selbst schon
//   skaliert hat oder nicht; so wird nichts doppelt skaliert. Vom Benutzer
//   gezogene Breiten bleiben im Verhältnis erhalten.
// - Keine eigenen Farben: Grund und Schrift kommen aus dem Stil der Wurzel.
// - FillColumn: eine Spalte (meist die letzte, ein Hinweis) nimmt die übrige
//   Breite der Liste und wächst mit dem Fenster, statt rechts abgeschnitten
//   zu werden; sie wird nie schmaler als ihre Mindestbreite.
// - FitColumnsToContent: die übrigen Spalten so breit wie Überschrift und
//   längster Eintrag (gemessen in der Schrift der Liste, höchstens eine
//   Obergrenze), statt fester Breiten, die bei längeren Werten abschneiden.
// - Sortable: Klick auf den Spaltenkopf sortiert nach dieser Spalte, ein
//   zweiter Klick kehrt um; Zahlen im Text zählen als Zahlen („9 %“ vor
//   „15 %“). Der Pfeil im Kopf zeigt Spalte und Richtung. Gleichstand
//   entscheiden die anderen Spalten, dann die Reihenfolge vor dem Sortieren
//   (die Sortierung von Windows ist nicht stabil, #3878). Zahlen mit Einheit
//   („1,7 MB“, „454 KB“, „12 ms“, „9 %“) zählen als Werte, Größen in Bytes.
//   Virtuelle Listen (OwnerData) sortiert die Datenquelle über OnSortRequest;
//   danach zeichnet die Liste neu. Resort wendet die Sortierung nach neuem
//   Füllen wieder an. Listen mit fachlicher Reihenfolge (Aufrufstapel,
//   Zeitachse, Rangliste) lassen Sortable aus.
// - Zeilennummer bleibt beim Sortieren: Jede Zeile merkt sich beim Anfügen
//   (Items.Add) ihre Position. Fenster, die Zeilen über die Position ihren
//   Daten zuordnen, fragen RowOf/SelectedRow/ItemOfRow statt Item.Index.
//   Nur Items.Add zählt (nicht Items.Insert); mit OnCreateItemClass gilt Index.
// - Gepuffert gezeichnet (LVS_EX_DOUBLEBUFFER): Beim Überfahren mit der Maus
//   zeichnet die Liste unter dem IDE-Stil die Zeilen neu und flackerte ohne
//   Puffer. Die VCL setzt die erweiterten Stile bei Änderungen (RowSelect,
//   Checkboxes …) neu; WndProc hält das Bit dabei fest.
// Für DFM-Frames bleibt TListView (kein Design-Time-Package).

interface

uses
  Winapi.Messages,
  System.Classes,
  System.Generics.Collections,
  Vcl.ComCtrls;

type
  /// <summary>Text der Zelle AColumn in Zeile ARow einer Datenquelle (für SortedOrder).</summary>
  TAtlasCellText = reference to function(ARow, AColumn: Integer): string;

  /// <summary>Virtuelle Liste: Die Datenquelle soll nach Spalte AColumn sortieren (#3878).</summary>
  TAtlasListSortEvent = procedure(Sender: TObject; AColumn: Integer; ADescending: Boolean) of object;

  /// <summary>Zeile, die ihre Position beim Anfügen behält (Zuordnung zu den Daten nach dem Sortieren).</summary>
  TAtlasListItem = class(TListItem)
  private
    FRow: Integer;
  public
    property Row: Integer read FRow;
  end;

  TAtlasListView = class(TListView)
  private
    FOnSortRequest: TAtlasListSortEvent;
    /// <summary>Position jeder Zeile vor dem Sortieren (nur während SortBy), für stabilen Gleichstand.</summary>
    FOrder: TDictionary<TListItem, Integer>;
    FFillColumn: Integer;
    FFillMinWidth96: Integer;
    FSortable: Boolean;
    FSortColumn: Integer;
    FSortDescending: Boolean;
    class function CellText(AItem: TListItem; AColumn: Integer): string; static;
    /// <summary>Position hinter der Ziffernfolge ab AFrom.</summary>
    class function DigitsEnd(const AText: string; AFrom: Integer): Integer; static;
    /// <summary>Ziffernfolgen als Zahlen vergleichen (führende Nullen zählen nicht, ohne Überlauf).</summary>
    class function CompareDigits(const ALeft, ARight: string): Integer; static;
    /// <summary>Einheit am Ende einer Zahl als Faktor (Bytes, Sekunden, Prozent); False für unbekannte.</summary>
    class function UnitFactor(const AUnit: string; out AFactor: Double): Boolean; static;
    function CompareCells(AItem1, AItem2: TListItem): Integer;
    procedure CompareRows(Sender: TObject; Item1, Item2: TListItem; Data: Integer; var Compare: Integer);
    procedure ShowSortMark;
  protected
    function CreateListItem: TListItem; override;
    procedure ChangeScale(AM, AD: Integer; AIsDpiChange: Boolean); override;
    procedure Resize; override;
    procedure CreateWnd; override;
    procedure WndProc(var Message: TMessage); override;
    procedure ColClick(Field: TListColumn); override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Spalte AIndex nimmt die übrige Breite der Liste, mindestens AMinWidth96 (logische Pixel);
    /// AIndex -1 schaltet das ab.</summary>
    procedure FillColumn(AIndex, AMinWidth96: Integer);
    /// <summary>Breite der füllenden Spalte neu setzen (nach Größenwechsel, neuen Zeilen oder Bildlaufleiste).
    /// </summary>
    procedure FitColumns;
    /// <summary>Zeile AIndex wählen und fokussieren; außerhalb der Zeilen bleibt die Auswahl, wie sie ist.</summary>
    procedure SelectRow(AIndex: Integer);
    /// <summary>Position, an der AItem angefügt wurde (unabhängig von der Sortierung); nil: -1.</summary>
    function RowOf(AItem: TListItem): Integer;
    /// <summary>RowOf für Zeilen jeder TListView (Felder vom Typ TListView); sonst Index.</summary>
    class function RowIndexOf(AItem: TListItem): Integer; static;
    /// <summary>ItemOfRow für jede TListView.</summary>
    class function FindRow(AList: TListView; ARow: Integer): TListItem; static;
    /// <summary>Zeile ARow der Daten wählen (und mit AFocus fokussieren, mit AVisible in Sicht holen); ohne Zeile
    /// nichts.</summary>
    class procedure SelectRowIn(AList: TListView; ARow: Integer; AFocus: Boolean = False;
      AVisible: Boolean = False); static;
    /// <summary>Zelle AColumn (0: Caption) der Zeile ARow der Daten setzen; ohne Zeile bzw. Spalte nichts.</summary>
    class procedure SetRowCell(AList: TListView; ARow, AColumn: Integer; const AText: string); static;
    /// <summary>Sortable an AList setzen, wenn sie eine TAtlasListView ist.</summary>
    class procedure MakeSortable(AList: TListView); static;
    /// <summary>Resort an AList, wenn sie eine TAtlasListView ist.</summary>
    class procedure ResortList(AList: TListView); static;
    /// <summary>RowOf(Selected).</summary>
    function SelectedRow: Integer;
    /// <summary>Zeile, die an Position ARow angefügt wurde; nil, wenn es sie nicht gibt.</summary>
    function ItemOfRow(ARow: Integer): TListItem;
    /// <summary>Zeile ARow (Position beim Anfügen) wählen, fokussieren und zeigen.</summary>
    procedure SelectDataRow(ARow: Integer);
    /// <summary>Spalte mit Überschrift ACaption und Breite AWidth96 in logischen Pixeln anfügen; negative
    /// Breiten (LVSCW_AUTOSIZE, LVSCW_AUTOSIZE_USEHEADER) bleiben unverändert.</summary>
    function AddColumn(const ACaption: string; AWidth96: Integer; AAlignment: TAlignment): TListColumn; overload;
    /// <summary>Linksbündige Spalte anfügen.</summary>
    function AddColumn(const ACaption: string; AWidth96: Integer): TListColumn; overload;
    /// <summary>Linksbündige Spalte wie AddColumn, für jede TListView (auch aus DFM-Frames); skaliert über die
    /// Pixeldichte von AList.</summary>
    class function AddColumnTo(AList: TListView; const ACaption: string; AWidth96: Integer): TListColumn; static;
    /// <summary>Breite in Gerätepixeln, die Überschrift und längster Eintrag der Spalte AColumn brauchen.</summary>
    function ContentWidth(AColumn: Integer): Integer;
    /// <summary>Alle Spalten außer der füllenden nach ContentWidth, höchstens AMaxWidth96 (logische Pixel);
    /// danach nimmt die füllende den Rest.</summary>
    procedure FitColumnsToContent(AMaxWidth96: Integer);
    /// <summary>Nach Spalte AColumn sortieren (-1: nicht sortiert) und den Pfeil im Kopf setzen.</summary>
    procedure SortBy(AColumn: Integer; ADescending: Boolean);
    /// <summary>Die aktuelle Sortierung erneut anwenden (nach neuem Füllen); ohne Sortierung nichts.</summary>
    procedure Resort;
    /// <summary>Nur den Pfeil im Kopf auf Spalte AColumn setzen (-1: keiner), ohne die Zeilen
    /// umzustellen: für Listen, die der Aufrufer selbst sortiert (z. B. Größen nach Bytes statt nach Text).</summary>
    procedure MarkSorted(AColumn: Integer; ADescending: Boolean);
    /// <summary>Virtuelle Liste: nur die Anzeigezeile AIndex wählen, fokussieren und in Sicht holen (-1: keine);
    /// für die Auswahl nach dem Sortieren der Datenquelle (#3878).</summary>
    procedure SelectShownIndex(AIndex: Integer);
    /// <summary>Vergleich wie im Explorer: Ziffernfolgen als Zahlen, sonst ohne Groß-/Kleinschreibung.</summary>
    class function CompareNatural(const ALeft, ARight: string): Integer; static;
    /// <summary>Zahl mit optionaler Einheit („1,7 MB“, „-3“, „12 ms“, „9 %“) als Wert in der Grundeinheit.
    /// </summary>
    class function TryParseQuantity(const AText: string; out AValue: Double): Boolean; static;
    /// <summary>Zellen vergleichen: beide Zahlen (mit Einheit) nach Wert, sonst CompareNatural.</summary>
    class function CompareCellTexts(const ALeft, ARight: string): Integer; static;
    /// <summary>Reihenfolge der Zeilen 0..ACount-1 einer Datenquelle nach Spalte AColumn wie beim Klick auf den
    /// Spaltenkopf; Gleichstand behält die bisherige Reihenfolge (für OnSortRequest virtueller Listen).</summary>
    class function SortedOrder(ACount: Integer; const ACell: TAtlasCellText; AColumn: Integer;
      ADescending: Boolean): TArray<Integer>; static;
    /// <summary>Eine Zeile je Eintrag von AList, die Zellen durch Tabulatoren getrennt (Kopieren, Tests).</summary>
    class function RowsText(AList: TListView): TArray<string>; static;
    /// <summary>Klick auf den Spaltenkopf sortiert (zweiter Klick kehrt um).</summary>
    property Sortable: Boolean read FSortable write FSortable;
    property SortColumn: Integer read FSortColumn;
    property SortDescending: Boolean read FSortDescending;
    /// <summary>Virtuelle Liste (OwnerData): sortiert die Datenquelle; ohne Handler sortiert ein Klick nicht.
    /// </summary>
    property OnSortRequest: TAtlasListSortEvent read FOnSortRequest write FOnSortRequest;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.CommCtrl,
  System.SysUtils,
  System.Math,
  System.Generics.Defaults,
  Vcl.Graphics,
  Atlas.Plugin.Style.Scaling;

const
  /// <summary>Rand links und rechts des Texts einer Zelle, logische Pixel.</summary>
  cCellPadding96 = 16;
  /// <summary>Rand des Spaltenkopfs samt Platz für den Sortierpfeil, logische Pixel.</summary>
  cHeaderPadding96 = 28;
  /// <summary>Kästchen vor der ersten Spalte (Checkboxes), logische Pixel.</summary>
  cCheckBox96 = 22;

{ TAtlasListView }

constructor TAtlasListView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ViewStyle := vsReport;
  FFillColumn := -1;
  FSortColumn := -1;
end;

function TAtlasListView.CreateListItem: TListItem;
begin
  // Wer eine eigene Zeilenklasse wählt (OnCreateItemClass), behält das geerbte Verhalten; RowOf nimmt dann Index.
  if Assigned(OnCreateItemClass) then
  begin
    Exit(inherited CreateListItem);
  end;
  Result := TAtlasListItem.Create(Items);
  // Items.Add hängt hinten an: die Position ist die bisherige Anzahl. Items.Insert setzt die Zeile nicht
  // ans Ende; Listen, die über Row zugeordnet werden, füllen nur mit Items.Add.
  TAtlasListItem(Result).FRow := Items.Count;
end;

class function TAtlasListView.RowIndexOf(AItem: TListItem): Integer;
begin
  Result := -1;
  if AItem is TAtlasListItem then
  begin
    Result := TAtlasListItem(AItem).Row;
  end
  else if AItem <> nil then
  begin
    Result := AItem.Index;
  end;
end;

class function TAtlasListView.FindRow(AList: TListView; ARow: Integer): TListItem;
var
  mIndex: Integer;
begin
  Result := nil;
  if (AList = nil) or (ARow < 0) then
  begin
    Exit;
  end;
  if (ARow < AList.Items.Count) and (RowIndexOf(AList.Items[ARow]) = ARow) then
  begin
    Exit(AList.Items[ARow]);
  end;
  for mIndex := 0 to AList.Items.Count - 1 do
  begin
    if RowIndexOf(AList.Items[mIndex]) = ARow then
    begin
      Exit(AList.Items[mIndex]);
    end;
  end;
end;

class procedure TAtlasListView.MakeSortable(AList: TListView);
begin
  if AList is TAtlasListView then
  begin
    TAtlasListView(AList).Sortable := True;
  end;
end;

class procedure TAtlasListView.SelectRowIn(AList: TListView; ARow: Integer; AFocus, AVisible: Boolean);
var
  mItem: TListItem;
begin
  mItem := FindRow(AList, ARow);
  if mItem = nil then
  begin
    Exit;
  end;
  mItem.Selected := True;
  if AFocus then
  begin
    mItem.Focused := True;
  end;
  if AVisible then
  begin
    mItem.MakeVisible(False);
  end;
end;

class procedure TAtlasListView.SetRowCell(AList: TListView; ARow, AColumn: Integer; const AText: string);
var
  mItem: TListItem;
begin
  mItem := FindRow(AList, ARow);
  if (mItem = nil) or (AColumn < 0) then
  begin
    Exit;
  end;
  if AColumn = 0 then
  begin
    mItem.Caption := AText;
  end
  else if AColumn - 1 < mItem.SubItems.Count then
  begin
    mItem.SubItems[AColumn - 1] := AText;
  end;
end;

procedure TAtlasListView.SelectShownIndex(AIndex: Integer);
begin
  if not HandleAllocated then
  begin
    Exit;
  end;
  // ClearSelection holte jede Zeile über OnData.
  ListView_SetItemState(Handle, -1, 0, LVIS_SELECTED);
  if (AIndex < 0) or (AIndex >= Items.Count) then
  begin
    Exit;
  end;
  Items[AIndex].Selected := True;
  Items[AIndex].Focused := True;
  Items[AIndex].MakeVisible(False);
end;

class procedure TAtlasListView.ResortList(AList: TListView);
begin
  if AList is TAtlasListView then
  begin
    TAtlasListView(AList).Resort;
  end;
end;

function TAtlasListView.RowOf(AItem: TListItem): Integer;
begin
  Result := -1;
  if AItem is TAtlasListItem then
  begin
    Result := TAtlasListItem(AItem).Row;
  end
  else if AItem <> nil then
  begin
    Result := AItem.Index;
  end;
end;

function TAtlasListView.SelectedRow: Integer;
begin
  Result := RowOf(Selected);
end;

function TAtlasListView.ItemOfRow(ARow: Integer): TListItem;
var
  mIndex: Integer;
begin
  Result := nil;
  if ARow < 0 then
  begin
    Exit;
  end;
  // Unsortiert steht die Zeile meist an ihrer Position.
  if (ARow < Items.Count) and (RowOf(Items[ARow]) = ARow) then
  begin
    Exit(Items[ARow]);
  end;
  for mIndex := 0 to Items.Count - 1 do
  begin
    if RowOf(Items[mIndex]) = ARow then
    begin
      Exit(Items[mIndex]);
    end;
  end;
end;

procedure TAtlasListView.SelectDataRow(ARow: Integer);
var
  mItem: TListItem;
begin
  mItem := ItemOfRow(ARow);
  if mItem <> nil then
  begin
    Selected := mItem;
    ItemFocused := mItem;
    mItem.MakeVisible(False);
  end;
end;

procedure TAtlasListView.ChangeScale(AM, AD: Integer; AIsDpiChange: Boolean);
var
  mWidths: TArray<Integer>;
  mIndex: Integer;
begin
  SetLength(mWidths, Columns.Count);
  for mIndex := 0 to Columns.Count - 1 do
  begin
    mWidths[mIndex] := Columns[mIndex].Width;
  end;
  inherited ChangeScale(AM, AD, AIsDpiChange);
  if (AD <= 0) or (AM = AD) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(mWidths) do
  begin
    if (mIndex < Columns.Count) and (mWidths[mIndex] > 0) then
    begin
      Columns[mIndex].Width := (mWidths[mIndex] * AM + AD div 2) div AD;
    end;
  end;
  FitColumns;
end;

procedure TAtlasListView.Resize;
begin
  inherited;
  FitColumns;
end;

procedure TAtlasListView.CreateWnd;
begin
  inherited CreateWnd;
  ListView_SetExtendedListViewStyleEx(Handle, LVS_EX_DOUBLEBUFFER, LVS_EX_DOUBLEBUFFER);
end;

procedure TAtlasListView.WndProc(var Message: TMessage);
begin
  // Maske 0 setzt alle erweiterten Stile: Der Puffer bleibt an, auch wenn die VCL ihn nicht kennt.
  if (Message.Msg = LVM_SETEXTENDEDLISTVIEWSTYLE) and
    ((Message.WParam = 0) or ((Message.WParam and LVS_EX_DOUBLEBUFFER) <> 0)) then
  begin
    Message.LParam := Message.LParam or LVS_EX_DOUBLEBUFFER;
  end;
  inherited WndProc(Message);
end;

procedure TAtlasListView.FillColumn(AIndex, AMinWidth96: Integer);
begin
  FFillColumn := AIndex;
  FFillMinWidth96 := AMinWidth96;
  FitColumns;
end;

procedure TAtlasListView.SelectRow(AIndex: Integer);
begin
  if (AIndex >= 0) and (AIndex < Items.Count) then
  begin
    Selected := Items[AIndex];
    ItemFocused := Items[AIndex];
  end;
end;

procedure TAtlasListView.FitColumns;
var
  mRest, mMin, mIndex: Integer;
begin
  if (FFillColumn < 0) or (FFillColumn >= Columns.Count) then
  begin
    Exit;
  end;
  mRest := ClientWidth;
  for mIndex := 0 to Columns.Count - 1 do
  begin
    if mIndex <> FFillColumn then
    begin
      Dec(mRest, Columns[mIndex].Width);
    end;
  end;
  mMin := TAtlasScaling.ToDevice(FFillMinWidth96, CurrentPPI);
  if mRest < mMin then
  begin
    mRest := mMin;
  end;
  if Columns[FFillColumn].Width <> mRest then
  begin
    Columns[FFillColumn].Width := mRest;
    // Die VCL setzt beim Ändern einer Spalte deren Format neu und löscht damit den Pfeil.
    ShowSortMark;
  end;
end;

class function TAtlasListView.AddColumnTo(AList: TListView; const ACaption: string; AWidth96: Integer): TListColumn;
begin
  Result := AList.Columns.Add;
  Result.Caption := ACaption;
  Result.Width := TAtlasScaling.ToDevice(AWidth96, AList.CurrentPPI);
end;

function TAtlasListView.AddColumn(const ACaption: string; AWidth96: Integer; AAlignment: TAlignment): TListColumn;
begin
  Result := AddColumnTo(Self, ACaption, AWidth96);
  Result.Alignment := AAlignment;
end;

function TAtlasListView.AddColumn(const ACaption: string; AWidth96: Integer): TListColumn;
begin
  Result := AddColumn(ACaption, AWidth96, taLeftJustify);
end;

function TAtlasListView.ContentWidth(AColumn: Integer): Integer;
var
  mBitmap: TBitmap;
  mIndex: Integer;
begin
  mBitmap := TBitmap.Create;
  try
    // Font.Height ist schon in Gerätepixeln der Liste.
    mBitmap.Canvas.Font.Assign(Font);
    Result := mBitmap.Canvas.TextWidth(Columns[AColumn].Caption) + TAtlasScaling.ToDevice(cHeaderPadding96,
      CurrentPPI);
    for mIndex := 0 to Items.Count - 1 do
    begin
      Result := Max(Result, mBitmap.Canvas.TextWidth(CellText(Items[mIndex], AColumn)) +
        TAtlasScaling.ToDevice(cCellPadding96, CurrentPPI));
    end;
  finally
    mBitmap.Free;
  end;
  if (AColumn = 0) and Checkboxes then
  begin
    Inc(Result, TAtlasScaling.ToDevice(cCheckBox96, CurrentPPI));
  end;
end;

procedure TAtlasListView.FitColumnsToContent(AMaxWidth96: Integer);
var
  mIndex, mMax: Integer;
begin
  mMax := TAtlasScaling.ToDevice(AMaxWidth96, CurrentPPI);
  Columns.BeginUpdate;
  try
    for mIndex := 0 to Columns.Count - 1 do
    begin
      if mIndex <> FFillColumn then
      begin
        Columns[mIndex].Width := Min(ContentWidth(mIndex), mMax);
      end;
    end;
  finally
    Columns.EndUpdate;
  end;
  FitColumns;
  ShowSortMark;
end;

class function TAtlasListView.CellText(AItem: TListItem; AColumn: Integer): string;
begin
  Result := '';
  if AColumn = 0 then
  begin
    Result := AItem.Caption;
  end
  else if (AColumn > 0) and (AColumn <= AItem.SubItems.Count) then
  begin
    Result := AItem.SubItems[AColumn - 1];
  end;
end;

class function TAtlasListView.RowsText(AList: TListView): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, AList.Items.Count);
  for mIndex := 0 to AList.Items.Count - 1 do
  begin
    Result[mIndex] := string.Join(#9, TArray<string>.Create(AList.Items[mIndex].Caption) +
      AList.Items[mIndex].SubItems.ToStringArray);
  end;
end;

class function TAtlasListView.DigitsEnd(const AText: string; AFrom: Integer): Integer;
begin
  Result := AFrom;
  while (Result <= Length(AText)) and CharInSet(AText[Result], ['0'..'9']) do
  begin
    Inc(Result);
  end;
end;

class function TAtlasListView.CompareDigits(const ALeft, ARight: string): Integer;
var
  mLeft, mRight: string;
begin
  // Die längere Ziffernfolge ist die größere Zahl.
  mLeft := ALeft.TrimLeft(['0']);
  mRight := ARight.TrimLeft(['0']);
  Result := CompareValue(Length(mLeft), Length(mRight));
  if Result = 0 then
  begin
    Result := CompareStr(mLeft, mRight);
  end;
end;

class function TAtlasListView.CompareNatural(const ALeft, ARight: string): Integer;
var
  mLeft, mRight, mLeftEnd, mRightEnd: Integer;
begin
  Result := 0;
  mLeft := 1;
  mRight := 1;
  while (Result = 0) and (mLeft <= Length(ALeft)) and (mRight <= Length(ARight)) do
  begin
    mLeftEnd := DigitsEnd(ALeft, mLeft);
    mRightEnd := DigitsEnd(ARight, mRight);
    if (mLeftEnd > mLeft) and (mRightEnd > mRight) then
    begin
      Result := CompareDigits(Copy(ALeft, mLeft, mLeftEnd - mLeft), Copy(ARight, mRight, mRightEnd - mRight));
      mLeft := mLeftEnd;
      mRight := mRightEnd;
    end
    else
    begin
      Result := AnsiCompareText(ALeft[mLeft], ARight[mRight]);
      Inc(mLeft);
      Inc(mRight);
    end;
  end;
  if Result = 0 then
  begin
    Result := CompareValue(Length(ALeft) - mLeft, Length(ARight) - mRight);
  end;
end;

class function TAtlasListView.UnitFactor(const AUnit: string; out AFactor: Double): Boolean;
const
  cUnits: array[0..14] of string = ('', '%', 'B', 'BYTES', 'KB', 'KIB', 'MB', 'MIB', 'GB', 'GIB', 'TB', 'TIB',
    'MS', 'S', 'µS');
  cFactors: array[0..14] of Double = (1, 1, 1, 1, 1024.0, 1024.0, 1048576.0, 1048576.0, 1073741824.0,
    1073741824.0, 1099511627776.0, 1099511627776.0, 0.001, 1, 0.000001);
var
  mIndex: Integer;
begin
  AFactor := 1;
  for mIndex := Low(cUnits) to High(cUnits) do
  begin
    if SameText(AUnit, cUnits[mIndex]) then
    begin
      AFactor := cFactors[mIndex];
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Zahl mit Punkt und Komma in die Schreibweise mit Punkt als Dezimaltrenner; '' bei unklarer Form.
/// Kommen beide Zeichen vor, ist das letzte der Dezimaltrenner, das andere trennt Tausender. Kommt ein Zeichen
/// mehrfach vor, trennt es Tausender; einmal allein ist es der Dezimaltrenner.</summary>
function NormalizeNumber(const ANumber: string): string;
var
  mDecimal, mThousands: Char;
  mLastDot, mLastComma: Integer;
begin
  mLastDot := ANumber.LastIndexOf('.');
  mLastComma := ANumber.LastIndexOf(',');
  mDecimal := #0;
  mThousands := #0;
  if (mLastDot >= 0) and (mLastComma >= 0) then
  begin
    mDecimal := '.';
    mThousands := ',';
    if mLastComma > mLastDot then
    begin
      mDecimal := ',';
      mThousands := '.';
    end;
  end
  else if mLastDot >= 0 then
  begin
    mDecimal := '.';
    if ANumber.IndexOf('.') <> mLastDot then
    begin
      mDecimal := #0;
      mThousands := '.';
    end;
  end
  else if mLastComma >= 0 then
  begin
    mDecimal := ',';
    if ANumber.IndexOf(',') <> mLastComma then
    begin
      mDecimal := #0;
      mThousands := ',';
    end;
  end;
  Result := ANumber;
  if mThousands <> #0 then
  begin
    Result := Result.Replace(mThousands, '');
  end;
  if (mDecimal <> #0) and (Result.IndexOf(mDecimal) <> Result.LastIndexOf(mDecimal)) then
  begin
    Exit('');
  end;
  if mDecimal <> #0 then
  begin
    Result := Result.Replace(mDecimal, '.');
  end;
end;

class function TAtlasListView.TryParseQuantity(const AText: string; out AValue: Double): Boolean;
var
  mText, mNumber: string;
  mPos, mStart: Integer;
  mFactor: Double;
  mSettings: TFormatSettings;
begin
  AValue := 0;
  Result := False;
  mText := AText.Trim;
  mPos := 1;
  if (mPos <= Length(mText)) and CharInSet(mText[mPos], ['-', '+']) then
  begin
    Inc(mPos);
  end;
  mStart := mPos;
  // Ziffern mit Punkt und Komma (#3878): Tausendertrenner in beiden Schreibweisen („1.234,5“, „1,234.5“).
  while (mPos <= Length(mText)) and CharInSet(mText[mPos], ['0'..'9', ',', '.']) do
  begin
    Inc(mPos);
  end;
  // Mindestens eine Ziffer, die Zahl endet nicht auf dem Trennzeichen.
  if (mPos = mStart) or not CharInSet(mText[mPos - 1], ['0'..'9']) or not CharInSet(mText[mStart], ['0'..'9']) then
  begin
    Exit;
  end;
  if not UnitFactor(Copy(mText, mPos, MaxInt).Trim, mFactor) then
  begin
    Exit;
  end;
  mNumber := NormalizeNumber(Copy(mText, 1, mPos - 1));
  if mNumber = '' then
  begin
    Exit;
  end;
  mSettings := TFormatSettings.Invariant;
  Result := TryStrToFloat(mNumber, AValue, mSettings);
  if Result then
  begin
    AValue := AValue * mFactor;
  end;
end;

class function TAtlasListView.CompareCellTexts(const ALeft, ARight: string): Integer;
var
  mLeft, mRight: Double;
  mLeftNumber, mRightNumber: Boolean;
begin
  mLeftNumber := TryParseQuantity(ALeft, mLeft);
  mRightNumber := TryParseQuantity(ARight, mRight);
  // Zahlen immer vor Text, damit der Vergleich transitiv bleibt (#3878).
  if mLeftNumber <> mRightNumber then
  begin
    Result := 1;
    if mLeftNumber then
    begin
      Result := -1;
    end;
    Exit;
  end;
  if mLeftNumber then
  begin
    Result := CompareValue(mLeft, mRight);
    if Result <> 0 then
    begin
      Exit;
    end;
  end;
  Result := CompareNatural(ALeft, ARight);
end;

class function TAtlasListView.SortedOrder(ACount: Integer; const ACell: TAtlasCellText; AColumn: Integer;
  ADescending: Boolean): TArray<Integer>;
var
  mKeys: TArray<string>;
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Max(0, ACount));
  SetLength(mKeys, Max(0, ACount));
  for mIndex := 0 to ACount - 1 do
  begin
    Result[mIndex] := mIndex;
    mKeys[mIndex] := ACell(mIndex, AColumn);
  end;
  TArray.Sort<Integer>(Result, TComparer<Integer>.Construct(
    function(const ALeft, ARight: Integer): Integer
    begin
      Result := CompareCellTexts(mKeys[ALeft], mKeys[ARight]);
      if ADescending then
      begin
        Result := -Result;
      end;
      if Result = 0 then
      begin
        // TArray.Sort ist nicht stabil.
        Result := CompareValue(ALeft, ARight);
      end;
    end));
end;

function TAtlasListView.CompareCells(AItem1, AItem2: TListItem): Integer;
var
  mIndex: Integer;
begin
  Result := CompareCellTexts(CellText(AItem1, FSortColumn), CellText(AItem2, FSortColumn));
  mIndex := 0;
  while (Result = 0) and (mIndex < Columns.Count) do
  begin
    if mIndex <> FSortColumn then
    begin
      Result := CompareCellTexts(CellText(AItem1, mIndex), CellText(AItem2, mIndex));
    end;
    Inc(mIndex);
  end;
end;

procedure TAtlasListView.CompareRows(Sender: TObject; Item1, Item2: TListItem; Data: Integer; var Compare: Integer);
var
  mOrder1, mOrder2: Integer;
begin
  Compare := CompareCells(Item1, Item2);
  if FSortDescending then
  begin
    Compare := -Compare;
  end;
  if (Compare = 0) and (FOrder <> nil) and FOrder.TryGetValue(Item1, mOrder1) and
    FOrder.TryGetValue(Item2, mOrder2) then
  begin
    // Stabil: Gleichstand behält in beiden Richtungen die Reihenfolge vor dem Sortieren.
    Compare := CompareValue(mOrder1, mOrder2);
  end;
end;

procedure TAtlasListView.SortBy(AColumn: Integer; ADescending: Boolean);
var
  mIndex: Integer;
begin
  FSortColumn := AColumn;
  FSortDescending := ADescending;
  if (AColumn >= 0) and (AColumn < Columns.Count) and OwnerData then
  begin
    if Assigned(FOnSortRequest) then
    begin
      FOnSortRequest(Self, AColumn, ADescending);
      Invalidate;
    end;
  end
  else if (AColumn >= 0) and (AColumn < Columns.Count) then
  begin
    FOrder := TDictionary<TListItem, Integer>.Create(Items.Count);
    try
      for mIndex := 0 to Items.Count - 1 do
      begin
        FOrder.Add(Items[mIndex], mIndex);
      end;
      OnCompare := CompareRows;
      AlphaSort;
    finally
      FreeAndNil(FOrder);
    end;
    if Selected <> nil then
    begin
      Selected.MakeVisible(False);
    end;
  end;
  ShowSortMark;
end;

procedure TAtlasListView.Resort;
begin
  if FSortColumn >= 0 then
  begin
    SortBy(FSortColumn, FSortDescending);
  end;
end;

procedure TAtlasListView.MarkSorted(AColumn: Integer; ADescending: Boolean);
begin
  FSortColumn := AColumn;
  FSortDescending := ADescending;
  ShowSortMark;
end;

procedure TAtlasListView.ColClick(Field: TListColumn);
begin
  inherited ColClick(Field);
  if not FSortable then
  begin
    Exit;
  end;
  SortBy(Field.Index, (Field.Index = FSortColumn) and not FSortDescending);
end;

procedure TAtlasListView.ShowSortMark;
var
  mHeader: HWND;
  mItem: THDItem;
  mIndex: Integer;
begin
  if not HandleAllocated then
  begin
    Exit;
  end;
  mHeader := ListView_GetHeader(Handle);
  for mIndex := 0 to Columns.Count - 1 do
  begin
    mItem := Default(THDItem);
    mItem.Mask := HDI_FORMAT;
    Header_GetItem(mHeader, mIndex, mItem);
    mItem.fmt := mItem.fmt and not (HDF_SORTUP or HDF_SORTDOWN);
    if (mIndex = FSortColumn) and FSortDescending then
    begin
      mItem.fmt := mItem.fmt or HDF_SORTDOWN;
    end
    else if mIndex = FSortColumn then
    begin
      mItem.fmt := mItem.fmt or HDF_SORTUP;
    end;
    Header_SetItem(mHeader, mIndex, mItem);
  end;
end;

end.
