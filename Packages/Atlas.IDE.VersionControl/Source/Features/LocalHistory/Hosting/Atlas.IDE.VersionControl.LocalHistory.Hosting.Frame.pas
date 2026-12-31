/// <summary>Inhalt des Fensters „Atlas-Lokaler Verlauf“ (#4005), reine VCL: Befehle, Auswahl und Suche, Zeitleiste der
/// Stände, darunter die Dateien des gewählten Stands, Status- und Tastenzeile.</summary>
/// <remarks>
/// Was zu sehen ist, liefert der Ablauf (Hosting.Session) mit ShowView; Texte und gültige Befehle rechnet
/// Hosting.View, die beiden Listen füllt und zeichnet Hosting.Lists. Befehle und Filterzeile brechen bei schmalem
/// Fenster um. Wird die Höhe knapp, geben die Dateien zuerst nach (nie unter 60, die Stände nie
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
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Lists,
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
      /// <summary>Gewünschte Höhe der Dateien bei 96 dpi, nach dem Ziehen der Leiste.</summary>
      Wanted: Integer;
      /// <summary>Der Suchtext des Ablaufs steht noch nicht im Feld.</summary>
      TakeSearch: Boolean;
    end;
  private
    FParts: TAtlasLocalHistoryFrameParts;
    FLists: TAtlasLocalHistoryLists;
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
    /// <summary>Was die beiden Listen auslösen.</summary>
    function ListHandlers: TAtlasLocalHistoryListHandlers;
    /// <summary>Knopf oder Menüeintrag (Tag: TCommand) führt seinen Befehl aus.</summary>
    procedure CommandClick(Sender: TObject);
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
  /// <summary>Befehl eines Knopfs oder eines Menüeintrags (Tag); None ist Tag 0.</summary>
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

/// <summary>Gilt der Befehl ACommand gerade?</summary>
function IsAllowed(AFrame: TAtlasLocalHistoryFrame; ACommand: TCommand): Boolean;
var
  mRow: TAtlasLocalHistoryFileRow;
begin
  Result := TAtlasLocalHistoryCells.CanMark(AFrame.FData.View);
  case ACommand of
    TCommand.Compare:
      Result := Result and AFrame.FLists.CurrentFile(mRow) and TAtlasLocalHistoryCells.CanCompare(mRow);
    TCommand.RestoreFile:
      Result := Result and AFrame.FLists.CurrentFile(mRow) and TAtlasLocalHistoryCells.CanRestore(mRow);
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
  AFrame.FLists.CurrentFile(mRow);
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

/// <summary>Zeitleiste.</summary>
procedure BuildEntries(AFrame: TAtlasLocalHistoryFrame);
begin
  AFrame.FLists.AddEntries(AFrame, AFrame.FParts.EntriesMenu);
  AFrame.FParts.Entries := AFrame.FLists.Entries;
  AFrame.FParts.Empty := AFrame.FLists.NoEntries;
  AFrame.FParts.Search.ListTarget := AFrame.FParts.Entries;
end;

/// <summary>Dateien des Stands mit Überschrift und Ziehleiste darüber.</summary>
procedure BuildFiles(AFrame: TAtlasLocalHistoryFrame);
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
  AFrame.FLists.AddFiles(AFrame.FParts.Lower, AFrame.FParts.FilesMenu);
  AFrame.FParts.Files := AFrame.FLists.Files;
  AFrame.FParts.NoFiles := AFrame.FLists.NoFiles;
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

/// <summary>Auswahl nach Art; ihre Einträge hält das Fenster.</summary>
procedure FillShow(AFrame: TAtlasLocalHistoryFrame);
var
  mShow: TAtlasLocalHistoryShow;
begin
  if AFrame.FParts.Show.Items.Count = 0 then
  begin
    AFrame.FParts.Show.Items.BeginUpdate;
    try
      for mShow := Low(TAtlasLocalHistoryShow) to High(TAtlasLocalHistoryShow) do
      begin
        AFrame.FParts.Show.Items.Add(T(cShows[mShow]));
      end;
    finally
      AFrame.FParts.Show.Items.EndUpdate;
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

{ TAtlasLocalHistoryFrame }

constructor TAtlasLocalHistoryFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  // Der Name aus der DFM stört, wenn mehrere Frames denselben Besitzer haben.
  Name := '';
  FData.Wanted := TAtlasLocalHistoryLayout.cFilesHeight;
  FLists := TAtlasLocalHistoryLists.Create(Self);
  FLists.Handlers := ListHandlers;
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
  if HandleAllocated then
  begin
    FillShow(Self);
  end;
  FLists.Show(FData.View);
  FParts.Title.Caption := TAtlasLocalHistoryCells.FilesHead(FData.View);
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
  // Wächst nur der Bereich des Rollbalkens, ordnet die VCL die Teile nicht von selbst neu.
  Realign;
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

function TAtlasLocalHistoryFrame.ListHandlers: TAtlasLocalHistoryListHandlers;
begin
  Result.Select :=
    procedure(AEntryId: Integer)
    begin
      if Assigned(FHandlers.Select) then
      begin
        FHandlers.Select(AEntryId);
      end;
    end;
  Result.FileChosen :=
    procedure
    begin
      UpdateCommands(Self);
    end;
  Result.Compare :=
    procedure
    begin
      Run(Self, TCommand.Compare);
    end;
end;

procedure TAtlasLocalHistoryFrame.CommandClick(Sender: TObject);
begin
  Run(Self, TCommand((Sender as TComponent).Tag));
end;

end.
