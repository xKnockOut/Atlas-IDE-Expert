unit Atlas.Vcl.Controls.ListView.Tests;

// Liste der Atlas-Fenster (#2063): Spaltenbreiten in logischen Pixeln, nach
// einem DPI-Wechsel genau einmal skaliert (nicht doppelt), Sonderbreiten
// unverändert, Berichtsansicht ohne eigene Farben; die füllende Spalte nimmt
// die übrige Breite und wächst mit der Liste; Spalten nach Inhalt, Sortieren
// per Spaltenkopf (Vergleich in Atlas.Vcl.Controls.ListView.Sort.Tests); gepuffertes Zeichnen bleibt an, auch
// wenn die VCL die erweiterten Stile neu setzt. WM_ERASEBKGND füllt nichts am
// Bildschirm (#3883), TAtlasListRows.InvalidateRowIn macht nur die eine Zeile ungültig;
// Gruppenköpfe in Grund und Schrift der Liste statt in der Systemfarbe von Windows.

interface

uses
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
    procedure ColumnClickSortsAndSecondClickReverses;
    [Test]
    procedure SortTieKeepsOrderInBothDirections;
    [Test]
    procedure VirtualListAsksDataSource;
    [Test]
    procedure ResortAppliesSortAfterRefill;
    [Test]
    procedure RowOfKeepsPositionAfterSort;
    [Test]
    procedure OwnItemClassStillHonoured;
    [Test]
    procedure MarkSortedSetsArrowWithoutMovingRows;
    [Test]
    procedure RowsTextJoinsCellsWithTab;
    [Test]
    procedure DoubleBufferSurvivesStyleChanges;
    [Test]
    procedure SelectRowSelectsAndFocusesInsideTheRows;
    [Test]
    procedure FillColumnWithoutWindowCreatesNone;
    [Test]
    procedure GroupHeaderColorsReadableOnDarkGround;
    [Test]
    procedure GroupHeaderTextFindsGroupById;
    [Test]
    procedure GroupHeaderIsDrawnByTheList;
    [Test]
    procedure EraseLeavesTheBackgroundToTheBufferedPaint;
    [Test]
    procedure InvalidateRowMarksOnlyThatRow;
  end;

implementation

uses
  Winapi.Windows, // Inline-Funktion ListView_GetExtendedListViewStyle (H2443)
  Winapi.Messages,
  Winapi.CommCtrl,
  System.Types, // dieselbe Inline-Funktion (H2443)
  System.Classes,
  System.SysUtils,
  Vcl.Graphics,
  Vcl.Controls,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Scaling,
  Atlas.Vcl.Controls.Internals.ListViewGroups,
  Atlas.Vcl.Controls.ListView.Rows;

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

procedure TAtlasListViewTests.GroupHeaderColorsReadableOnDarkGround;
const
  cDarkBack = TColor($00202020);
  cLightText = TColor($00E0E0E0);
var
  mColors: TAtlasGroupHeaderColors;
begin
  // Windows malte den Kopf dunkelblau auf den dunklen Grund des IDE-Stils.
  mColors := TAtlasListGroups.HeaderColors(cDarkBack, cLightText);
  Assert.AreEqual(Integer(cDarkBack), Integer(mColors.Back), 'Grund der Liste');
  Assert.AreEqual(Integer(cLightText), Integer(mColors.Text), 'Schrift der Liste');
  Assert.IsTrue(TAtlasColorMath.Contrast(TAtlasColor(mColors.Text), TAtlasColor(mColors.Back)) >= 4.5,
    'Text lesbar');
  Assert.AreNotEqual(Integer(mColors.Back), Integer(mColors.Line), 'Linie sichtbar');
  mColors := TAtlasListGroups.HeaderColors(clWhite, clBlack);
  Assert.IsTrue(TAtlasColorMath.Contrast(TAtlasColor(mColors.Text), TAtlasColor(mColors.Back)) >= 4.5,
    'hell lesbar');
end;

procedure TAtlasListViewTests.GroupHeaderTextFindsGroupById;
var
  mGroup: TListGroup;
begin
  mGroup := FList.Groups.Add;
  mGroup.GroupID := 3;
  mGroup.Header := 'Embarcadero · 2';
  Assert.AreEqual('Embarcadero · 2', TAtlasListGroups.HeaderText(FList, 3));
  Assert.AreEqual('', TAtlasListGroups.HeaderText(FList, 7), 'unbekannte Gruppe');
end;

procedure TAtlasListViewTests.GroupHeaderIsDrawnByTheList;
var
  mDraw: TNMLVCustomDraw;
  mBitmap: TBitmap;
  mGroup: TListGroup;
  mItem: TListItem;
begin
  FList.AddColumn('Name', 100);
  FList.GroupView := True;
  mGroup := FList.Groups.Add;
  mGroup.GroupID := 0;
  mGroup.Header := 'Embarcadero · 1';
  mItem := FList.Items.Add;
  mItem.Caption := 'Delphi VCL';
  mItem.GroupID := 0;
  FList.HandleNeeded;
  mBitmap := TBitmap.Create;
  try
    mBitmap.SetSize(200, 30);
    mDraw := Default(TNMLVCustomDraw);
    mDraw.nmcd.hdr.hwndFrom := FList.Handle;
    mDraw.nmcd.hdr.code := NM_CUSTOMDRAW;
    mDraw.nmcd.hdc := mBitmap.Canvas.Handle;
    mDraw.nmcd.dwDrawStage := CDDS_PREPAINT;
    mDraw.rcText := TRect.Create(0, 0, 200, 30);
    // Die Liste selbst: Gruppen werden nur gemeldet, wenn sie um die Einträge bittet.
    Assert.AreNotEqual<NativeInt>(0, FList.Perform(CN_NOTIFY, 0, LPARAM(@mDraw)) and CDRF_NOTIFYITEMDRAW,
      'Einträge und Gruppen angefordert');
    // Der Kopf: selbst gezeichnet, Windows malt nichts mehr.
    mDraw.dwItemType := LVCDI_GROUP;
    mDraw.nmcd.dwItemSpec := 0;
    Assert.AreEqual<NativeInt>(CDRF_SKIPDEFAULT, FList.Perform(CN_NOTIFY, 0, LPARAM(@mDraw)), 'Kopf gezeichnet');
  finally
    mBitmap.Free;
  end;
end;

procedure TAtlasListViewTests.FillColumnWithoutWindowCreatesNone;
var
  mFixed: Integer;
begin
  // Baseline-Ansicht: FillColumn im Konstruktor legte über ClientWidth das Fenster samt Eltern an,
  // deren CreateWnd griff auf noch fehlende Teile zu (Zugriffsverletzung).
  FList.AddColumn('Name', 100);
  FList.AddColumn('Rest', 50);
  FList.FillColumn(1, 40);
  Assert.IsFalse(FList.HandleAllocated, 'kein Fenster angelegt');
  Assert.IsFalse(FForm.HandleAllocated, 'kein Elternfenster angelegt');
  FList.HandleNeeded;
  mFixed := FList.Columns[0].Width;
  Assert.AreEqual(FList.ClientWidth - mFixed, Integer(FList.Columns[1].Width), 'mit Fenster angepasst');
end;

procedure TAtlasListViewTests.EraseLeavesTheBackgroundToTheBufferedPaint;
var
  mBitmap: Vcl.Graphics.TBitmap;
  mResult: LRESULT;
  mPixel: TColor;
begin
  // Unter dem dunklen Thema füllte das Löschen die ganze Liste am Bildschirm vorbei am Puffer, danach kamen erst
  // die Zeilen: Jeder Klick und jedes Überfahren blitzte (#3883). Den Grund malt die Liste gepuffert selbst.
  FList.Color := clLime;
  FList.AddColumn('Name', 100);
  AddRow(['eins'], 0);
  FList.HandleNeeded;
  mBitmap := Vcl.Graphics.TBitmap.Create;
  try
    mBitmap.SetSize(FList.ClientWidth, FList.ClientHeight);
    mBitmap.Canvas.Brush.Color := clRed;
    mBitmap.Canvas.FillRect(TRect.Create(0, 0, mBitmap.Width, mBitmap.Height));
    // Gesperrt bleibt der DC gültig, auch wenn die Liste dabei Nachrichten bekommt (FreeMemoryContexts).
    mBitmap.Canvas.Lock;
    try
      mResult := FList.Perform(WM_ERASEBKGND, WPARAM(mBitmap.Canvas.Handle), 0);
    finally
      mBitmap.Canvas.Unlock;
    end;
    mPixel := ColorToRGB(mBitmap.Canvas.Pixels[4, mBitmap.Height - 2]);
  finally
    mBitmap.Free;
  end;
  Assert.AreEqual(Integer(ColorToRGB(clRed)), Integer(mPixel), 'nichts gefüllt');
  Assert.AreEqual(Integer(1), Integer(mResult), 'als gelöscht beantwortet');
end;

procedure TAtlasListViewTests.InvalidateRowMarksOnlyThatRow;
var
  mRow, mDirty: TRect;
begin
  FList.AddColumn('Name', 100);
  AddRow(['eins'], 0);
  AddRow(['zwei'], 1);
  AddRow(['drei'], 2);
  FForm.Show;
  ValidateRect(FList.Handle, nil);
  TAtlasListRows.InvalidateRowIn(FList, 1);
  mRow := Default(TRect);
  ListView_GetItemRect(FList.Handle, 1, mRow, LVIR_BOUNDS);
  mDirty := Default(TRect);
  Assert.IsTrue(GetUpdateRect(FList.Handle, mDirty, False), 'Zeile ungültig');
  Assert.IsTrue(mDirty.Top >= mRow.Top, 'nichts über der Zeile');
  Assert.IsTrue(mDirty.Bottom <= mRow.Bottom, 'nichts unter der Zeile');
  // Außerhalb der Zeilen geschieht nichts.
  ValidateRect(FList.Handle, nil);
  TAtlasListRows.InvalidateRowIn(FList, 5);
  TAtlasListRows.InvalidateRowIn(FList, -1);
  Assert.IsFalse(GetUpdateRect(FList.Handle, mDirty, False), 'nichts ungültig');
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
  Assert.AreNotEqual(0, Integer(mItem.fmt and HDF_SORTDOWN), 'Pfeil abwärts');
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
