/// <summary>Inhalt des Fensters „Atlas-Lokaler Verlauf“ (#4005), reine VCL: Befehle, Auswahl und Suche, Zeitleiste der
/// Stände, darunter die Dateien des gewählten Stands, Status- und Tastenzeile.</summary>
/// <remarks>
/// Was zu sehen ist, liefert der Ablauf (Hosting.Session) mit ShowView; Texte und gültige Befehle rechnet
/// Hosting.View. Beide Listen sind virtuell: Ein Verlauf hat bis zu einigen Tausend Ständen. Befehle und Filterzeile
/// brechen bei schmalem Fenster um. Wird die Höhe knapp, geben die Dateien zuerst nach (nie unter 60, die Stände nie
/// unter 100 logische Pixel); darunter rollt der ganze Inhalt.
/// Strg+Z steht nur in den Menüs der beiden Listen, damit es im Suchfeld die Eingabe zurücknimmt; Strg+M und F5 stehen
/// im Menü des Frames und gelten überall. Als Kürzel eines Kontextmenüs, weil die IDE sie sonst vorher bekommt (#1243).
/// Die DFM ist leer, weil TCustomFrame.Create für abgeleitete Frames eine Ressource verlangt.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Hosting.Frame;

interface

uses
  Winapi.Messages,
  System.Classes,
  System.SysUtils,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Forms,
  Vcl.Menus,
  Atlas.Vcl.Controls.EmptyNote,
  Atlas.Vcl.Controls.FilterBar,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.StatusLine,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Plan,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.View;

type
  /// <summary>Was das Fenster auslöst; setzt der Ablauf.</summary>
  TAtlasLocalHistoryHandlers = record
    /// <summary>Das Fenster ist zu sehen bzw. nicht mehr.</summary>
    Shown: TProc<Boolean>;
    /// <summary>Andere Auswahl oder Suche.</summary>
    Query: TProc<TAtlasLocalHistoryQuery>;
    /// <summary>Der Benutzer hat den Stand mit dieser Kennung gewählt.</summary>
    Select: TProc<Integer>;
    /// <summary>„Aktualisieren“.</summary>
    Refresh: TProc;
    /// <summary>„Vergleichen“ für diese Datei.</summary>
    Compare: TProc<TAtlasLocalHistoryFileRow>;
    /// <summary>„Marke setzen“.</summary>
    SetMark: TProc;
    /// <summary>Diese Datei auf den gewählten Stand; '' = alle Dateien.</summary>
    Restore: TProc<string>;
  end;

  /// <summary>Steuerelemente des Fensters, von oben nach unten.</summary>
  TAtlasLocalHistoryFrameParts = record
    /// <summary>Zeile der Befehle.</summary>
    Commands: TFlowPanel;
    /// <summary>„Vergleichen“.</summary>
    Compare: TButton;
    /// <summary>„Zurücknehmen“ mit Aufklappmenü.</summary>
    Restore: TButton;
    /// <summary>„Marke setzen“.</summary>
    Mark: TButton;
    /// <summary>Zeile mit Auswahl und Suche.</summary>
    Filters: TFlowPanel;
    /// <summary>Auswahl nach Art des Ereignisses.</summary>
    Show: TComboBox;
    /// <summary>Suche nach Datei oder Marke.</summary>
    Search: TAtlasFilterBar;
    /// <summary>Ergebnis des letzten Befehls oder ein Fehler.</summary>
    Notice: TAtlasWrapLabel;
    /// <summary>Zeitleiste.</summary>
    Entries: TAtlasListView;
    /// <summary>Text statt der Zeitleiste.</summary>
    Empty: TAtlasEmptyNote;
    /// <summary>Ziehleiste zwischen den Listen.</summary>
    Splitter: TSplitter;
    /// <summary>Unterer Teil mit den Dateien.</summary>
    Lower: TPanel;
    /// <summary>Überschrift der Dateien.</summary>
    Title: TAtlasStatusLabel;
    /// <summary>Dateien des gewählten Stands.</summary>
    Files: TAtlasListView;
    /// <summary>Text statt der Dateien.</summary>
    NoFiles: TAtlasEmptyNote;
    /// <summary>Statuszeile.</summary>
    Status: TAtlasStatusLabel;
    /// <summary>Tastenzeile.</summary>
    Keys: TAtlasWrapLabel;
    /// <summary>Menü unter „Zurücknehmen“.</summary>
    RestoreMenu: TPopupMenu;
    /// <summary>Kontextmenü der Zeitleiste.</summary>
    EntriesMenu: TPopupMenu;
    /// <summary>Kontextmenü der Dateien.</summary>
    FilesMenu: TPopupMenu;
  end;

  /// <summary>Frame des Fensters „Atlas-Lokaler Verlauf“.</summary>
  TAtlasLocalHistoryFrame = class(TFrame)
  private type
    /// <summary>Was das Fenster gerade zeigt.</summary>
    TData = record
      /// <summary>Stand des Ablaufs.</summary>
      View: TAtlasLocalHistoryView;
      /// <summary>Kennung des Stands, den die Zeitleiste zuletzt gewählt hatte.</summary>
      EntryId: Integer;
      /// <summary>Datei, die der Benutzer gewählt hat; '' ohne.</summary>
      Chosen: string;
      /// <summary>Datei, die gerade gewählt ist; '' ohne.</summary>
      Current: string;
      /// <summary>Gewünschte Höhe der Dateien bei 96 dpi, nach dem Ziehen der Leiste.</summary>
      Wanted: Integer;
      /// <summary>Die Listen werden gerade gefüllt; die Auswahl ist dann keine des Benutzers.</summary>
      Filling: Boolean;
      /// <summary>Der Suchtext des Ablaufs steht noch nicht im Feld.</summary>
      TakeSearch: Boolean;
    end;
  private
    FParts: TAtlasLocalHistoryFrameParts;
    FHandlers: TAtlasLocalHistoryHandlers;
    FData: TData;
    /// <summary>Meldet, ob das Fenster zu sehen ist.</summary>
    procedure CMShowingChanged(var AMessage: TMessage); message CM_SHOWINGCHANGED;
    /// <summary>Zeigt FData.View.</summary>
    procedure ShowAll;
    /// <summary>Breite des Suchfelds: der Rest der Zeile oder eine eigene.</summary>
    procedure FitSearch;
    /// <summary>Verteilt die Höhe zwischen den Listen.</summary>
    procedure ShareHeight;
    /// <summary>Meldet Auswahl und Suche, wenn sie sich geändert haben.</summary>
    procedure QueryChanged(Sender: TObject);
    /// <summary>Enter im Suchfeld: sofort suchen und in die Zeitleiste.</summary>
    procedure SearchAccepted(Sender: TObject);
    /// <summary>Zeile einer der beiden Fließzeilen umgebrochen.</summary>
    procedure RowResized(Sender: TObject);
    /// <summary>Ziehleiste losgelassen: merkt sich die gewünschte Höhe der Dateien.</summary>
    procedure SplitterMoved(Sender: TObject);
    /// <summary>Klappt das Menü unter „Zurücknehmen“ auf.</summary>
    procedure RestoreClick(Sender: TObject);
    /// <summary>Knopf, Menüeintrag oder Doppelklick (Tag: TCommand) führt seinen Befehl aus.</summary>
    procedure CommandClick(Sender: TObject);
    /// <summary>Enter in einer der Listen vergleicht.</summary>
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
  protected
    /// <summary>Füllt die Listen, die ihre Zeilen im Fenster halten.</summary>
    procedure CreateWnd; override;
    /// <summary>Suchfeld und Höhen nach der neuen Größe.</summary>
    procedure Resize; override;
  public
    /// <summary>Baut die Steuerelemente; ohne Bind bleibt das Fenster leer.</summary>
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Rückrufe des Ablaufs einsetzen; das nächste ShowView füllt auch das Suchfeld.</summary>
    procedure Bind(const AHandlers: TAtlasLocalHistoryHandlers);
    /// <summary>Rückrufe lösen (beim Anhalten des Moduls); danach bewirkt kein Klick mehr etwas.</summary>
    procedure Unbind;
    /// <summary>AView zeigen; gewählte Datei und Bildlauf bleiben.</summary>
    procedure ShowView(const AView: TAtlasLocalHistoryView);
    /// <summary>Fokus ins Suchfeld, ohne es in die Zeitleiste, wenn möglich.</summary>
    procedure FocusContent;
    /// <summary>Steuerelemente des Fensters.</summary>
    property Parts: TAtlasLocalHistoryFrameParts read FParts;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  System.UITypes,
  Vcl.Graphics,
  Atlas.Plugin.LocalHistory.Contract,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service,
  Atlas.Vcl.Controls.BarCustomizer,
  Atlas.Vcl.Controls.Helpers,
  Atlas.Vcl.Controls.Menus,
  Atlas.Vcl.Controls.SplitPane,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Texts;

{$R *.dfm}

type
  /// <summary>Kurzname für die Texte des Fensters.</summary>
  TId = TAtlasLocalHistoryTextId;

{$SCOPEDENUMS ON}
  /// <summary>Befehl eines Knopfs, eines Menüeintrags oder einer Liste (Tag); None ist Tag 0.</summary>
  TCommand = (None, Compare, RestoreFile, RestoreAll, SetMark, Refresh);
{$SCOPEDENUMS OFF}

const
  // Maße in logischen Pixeln bei 96 dpi; Knöpfe: Textbreite plus 32 am längeren Text (deutsch, englisch).
  /// <summary>Breite von „Vergleichen“.</summary>
  cCompareWidth = 97;
  /// <summary>Breite von „Zurücknehmen“ mit Pfeil.</summary>
  cRestoreWidth = 126;
  /// <summary>Breite von „Marke setzen …“.</summary>
  cMarkWidth = 120;
  /// <summary>Höhe der Knöpfe.</summary>
  cButtonHeight = 24;
  /// <summary>Breite der Auswahl.</summary>
  cShowWidth = 140;
  /// <summary>Schmaler wird das Suchfeld neben der Auswahl nicht; dann bekommt es eine eigene Zeile.</summary>
  cSearchMinimum = 200;
  /// <summary>Bleibt rechts frei, damit das Suchfeld beim Runden nicht umbricht.</summary>
  cSearchReserve = 2;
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
  /// <summary>Höhe der Ziehleiste.</summary>
  cSplitterHeight = 4;
  /// <summary>Auflösung, auf die sich die Maße beziehen.</summary>
  cBaseDpi = 96;
  // Reihenfolge der alTop- und alBottom-Elemente (Top ordnet; bei alBottom ist größer weiter unten).
  /// <summary>Lage der Filterzeile.</summary>
  cFiltersTop = 100;
  /// <summary>Lage der Meldung.</summary>
  cNoticeTop = 200;
  /// <summary>Lage der Statuszeile.</summary>
  cStatusTop = 3000;
  /// <summary>Lage des unteren Teils.</summary>
  cLowerTop = 1000;
  /// <summary>Lage der Tastenzeile.</summary>
  cKeysTop = 4000;
  /// <summary>Unterspalte „Ereignis“ bzw. „Änderung“.</summary>
  cFirstSubItem = 1;
  /// <summary>Folgt der Beschriftung eines Knopfs, der ein Menü aufklappt.</summary>
  cMenuMark = ' ▾';
  /// <summary>Beschriftung der Auswahl.</summary>
  cShows: array[TAtlasLocalHistoryShow] of TId = (TId.ShowAll, TId.ShowMarks, TId.ShowBuild, TId.ShowTests,
    TId.ShowEdits, TId.ShowOwn);
  /// <summary>Beschriftung der Menüeinträge.</summary>
  cCommands: array[TCommand] of TId = (TId.Caption, TId.Compare, TId.RestoreFile, TId.RestoreAll, TId.SetMark,
    TId.Refresh);

/// <summary>Kurzform für den Text AId.</summary>
function T(AId: TId): string;
begin
  Result := TAtlasLocalHistoryTexts.Text(AId);
end;

{ Zustand }

/// <summary>Gewählte Datei; False ohne.</summary>
function CurrentFile(AFrame: TAtlasLocalHistoryFrame; out ARow: TAtlasLocalHistoryFileRow): Boolean;
var
  mIndex: Integer;
begin
  ARow := Default(TAtlasLocalHistoryFileRow);
  mIndex := -1;
  if AFrame.FParts.Files.HandleAllocated then
  begin
    mIndex := AFrame.FParts.Files.ItemIndex;
  end;
  Result := (mIndex >= 0) and (mIndex <= High(AFrame.FData.View.Files));
  if Result then
  begin
    ARow := AFrame.FData.View.Files[mIndex];
  end;
end;

/// <summary>Gilt der Befehl ACommand gerade?</summary>
function IsAllowed(AFrame: TAtlasLocalHistoryFrame; ACommand: TCommand): Boolean;
var
  mRow: TAtlasLocalHistoryFileRow;
begin
  Result := TAtlasLocalHistoryCells.CanMark(AFrame.FData.View);
  case ACommand of
    TCommand.Compare:
      Result := Result and CurrentFile(AFrame, mRow) and TAtlasLocalHistoryCells.CanCompare(mRow);
    TCommand.RestoreFile:
      Result := Result and CurrentFile(AFrame, mRow) and TAtlasLocalHistoryCells.CanRestore(mRow);
    TCommand.RestoreAll:
      Result := TAtlasLocalHistoryCells.CanRestoreAll(AFrame.FData.View);
    TCommand.Refresh:
      Result := True;
  else
    // „Marke setzen“: wie CanMark.
  end;
end;

/// <summary>Führt ACommand aus, wenn er gerade gilt.</summary>
procedure Run(AFrame: TAtlasLocalHistoryFrame; ACommand: TCommand);
var
  mRow: TAtlasLocalHistoryFileRow;
begin
  if not IsAllowed(AFrame, ACommand) then
  begin
    Exit;
  end;
  CurrentFile(AFrame, mRow);
  case ACommand of
    TCommand.Compare:
      if Assigned(AFrame.FHandlers.Compare) then
      begin
        AFrame.FHandlers.Compare(mRow);
      end;
    TCommand.RestoreFile:
      if Assigned(AFrame.FHandlers.Restore) then
      begin
        AFrame.FHandlers.Restore(mRow.FileName);
      end;
    TCommand.RestoreAll:
      if Assigned(AFrame.FHandlers.Restore) then
      begin
        AFrame.FHandlers.Restore('');
      end;
    TCommand.SetMark:
      TAtlasControls.Call(AFrame.FHandlers.SetMark);
    TCommand.Refresh:
      TAtlasControls.Call(AFrame.FHandlers.Refresh);
  else
    // Ohne Befehl: nichts zu tun.
  end;
end;

{ Aufbau }

/// <summary>Zeile, die bei schmalem Fenster umbricht und ihre Höhe anpasst.</summary>
function NewFlowRow(AFrame: TAtlasLocalHistoryFrame; ATop: Integer): TFlowPanel;
begin
  Result := TFlowPanel.Create(AFrame);
  // Top vor Align und Parent, sonst vertauscht die VCL die Zeilen.
  Result.Top := ATop;
  Result.Align := alTop;
  Result.Parent := AFrame;
  Result.BevelOuter := bvNone;
  Result.ShowCaption := False;
  Result.AutoWrap := True;
  Result.AutoSize := True;
  Result.OnResize := AFrame.RowResized;
end;

/// <summary>Knopf für ACommand mit AWidth96 logischen Pixeln in der Befehlszeile.</summary>
function NewButton(AFrame: TAtlasLocalHistoryFrame; const ACaption: string; ACommand: TCommand; AWidth96: Integer;
  const AClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(AFrame);
  Result.AlignWithMargins := True;
  Result.Caption := ACaption;
  Result.Tag := Ord(ACommand);
  Result.Width := Result.ScaleValue(AWidth96);
  Result.Height := Result.ScaleValue(cButtonHeight);
  Result.OnClick := AClick;
  Result.Parent := AFrame.FParts.Commands;
end;

/// <summary>Eintrag für ACommand am Ende von AMenu.</summary>
function AddCommand(AFrame: TAtlasLocalHistoryFrame; AMenu: TPopupMenu; ACommand: TCommand): TMenuItem;
begin
  Result := TAtlasMenus.Add(AMenu, T(cCommands[ACommand]), Ord(ACommand), AFrame.CommandClick);
end;

/// <summary>Kontextmenü einer Liste; Strg+Z führt darin AUndo aus.</summary>
function NewListMenu(AFrame: TAtlasLocalHistoryFrame; AUndo: TCommand): TPopupMenu;
var
  mCommand: TCommand;
  mItem: TMenuItem;
begin
  Result := TPopupMenu.Create(AFrame);
  AddCommand(AFrame, Result, TCommand.Compare).Default := True;
  for mCommand := TCommand.RestoreFile to TCommand.RestoreAll do
  begin
    mItem := AddCommand(AFrame, Result, mCommand);
    if mCommand = AUndo then
    begin
      mItem.ShortCut := ShortCut(Ord('Z'), [ssCtrl]);
    end;
  end;
  TAtlasMenus.Add(Result, '-', nil);
  AddCommand(AFrame, Result, TCommand.SetMark).ShortCut := ShortCut(Ord('M'), [ssCtrl]);
  AddCommand(AFrame, Result, TCommand.Refresh).ShortCut := ShortCut(VK_F5, []);
end;

/// <summary>Kontextmenüs der Listen, des Frames und das Menü unter „Zurücknehmen“.</summary>
procedure BuildMenus(AFrame: TAtlasLocalHistoryFrame);
var
  mMenu: TPopupMenu;
begin
  AFrame.FParts.RestoreMenu := TPopupMenu.Create(AFrame);
  AddCommand(AFrame, AFrame.FParts.RestoreMenu, TCommand.RestoreFile);
  AddCommand(AFrame, AFrame.FParts.RestoreMenu, TCommand.RestoreAll);
  AFrame.FParts.EntriesMenu := NewListMenu(AFrame, TCommand.RestoreAll);
  AFrame.FParts.FilesMenu := NewListMenu(AFrame, TCommand.RestoreFile);
  mMenu := TPopupMenu.Create(AFrame);
  AddCommand(AFrame, mMenu, TCommand.SetMark).ShortCut := ShortCut(Ord('M'), [ssCtrl]);
  AddCommand(AFrame, mMenu, TCommand.Refresh).ShortCut := ShortCut(VK_F5, []);
  AFrame.PopupMenu := mMenu;
end;

/// <summary>Befehle, Auswahl mit Suche und Meldung.</summary>
procedure BuildTop(AFrame: TAtlasLocalHistoryFrame);
begin
  AFrame.FParts.Commands := NewFlowRow(AFrame, 0);
  AFrame.FParts.Compare := NewButton(AFrame, T(TId.Compare), TCommand.Compare, cCompareWidth, AFrame.CommandClick);
  AFrame.FParts.Restore := NewButton(AFrame, T(TId.Restore) + cMenuMark, TCommand.None, cRestoreWidth,
    AFrame.RestoreClick);
  AFrame.FParts.Mark := NewButton(AFrame, T(TId.SetMark), TCommand.SetMark, cMarkWidth, AFrame.CommandClick);
  AFrame.FParts.Filters := NewFlowRow(AFrame, cFiltersTop);
  AFrame.FParts.Show := TComboBox.Create(AFrame);
  AFrame.FParts.Show.Style := csDropDownList;
  AFrame.FParts.Show.AlignWithMargins := True;
  AFrame.FParts.Show.Width := AFrame.FParts.Show.ScaleValue(cShowWidth);
  AFrame.FParts.Show.Hint := T(TId.ShowCaption);
  AFrame.FParts.Show.ShowHint := True;
  AFrame.FParts.Show.OnChange := AFrame.QueryChanged;
  AFrame.FParts.Show.Parent := AFrame.FParts.Filters;
  AFrame.FParts.Search := TAtlasFilterBar.Create(AFrame);
  AFrame.FParts.Search.Parent := AFrame.FParts.Filters;
  AFrame.FParts.Search.FitToEdit;
  AFrame.FParts.Search.Edit.TextHint := T(TId.SearchHint);
  AFrame.FParts.Search.OnFilter := AFrame.QueryChanged;
  AFrame.FParts.Search.OnAccept := AFrame.SearchAccepted;
  AFrame.FParts.Notice := TAtlasWrapLabel.Create(AFrame);
  AFrame.FParts.Notice.AutoSize := True;
  AFrame.FParts.Notice.AlignWithMargins := True;
  AFrame.FParts.Notice.ShowAccelChar := False;
  AFrame.FParts.Notice.Visible := False;
  AFrame.FParts.Notice.Top := cNoticeTop;
  AFrame.FParts.Notice.Align := alTop;
  AFrame.FParts.Notice.Parent := AFrame;
end;

/// <summary>Virtuelle Liste in AParent mit dem Menü AMenu; Doppelklick und Enter vergleichen.</summary>
function NewList(AFrame: TAtlasLocalHistoryFrame; AParent: TWinControl; AMenu: TPopupMenu): TAtlasListView;
begin
  Result := TAtlasListView.Create(AFrame);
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
  Result.Tag := Ord(TCommand.Compare);
  Result.OnDblClick := AFrame.CommandClick;
  Result.OnKeyDown := AFrame.ListKeyDown;
end;

/// <summary>Text, der die leere Liste AList vertritt.</summary>
function NewEmptyNote(AFrame: TAtlasLocalHistoryFrame; AList: TAtlasListView): TAtlasEmptyNote;
begin
  Result := TAtlasEmptyNote.Create(AFrame);
  Result.Parent := AList.Parent;
  Result.List := AList;
end;

/// <summary>Zeitleiste.</summary>
procedure BuildEntries(AFrame: TAtlasLocalHistoryFrame);
var
  mList: TAtlasListView;
begin
  mList := NewList(AFrame, AFrame, AFrame.FParts.EntriesMenu);
  AFrame.FParts.Entries := mList;
  mList.AddColumn(T(TId.ColumnTime), cTimeWidth);
  mList.AddColumn(T(TId.ColumnEvent), cEventWidth);
  mList.AddColumn(T(TId.ColumnFiles), cCountWidth, taRightJustify);
  mList.FillColumn(1, cEventMinimum);
  mList.OnData := AFrame.EntryData;
  mList.OnSelectItem := AFrame.EntrySelected;
  mList.OnInfoTip := AFrame.EntryTip;
  mList.OnCustomDrawSubItem := AFrame.EntryDrawCell;
  AFrame.FParts.Search.ListTarget := mList;
  AFrame.FParts.Empty := NewEmptyNote(AFrame, mList);
end;

/// <summary>Dateien des Stands mit Überschrift und Ziehleiste darüber.</summary>
procedure BuildFiles(AFrame: TAtlasLocalHistoryFrame);
var
  mList: TAtlasListView;
begin
  AFrame.FParts.Lower := TPanel.Create(AFrame);
  AFrame.FParts.Lower.BevelOuter := bvNone;
  AFrame.FParts.Lower.ShowCaption := False;
  AFrame.FParts.Lower.Height := AFrame.FParts.Lower.ScaleValue(TAtlasLocalHistoryLayout.cFilesHeight);
  AFrame.FParts.Lower.Top := cLowerTop;
  AFrame.FParts.Lower.Align := alBottom;
  AFrame.FParts.Lower.Parent := AFrame;
  AFrame.FParts.Splitter := TAtlasSplitPane.Place(AFrame, AFrame, AFrame.FParts.Lower, alBottom,
    TAtlasLocalHistoryLayout.cFilesMinimum, cSplitterHeight);
  AFrame.FParts.Splitter.OnMoved := AFrame.SplitterMoved;
  AFrame.FParts.Title := TAtlasStatusLabel.Create(AFrame);
  AFrame.FParts.Title.ShowFull := True;
  AFrame.FParts.Title.Align := alTop;
  AFrame.FParts.Title.Parent := AFrame.FParts.Lower;
  TAtlasUiTheme.UseFontColor(AFrame.FParts.Title, clWindowText);
  mList := NewList(AFrame, AFrame.FParts.Lower, AFrame.FParts.FilesMenu);
  AFrame.FParts.Files := mList;
  mList.AddColumn(T(TId.ColumnFile), cFileWidth);
  mList.AddColumn(T(TId.ColumnChange), cChangeWidth, taRightJustify);
  mList.FillColumn(0, cFileMinimum);
  mList.OnData := AFrame.FileData;
  mList.OnSelectItem := AFrame.FileSelected;
  mList.OnInfoTip := AFrame.FileTip;
  mList.OnCustomDrawItem := AFrame.FileDrawName;
  mList.OnCustomDrawSubItem := AFrame.FileDrawCell;
  AFrame.FParts.NoFiles := NewEmptyNote(AFrame, mList);
end;

/// <summary>Status- und Tastenzeile.</summary>
procedure BuildBottom(AFrame: TAtlasLocalHistoryFrame);
begin
  AFrame.FParts.Status := TAtlasStatusLabel.Create(AFrame);
  AFrame.FParts.Status.ShowFull := True;
  AFrame.FParts.Status.ShowAccelChar := False;
  AFrame.FParts.Status.Top := cStatusTop;
  AFrame.FParts.Status.Align := alBottom;
  AFrame.FParts.Status.Parent := AFrame;
  AFrame.FParts.Keys := TAtlasWrapLabel.Create(AFrame);
  AFrame.FParts.Keys.AutoSize := True;
  AFrame.FParts.Keys.AlignWithMargins := True;
  AFrame.FParts.Keys.Caption := T(TId.Keys);
  AFrame.FParts.Keys.Top := cKeysTop;
  AFrame.FParts.Keys.Align := alBottom;
  AFrame.FParts.Keys.Parent := AFrame;
  TAtlasUiTheme.UseFontColor(AFrame.FParts.Keys, clGrayText);
end;

/// <summary>Leiste anpassen (#3546): Knöpfe, Auswahl, Suche und die beiden unteren Zeilen lassen sich ausblenden.
/// Eine ausgeblendete Auswahl oder Suche filtert nicht weiter.</summary>
procedure CustomizeBar(AFrame: TAtlasLocalHistoryFrame);
var
  mBars: TAtlasBarCustomizer;
begin
  mBars := TAtlasBarCustomizer.Create(AFrame, 'vcs.localHistory');
  mBars.AddControl('compare', AFrame.FParts.Compare);
  mBars.Add('restore', T(TId.Restore), [AFrame.FParts.Restore]);
  mBars.AddControl('mark', AFrame.FParts.Mark);
  mBars.EndGroup;
  mBars.Add('show', T(TId.ShowCaption), [AFrame.FParts.Show]);
  mBars.SetOnHide('show',
    procedure
    begin
      if AFrame.FParts.Show.HandleAllocated then
      begin
        AFrame.FParts.Show.ItemIndex := Ord(TAtlasLocalHistoryShow.All);
      end;
      AFrame.QueryChanged(nil);
    end);
  mBars.Add('search', TAtlasBarCustomizer.Text(TAtlasBarTextId.SearchField), [AFrame.FParts.Search]);
  mBars.SetOnHide('search',
    procedure
    begin
      AFrame.FParts.Search.Edit.Text := '';
      AFrame.FParts.Search.FilterNow;
    end);
  mBars.EndGroup;
  mBars.Add('status', TAtlasBarCustomizer.Text(TAtlasBarTextId.StatusLine), [AFrame.FParts.Status]);
  mBars.Add('keys', TAtlasBarCustomizer.Text(TAtlasBarTextId.KeyLine), [AFrame.FParts.Keys]);
  mBars.AddBars([AFrame.FParts.Commands, AFrame.FParts.Filters]);
  mBars.AttachMenu(AFrame.FParts.Status);
  mBars.AddToMenu(AFrame.FParts.EntriesMenu, -1);
  mBars.AddToMenu(AFrame.FParts.FilesMenu, -1);
  mBars.OnChanged :=
    procedure
    begin
      AFrame.Resize;
    end;
  mBars.Load;
end;

{ Anzeige }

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

/// <summary>Zeitleiste mit dem gewählten Stand.</summary>
procedure FillEntries(AFrame: TAtlasLocalHistoryFrame);
var
  mIndex, mSelect: Integer;
begin
  SetRows(AFrame.FParts.Entries, Length(AFrame.FData.View.Entries));
  mSelect := -1;
  for mIndex := 0 to High(AFrame.FData.View.Entries) do
  begin
    if AFrame.FData.View.Entries[mIndex].Id = AFrame.FData.View.Selected then
    begin
      mSelect := mIndex;
    end;
  end;
  // Kommt nur ein neuer Stand dazu, bleibt der Bildlauf.
  SelectIn(AFrame.FParts.Entries, mSelect, AFrame.FData.View.Selected <> AFrame.FData.EntryId);
  AFrame.FData.EntryId := AFrame.FData.View.Selected;
end;

/// <summary>Zeile der Datei AFileName; -1, wenn der Stand sie nicht nennt.</summary>
function IndexOfFile(const ARows: TArray<TAtlasLocalHistoryFileRow>; const AFileName: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(ARows) do
  begin
    if (Result < 0) and (AFileName <> '') and SameText(ARows[mIndex].FileName, AFileName) then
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

/// <summary>Dateien des Stands; gewählt bleibt die Datei des Benutzers, sonst die bisherige, sonst die erste, die sich
/// vergleichen lässt.</summary>
procedure FillFiles(AFrame: TAtlasLocalHistoryFrame);
var
  mRow: TAtlasLocalHistoryFileRow;
  mSelect: Integer;
begin
  SetRows(AFrame.FParts.Files, Length(AFrame.FData.View.Files));
  mSelect := IndexOfFile(AFrame.FData.View.Files, AFrame.FData.Chosen);
  if mSelect < 0 then
  begin
    mSelect := IndexOfFile(AFrame.FData.View.Files, AFrame.FData.Current);
  end;
  if mSelect < 0 then
  begin
    mSelect := FirstComparable(AFrame.FData.View.Files);
  end;
  SelectIn(AFrame.FParts.Files, mSelect, True);
  if CurrentFile(AFrame, mRow) then
  begin
    AFrame.FData.Current := mRow.FileName;
  end;
end;

/// <summary>Auswahl nach Art; ihre Einträge hält das Fenster.</summary>
procedure FillShow(AFrame: TAtlasLocalHistoryFrame);
var
  mShow: TAtlasLocalHistoryShow;
begin
  if AFrame.FParts.Show.Items.Count = 0 then
  begin
    for mShow := Low(TAtlasLocalHistoryShow) to High(TAtlasLocalHistoryShow) do
    begin
      AFrame.FParts.Show.Items.Add(T(cShows[mShow]));
    end;
  end;
  AFrame.FParts.Show.ItemIndex := Ord(AFrame.FData.View.Query.Show);
end;

/// <summary>Meldung über der Zeitleiste; beim Zeigen steht sie unter der Filterzeile, wo die VCL sie sonst an ihrer
/// alten Lage einordnet.</summary>
procedure UpdateNotice(AFrame: TAtlasLocalHistoryFrame);
var
  mText: string;
begin
  mText := TAtlasLocalHistoryCells.Notice(AFrame.FData.View);
  AFrame.FParts.Notice.Caption := mText;
  if TAtlasLocalHistoryCells.NoticeIsBad(AFrame.FData.View) then
  begin
    TAtlasUiTheme.UseFontColor(AFrame.FParts.Notice, TAtlasUiTheme.TextColor(TAtlasSignalKind.Error));
  end
  else
  begin
    TAtlasUiTheme.UseFontColor(AFrame.FParts.Notice, clWindowText);
  end;
  if (mText <> '') and not AFrame.FParts.Notice.Visible then
  begin
    AFrame.FParts.Notice.Top := AFrame.FParts.Filters.Top + AFrame.FParts.Filters.Height + 1;
  end;
  AFrame.FParts.Notice.Visible := mText <> '';
end;

/// <summary>Gibt die Einträge von AMenu frei bzw. sperrt sie.</summary>
procedure UpdateMenu(AFrame: TAtlasLocalHistoryFrame; AMenu: TPopupMenu);
var
  mIndex: Integer;
  mCommand: TCommand;
begin
  for mIndex := 0 to AMenu.Items.Count - 1 do
  begin
    for mCommand := Succ(TCommand.None) to High(TCommand) do
    begin
      if AMenu.Items[mIndex].Tag = Ord(mCommand) then
      begin
        AMenu.Items[mIndex].Enabled := IsAllowed(AFrame, mCommand);
      end;
    end;
  end;
end;

/// <summary>Knöpfe und Menüeinträge nach Zustand und gewählter Datei.</summary>
procedure UpdateCommands(AFrame: TAtlasLocalHistoryFrame);
begin
  AFrame.FParts.Compare.Enabled := IsAllowed(AFrame, TCommand.Compare);
  AFrame.FParts.Restore.Enabled := IsAllowed(AFrame, TCommand.RestoreFile) or
    IsAllowed(AFrame, TCommand.RestoreAll);
  AFrame.FParts.Mark.Enabled := IsAllowed(AFrame, TCommand.SetMark);
  UpdateMenu(AFrame, AFrame.FParts.RestoreMenu);
  UpdateMenu(AFrame, AFrame.FParts.EntriesMenu);
  UpdateMenu(AFrame, AFrame.FParts.FilesMenu);
  UpdateMenu(AFrame, AFrame.PopupMenu);
end;

/// <summary>Haben beide Listen ein Fenster (bei Bedarf angelegt)?</summary>
function ListsReady(AFrame: TAtlasLocalHistoryFrame): Boolean;
begin
  Result := AFrame.HandleAllocated;
  if Result then
  begin
    AFrame.FParts.Entries.HandleNeeded;
    AFrame.FParts.Files.HandleNeeded;
  end;
end;

{ TAtlasLocalHistoryFrame }

constructor TAtlasLocalHistoryFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  // Der Name aus der DFM stört, wenn mehrere Frames denselben Besitzer haben.
  Name := '';
  FData.Wanted := TAtlasLocalHistoryLayout.cFilesHeight;
  // Reihenfolge der Anlage = Tabulatorreihenfolge.
  BuildMenus(Self);
  BuildTop(Self);
  BuildEntries(Self);
  BuildFiles(Self);
  BuildBottom(Self);
  CustomizeBar(Self);
  TAtlasUiTheme.Subscribe(Self,
    procedure
    begin
      ShowAll;
    end);
  ShowAll;
end;

destructor TAtlasLocalHistoryFrame.Destroy;
begin
  TAtlasUiTheme.Unsubscribe(Self);
  inherited Destroy;
end;

procedure TAtlasLocalHistoryFrame.CreateWnd;
begin
  inherited CreateWnd;
  if FParts.Keys <> nil then
  begin
    ShowAll;
  end;
end;

procedure TAtlasLocalHistoryFrame.Resize;
begin
  inherited Resize;
  // Resize kommt schon beim Laden der DFM, vor den Steuerelementen.
  if FParts.Keys <> nil then
  begin
    FitSearch;
    ShareHeight;
  end;
end;

procedure TAtlasLocalHistoryFrame.CMShowingChanged(var AMessage: TMessage);
begin
  inherited;
  if Assigned(FHandlers.Shown) then
  begin
    FHandlers.Shown(Showing);
  end;
end;

procedure TAtlasLocalHistoryFrame.Bind(const AHandlers: TAtlasLocalHistoryHandlers);
begin
  FHandlers := AHandlers;
  FData.TakeSearch := True;
end;

procedure TAtlasLocalHistoryFrame.Unbind;
begin
  FHandlers := Default(TAtlasLocalHistoryHandlers);
end;

procedure TAtlasLocalHistoryFrame.ShowView(const AView: TAtlasLocalHistoryView);
begin
  FData.View := AView;
  if FData.TakeSearch then
  begin
    FData.TakeSearch := False;
    FParts.Search.Edit.Text := AView.Query.Search;
  end;
  ShowAll;
end;

procedure TAtlasLocalHistoryFrame.ShowAll;
begin
  if ListsReady(Self) then
  begin
    FData.Filling := True;
    try
      FillShow(Self);
      FillEntries(Self);
      FillFiles(Self);
    finally
      FData.Filling := False;
    end;
  end;
  FParts.Empty.Caption := TAtlasLocalHistoryCells.EmptyList(FData.View);
  FParts.Empty.ShowIf(FData.View.Entries = nil);
  FParts.Title.Caption := TAtlasLocalHistoryCells.FilesHead(FData.View);
  FParts.NoFiles.Caption := TAtlasLocalHistoryCells.EmptyFiles(FData.View);
  FParts.NoFiles.ShowIf(FData.View.Files = nil);
  FParts.Status.Caption := TAtlasLocalHistoryCells.Status(FData.View);
  UpdateNotice(Self);
  UpdateCommands(Self);
  FitSearch;
  ShareHeight;
end;

procedure TAtlasLocalHistoryFrame.FitSearch;
var
  mWidth, mRest: Integer;
begin
  mWidth := Width;
  if HandleAllocated then
  begin
    mWidth := ClientWidth;
  end;
  Dec(mWidth, ScaleValue(cSearchReserve));
  mRest := mWidth;
  if FParts.Show.Visible then
  begin
    Dec(mRest, FParts.Show.Width + FParts.Show.Margins.Left + FParts.Show.Margins.Right);
  end;
  if mRest < ScaleValue(cSearchMinimum) then
  begin
    mRest := mWidth;
  end;
  FParts.Search.Width := Max(0, mRest);
end;

procedure TAtlasLocalHistoryFrame.ShareHeight;
var
  mFixed, mSpace, mLeast, mHeight: Integer;
  mRow: TControl;
begin
  mFixed := 0;
  for mRow in TArray<TControl>.Create(FParts.Commands, FParts.Filters, FParts.Notice, FParts.Splitter, FParts.Title,
    FParts.Status, FParts.Keys) do
  begin
    Inc(mFixed, TAtlasControls.OuterHeight(mRow));
  end;
  // Unter dieser Höhe rollt der Inhalt, statt dass eine Liste verschwindet.
  mLeast := mFixed + ScaleValue(TAtlasLocalHistoryLayout.cEntriesMinimum + TAtlasLocalHistoryLayout.cFilesMinimum);
  if VertScrollBar.Range <> mLeast then
  begin
    VertScrollBar.Range := mLeast;
  end;
  mSpace := Max(Height, mLeast) - mFixed;
  mHeight := TAtlasControls.OuterHeight(FParts.Title) + ScaleValue(TAtlasLocalHistoryLayout.FilesHeight(
    FData.Wanted, MulDiv(mSpace, cBaseDpi, Max(CurrentPPI, 1))));
  // Nach oben wachsen: Ragte der untere Teil unter die Statuszeile, ordnete die VCL ihn darunter ein.
  FParts.Lower.SetBounds(FParts.Lower.Left, FParts.Lower.Top + FParts.Lower.Height - mHeight, FParts.Lower.Width,
    mHeight);
end;

procedure TAtlasLocalHistoryFrame.FocusContent;
begin
  if TAtlasControls.CanFocusNow(FParts.Search.Edit) then
  begin
    FParts.Search.FocusFilter;
  end
  else if TAtlasControls.CanFocusNow(FParts.Entries) then
  begin
    FParts.Entries.SetFocus;
  end;
end;

{ Ereignisse }

procedure TAtlasLocalHistoryFrame.QueryChanged(Sender: TObject);
var
  mQuery: TAtlasLocalHistoryQuery;
begin
  mQuery := FData.View.Query;
  if FParts.Show.HandleAllocated and (FParts.Show.ItemIndex >= 0) then
  begin
    mQuery.Show := TAtlasLocalHistoryShow(FParts.Show.ItemIndex);
  end;
  mQuery.Search := FParts.Search.FilterText;
  if ((mQuery.Show <> FData.View.Query.Show) or (mQuery.Search <> FData.View.Query.Search)) and
    Assigned(FHandlers.Query) then
  begin
    FHandlers.Query(mQuery);
  end;
end;

procedure TAtlasLocalHistoryFrame.SearchAccepted(Sender: TObject);
begin
  FParts.Search.FilterNow;
  if TAtlasControls.CanFocusNow(FParts.Entries) then
  begin
    FParts.Entries.SetFocus;
  end;
end;

procedure TAtlasLocalHistoryFrame.RowResized(Sender: TObject);
begin
  if FParts.Keys <> nil then
  begin
    ShareHeight;
  end;
end;

procedure TAtlasLocalHistoryFrame.SplitterMoved(Sender: TObject);
begin
  FData.Wanted := MulDiv(FParts.Lower.Height - TAtlasControls.OuterHeight(FParts.Title), cBaseDpi,
    Max(CurrentPPI, 1));
  ShareHeight;
end;

procedure TAtlasLocalHistoryFrame.RestoreClick(Sender: TObject);
begin
  TAtlasMenus.PopupBelow(FParts.RestoreMenu, FParts.Restore);
end;

procedure TAtlasLocalHistoryFrame.CommandClick(Sender: TObject);
begin
  Run(Self, TCommand((Sender as TComponent).Tag));
end;

procedure TAtlasLocalHistoryFrame.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  TAtlasControls.ReturnKey(Key,
    procedure
    begin
      Run(Self, TCommand.Compare);
    end);
end;

procedure TAtlasLocalHistoryFrame.EntryData(Sender: TObject; Item: TListItem);
var
  mEntry: TAtlasLocalHistoryEntry;
begin
  if Item.Index <= High(FData.View.Entries) then
  begin
    mEntry := FData.View.Entries[Item.Index];
    Item.Caption := TAtlasLocalHistoryCells.Time(mEntry.TimeUtc, FData.View.NowUtc);
    Item.SubItems.Add(TAtlasLocalHistoryCells.Caption(mEntry));
    Item.SubItems.Add(TAtlasLocalHistoryCells.FileCount(mEntry.FileCount));
  end;
end;

procedure TAtlasLocalHistoryFrame.FileData(Sender: TObject; Item: TListItem);
begin
  if Item.Index <= High(FData.View.Files) then
  begin
    Item.Caption := FData.View.Files[Item.Index].Relative;
    Item.SubItems.Add(TAtlasLocalHistoryCells.Change(FData.View.Files[Item.Index]));
  end;
end;

procedure TAtlasLocalHistoryFrame.EntrySelected(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if Selected and not FData.Filling and (Item.Index <= High(FData.View.Entries)) and Assigned(FHandlers.Select) then
  begin
    FHandlers.Select(FData.View.Entries[Item.Index].Id);
  end;
end;

procedure TAtlasLocalHistoryFrame.FileSelected(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if Selected and not FData.Filling and (Item.Index <= High(FData.View.Files)) then
  begin
    FData.Chosen := FData.View.Files[Item.Index].FileName;
    FData.Current := FData.Chosen;
    UpdateCommands(Self);
  end;
end;

procedure TAtlasLocalHistoryFrame.EntryTip(Sender: TObject; Item: TListItem; var InfoTip: string);
begin
  if Item.Index <= High(FData.View.Entries) then
  begin
    InfoTip := TAtlasLocalHistoryCells.Time(FData.View.Entries[Item.Index].TimeUtc, FData.View.NowUtc) + ' · ' +
      TAtlasLocalHistoryCells.Caption(FData.View.Entries[Item.Index]);
  end;
end;

procedure TAtlasLocalHistoryFrame.FileTip(Sender: TObject; Item: TListItem; var InfoTip: string);
begin
  if Item.Index <= High(FData.View.Files) then
  begin
    InfoTip := TAtlasLocalHistoryCells.Hint(FData.View.Files[Item.Index]);
  end;
end;

procedure TAtlasLocalHistoryFrame.EntryDrawCell(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
  State: TCustomDrawState; var DefaultDraw: Boolean);
var
  mTone: TAtlasLocalHistoryTone;
begin
  DefaultDraw := True;
  mTone := TAtlasLocalHistoryTone.Normal;
  if (SubItem = cFirstSubItem) and (Item.Index <= High(FData.View.Entries)) then
  begin
    mTone := TAtlasLocalHistoryCells.EntryTone(FData.View.Entries[Item.Index].Kind);
  end;
  PaintCell(Sender.Canvas, FParts.Entries, Item.Selected, mTone);
end;

procedure TAtlasLocalHistoryFrame.FileDrawName(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState;
  var DefaultDraw: Boolean);
var
  mTone: TAtlasLocalHistoryTone;
begin
  DefaultDraw := True;
  mTone := TAtlasLocalHistoryTone.Normal;
  if Item.Index <= High(FData.View.Files) then
  begin
    mTone := TAtlasLocalHistoryCells.FileTone(FData.View.Files[Item.Index]);
  end;
  PaintCell(Sender.Canvas, FParts.Files, Item.Selected, mTone);
end;

procedure TAtlasLocalHistoryFrame.FileDrawCell(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
  State: TCustomDrawState; var DefaultDraw: Boolean);
var
  mTone: TAtlasLocalHistoryTone;
begin
  DefaultDraw := True;
  mTone := TAtlasLocalHistoryTone.Normal;
  if (SubItem = cFirstSubItem) and (Item.Index <= High(FData.View.Files)) then
  begin
    mTone := TAtlasLocalHistoryCells.ChangeTone(FData.View.Files[Item.Index]);
  end;
  PaintCell(Sender.Canvas, FParts.Files, Item.Selected, mTone);
end;

end.
