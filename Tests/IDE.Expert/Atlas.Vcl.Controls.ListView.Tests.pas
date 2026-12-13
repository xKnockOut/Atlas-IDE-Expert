unit Atlas.Vcl.Controls.ListView.Tests;

// Liste der Atlas-Fenster (#2063): Spaltenbreiten in logischen Pixeln, nach
// einem DPI-Wechsel genau einmal skaliert (nicht doppelt), Sonderbreiten
// unverändert, Berichtsansicht ohne eigene Farben; die füllende Spalte nimmt
// die übrige Breite und wächst mit der Liste; Spalten nach Inhalt, Sortieren
// per Spaltenkopf mit Zahlen als Zahlen; gepuffertes Zeichnen bleibt an, auch
// wenn die VCL die erweiterten Stile neu setzt.

interface

uses
  Winapi.Windows, // Inline-Funktion ListView_GetExtendedListViewStyle (H2443)
  DUnitX.TestFramework,
  Vcl.Forms,
  Vcl.ComCtrls,
  Atlas.Vcl.Controls.ListView;

type
  [TestFixture]
  TAtlasListViewTests = class
  private
    FForm: TForm;
    FList: TAtlasListView;
    FRequests: string;
    procedure AddRow(const ACells: array of string; AData: Integer);
    procedure SortRequested(Sender: TObject; AColumn: Integer; ADescending: Boolean);
    procedure OwnItemClass(Sender: TCustomListView; var ItemClass: TListItemClass);
    /// <summary>Texte der Spalte AColumn in der Reihenfolge der Liste, mit Komma getrennt.</summary>
    function Column(AColumn: Integer): string;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ColumnWidthIsLogical;
    [Test]
    procedure DpiChangeScalesColumnsOnce;
    [Test]
    procedure AutoSizeWidthsStay;
    [Test]
    procedure ReportViewWithoutOwnColors;
    [Test]
    procedure FillColumnTakesRestAndKeepsMinimum;
    [Test]
    procedure ContentWidthFitsLongestCell;
    [Test]
    procedure FitToContentCapsAndLeavesFillColumn;
    [Test]
    procedure CompareNaturalTreatsDigitsAsNumbers;
    [Test]
    procedure ColumnClickSortsAndSecondClickReverses;
    [Test]
    procedure SortTieKeepsOrderInBothDirections;
    [Test]
    procedure TryParseQuantityReadsNumbersWithUnits;
    [Test]
    procedure CompareCellTextsSortsSizesByBytes;
    [Test]
    procedure VirtualListAsksDataSource;
    [Test]
    procedure ResortAppliesSortAfterRefill;
    [Test]
    procedure RowOfKeepsPositionAfterSort;
    [Test]
    procedure OwnItemClassStillHonoured;
    [Test]
    procedure SortedOrderForVirtualSources;
    [Test]
    procedure MarkSortedSetsArrowWithoutMovingRows;
    [Test]
    procedure RowsTextJoinsCellsWithTab;
    [Test]
    procedure DoubleBufferSurvivesStyleChanges;
    [Test]
    procedure SelectRowSelectsAndFocusesInsideTheRows;
  end;

implementation

uses
  Winapi.CommCtrl,
  System.Classes,
  System.SysUtils,
  Vcl.Graphics,
  Vcl.Controls,
  Atlas.Plugin.Style.Scaling;

type
  /// <summary>Zugriff auf ColClick (Klick auf den Spaltenkopf).</summary>
  TListViewAccess = class(TAtlasListView);

{ TAtlasListViewTests }

procedure TAtlasListViewTests.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.Width := FForm.ScaleValue(600);
  FForm.Height := FForm.ScaleValue(300);
  FList := TAtlasListView.Create(FForm);
  FList.Parent := FForm;
  FList.Align := alClient;
end;

procedure TAtlasListViewTests.TearDown;
begin
  FRequests := '';
  FForm.Free;
  FForm := nil;
  FList := nil;
end;

procedure TAtlasListViewTests.SelectRowSelectsAndFocusesInsideTheRows;
begin
  FList.AddColumn('Name', 100);
  AddRow(['eins'], 0);
  AddRow(['zwei'], 1);
  FList.SelectRow(1);
  Assert.AreEqual('zwei', FList.Selected.Caption, 'gewählt');
  Assert.AreEqual('zwei', FList.ItemFocused.Caption, 'fokussiert');
  // Außerhalb der Zeilen bleibt die Auswahl.
  FList.SelectRow(5);
  FList.SelectRow(-1);
  Assert.AreEqual('zwei', FList.Selected.Caption, 'unverändert');
end;

procedure TAtlasListViewTests.DoubleBufferSurvivesStyleChanges;
begin
  FList.HandleNeeded;
  Assert.AreNotEqual<Cardinal>(0,
    ListView_GetExtendedListViewStyle(FList.Handle) and LVS_EX_DOUBLEBUFFER, 'nach dem Anlegen');
  // RowSelect und Checkboxes setzt die VCL über die erweiterten Stile neu.
  FList.RowSelect := not FList.RowSelect;
  FList.Checkboxes := True;
  Assert.AreNotEqual<Cardinal>(0,
    ListView_GetExtendedListViewStyle(FList.Handle) and LVS_EX_DOUBLEBUFFER, 'nach RowSelect');
  Assert.AreEqual(FList.RowSelect, (ListView_GetExtendedListViewStyle(FList.Handle) and LVS_EX_FULLROWSELECT) <> 0,
    'RowSelect wirkt weiter');
end;

procedure TAtlasListViewTests.ColumnWidthIsLogical;
var
  mColumn: TListColumn;
begin
  // Windows richtet die erste Spalte immer links aus: Ausrichtung an der zweiten prüfen.
  FList.AddColumn('Erste', 50);
  mColumn := FList.AddColumn('Name', 120, taRightJustify);
  Assert.AreEqual(TAtlasScaling.ToDevice(120, FList.CurrentPPI), Integer(mColumn.Width));
  Assert.AreEqual('Name', string(mColumn.Caption));
  Assert.AreEqual<TAlignment>(taRightJustify, mColumn.Alignment);
end;

procedure TAtlasListViewTests.DpiChangeScalesColumnsOnce;
var
  mBefore, mPPI: Integer;
begin
  FList.AddColumn('Name', 100);
  mBefore := FList.Columns[0].Width;
  mPPI := FForm.CurrentPPI;
  FForm.ScaleForPPI(mPPI * 3 div 2);
  Assert.AreEqual((mBefore * 3 + 1) div 2, Integer(FList.Columns[0].Width));
  // Zurück: wieder die alte Breite.
  FForm.ScaleForPPI(mPPI);
  Assert.AreEqual(mBefore, Integer(FList.Columns[0].Width));
end;

procedure TAtlasListViewTests.AutoSizeWidthsStay;
begin
  FList.AddColumn('Rest', -2);
  Assert.AreEqual(-2, Integer(FList.Columns[0].Width));
end;

procedure TAtlasListViewTests.ReportViewWithoutOwnColors;
begin
  Assert.AreEqual<TViewStyle>(vsReport, FList.ViewStyle);
  Assert.AreEqual(Integer(clWindow), Integer(FList.Color));
end;

procedure TAtlasListViewTests.FillColumnTakesRestAndKeepsMinimum;
var
  mFixed: Integer;
begin
  FList.AddColumn('Taste', 100);
  FList.AddColumn('Befehl', 120);
  FList.AddColumn('Hinweis', 50);
  mFixed := FList.Columns[0].Width + FList.Columns[1].Width;
  FList.FillColumn(2, 80);
  Assert.AreEqual(FList.ClientWidth - mFixed, Integer(FList.Columns[2].Width), 'übrige Breite');
  // Breiter: die Spalte wächst mit.
  FForm.Width := FForm.ScaleValue(900);
  Assert.AreEqual(FList.ClientWidth - mFixed, Integer(FList.Columns[2].Width), 'wächst mit dem Fenster');
  // Zu schmal: Mindestbreite, die anderen Spalten bleiben.
  FForm.Width := FForm.ScaleValue(200);
  Assert.AreEqual(TAtlasScaling.ToDevice(80, FList.CurrentPPI), Integer(FList.Columns[2].Width), 'Mindestbreite');
  Assert.AreEqual(TAtlasScaling.ToDevice(100, FList.CurrentPPI), Integer(FList.Columns[0].Width));
  // Abgeschaltet: Breite bleibt beim Größenwechsel.
  FList.FillColumn(-1, 0);
  FForm.Width := FForm.ScaleValue(700);
  Assert.AreEqual(TAtlasScaling.ToDevice(80, FList.CurrentPPI), Integer(FList.Columns[2].Width), 'ohne Füllen fest');
end;

procedure TAtlasListViewTests.AddRow(const ACells: array of string; AData: Integer);
var
  mItem: TListItem;
  mIndex: Integer;
begin
  mItem := FList.Items.Add;
  mItem.Caption := ACells[0];
  for mIndex := 1 to High(ACells) do
  begin
    mItem.SubItems.Add(ACells[mIndex]);
  end;
  mItem.Data := Pointer(AData);
end;

function TAtlasListViewTests.Column(AColumn: Integer): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to FList.Items.Count - 1 do
  begin
    if mIndex > 0 then
    begin
      Result := Result + ',';
    end;
    if AColumn = 0 then
    begin
      Result := Result + FList.Items[mIndex].Caption;
    end
    else
    begin
      Result := Result + FList.Items[mIndex].SubItems[AColumn - 1];
    end;
  end;
end;

procedure TAtlasListViewTests.ContentWidthFitsLongestCell;
var
  mShort, mLong: Integer;
begin
  FList.AddColumn('Stellen', 20);
  mShort := FList.ContentWidth(0);
  AddRow(['2533 / 16000 und noch viel mehr Text'], 0);
  mLong := FList.ContentWidth(0);
  Assert.IsTrue(mLong > mShort, 'längster Eintrag zählt');
  Assert.IsTrue(mLong > FList.Canvas.TextWidth('2533 / 16000 und noch viel mehr Text'), 'mit Rand');
end;

procedure TAtlasListViewTests.FitToContentCapsAndLeavesFillColumn;
begin
  FList.AddColumn('A', 10);
  FList.AddColumn('Folge', 10);
  FList.AddColumn('B', 10);
  AddRow(['kurz', 'egal', StringOfChar('x', 400)], 0);
  FList.FillColumn(1, 50);
  FList.FitColumnsToContent(150);
  Assert.AreEqual(FList.ContentWidth(0), Integer(FList.Columns[0].Width), 'nach Inhalt');
  Assert.AreEqual(TAtlasScaling.ToDevice(150, FList.CurrentPPI), Integer(FList.Columns[2].Width), 'Obergrenze');
  Assert.AreEqual(FList.ClientWidth - FList.Columns[0].Width - FList.Columns[2].Width,
    Integer(FList.Columns[1].Width), 'füllende Spalte nimmt den Rest');
end;

procedure TAtlasListViewTests.CompareNaturalTreatsDigitsAsNumbers;
begin
  Assert.IsTrue(TAtlasListView.CompareNatural('9 %', '15 %') < 0, '9 vor 15');
  Assert.IsTrue(TAtlasListView.CompareNatural('2533 / 16000', '1245 / 16000') > 0, '2533 nach 1245');
  Assert.IsTrue(TAtlasListView.CompareNatural('Datei2', 'datei10') < 0, 'ohne Groß-/Kleinschreibung');
  Assert.AreEqual(0, TAtlasListView.CompareNatural('007', '7'), 'führende Nullen');
  Assert.IsTrue(TAtlasListView.CompareNatural('abc', 'abcd') < 0, 'kürzer zuerst');
  Assert.IsTrue(TAtlasListView.CompareNatural('', 'a') < 0, 'leer zuerst');
end;

procedure TAtlasListViewTests.ColumnClickSortsAndSecondClickReverses;
begin
  FList.AddColumn('Auslöser', 100);
  FList.AddColumn('Anteil', 60);
  AddRow(['b', '15 %'], 0);
  AddRow(['a', '9 %'], 1);
  AddRow(['c', '100 %'], 2);
  FList.Sortable := True;
  TListViewAccess(FList).ColClick(FList.Columns[1]);
  Assert.AreEqual('9 %,15 %,100 %', Column(1), 'aufsteigend');
  Assert.AreEqual(1, FList.SortColumn);
  Assert.IsFalse(FList.SortDescending);
  TListViewAccess(FList).ColClick(FList.Columns[1]);
  Assert.AreEqual('100 %,15 %,9 %', Column(1), 'zweiter Klick kehrt um');
  Assert.IsTrue(FList.SortDescending);
  TListViewAccess(FList).ColClick(FList.Columns[0]);
  Assert.AreEqual('a,b,c', Column(0), 'andere Spalte wieder aufsteigend');
end;

procedure TAtlasListViewTests.MarkSortedSetsArrowWithoutMovingRows;
var
  mItem: THDItem;
begin
  FList.AddColumn('Name', 100);
  FList.AddColumn('Size', 60);
  AddRow(['b', '1,7 MB'], 0);
  AddRow(['a', '454 KB'], 1);
  FList.HandleNeeded;
  FList.MarkSorted(1, True);
  Assert.AreEqual('b,a', Column(0), 'Zeilen bleiben stehen');
  Assert.AreEqual(1, FList.SortColumn);
  Assert.IsTrue(FList.SortDescending);
  mItem := Default(THDItem);
  mItem.Mask := HDI_FORMAT;
  Header_GetItem(ListView_GetHeader(FList.Handle), 1, mItem);
  Assert.IsTrue(mItem.fmt and HDF_SORTDOWN <> 0, 'Pfeil abwärts');
end;

procedure TAtlasListViewTests.SortTieKeepsOrderInBothDirections;
begin
  FList.AddColumn('Name', 100);
  FList.AddColumn('Wert', 60);
  AddRow(['x', '1'], 2);
  AddRow(['y', '2'], 0);
  AddRow(['x', '1'], 1);
  FList.SortBy(0, False);
  Assert.AreEqual(2, Integer(NativeInt(FList.Items[0].Data)), 'aufsteigend: alte Reihenfolge');
  Assert.AreEqual(1, Integer(NativeInt(FList.Items[1].Data)));
  FList.SortBy(0, True);
  Assert.AreEqual('y', FList.Items[0].Caption, 'absteigend');
  Assert.AreEqual(2, Integer(NativeInt(FList.Items[1].Data)), 'absteigend: Gleichstand bleibt');
  Assert.AreEqual(1, Integer(NativeInt(FList.Items[2].Data)));
end;

procedure TAtlasListViewTests.TryParseQuantityReadsNumbersWithUnits;
var
  mValue: Double;
begin
  Assert.IsTrue(TAtlasListView.TryParseQuantity('1,7 MB', mValue), 'MB');
  Assert.AreEqual(Double(1.7 * 1048576), mValue, 1, 'MB in Bytes');
  Assert.IsTrue(TAtlasListView.TryParseQuantity('454 KB', mValue), 'KB');
  Assert.AreEqual(Double(454 * 1024), mValue, 0.5);
  Assert.IsTrue(TAtlasListView.TryParseQuantity('12 ms', mValue), 'ms');
  Assert.AreEqual(Double(0.012), mValue, 0.0000001);
  Assert.IsTrue(TAtlasListView.TryParseQuantity('-3', mValue), 'negativ');
  Assert.AreEqual(Double(-3), mValue, 0);
  Assert.IsTrue(TAtlasListView.TryParseQuantity('9 %', mValue), 'Prozent');
  Assert.IsTrue(TAtlasListView.TryParseQuantity('1.5', mValue), 'Punkt');
  Assert.AreEqual(Double(1.5), mValue, 0);
  Assert.IsFalse(TAtlasListView.TryParseQuantity('Datei2', mValue), 'Text');
  Assert.IsFalse(TAtlasListView.TryParseQuantity('2533 / 16000', mValue), 'Bruch');
  Assert.IsTrue(TAtlasListView.TryParseQuantity('1.234.567', mValue), 'Tausenderpunkte');
  Assert.AreEqual(Double(1234567), mValue, 0);
  Assert.IsTrue(TAtlasListView.TryParseQuantity('1.234,5 KB', mValue), 'deutsch mit Tausenderpunkt');
  Assert.AreEqual(Double(1234.5 * 1024), mValue, 0.001);
  Assert.IsTrue(TAtlasListView.TryParseQuantity('1,234.5 KB', mValue), 'englisch mit Tausenderkomma');
  Assert.AreEqual(Double(1234.5 * 1024), mValue, 0.001);
  Assert.IsFalse(TAtlasListView.TryParseQuantity('1,2,3.4.5', mValue), 'Dezimaltrenner doppelt');
  Assert.IsFalse(TAtlasListView.TryParseQuantity('', mValue), 'leer');
  Assert.IsFalse(TAtlasListView.TryParseQuantity('3,', mValue), 'endet auf Trennzeichen');
end;

procedure TAtlasListViewTests.CompareCellTextsSortsSizesByBytes;
begin
  Assert.IsTrue(TAtlasListView.CompareCellTexts('454 KB', '1,7 MB') < 0, 'KB vor MB');
  Assert.IsTrue(TAtlasListView.CompareCellTexts('1,15', '1,7') < 0, 'Dezimalstellen als Wert');
  Assert.IsTrue(TAtlasListView.CompareCellTexts('-5', '3') < 0, 'negativ zuerst');
  Assert.IsTrue(TAtlasListView.CompareCellTexts('Beta', 'alpha') > 0, 'Text ohne Groß-/Kleinschreibung');
  Assert.IsTrue(TAtlasListView.CompareCellTexts('Datei2', 'Datei10') < 0, 'natürlich');
  Assert.IsTrue(TAtlasListView.CompareCellTexts('1.234,5 KB', '999,0 KB') > 0, 'Tausenderpunkt (de)');
  Assert.IsTrue(TAtlasListView.CompareCellTexts('1,234.5 KB', '999.0 KB') > 0, 'Tausenderkomma (en)');
  // Zahlen vor Text, auch wenn der Text natürlich davor käme: transitiv.
  Assert.IsTrue(TAtlasListView.CompareCellTexts('10', '1a') < 0, 'Zahl vor Text');
  Assert.IsTrue(TAtlasListView.CompareCellTexts('1a', '2') > 0, 'Text nach Zahl');
end;

procedure TAtlasListViewTests.SortRequested(Sender: TObject; AColumn: Integer; ADescending: Boolean);
begin
  FRequests := FRequests + Format('%d:%s;', [AColumn, BoolToStr(ADescending, True)]);
end;

procedure TAtlasListViewTests.VirtualListAsksDataSource;
begin
  FList.AddColumn('Name', 100);
  FList.AddColumn('Wert', 60);
  FList.OwnerData := True;
  FList.HandleNeeded;
  FList.Sortable := True;
  TListViewAccess(FList).ColClick(FList.Columns[1]);
  Assert.AreEqual('', FRequests, 'ohne Handler keine Anfrage');
  FList.OnSortRequest := SortRequested;
  TListViewAccess(FList).ColClick(FList.Columns[0]);
  TListViewAccess(FList).ColClick(FList.Columns[0]);
  Assert.AreEqual('0:False;0:True;', FRequests);
  Assert.AreEqual(0, FList.SortColumn);
  Assert.IsTrue(FList.SortDescending);
end;

procedure TAtlasListViewTests.ResortAppliesSortAfterRefill;
begin
  FList.AddColumn('Name', 100);
  FList.Resort;
  AddRow(['b'], 0);
  AddRow(['a'], 1);
  Assert.AreEqual('b,a', Column(0), 'ohne Sortierung bleibt die Reihenfolge');
  FList.SortBy(0, True);
  FList.Items.Clear;
  AddRow(['a'], 0);
  AddRow(['c'], 1);
  AddRow(['b'], 2);
  FList.Resort;
  Assert.AreEqual('c,b,a', Column(0), 'nach neuem Füllen');
end;

procedure TAtlasListViewTests.RowOfKeepsPositionAfterSort;
begin
  FList.AddColumn('Name', 100);
  AddRow(['c'], 0);
  AddRow(['a'], 0);
  AddRow(['b'], 0);
  Assert.AreEqual(-1, FList.RowOf(nil), 'nil');
  FList.SortBy(0, False);
  Assert.AreEqual('a,b,c', Column(0));
  Assert.AreEqual(1, FList.RowOf(FList.Items[0]), 'a wurde als zweite angefügt');
  Assert.AreEqual(0, FList.RowOf(FList.Items[2]), 'c als erste');
  Assert.AreEqual('b', FList.ItemOfRow(2).Caption);
  Assert.IsNull(FList.ItemOfRow(3), 'außerhalb');
  FList.SelectDataRow(0);
  Assert.AreEqual('c', FList.Selected.Caption);
  Assert.AreEqual(0, FList.SelectedRow);
  FList.Items.Clear;
  AddRow(['neu'], 0);
  Assert.AreEqual(0, FList.RowOf(FList.Items[0]), 'nach Clear wieder ab null');
end;

type
  /// <summary>Eigene Zeilenklasse für OnCreateItemClass.</summary>
  TOwnListItem = class(TListItem);

procedure TAtlasListViewTests.OwnItemClass(Sender: TCustomListView; var ItemClass: TListItemClass);
begin
  ItemClass := TOwnListItem;
end;

procedure TAtlasListViewTests.OwnItemClassStillHonoured;
begin
  FList.AddColumn('Name', 100);
  FList.OnCreateItemClass := OwnItemClass;
  AddRow(['b'], 0);
  AddRow(['a'], 0);
  Assert.IsTrue(FList.Items[0] is TOwnListItem, 'eigene Klasse');
  Assert.AreEqual(1, FList.RowOf(FList.Items[1]), 'RowOf nimmt dann Index');
end;

procedure TAtlasListViewTests.SortedOrderForVirtualSources;
const
  cCells: array[0..3] of string = ('1,7 MB', '454 KB', '454 KB', '2 KB');
var
  mOrder: TArray<Integer>;
  mCell: TAtlasCellText;
begin
  mCell :=
    function(ARow, AColumn: Integer): string
    begin
      Result := cCells[ARow];
    end;
  mOrder := TAtlasListView.SortedOrder(4, mCell, 0, False);
  Assert.AreEqual('3,1,2,0', Format('%d,%d,%d,%d', [mOrder[0], mOrder[1], mOrder[2], mOrder[3]]), 'aufsteigend');
  mOrder := TAtlasListView.SortedOrder(4, mCell, 0, True);
  Assert.AreEqual('0,1,2,3', Format('%d,%d,%d,%d', [mOrder[0], mOrder[1], mOrder[2], mOrder[3]]),
    'absteigend, Gleichstand stabil');
  Assert.AreEqual(0, Integer(Length(TAtlasListView.SortedOrder(0, mCell, 0, False))), 'leer');
  mOrder := nil;
end;

procedure TAtlasListViewTests.RowsTextJoinsCellsWithTab;
var
  mRows: TArray<string>;
begin
  FList.AddColumn('Name', 100);
  FList.AddColumn('Wert', 100);
  AddRow(['a', '1'], 0);
  AddRow(['b'], 1);
  mRows := TAtlasListView.RowsText(FList);
  Assert.AreEqual(2, Integer(Length(mRows)));
  Assert.AreEqual('a'#9'1', mRows[0]);
  Assert.AreEqual('b', mRows[1]);
  mRows := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasListViewTests);

end.
