unit Atlas.IDE.VersionControl.LocalHistory.Hosting.Frame.Tests;

// Fenster „Atlas-Lokaler Verlauf“ (#4005): Zustände, beide Listen, Befehle, Tasten, Umbruch und Höhen in den Breiten
// 260, 328 und 900.

interface

uses
  System.Classes,
  System.UITypes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.Menus,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Plan,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.View,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Frame;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistoryFrameTests = class
  private
    FForm: TForm;
    FFrame: TAtlasLocalHistoryFrame;
    FView: TAtlasLocalHistoryView;
    FCalls: string;
    FLanguage: TAtlasLanguage;
    /// <summary>Rückrufe, die FCalls schreiben.</summary>
    function Handlers: TAtlasLocalHistoryHandlers;
    /// <summary>Zeigt FView in einem Fenster dieser Größe.</summary>
    procedure ShowSized(AWidth, AHeight: Integer);
    /// <summary>Prüft, dass kein sichtbares Element der Zeile ARow rechts abgeschnitten ist.</summary>
    procedure CheckInside(ARow: TWinControl);
    /// <summary>Prüft, dass Zeitleiste, Ziehleiste, Dateien, Status- und Tastenzeile untereinander stehen.</summary>
    procedure CheckOrder;
    /// <summary>Eintrag von AMenu mit dem Kürzel AShortCut.</summary>
    function ItemOf(AMenu: TPopupMenu; AShortCut: TShortCut): TMenuItem;
    /// <summary>Drückt AKey in AList.</summary>
    procedure Press(AList: TWinControl; AKey: Word);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ShowsStandsAndFiles;
    [Test]
    procedure ExplainsEmptyStates;
    [Test]
    procedure NoticeAppearsAboveTheStands;
    [Test]
    procedure ShowingReportsNothing;
    [Test]
    procedure ChosenStandIsReported;
    [Test]
    procedure SelectionFollowsItsStand;
    [Test]
    procedure FileSelectionStaysByName;
    /// <summary>Auch die Wahl einer Datei hält den gezeigten Stand fest (#4346).</summary>
    [Test]
    procedure ChosenFileKeepsTheStand;
    [Test]
    procedure FirstComparableFileIsSelected;
    [Test]
    procedure CommandsFollowTheFile;
    [Test]
    procedure BusyLocksTheCommands;
    [Test]
    procedure ButtonsRunTheirCommands;
    [Test]
    procedure EnterAndDoubleClickCompare;
    [Test]
    procedure ShortcutsBelongToTheirLists;
    [Test]
    procedure FilterAndSearchAreReported;
    [Test]
    procedure EnterInTheSearchGoesToTheStands;
    [Test]
    procedure HiddenFiltersFilterNothing;
    [Test]
    procedure KnownQueryIsTakenOver;
    [Test]
    procedure VisibilityIsReported;
    [Test]
    procedure FocusGoesToTheSearch;
    [Test]
    procedure TabOrderFollowsTheWindow;
    [Test]
    procedure CellsAreTinted;
    [Test]
    procedure HintsNameThePath;
    [Test]
    procedure WideWindowNeedsOneRowEach;
    [Test]
    procedure NarrowWindowWrapsBothRows;
    [Test]
    procedure SmallestWidthCutsNothing;
    [Test]
    procedure FilesGiveWayFirst;
    [Test]
    procedure TooLowWindowScrolls;
    [Test]
    procedure DraggedHeightReturns;
    [Test]
    procedure UnboundFrameStaysQuiet;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  Vcl.ComCtrls,
  Vcl.Graphics,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.Vcl.Theme.Service,
  Atlas.Vcl.Controls.BarCustomizer;

const
  cNewest = 7;
  cMiddle = 5;
  cOldest = 2;

/// <summary>Stand AId, AMinutes Minuten nach 14 Uhr.</summary>
function Entry(AId, AMinutes: Integer; AKind: TAtlasLocalHistoryKind; ACount: Integer): TAtlasLocalHistoryEntry;
begin
  Result := Default(TAtlasLocalHistoryEntry);
  Result.Id := AId;
  Result.TimeUtc := EncodeDate(2026, 12, 22) + EncodeTime(12, AMinutes, 0, 0);
  Result.Kind := AKind;
  Result.FileCount := ACount;
end;

/// <summary>Datei ARelative mit dem Unterschied ADifference.</summary>
function FileRow(const ARelative: string; ADifference: TAtlasLocalHistoryDifference): TAtlasLocalHistoryFileRow;
begin
  Result := Default(TAtlasLocalHistoryFileRow);
  Result.FileName := 'C:\Kasse\' + ARelative;
  Result.Relative := ARelative;
  Result.Known := ADifference <> TAtlasLocalHistoryDifference.Created;
  Result.OfEntry := True;
  Result.Measure.Difference := ADifference;
  Result.Measure.Added := 8;
  Result.Measure.Removed := 2;
end;

{ TAtlasLocalHistoryFrameTests }

procedure TAtlasLocalHistoryFrameTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FCalls := '';
  FView := Default(TAtlasLocalHistoryView);
  FView.Phase := TAtlasLocalHistoryPhase.Ready;
  FView.Root := 'C:\Kasse';
  FView.NowUtc := EncodeDate(2026, 12, 22) + EncodeTime(13, 0, 0, 0);
  FView.Entries := [Entry(cNewest, 52, TAtlasLocalHistoryKind.TestsRed, 3),
    Entry(cMiddle, 40, TAtlasLocalHistoryKind.Saved, 1), Entry(cOldest, 31, TAtlasLocalHistoryKind.BuildOk, 0)];
  FView.Totals.Stands := 3;
  FView.Totals.Marks := 2;
  FView.Totals.Days := 1;
  FView.Selected := cNewest;
  FView.FilesOf := cNewest;
  FView.Files := [FileRow('Kasse.Beleg.pas', TAtlasLocalHistoryDifference.Changed),
    FileRow('Kasse.Neu.pas', TAtlasLocalHistoryDifference.Created),
    FileRow('Kasse.Weg.pas', TAtlasLocalHistoryDifference.Gone)];
  FForm := TForm.CreateNew(nil);
  FForm.Width := 1000;
  FForm.Height := 800;
  FFrame := TAtlasLocalHistoryFrame.Create(FForm);
  FFrame.Parent := FForm;
  FFrame.SetBounds(0, 0, 480, 520);
  FFrame.Bind(Handlers);
  FForm.Show;
  FFrame.HandleNeeded;
  FFrame.ShowView(FView);
  FCalls := '';
end;

procedure TAtlasLocalHistoryFrameTests.TearDown;
begin
  FreeAndNil(FForm);
  FFrame := nil;
  FView := Default(TAtlasLocalHistoryView);
  FCalls := '';
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasLocalHistoryFrameTests.Handlers: TAtlasLocalHistoryHandlers;
begin
  Result := Default(TAtlasLocalHistoryHandlers);
  Result.Shown :=
    procedure(AVisible: Boolean)
    begin
      FCalls := FCalls + 'zu sehen ' + BoolToStr(AVisible, True) + '|';
    end;
  Result.Query :=
    procedure(AQuery: TAtlasLocalHistoryQuery)
    begin
      FView.Query := AQuery;
      FCalls := FCalls + Format('Filter %d %s|', [Ord(AQuery.Show), AQuery.Search]);
      FFrame.ShowView(FView);
    end;
  Result.Select :=
    procedure(AId: Integer)
    begin
      FCalls := FCalls + Format('Stand %d|', [AId]);
    end;
  Result.Refresh :=
    procedure
    begin
      FCalls := FCalls + 'neu lesen|';
    end;
  Result.Compare :=
    procedure(ARow: TAtlasLocalHistoryFileRow)
    begin
      FCalls := FCalls + 'vergleichen ' + ARow.Relative + '|';
    end;
  Result.SetMark :=
    procedure
    begin
      FCalls := FCalls + 'Marke|';
    end;
  Result.Restore :=
    procedure(AFileName: string)
    begin
      FCalls := FCalls + 'zurück ' + AFileName + '|';
    end;
end;

procedure TAtlasLocalHistoryFrameTests.ShowSized(AWidth, AHeight: Integer);
begin
  FFrame.SetBounds(0, 0, AWidth, AHeight);
  FFrame.ShowView(FView);
end;

procedure TAtlasLocalHistoryFrameTests.CheckInside(ARow: TWinControl);
var
  mIndex: Integer;
begin
  Assert.IsTrue(ARow.Left + ARow.Width <= FFrame.Width, 'Zeile ragt hinaus');
  for mIndex := 0 to ARow.ControlCount - 1 do
  begin
    Assert.IsTrue(ARow.Controls[mIndex].Left + ARow.Controls[mIndex].Width <= ARow.Width,
      Format('Element %d ragt rechts hinaus', [mIndex]));
    Assert.IsTrue(ARow.Controls[mIndex].Top + ARow.Controls[mIndex].Height <= ARow.Height,
      Format('Element %d ragt unten hinaus', [mIndex]));
  end;
end;

procedure TAtlasLocalHistoryFrameTests.CheckOrder;
begin
  Assert.IsTrue(FFrame.Parts.Entries.Top < FFrame.Parts.Splitter.Top, 'Ziehleiste');
  Assert.IsTrue(FFrame.Parts.Splitter.Top < FFrame.Parts.Lower.Top, 'Dateien');
  Assert.IsTrue(FFrame.Parts.Lower.Top < FFrame.Parts.Status.Top, 'Statuszeile');
  Assert.IsTrue(FFrame.Parts.Status.Top < FFrame.Parts.Keys.Top, 'Tastenzeile');
end;

function TAtlasLocalHistoryFrameTests.ItemOf(AMenu: TPopupMenu; AShortCut: TShortCut): TMenuItem;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to AMenu.Items.Count - 1 do
  begin
    if AMenu.Items[mIndex].ShortCut = AShortCut then
    begin
      Result := AMenu.Items[mIndex];
    end;
  end;
  Assert.IsTrue(Result <> nil, 'Eintrag mit diesem Kürzel fehlt');
end;

procedure TAtlasLocalHistoryFrameTests.Press(AList: TWinControl; AKey: Word);
var
  mKey: Word;
begin
  mKey := AKey;
  (AList as TListView).OnKeyDown(AList, mKey, []);
  Assert.AreEqual(0, Integer(mKey), 'Taste nicht behandelt');
end;

procedure TAtlasLocalHistoryFrameTests.ShowsStandsAndFiles;
begin
  Assert.AreEqual(3, Integer(FFrame.Parts.Entries.Items.Count));
  Assert.AreEqual(TAtlasLocalHistoryCells.Time(FView.Entries[0].TimeUtc, FView.NowUtc),
    FFrame.Parts.Entries.Items[0].Caption);
  Assert.AreEqual('◆ Tests rot', FFrame.Parts.Entries.Items[0].SubItems[0]);
  Assert.AreEqual('3', FFrame.Parts.Entries.Items[0].SubItems[1]);
  Assert.AreEqual('–', FFrame.Parts.Entries.Items[2].SubItems[1]);
  Assert.AreEqual(0, FFrame.Parts.Entries.ItemIndex);
  Assert.AreEqual(3, Integer(FFrame.Parts.Files.Items.Count));
  Assert.AreEqual('Kasse.Beleg.pas', FFrame.Parts.Files.Items[0].Caption);
  Assert.AreEqual('+8 −2', FFrame.Parts.Files.Items[0].SubItems[0]);
  Assert.AreEqual(TAtlasLocalHistoryCells.FilesHead(FView), string(FFrame.Parts.Title.Caption));
  Assert.AreEqual(TAtlasLocalHistoryCells.Status(FView), string(FFrame.Parts.Status.Caption));
  Assert.IsFalse(FFrame.Parts.Empty.Visible);
  Assert.IsFalse(FFrame.Parts.NoFiles.Visible);
end;

procedure TAtlasLocalHistoryFrameTests.ExplainsEmptyStates;
var
  mPhase: TAtlasLocalHistoryPhase;
begin
  FView.Entries := nil;
  FView.Totals := Default(TAtlasLocalHistoryTotals);
  FView.Selected := 0;
  FView.FilesOf := 0;
  FView.Files := nil;
  for mPhase := Low(TAtlasLocalHistoryPhase) to High(TAtlasLocalHistoryPhase) do
  begin
    FView.Phase := mPhase;
    FFrame.ShowView(FView);
    Assert.IsTrue(FFrame.Parts.Empty.Visible);
    Assert.IsFalse(FFrame.Parts.Entries.Visible);
    Assert.AreEqual(TAtlasLocalHistoryCells.EmptyList(FView), string(FFrame.Parts.Empty.Caption));
    Assert.IsFalse(FFrame.Parts.Compare.Enabled);
    Assert.IsFalse(FFrame.Parts.Restore.Enabled);
    Assert.AreEqual(Ord(mPhase = TAtlasLocalHistoryPhase.Ready), Ord(FFrame.Parts.Mark.Enabled));
  end;
end;

procedure TAtlasLocalHistoryFrameTests.NoticeAppearsAboveTheStands;
begin
  Assert.IsFalse(FFrame.Parts.Notice.Visible);
  FView.LastError := 'Datenträger voll';
  FFrame.ShowView(FView);
  Assert.IsTrue(FFrame.Parts.Notice.Visible);
  Assert.IsTrue(string(FFrame.Parts.Notice.Caption).Contains('Datenträger voll'));
  Assert.AreEqual(Integer(TAtlasUiTheme.TextColor(TAtlasSignalKind.Error)), Integer(FFrame.Parts.Notice.Font.Color));
  Assert.IsTrue(FFrame.Parts.Notice.Top >= FFrame.Parts.Filters.Top + FFrame.Parts.Filters.Height);
  Assert.IsTrue(FFrame.Parts.Entries.Top >= FFrame.Parts.Notice.Top + FFrame.Parts.Notice.Height);
  FView.Message := 'Zwei Dateien sind auf dem Stand.';
  FFrame.ShowView(FView);
  Assert.AreEqual(Integer(TAtlasUiTheme.SystemColor(FFrame.Parts.Notice, clWindowText)),
    Integer(FFrame.Parts.Notice.Font.Color));
  FView.Message := '';
  FView.LastError := '';
  FFrame.ShowView(FView);
  Assert.IsFalse(FFrame.Parts.Notice.Visible);
end;

procedure TAtlasLocalHistoryFrameTests.ShowingReportsNothing;
begin
  FView.Selected := cMiddle;
  FView.Files := nil;
  FView.FilesOf := 0;
  FFrame.ShowView(FView);
  FView.Entries := nil;
  FFrame.ShowView(FView);
  Assert.AreEqual('', FCalls);
end;

procedure TAtlasLocalHistoryFrameTests.ChosenStandIsReported;
begin
  FFrame.Parts.Entries.ItemIndex := 1;
  Assert.AreEqual('Stand 5|', FCalls);
end;

procedure TAtlasLocalHistoryFrameTests.SelectionFollowsItsStand;
begin
  FView.Selected := cMiddle;
  FFrame.ShowView(FView);
  Assert.AreEqual(1, FFrame.Parts.Entries.ItemIndex);
  FView.Entries := [Entry(cNewest + 1, 55, TAtlasLocalHistoryKind.Saved, 1)] + FView.Entries;
  FFrame.ShowView(FView);
  Assert.AreEqual(2, FFrame.Parts.Entries.ItemIndex);
  FView.Selected := 0;
  FFrame.ShowView(FView);
  Assert.AreEqual(-1, FFrame.Parts.Entries.ItemIndex);
end;

procedure TAtlasLocalHistoryFrameTests.FileSelectionStaysByName;
begin
  FFrame.Parts.Files.ItemIndex := 1;
  FView.Files := [FileRow('Kasse.Aaa.pas', TAtlasLocalHistoryDifference.Changed)] + FView.Files;
  FFrame.ShowView(FView);
  Assert.AreEqual(2, FFrame.Parts.Files.ItemIndex);
end;

procedure TAtlasLocalHistoryFrameTests.ChosenFileKeepsTheStand;
begin
  FFrame.Parts.Files.ItemIndex := 1;
  Assert.AreEqual(Format('Stand %d|', [FView.Selected]), FCalls);
end;

procedure TAtlasLocalHistoryFrameTests.FirstComparableFileIsSelected;
begin
  FView.Selected := cMiddle;
  FView.FilesOf := cMiddle;
  FView.Files := [FileRow('A.pas', TAtlasLocalHistoryDifference.Gone),
    FileRow('B.pas', TAtlasLocalHistoryDifference.Changed)];
  FFrame.ShowView(FView);
  Assert.AreEqual(1, FFrame.Parts.Files.ItemIndex);
  FView.Files := [FileRow('C.pas', TAtlasLocalHistoryDifference.Gone)];
  FFrame.ShowView(FView);
  Assert.AreEqual(0, FFrame.Parts.Files.ItemIndex);
end;

procedure TAtlasLocalHistoryFrameTests.CommandsFollowTheFile;
begin
  Assert.IsTrue(FFrame.Parts.Compare.Enabled);
  Assert.IsTrue(ItemOf(FFrame.Parts.FilesMenu, ShortCut(Ord('Z'), [ssCtrl])).Enabled);
  // „neu“: vergleichen ja, zurücknehmen nein, denn Atlas löscht nichts.
  FFrame.Parts.Files.ItemIndex := 1;
  Assert.IsTrue(FFrame.Parts.Compare.Enabled);
  Assert.IsFalse(ItemOf(FFrame.Parts.FilesMenu, ShortCut(Ord('Z'), [ssCtrl])).Enabled);
  Assert.IsTrue(FFrame.Parts.Restore.Enabled, 'alle Dateien');
  FFrame.Parts.Files.ItemIndex := 2;
  Assert.IsFalse(FFrame.Parts.Compare.Enabled);
end;

procedure TAtlasLocalHistoryFrameTests.BusyLocksTheCommands;
begin
  FView.Busy := True;
  FFrame.ShowView(FView);
  Assert.IsFalse(FFrame.Parts.Compare.Enabled);
  Assert.IsFalse(FFrame.Parts.Restore.Enabled);
  Assert.IsFalse(FFrame.Parts.Mark.Enabled);
  Assert.IsFalse(ItemOf(FFrame.Parts.EntriesMenu, ShortCut(Ord('Z'), [ssCtrl])).Enabled);
  Press(FFrame.Parts.Files, VK_RETURN);
  Assert.AreEqual('', FCalls);
end;

procedure TAtlasLocalHistoryFrameTests.ButtonsRunTheirCommands;
begin
  FFrame.Parts.Compare.Click;
  FFrame.Parts.Mark.Click;
  Assert.AreEqual('vergleichen Kasse.Beleg.pas|Marke|', FCalls);
  FCalls := '';
  Assert.AreEqual(2, Integer(FFrame.Parts.RestoreMenu.Items.Count));
  FFrame.Parts.RestoreMenu.Items[0].Click;
  FFrame.Parts.RestoreMenu.Items[1].Click;
  Assert.AreEqual('zurück C:\Kasse\Kasse.Beleg.pas|zurück |', FCalls);
end;

procedure TAtlasLocalHistoryFrameTests.EnterAndDoubleClickCompare;
begin
  Press(FFrame.Parts.Entries, VK_RETURN);
  Press(FFrame.Parts.Files, VK_RETURN);
  FFrame.Parts.Entries.OnDblClick(FFrame.Parts.Entries);
  FFrame.Parts.Files.OnDblClick(FFrame.Parts.Files);
  Assert.AreEqual('vergleichen Kasse.Beleg.pas|vergleichen Kasse.Beleg.pas|vergleichen Kasse.Beleg.pas|' +
    'vergleichen Kasse.Beleg.pas|', FCalls);
end;

procedure TAtlasLocalHistoryFrameTests.ShortcutsBelongToTheirLists;
begin
  ItemOf(FFrame.Parts.EntriesMenu, ShortCut(Ord('Z'), [ssCtrl])).Click;
  ItemOf(FFrame.Parts.FilesMenu, ShortCut(Ord('Z'), [ssCtrl])).Click;
  // Marke und Aktualisieren gelten im ganzen Fenster, auch im Suchfeld.
  ItemOf(FFrame.PopupMenu, ShortCut(Ord('M'), [ssCtrl])).Click;
  ItemOf(FFrame.PopupMenu, ShortCut(VK_F5, [])).Click;
  Assert.AreEqual('zurück |zurück C:\Kasse\Kasse.Beleg.pas|Marke|neu lesen|', FCalls);
end;

procedure TAtlasLocalHistoryFrameTests.FilterAndSearchAreReported;
begin
  Assert.AreEqual(6, Integer(FFrame.Parts.Show.Items.Count));
  Assert.AreEqual(0, FFrame.Parts.Show.ItemIndex);
  FFrame.Parts.Show.ItemIndex := Ord(TAtlasLocalHistoryShow.Marks);
  FFrame.Parts.Show.OnChange(FFrame.Parts.Show);
  FFrame.Parts.Search.Edit.Text := ' Beleg ';
  FFrame.Parts.Search.FilterNow;
  FFrame.Parts.Search.FilterNow;
  Assert.AreEqual('Filter 1 |Filter 1 Beleg|', FCalls);
end;

procedure TAtlasLocalHistoryFrameTests.EnterInTheSearchGoesToTheStands;
var
  mKey: Word;
begin
  FForm.Show;
  FFrame.FocusContent;
  FCalls := '';
  FFrame.Parts.Search.Edit.Text := 'Beleg';
  mKey := VK_RETURN;
  FFrame.Parts.Search.Edit.OnKeyDown(FFrame.Parts.Search.Edit, mKey, []);
  Assert.AreEqual('Filter 0 Beleg|', FCalls);
  Assert.IsTrue(FFrame.Parts.Entries.Focused);
  FCalls := '';
  mKey := VK_ESCAPE;
  FFrame.Parts.Search.Edit.OnKeyDown(FFrame.Parts.Search.Edit, mKey, []);
  FFrame.Parts.Search.FilterNow;
  Assert.AreEqual('Filter 0 |', FCalls);
end;

procedure TAtlasLocalHistoryFrameTests.HiddenFiltersFilterNothing;
var
  mIndex: Integer;
  mStore: TAtlasBarStore;
begin
  FFrame.Parts.Show.ItemIndex := Ord(TAtlasLocalHistoryShow.Own);
  FFrame.Parts.Show.OnChange(FFrame.Parts.Show);
  FFrame.Parts.Search.Edit.Text := 'Beleg';
  FFrame.Parts.Search.FilterNow;
  FCalls := '';
  mStore := Default(TAtlasBarStore);
  mStore.Load :=
    function: string
    begin
      Result := '';
    end;
  mStore.Save :=
    procedure(AText: string)
    begin
      // Die Einstellungen bleiben unberührt.
    end;
  for mIndex := 0 to FFrame.ComponentCount - 1 do
  begin
    if FFrame.Components[mIndex] is TAtlasBarCustomizer then
    begin
      TAtlasBarCustomizer(FFrame.Components[mIndex]).SetStore(mStore);
      TAtlasBarCustomizer(FFrame.Components[mIndex]).SetHidden(['show', 'search']);
    end;
  end;
  Assert.AreEqual(Ord(TAtlasLocalHistoryShow.All), Ord(FView.Query.Show));
  Assert.AreEqual('', FView.Query.Search);
  Assert.IsFalse(FFrame.Parts.Show.Visible);
  Assert.IsFalse(FFrame.Parts.Search.Visible);
end;

procedure TAtlasLocalHistoryFrameTests.KnownQueryIsTakenOver;
var
  mFrame: TAtlasLocalHistoryFrame;
begin
  FView.Query.Show := TAtlasLocalHistoryShow.Tests;
  FView.Query.Search := 'Beleg';
  mFrame := TAtlasLocalHistoryFrame.Create(FForm);
  mFrame.Bind(Handlers);
  mFrame.ShowView(FView);
  mFrame.Parent := FForm;
  mFrame.HandleNeeded;
  Assert.AreEqual(Ord(TAtlasLocalHistoryShow.Tests), mFrame.Parts.Show.ItemIndex);
  Assert.AreEqual('Beleg', mFrame.Parts.Search.FilterText);
  Assert.AreEqual(3, Integer(mFrame.Parts.Entries.Items.Count));
end;

procedure TAtlasLocalHistoryFrameTests.VisibilityIsReported;
begin
  FForm.Show;
  FCalls := '';
  FFrame.Visible := False;
  FFrame.Visible := True;
  Assert.AreEqual('zu sehen False|zu sehen True|', FCalls);
end;

procedure TAtlasLocalHistoryFrameTests.FocusGoesToTheSearch;
begin
  FForm.Show;
  FFrame.FocusContent;
  Assert.IsTrue(FFrame.Parts.Search.Edit.Focused);
  FFrame.Parts.Search.Visible := False;
  FFrame.FocusContent;
  Assert.IsTrue(FFrame.Parts.Entries.Focused);
end;

procedure TAtlasLocalHistoryFrameTests.TabOrderFollowsTheWindow;
begin
  Assert.IsTrue(FFrame.Parts.Commands.TabOrder < FFrame.Parts.Filters.TabOrder);
  Assert.IsTrue(FFrame.Parts.Filters.TabOrder < FFrame.Parts.Entries.TabOrder);
  Assert.IsTrue(FFrame.Parts.Entries.TabOrder < FFrame.Parts.Lower.TabOrder);
  Assert.IsTrue(FFrame.Parts.Compare.TabOrder < FFrame.Parts.Restore.TabOrder);
  Assert.IsTrue(FFrame.Parts.Restore.TabOrder < FFrame.Parts.Mark.TabOrder);
  Assert.IsTrue(FFrame.Parts.Show.TabOrder < FFrame.Parts.Search.TabOrder);
end;

procedure TAtlasLocalHistoryFrameTests.CellsAreTinted;
const
  cEvent = 1;
var
  mDraw: Boolean;
  mList: TListView;
begin
  mList := FFrame.Parts.Entries;
  mList.ItemIndex := 2;
  mDraw := False;
  mList.OnCustomDrawSubItem(mList, mList.Items[0], cEvent, [], mDraw);
  Assert.IsTrue(mDraw);
  Assert.AreEqual(Integer(TAtlasUiTheme.TextColor(TAtlasSignalKind.Error)), Integer(mList.Canvas.Font.Color));
  Assert.IsTrue(fsBold in mList.Canvas.Font.Style);
  mList := FFrame.Parts.Files;
  FView.Files[0].Measure.Difference := TAtlasLocalHistoryDifference.Missing;
  FFrame.ShowView(FView);
  mList.ItemIndex := 2;
  mList.OnCustomDrawSubItem(mList, mList.Items[0], cEvent, [], mDraw);
  Assert.AreEqual(Integer(TAtlasUiTheme.TextColor(TAtlasSignalKind.Warn)), Integer(mList.Canvas.Font.Color));
end;

procedure TAtlasLocalHistoryFrameTests.HintsNameThePath;
var
  mHint: string;
begin
  mHint := '';
  FFrame.Parts.Files.OnInfoTip(FFrame.Parts.Files, FFrame.Parts.Files.Items[1], mHint);
  Assert.AreEqual(TAtlasLocalHistoryCells.Hint(FView.Files[1]), mHint);
  FFrame.Parts.Entries.OnInfoTip(FFrame.Parts.Entries, FFrame.Parts.Entries.Items[0], mHint);
  Assert.IsTrue(mHint.EndsWith('◆ Tests rot'));
end;

procedure TAtlasLocalHistoryFrameTests.WideWindowNeedsOneRowEach;
begin
  ShowSized(900, 520);
  Assert.AreEqual(FFrame.Parts.Compare.Top, FFrame.Parts.Mark.Top);
  Assert.IsTrue(FFrame.Parts.Search.Left > FFrame.Parts.Show.Left);
  Assert.IsTrue(FFrame.Parts.Search.Top < FFrame.Parts.Show.Height);
  Assert.IsTrue(FFrame.Parts.Search.Width > 700, 'Suchfeld nimmt den Rest');
  CheckInside(FFrame.Parts.Commands);
  CheckInside(FFrame.Parts.Filters);
end;

procedure TAtlasLocalHistoryFrameTests.NarrowWindowWrapsBothRows;
begin
  ShowSized(328, 520);
  Assert.IsTrue(FFrame.Parts.Mark.Top > FFrame.Parts.Compare.Top);
  Assert.AreEqual(FFrame.Parts.Compare.Top, FFrame.Parts.Restore.Top);
  Assert.IsTrue(FFrame.Parts.Search.Top >= FFrame.Parts.Show.Top + FFrame.Parts.Show.Height);
  Assert.IsTrue(FFrame.Parts.Search.Width > 300, 'Suchfeld nimmt die ganze Zeile');
  CheckInside(FFrame.Parts.Commands);
  CheckInside(FFrame.Parts.Filters);
end;

procedure TAtlasLocalHistoryFrameTests.SmallestWidthCutsNothing;
begin
  ShowSized(260, 520);
  CheckInside(FFrame.Parts.Commands);
  CheckInside(FFrame.Parts.Filters);
  Assert.IsTrue(FFrame.Parts.Entries.Height >= TAtlasLocalHistoryLayout.cEntriesMinimum);
  Assert.IsTrue(FFrame.Parts.Files.Height >= TAtlasLocalHistoryLayout.cFilesMinimum);
  Assert.IsTrue(FFrame.VertScrollBar.Range <= 520, 'es rollt nichts');
end;

procedure TAtlasLocalHistoryFrameTests.FilesGiveWayFirst;
var
  mFull: Integer;
begin
  ShowSized(900, 520);
  Assert.IsTrue(Abs(FFrame.Parts.Files.Height - TAtlasLocalHistoryLayout.cFilesHeight) <= 1);
  mFull := FFrame.Parts.Entries.Height;
  Assert.IsTrue(mFull > TAtlasLocalHistoryLayout.cEntriesMinimum);
  ShowSized(900, 520 - mFull + TAtlasLocalHistoryLayout.cEntriesMinimum - 20);
  Assert.IsTrue(Abs(FFrame.Parts.Entries.Height - TAtlasLocalHistoryLayout.cEntriesMinimum) <= 1);
  Assert.IsTrue(Abs(FFrame.Parts.Files.Height - TAtlasLocalHistoryLayout.cFilesHeight + 20) <= 1);
end;

procedure TAtlasLocalHistoryFrameTests.TooLowWindowScrolls;
begin
  ShowSized(260, 200);
  Assert.IsTrue(FFrame.VertScrollBar.Range > 200);
  Assert.IsTrue(FFrame.Parts.Entries.Height >= TAtlasLocalHistoryLayout.cEntriesMinimum - 1);
  Assert.IsTrue(FFrame.Parts.Files.Height >= TAtlasLocalHistoryLayout.cFilesMinimum - 1);
  CheckOrder;
  ShowSized(260, 520);
  CheckOrder;
end;

procedure TAtlasLocalHistoryFrameTests.DraggedHeightReturns;
var
  mWanted: Integer;
begin
  ShowSized(900, 520);
  // Wie die Ziehleiste: Der untere Rand bleibt.
  FFrame.Parts.Lower.SetBounds(0, FFrame.Parts.Lower.Top - 40, 900, FFrame.Parts.Lower.Height + 40);
  FFrame.Parts.Splitter.OnMoved(FFrame.Parts.Splitter);
  mWanted := FFrame.Parts.Files.Height;
  Assert.IsTrue(mWanted >= TAtlasLocalHistoryLayout.cFilesHeight + 39);
  ShowSized(900, 320);
  Assert.IsTrue(FFrame.Parts.Files.Height < mWanted);
  ShowSized(900, 520);
  Assert.IsTrue(Abs(FFrame.Parts.Files.Height - mWanted) <= 1);
  CheckOrder;
end;

procedure TAtlasLocalHistoryFrameTests.UnboundFrameStaysQuiet;
begin
  FFrame.Unbind;
  FFrame.Parts.Compare.Click;
  FFrame.Parts.Mark.Click;
  FFrame.Parts.Entries.ItemIndex := 1;
  FFrame.Parts.Search.Edit.Text := 'x';
  FFrame.Parts.Search.FilterNow;
  Assert.AreEqual('', FCalls);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryFrameTests);

end.
