/// <summary>Die beiden Listen des Fensters „Atlas-Lokaler Verlauf“ (#4005): Zeitleiste der Stände und Dateien des
/// gewählten Stands.</summary>
/// <remarks>
/// Füllt und zeichnet sie, hält die Auswahl und meldet, was der Benutzer darin tut. Beide sind virtuell: Ein Verlauf
/// hat bis zu einigen Tausend Ständen. Zelltexte und Tönung rechnet Hosting.View. Aufbau und Höhen bestimmt der Frame
/// (Hosting.Frame), dem die Klasse gehört.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Hosting.Lists;

interface

uses
  System.Classes,
  System.SysUtils,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.Menus,
  Atlas.Vcl.Controls.EmptyNote,
  Atlas.Vcl.Controls.ListView,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Plan,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.View;

type
  /// <summary>Was die Listen auslösen; setzt der Frame.</summary>
  TAtlasLocalHistoryListHandlers = record
    /// <summary>Der Benutzer hat den Stand mit dieser Kennung gewählt.</summary>
    Select: TProc<Integer>;
    /// <summary>Der Benutzer hat eine andere Datei gewählt.</summary>
    FileChosen: TProc;
    /// <summary>Enter oder Doppelklick in einer der Listen.</summary>
    Compare: TProc;
  end;

  /// <summary>Zeitleiste und Dateien.</summary>
  TAtlasLocalHistoryLists = class(TComponent)
  private
    FHandlers: TAtlasLocalHistoryListHandlers;
    FEntries: TAtlasListView;
    FNoEntries: TAtlasEmptyNote;
    FFiles: TAtlasListView;
    FNoFiles: TAtlasEmptyNote;
    /// <summary>Was die Listen zeigen.</summary>
    FView: TAtlasLocalHistoryView;
    /// <summary>Kennung des Stands, den die Zeitleiste zuletzt gewählt hatte.</summary>
    FEntryId: Integer;
    /// <summary>Datei, die der Benutzer gewählt hat; '' ohne.</summary>
    FChosen: string;
    /// <summary>Datei, die gerade gewählt ist; '' ohne.</summary>
    FCurrent: string;
    /// <summary>Die Listen werden gerade gefüllt; die Auswahl ist dann keine des Benutzers.</summary>
    FFilling: Boolean;
    /// <summary>Virtuelle Liste in AParent mit dem Menü AMenu; Doppelklick und Enter vergleichen.</summary>
    function NewList(AParent: TWinControl; AMenu: TPopupMenu): TAtlasListView;
    /// <summary>Text, der die leere Liste AList vertritt.</summary>
    function NewEmptyNote(AList: TAtlasListView): TAtlasEmptyNote;
    /// <summary>Zeitleiste mit dem gewählten Stand.</summary>
    procedure FillEntries;
    /// <summary>Dateien des Stands; gewählt bleibt die Datei des Benutzers, sonst die bisherige, sonst die erste, die
    /// sich vergleichen lässt.</summary>
    procedure FillFiles;
    /// <summary>Doppelklick vergleicht.</summary>
    procedure ListDblClick(Sender: TObject);
    /// <summary>Enter vergleicht.</summary>
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Zellen eines Stands.</summary>
    procedure EntryData(Sender: TObject; Item: TListItem);
    /// <summary>Zellen einer Datei.</summary>
    procedure FileData(Sender: TObject; Item: TListItem);
    /// <summary>Anderen Stand gewählt.</summary>
    procedure EntrySelected(Sender: TObject; Item: TListItem; Selected: Boolean);
    /// <summary>Andere Datei gewählt.</summary>
    procedure FileSelected(Sender: TObject; Item: TListItem; Selected: Boolean);
    /// <summary>Stand ungekürzt.</summary>
    procedure EntryTip(Sender: TObject; Item: TListItem; var InfoTip: string);
    /// <summary>Pfad einer Datei und warum sie so dasteht.</summary>
    procedure FileTip(Sender: TObject; Item: TListItem; var InfoTip: string);
    /// <summary>Ereignis in seiner Tönung.</summary>
    procedure EntryDrawCell(Sender: TCustomListView; Item: TListItem; SubItem: Integer; State: TCustomDrawState;
      var DefaultDraw: Boolean);
    /// <summary>Dateiname (erste Spalte) in seiner Tönung.</summary>
    procedure FileDrawName(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState;
      var DefaultDraw: Boolean);
    /// <summary>Änderung in ihrer Tönung.</summary>
    procedure FileDrawCell(Sender: TCustomListView; Item: TListItem; SubItem: Integer; State: TCustomDrawState;
      var DefaultDraw: Boolean);
  public
    /// <summary>Legt die Zeitleiste mit dem Kontextmenü AMenu in AParent an.</summary>
    procedure AddEntries(AParent: TWinControl; AMenu: TPopupMenu);
    /// <summary>Legt die Liste der Dateien mit dem Kontextmenü AMenu in AParent an.</summary>
    procedure AddFiles(AParent: TWinControl; AMenu: TPopupMenu);
    /// <summary>Zeigt AView in beiden Listen; gewählte Datei und Bildlauf bleiben. Zeilen gibt es erst, wenn die Listen
    /// ein Fenster haben können.</summary>
    procedure Show(const AView: TAtlasLocalHistoryView);
    /// <summary>Gewählte Datei; False ohne.</summary>
    function CurrentFile(out ARow: TAtlasLocalHistoryFileRow): Boolean;
    /// <summary>Was die Listen auslösen.</summary>
    property Handlers: TAtlasLocalHistoryListHandlers read FHandlers write FHandlers;
    /// <summary>Zeitleiste.</summary>
    property Entries: TAtlasListView read FEntries;
    /// <summary>Text statt der Zeitleiste.</summary>
    property NoEntries: TAtlasEmptyNote read FNoEntries;
    /// <summary>Dateien des gewählten Stands.</summary>
    property Files: TAtlasListView read FFiles;
    /// <summary>Text statt der Dateien.</summary>
    property NoFiles: TAtlasEmptyNote read FNoFiles;
  end;

implementation

uses
  System.UITypes,
  Vcl.Graphics,
  Atlas.Text.PathKeys,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service,
  Atlas.Vcl.Controls.Helpers,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Texts;

const
  // Maße in logischen Pixeln bei 96 dpi.
  /// <summary>Spalte Zeit.</summary>
  cTimeWidth = 96;
  /// <summary>Spalte Ereignis.</summary>
  cEventWidth = 260;
  /// <summary>Darunter rollt die Zeitleiste waagerecht.</summary>
  cEventMinimum = 80;
  /// <summary>Spalte Dateien.</summary>
  cCountWidth = 60;
  /// <summary>Spalte Datei.</summary>
  cFileWidth = 330;
  /// <summary>Darunter rollen die Dateien waagerecht.</summary>
  cFileMinimum = 100;
  /// <summary>Spalte Änderung.</summary>
  cChangeWidth = 90;
  /// <summary>Unterspalte „Ereignis“ bzw. „Änderung“.</summary>
  cFirstSubItem = 1;

/// <summary>Farben einer Zelle: gewählt wie die Auswahl, sonst in der Tönung ATone.</summary>
procedure PaintCell(ACanvas: TCanvas; AList: TControl; ASelected: Boolean; ATone: TAtlasLocalHistoryTone);
begin
  TAtlasUiTheme.RowColors(ACanvas, AList, ASelected, ATone = TAtlasLocalHistoryTone.Muted);
  if ASelected then
  begin
    Exit;
  end;
  case ATone of
    TAtlasLocalHistoryTone.Good:
      ACanvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Ok);
    TAtlasLocalHistoryTone.Warning:
      ACanvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Warn);
    TAtlasLocalHistoryTone.Bad:
      begin
        ACanvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Error);
        ACanvas.Font.Style := [fsBold];
      end;
  else
    // Schrift der Liste bzw. gedämpft: hat RowColors schon gesetzt.
  end;
end;

/// <summary>Wählt Zeile AIndex der Liste AList (-1: keine); nur mit AScroll rollt sie in Sicht.</summary>
procedure SelectIn(AList: TAtlasListView; AIndex: Integer; AScroll: Boolean);
begin
  if AIndex = AList.ItemIndex then
  begin
    Exit;
  end;
  if AScroll or (AIndex < 0) then
  begin
    AList.SelectShownIndex(AIndex);
  end
  else
  begin
    AList.ItemIndex := AIndex;
  end;
end;

/// <summary>Bringt AList auf ACount Zeilen und lässt sie neu zeichnen.</summary>
procedure SetRows(AList: TAtlasListView; ACount: Integer);
begin
  if AList.Items.Count <> ACount then
  begin
    AList.Items.Count := ACount;
    AList.FitColumns;
  end;
  AList.Invalidate;
end;

/// <summary>Zeile der Datei AFileName; -1, wenn der Stand sie nicht nennt.</summary>
function IndexOfFile(const ARows: TArray<TAtlasLocalHistoryFileRow>; const AFileName: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(ARows) do
  begin
    if (Result < 0) and (AFileName <> '') and TPathKeys.Same(ARows[mIndex].FileName, AFileName) then
    begin
      Result := mIndex;
    end;
  end;
end;

/// <summary>Zeile der ersten Datei, die sich vergleichen lässt, sonst die erste; -1 ohne Dateien.</summary>
function FirstComparable(const ARows: TArray<TAtlasLocalHistoryFileRow>): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(ARows) do
  begin
    if (Result < 0) and TAtlasLocalHistoryCells.CanCompare(ARows[mIndex]) then
    begin
      Result := mIndex;
    end;
  end;
  if (Result < 0) and (ARows <> nil) then
  begin
    Result := 0;
  end;
end;

{ TAtlasLocalHistoryLists }

function TAtlasLocalHistoryLists.NewList(AParent: TWinControl; AMenu: TPopupMenu): TAtlasListView;
begin
  Result := TAtlasListView.Create(Owner);
  Result.Align := alClient;
  Result.Parent := AParent;
  Result.ViewStyle := vsReport;
  Result.OwnerData := True;
  Result.ReadOnly := True;
  Result.RowSelect := True;
  Result.HideSelection := False;
  Result.ColumnClick := False;
  Result.ShowHint := True;
  Result.PopupMenu := AMenu;
  Result.OnDblClick := ListDblClick;
  Result.OnKeyDown := ListKeyDown;
end;

function TAtlasLocalHistoryLists.NewEmptyNote(AList: TAtlasListView): TAtlasEmptyNote;
begin
  Result := TAtlasEmptyNote.Create(Owner);
  Result.Parent := AList.Parent;
  Result.List := AList;
end;

procedure TAtlasLocalHistoryLists.AddEntries(AParent: TWinControl; AMenu: TPopupMenu);
begin
  FEntries := NewList(AParent, AMenu);
  FEntries.AddColumn(TAtlasLocalHistoryTexts.Text(TAtlasLocalHistoryTextId.ColumnTime), cTimeWidth);
  FEntries.AddColumn(TAtlasLocalHistoryTexts.Text(TAtlasLocalHistoryTextId.ColumnEvent), cEventWidth);
  FEntries.AddColumn(TAtlasLocalHistoryTexts.Text(TAtlasLocalHistoryTextId.ColumnFiles), cCountWidth,
    taRightJustify);
  FEntries.FillColumn(1, cEventMinimum);
  FEntries.OnData := EntryData;
  FEntries.OnSelectItem := EntrySelected;
  FEntries.OnInfoTip := EntryTip;
  FEntries.OnCustomDrawSubItem := EntryDrawCell;
  FNoEntries := NewEmptyNote(FEntries);
end;

procedure TAtlasLocalHistoryLists.AddFiles(AParent: TWinControl; AMenu: TPopupMenu);
begin
  FFiles := NewList(AParent, AMenu);
  FFiles.AddColumn(TAtlasLocalHistoryTexts.Text(TAtlasLocalHistoryTextId.ColumnFile), cFileWidth);
  FFiles.AddColumn(TAtlasLocalHistoryTexts.Text(TAtlasLocalHistoryTextId.ColumnChange), cChangeWidth,
    taRightJustify);
  FFiles.FillColumn(0, cFileMinimum);
  FFiles.OnData := FileData;
  FFiles.OnSelectItem := FileSelected;
  FFiles.OnInfoTip := FileTip;
  FFiles.OnCustomDrawItem := FileDrawName;
  FFiles.OnCustomDrawSubItem := FileDrawCell;
  FNoFiles := NewEmptyNote(FFiles);
end;

procedure TAtlasLocalHistoryLists.Show(const AView: TAtlasLocalHistoryView);
begin
  FView := AView;
  if (Owner as TWinControl).HandleAllocated then
  begin
    FEntries.HandleNeeded;
    FFiles.HandleNeeded;
    FFilling := True;
    try
      FillEntries;
      FillFiles;
    finally
      FFilling := False;
    end;
  end;
  FNoEntries.Caption := TAtlasLocalHistoryCells.EmptyList(FView);
  FNoEntries.ShowIf(FView.Entries = nil);
  FNoFiles.Caption := TAtlasLocalHistoryCells.EmptyFiles(FView);
  FNoFiles.ShowIf(FView.Files = nil);
end;

procedure TAtlasLocalHistoryLists.FillEntries;
var
  mIndex, mSelect: Integer;
begin
  SetRows(FEntries, Length(FView.Entries));
  mSelect := -1;
  for mIndex := 0 to High(FView.Entries) do
  begin
    if FView.Entries[mIndex].Id = FView.Selected then
    begin
      mSelect := mIndex;
    end;
  end;
  // Kommt nur ein neuer Stand dazu, bleibt der Bildlauf.
  SelectIn(FEntries, mSelect, FView.Selected <> FEntryId);
  FEntryId := FView.Selected;
end;

procedure TAtlasLocalHistoryLists.FillFiles;
var
  mRow: TAtlasLocalHistoryFileRow;
  mSelect: Integer;
begin
  SetRows(FFiles, Length(FView.Files));
  mSelect := IndexOfFile(FView.Files, FChosen);
  if mSelect < 0 then
  begin
    mSelect := IndexOfFile(FView.Files, FCurrent);
  end;
  if mSelect < 0 then
  begin
    mSelect := FirstComparable(FView.Files);
  end;
  SelectIn(FFiles, mSelect, True);
  if CurrentFile(mRow) then
  begin
    FCurrent := mRow.FileName;
  end;
end;

function TAtlasLocalHistoryLists.CurrentFile(out ARow: TAtlasLocalHistoryFileRow): Boolean;
var
  mIndex: Integer;
begin
  ARow := Default(TAtlasLocalHistoryFileRow);
  mIndex := -1;
  if FFiles.HandleAllocated then
  begin
    mIndex := FFiles.ItemIndex;
  end;
  Result := (mIndex >= 0) and (mIndex <= High(FView.Files));
  if Result then
  begin
    ARow := FView.Files[mIndex];
  end;
end;

{ Ereignisse }

procedure TAtlasLocalHistoryLists.ListDblClick(Sender: TObject);
begin
  TAtlasControls.Call(FHandlers.Compare);
end;

procedure TAtlasLocalHistoryLists.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  TAtlasControls.ReturnKey(Key, FHandlers.Compare);
end;

procedure TAtlasLocalHistoryLists.EntryData(Sender: TObject; Item: TListItem);
var
  mEntry: TAtlasLocalHistoryEntry;
begin
  if Item.Index <= High(FView.Entries) then
  begin
    mEntry := FView.Entries[Item.Index];
    Item.Caption := TAtlasLocalHistoryCells.Time(mEntry.TimeUtc, FView.NowUtc);
    Item.SubItems.Add(TAtlasLocalHistoryCells.Caption(mEntry));
    Item.SubItems.Add(TAtlasLocalHistoryCells.FileCount(mEntry.FileCount));
  end;
end;

procedure TAtlasLocalHistoryLists.FileData(Sender: TObject; Item: TListItem);
begin
  if Item.Index <= High(FView.Files) then
  begin
    Item.Caption := FView.Files[Item.Index].Relative;
    Item.SubItems.Add(TAtlasLocalHistoryCells.Change(FView.Files[Item.Index]));
  end;
end;

procedure TAtlasLocalHistoryLists.EntrySelected(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if Selected and not FFilling and (Item.Index <= High(FView.Entries)) and Assigned(FHandlers.Select) then
  begin
    FHandlers.Select(FView.Entries[Item.Index].Id);
  end;
end;

procedure TAtlasLocalHistoryLists.FileSelected(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if Selected and not FFilling and (Item.Index <= High(FView.Files)) then
  begin
    FChosen := FView.Files[Item.Index].FileName;
    FCurrent := FChosen;
    if Assigned(FHandlers.Select) then
    begin
      // Wer hier eine Datei wählt, will diesen Stand behalten, auch wenn ein neuer dazukommt (#4346).
      FHandlers.Select(FView.Selected);
    end;
    TAtlasControls.Call(FHandlers.FileChosen);
  end;
end;

procedure TAtlasLocalHistoryLists.EntryTip(Sender: TObject; Item: TListItem; var InfoTip: string);
begin
  if Item.Index <= High(FView.Entries) then
  begin
    InfoTip := TAtlasLocalHistoryCells.Time(FView.Entries[Item.Index].TimeUtc, FView.NowUtc) + ' · ' +
      TAtlasLocalHistoryCells.Caption(FView.Entries[Item.Index]);
  end;
end;

procedure TAtlasLocalHistoryLists.FileTip(Sender: TObject; Item: TListItem; var InfoTip: string);
begin
  if Item.Index <= High(FView.Files) then
  begin
    InfoTip := TAtlasLocalHistoryCells.Hint(FView.Files[Item.Index]);
  end;
end;

procedure TAtlasLocalHistoryLists.EntryDrawCell(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
  State: TCustomDrawState; var DefaultDraw: Boolean);
var
  mTone: TAtlasLocalHistoryTone;
begin
  DefaultDraw := True;
  mTone := TAtlasLocalHistoryTone.Normal;
  if (SubItem = cFirstSubItem) and (Item.Index <= High(FView.Entries)) then
  begin
    mTone := TAtlasLocalHistoryCells.EntryTone(FView.Entries[Item.Index].Kind);
  end;
  PaintCell(Sender.Canvas, FEntries, Item.Selected, mTone);
end;

procedure TAtlasLocalHistoryLists.FileDrawName(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState;
  var DefaultDraw: Boolean);
var
  mTone: TAtlasLocalHistoryTone;
begin
  DefaultDraw := True;
  mTone := TAtlasLocalHistoryTone.Normal;
  if Item.Index <= High(FView.Files) then
  begin
    mTone := TAtlasLocalHistoryCells.FileTone(FView.Files[Item.Index]);
  end;
  PaintCell(Sender.Canvas, FFiles, Item.Selected, mTone);
end;

procedure TAtlasLocalHistoryLists.FileDrawCell(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
  State: TCustomDrawState; var DefaultDraw: Boolean);
var
  mTone: TAtlasLocalHistoryTone;
begin
  DefaultDraw := True;
  mTone := TAtlasLocalHistoryTone.Normal;
  if (SubItem = cFirstSubItem) and (Item.Index <= High(FView.Files)) then
  begin
    mTone := TAtlasLocalHistoryCells.ChangeTone(FView.Files[Item.Index]);
  end;
  PaintCell(Sender.Canvas, FFiles, Item.Selected, mTone);
end;

end.
