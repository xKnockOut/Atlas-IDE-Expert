/// <summary>Inhalt des Seitenfensters „Ereignisprotokoll“: Art, Filter, Liste der Einträge und Summe.</summary>
/// <remarks>
/// Inhalt des Seitenfensters „Ereignisprotokoll“ (#580), reine VCL: oben die
/// Art („Alle Arten“ oder eine), der Filter (Wörter oder /Ausdruck/, gemerkte
/// Filter des Projekts in der Auswahl), „Filter merken“ und „Logdatei
/// mitlesen …“ (Events.EditLogFiles, #4002), darunter die
/// virtuelle Liste mit Zeit (relativ zum Start), Art, Thread, Text und auf
/// Wunsch der Ausgabestelle (ShowSites, #4002), Farben nach
/// debug.eventLogColors. Unten die Summe bzw. der Hinweis auf einen
/// ungültigen Ausdruck. Neue Einträge rollen die Liste mit, solange keine
/// Zeile gewählt ist; eine gewählte bleibt derselbe Eintrag, auch wenn am Limit
/// vorn welche wegfallen, und holt den Bildlauf nicht zurück.
/// Bedienung: Doppelklick oder Enter springt zum Quelltext (Events.Open), Strg+C
/// kopiert die Zeile. Kontextmenü: Springen, Kopieren, Als Textdatei speichern,
/// Gemerkten Filter entfernen, Leeren.
/// Die IDE-Schicht hält das Protokoll und ruft nach Änderungen Refill. Die DFM
/// ist leer, weil TCustomFrame.Create für abgeleitete Frames eine Ressource
/// verlangt; aufgebaut wird im Code.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.EventLogFrame;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Menus,
  Vcl.Forms,
  Atlas.Vcl.Controls.ListView,
  Atlas.IDE.Debugger.Debug.Contract.EventLog,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogTexts,
  Atlas.IDE.Debugger.Debug.Hosting.LogicFrame;

type
  /// <summary>Ereignisse des Fensters an die IDE-Schicht.</summary>
  TAtlasEventLogEvents = record
    /// <summary>Zur Stelle eines Eintrags springen.</summary>
    Open: TProc<TAtlasEventEntry>;
    /// <summary>Protokoll speichern.</summary>
    Save: TProc;
    /// <summary>Protokoll leeren.</summary>
    Clear: TProc;
    /// <summary>Filter merken.</summary>
    RememberFilter: TProc<string>;
    /// <summary>Filter vergessen.</summary>
    ForgetFilter: TProc<string>;
    /// <summary>Text der Spalte „Stelle“ zu einem sichtbaren Eintrag (#4002).</summary>
    SiteText: TFunc<TAtlasEventEntry, string>;
    /// <summary>Logdateien des Startprofils bearbeiten (#4002).</summary>
    EditLogFiles: TProc;
  end;

  TAtlasDebugEventLogFrame = class(TAtlasDebugLogicFrame)
  private type
    /// <summary>Kontextmenü der Liste: Springen, Kopieren, Speichern, gemerkten Filter entfernen, Leeren.</summary>
    TListMenu = class(TPopupMenu)
    private
      FFrame: TAtlasDebugEventLogFrame;
      FOpenItem: TMenuItem;
      FCopyItem: TMenuItem;
      FSaveItem: TMenuItem;
      FForgetItem: TMenuItem;
      FClearItem: TMenuItem;
      /// <summary>Neuer Menüeintrag mit Beschriftung ACaption und Klick AClick.</summary>
      function AddItem(const ACaption: string; AClick: TNotifyEvent): TMenuItem;
      /// <summary>Gibt die Einträge je nach Auswahl und Inhalt frei.</summary>
      procedure MenuPopup(Sender: TObject);
      /// <summary>Springt zur Stelle des gewählten Eintrags.</summary>
      procedure OpenClick(Sender: TObject);
      /// <summary>Kopiert den gewählten Eintrag.</summary>
      procedure CopyClick(Sender: TObject);
      /// <summary>Speichert das Protokoll.</summary>
      procedure SaveClick(Sender: TObject);
      /// <summary>Vergisst den aktuellen Filter.</summary>
      procedure ForgetClick(Sender: TObject);
      /// <summary>Leert das Protokoll.</summary>
      procedure ClearClick(Sender: TObject);
    public
      /// <summary>Legt das Kontextmenü für AFrame an.</summary>
      constructor CreateFor(AFrame: TAtlasDebugEventLogFrame);
    end;
    /// <summary>Gezeigte Zeilen der Liste. Zwischen zwei Aktualisierungen kann das Protokoll vorn Einträge verwerfen;
    /// TryEntry und IndexOf rechnen das ein.</summary>
    TShownRows = record
      /// <summary>Je Zeile der Index im Protokoll, als die Liste gefüllt wurde.</summary>
      Indexes: TArray<Integer>;
      /// <summary>Damals schon verworfene Einträge.</summary>
      Dropped: Integer;
      /// <summary>Übernimmt die Einträge von ALog (nil = keins), die AFilter erfüllen.</summary>
      procedure Fill(const ALog: IAtlasEventLog; const AFilter: TAtlasEventFilter);
      /// <summary>Heutiger Index des Eintrags in Zeile ARow; -1 ohne.</summary>
      function IndexOf(const ALog: IAtlasEventLog; ARow: Integer): Integer;
      /// <summary>Eintrag in Zeile ARow; False, wenn es ihn nicht mehr gibt.</summary>
      function TryEntry(const ALog: IAtlasEventLog; ARow: Integer; out AEntry: TAtlasEventEntry): Boolean;
      /// <summary>Zeile, die den Eintrag AIndex zeigt; -1 ohne.</summary>
      function RowOf(AIndex: Integer): Integer;
      /// <summary>Wählt in AList den Eintrag AIndex (AShow: und holt ihn ins Bild); ohne (-1) oder ausgefiltert rollt
      /// sie ans Ende.</summary>
      procedure Select(AList: TAtlasListView; AIndex: Integer; AShow: Boolean);
    end;
  private
    /// <summary>Filterleiste oben.</summary>
    FTop: record
      /// <summary>Art der Einträge.</summary>
      Kind: TComboBox;
      /// <summary>Filtertext.</summary>
      Filter: TComboBox;
      /// <summary>„Filter merken“.</summary>
      Remember: TButton;
    end;
    /// <summary>Liste der Ereignisse.</summary>
    FList: TAtlasListView;
    FEmpty: TLabel;
    FSummary: TLabel;
    FMenu: TListMenu;
    FLog: IAtlasEventLog;
    FColors: TAtlasEventColors;
    FSavedFilters: TArray<string>;
    /// <summary>Gezeigte Zeilen.</summary>
    FRows: TShownRows;
    /// <summary>Rückrufe an den Besitzer des Fensters.</summary>
    FEvents: TAtlasEventLogEvents;
    /// <summary>Legt die Leiste mit Art, Filter, „Filter merken“ und „Logdatei mitlesen …“ an.</summary>
    procedure CreateFilterBar;
    /// <summary>Knopf rechts in der Leiste ABar, rechts von den bisherigen; AWidth in logischen Pixeln.</summary>
    function NewBarButton(ABar: TPanel; AId: TAtlasEventLogTextId; AWidth: Integer; AClick: TNotifyEvent): TButton;
    /// <summary>Legt die Liste an.</summary>
    procedure CreateList;
    /// <summary>Füllt die Auswahl der Arten und behält die Wahl.</summary>
    procedure FillKinds;
    /// <summary>Füllt die gemerkten Filter in die Auswahl und behält Text und Schreibmarke.</summary>
    procedure FillSavedFilters;
    /// <summary>Filter aus Text und gewählter Art.</summary>
    function CurrentFilter: TAtlasEventFilter;
    /// <summary>Filter geändert: neu füllen.</summary>
    procedure FilterChange(Sender: TObject);
    /// <summary>Merkt den aktuellen Filter.</summary>
    procedure RememberClick(Sender: TObject);
    /// <summary>Öffnet den Dialog zu den Logdateien.</summary>
    procedure LogFilesClick(Sender: TObject);
    /// <summary>Ist der aktuelle Filter gemerkt?</summary>
    function HasSavedFilter: Boolean;
    /// <summary>Füllt den Listeneintrag Item aus dem Protokoll.</summary>
    procedure ListData(Sender: TObject; Item: TListItem);
    /// <summary>Doppelklick: springt zur Stelle des Eintrags.</summary>
    procedure ListDblClick(Sender: TObject);
    /// <summary>Enter springt, Strg+C kopiert.</summary>
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Zeichnet die Zeile in der Farbe ihrer Art.</summary>
    procedure ListCustomDrawItem(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState;
      var DefaultDraw: Boolean);
    /// <summary>Zeichnet eine Teilzelle in der Farbe ihrer Art.</summary>
    procedure ListCustomDrawSubItem(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
      State: TCustomDrawState; var DefaultDraw: Boolean);
    /// <summary>Setzt die Farben für AItem nach Thema und Art.</summary>
    procedure RowColor(AItem: TListItem);
  protected
    /// <inheritdoc/>
    procedure DebugChanged; override;
    procedure CreateWnd; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Protokoll (gehört der IDE-Schicht), Farben und gemerkte Filter des Projekts zeigen.</summary>
    procedure SetLog(const ALog: IAtlasEventLog; const AColors: TAtlasEventColors; const ASavedFilters: TArray<string>);
    /// <summary>Liste neu filtern; Auswahl und Bildlauf bleiben, ohne Auswahl rollt sie ans Ende. AShowSelected holt
    /// die gewählte Zeile ins Bild, sonst bleibt sie nur dort, wenn sie es vorher war.</summary>
    procedure Refill(AShowSelected: Boolean);
    /// <summary>Gewählter Eintrag; False ohne Auswahl.</summary>
    function TrySelected(out AEntry: TAtlasEventEntry): Boolean;
    /// <summary>Eintrag mit Zeit AElapsedMs und Text AText wählen und zeigen (Sprung aus dem Logpunkt-Verlauf);
    /// False, wenn der Filter ihn ausblendet oder es ihn nicht mehr gibt.</summary>
    function SelectEntry(AElapsedMs: Int64; const AText: string): Boolean;
    /// <summary>Springt zur Stelle des gewählten Eintrags.</summary>
    procedure OpenSelected;
    /// <summary>Kopiert den Text des gewählten Eintrags.</summary>
    procedure CopySelected;
    /// <summary>Spalte „Stelle“ zeigen oder entfernen (debug.eventLog.findOutputSite).</summary>
    procedure ShowSites(AVisible: Boolean);
    /// <summary>Neue Ausgabestellen sind bekannt: Zeilen neu zeichnen.</summary>
    procedure RedrawSites;
    /// <summary>Bildschirmpunkt für ein Menü zum gewählten Eintrag: der Mauszeiger, wenn er darauf steht, sonst unter
    /// der Zeile.</summary>
    function SelectedPoint: TPoint;
    /// <summary>Ereignisse an die IDE-Schicht.</summary>
    property Events: TAtlasEventLogEvents read FEvents write FEvents;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Logic,
  Atlas.IDE.Debugger.Debug.Contract.EventSites,
  Winapi.Windows,
  Winapi.CommCtrl,
  Vcl.Clipbrd,
  Atlas.Vcl.Controls.EmptyNote,
  Atlas.Vcl.Controls.StatusLine,
  Atlas.Vcl.Controls.Helpers,
  Atlas.Vcl.Controls.Menus,
  Atlas.Vcl.Theme.Service;

{$R *.dfm}

const
  // Maße in logischen Pixeln (96 dpi).
  cBarHeight = 30;
  cKindBoxWidth = 120;
  cRememberWidth = 100;
  /// <summary>Schaltfläche „Logdatei mitlesen …“.</summary>
  cLogFilesWidth = 140;
  cTimeWidth = 80;
  cKindWidth = 80;
  cThreadWidth = 60;
  /// <summary>Kleinste Breite der Spalte „Text“, die den Rest der Liste füllt.</summary>
  cTextMinWidth = 320;
  /// <summary>Spalte „Stelle“.</summary>
  cSiteWidth = 150;
  // Einzug eines Menüs unter der gewählten Zeile.
  cMenuIndent = 16;
  // Spalten: Zeit, Art, Thread, Text, Stelle.
  cTextColumn = 3;
  /// <summary>Index der Spalte „Stelle“.</summary>
  cSiteColumn = 4;
  cKindTexts: array[TAtlasEventKind] of TAtlasEventLogTextId = (TAtlasEventLogTextId.DebugEventLogKindOutput,
    TAtlasEventLogTextId.DebugEventLogKindBreakpoint, TAtlasEventLogTextId.DebugEventLogKindModule,
    TAtlasEventLogTextId.DebugEventLogKindThread, TAtlasEventLogTextId.DebugEventLogKindProcess,
    TAtlasEventLogTextId.DebugEventLogKindLogpoint, TAtlasEventLogTextId.DebugEventLogKindLog,
    TAtlasEventLogTextId.DebugEventLogKindOther);

/// <summary>Name der Art für die Anzeige.</summary>
function KindCaption(AKind: TAtlasEventKind): string;
begin
  Result := TAtlasEventLogStrings.Text(cKindTexts[AKind]);
end;

/// <summary>Text der Spalten: Zeit, Art, Thread, Text.</summary>
function Cells(ADebug: TAtlasDebugLogic; const AEntry: TAtlasEventEntry): TArray<string>;
begin
  Result := TArray<string>.Create(ADebug.StopLogic.EventLog.EventTimeText(AEntry), KindCaption(AEntry.Kind),
    AEntry.Thread, AEntry.Text);
end;

/// <summary>Setzt die Zeilenzahl der virtuellen Liste AList, ohne zu rollen. Items.Count := … holt jedes Mal die Zeile
/// mit dem Fokus bzw. die erste ins Bild.</summary>
procedure SetRowCount(AList: TAtlasListView; ACount: Integer);
begin
  ListView_SetItemCountEx(AList.Handle, ACount, LVSICF_NOINVALIDATEALL or LVSICF_NOSCROLL);
end;

{ TAtlasDebugEventLogFrame.TShownRows }

procedure TAtlasDebugEventLogFrame.TShownRows.Fill(const ALog: IAtlasEventLog; const AFilter: TAtlasEventFilter);
begin
  Indexes := nil;
  Dropped := 0;
  if ALog <> nil then
  begin
    Indexes := ALog.Filter(AFilter);
    Dropped := ALog.Dropped;
  end;
end;

function TAtlasDebugEventLogFrame.TShownRows.IndexOf(const ALog: IAtlasEventLog; ARow: Integer): Integer;
begin
  Result := -1;
  if (ALog <> nil) and (ARow >= 0) and (ARow <= High(Indexes)) then
  begin
    Result := ALog.IndexNow(Indexes[ARow], Dropped);
  end;
end;

function TAtlasDebugEventLogFrame.TShownRows.TryEntry(const ALog: IAtlasEventLog; ARow: Integer;
  out AEntry: TAtlasEventEntry): Boolean;
var
  mIndex: Integer;
begin
  AEntry := Default(TAtlasEventEntry);
  mIndex := IndexOf(ALog, ARow);
  Result := mIndex >= 0;
  if Result then
  begin
    AEntry := ALog[mIndex];
  end;
end;

function TAtlasDebugEventLogFrame.TShownRows.RowOf(AIndex: Integer): Integer;
var
  mRow: Integer;
begin
  Result := -1;
  for mRow := 0 to High(Indexes) do
  begin
    if Indexes[mRow] = AIndex then
    begin
      Exit(mRow);
    end;
  end;
end;

procedure TAtlasDebugEventLogFrame.TShownRows.Select(AList: TAtlasListView; AIndex: Integer; AShow: Boolean);
var
  mRow: Integer;
begin
  ListView_SetItemState(AList.Handle, -1, 0, LVIS_SELECTED);
  if Indexes = nil then
  begin
    Exit;
  end;
  mRow := RowOf(AIndex);
  if mRow < 0 then
  begin
    // Ohne Auswahl, auch wenn der Filter sie gerade ausblendet, rollt die Liste mit.
    AList.Items[High(Indexes)].MakeVisible(False);
    Exit;
  end;
  AList.Items[mRow].Selected := True;
  if AShow then
  begin
    AList.Items[mRow].MakeVisible(False);
  end;
end;

{ TAtlasDebugEventLogFrame }

constructor TAtlasDebugEventLogFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  // Der Name aus der DFM stört, wenn mehrere Frames denselben Besitzer haben.
  Name := '';
  CreateFilterBar;
  FSummary := TAtlasStatusLabel.Create(Self);
  FSummary.Parent := Self;
  FMenu := TListMenu.CreateFor(Self);
  CreateList;
  FEmpty := TAtlasEmptyNote.Create(Self);
  FEmpty.Parent := Self;
  FEmpty.Caption := TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogEmpty);
end;

procedure TAtlasDebugEventLogFrame.DebugChanged;
begin
  Refill(False);
end;

procedure TAtlasDebugEventLogFrame.CreateWnd;
begin
  inherited CreateWnd;
  // Auswahllisten und Items.Count der virtuellen Liste brauchen ein Fenster.
  FillKinds;
  FillSavedFilters;
  Refill(False);
end;

procedure TAtlasDebugEventLogFrame.CreateFilterBar;
var
  mTop: TPanel;
begin
  mTop := TPanel.Create(Self);
  mTop.Top := 0;
  mTop.Height := MulDiv(cBarHeight, CurrentPPI, 96);
  mTop.Align := alTop;
  mTop.Parent := Self;
  mTop.BevelOuter := bvNone;
  mTop.ShowCaption := False;
  mTop.ParentBackground := True;

  FTop.Kind := TComboBox.Create(Self);
  FTop.Kind.Parent := mTop;
  FTop.Kind.Align := alLeft;
  FTop.Kind.AlignWithMargins := True;
  FTop.Kind.Style := csDropDownList;
  FTop.Kind.Width := MulDiv(cKindBoxWidth, CurrentPPI, 96);
  FTop.Kind.OnChange := FilterChange;

  FTop.Remember := NewBarButton(mTop, TAtlasEventLogTextId.DebugEventLogRememberFilter, cRememberWidth, RememberClick);
  NewBarButton(mTop, TAtlasEventLogTextId.LogFilesButton, cLogFilesWidth, LogFilesClick);

  FTop.Filter := TComboBox.Create(Self);
  FTop.Filter.Parent := mTop;
  FTop.Filter.Align := alClient;
  FTop.Filter.AlignWithMargins := True;
  FTop.Filter.Style := csDropDown;
  FTop.Filter.TextHint := TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogFilterHint);
  FTop.Filter.OnChange := FilterChange;
end;

function TAtlasDebugEventLogFrame.NewBarButton(ABar: TPanel; AId: TAtlasEventLogTextId; AWidth: Integer;
  AClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(Self);
  Result.Width := MulDiv(AWidth, CurrentPPI, 96);
  // Ohne Fenster richtet die VCL erst später aus, bei alRight nach Left: jeder Knopf rechts von den bisherigen.
  Result.Left := ABar.Width + ABar.ControlCount * Result.Width;
  Result.AlignWithMargins := True;
  Result.Align := alRight;
  Result.Parent := ABar;
  Result.Caption := TAtlasEventLogStrings.Text(AId);
  Result.OnClick := AClick;
end;

{ TAtlasDebugEventLogFrame.TListMenu }

constructor TAtlasDebugEventLogFrame.TListMenu.CreateFor(AFrame: TAtlasDebugEventLogFrame);
begin
  inherited Create(AFrame);
  FFrame := AFrame;
  OnPopup := MenuPopup;
  FOpenItem := AddItem(TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogGoTo), OpenClick);
  FOpenItem.Default := True;
  FCopyItem := AddItem(TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogCopy), CopyClick);
  FSaveItem := AddItem(TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogSave), SaveClick);
  FForgetItem := AddItem(TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogForgetFilter), ForgetClick);
  FClearItem := AddItem(TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogClear), ClearClick);
end;

function TAtlasDebugEventLogFrame.TListMenu.AddItem(const ACaption: string; AClick: TNotifyEvent): TMenuItem;
begin
  Result := TAtlasMenus.Add(Self, ACaption, AClick);
end;

procedure TAtlasDebugEventLogFrame.TListMenu.MenuPopup(Sender: TObject);
var
  mEntry: TAtlasEventEntry;
  mHas, mAny: Boolean;
begin
  mHas := FFrame.TrySelected(mEntry);
  mAny := (FFrame.FLog <> nil) and (FFrame.FLog.Count > 0);
  FOpenItem.Enabled := mHas
    and ((FFrame.Debug.StopLogic.EventLog.EventJumpFind(mEntry.Text).Kind <> TAtlasEventJumpKind.None)
    or ((FFrame.FList.Columns.Count > cSiteColumn) and (mEntry.Kind in cAtlasEventSiteKinds)));
  FCopyItem.Enabled := mHas;
  FSaveItem.Enabled := mAny;
  FForgetItem.Visible := FFrame.HasSavedFilter;
  FClearItem.Enabled := mAny;
end;

procedure TAtlasDebugEventLogFrame.TListMenu.OpenClick(Sender: TObject);
begin
  FFrame.OpenSelected;
end;

procedure TAtlasDebugEventLogFrame.TListMenu.CopyClick(Sender: TObject);
begin
  FFrame.CopySelected;
end;

procedure TAtlasDebugEventLogFrame.TListMenu.SaveClick(Sender: TObject);
begin
  if Assigned(FFrame.FEvents.Save) then
  begin
    FFrame.FEvents.Save();
  end;
end;

procedure TAtlasDebugEventLogFrame.TListMenu.ForgetClick(Sender: TObject);
begin
  if Assigned(FFrame.FEvents.ForgetFilter) then
  begin
    FFrame.FEvents.ForgetFilter(Trim(FFrame.FTop.Filter.Text));
  end;
end;

procedure TAtlasDebugEventLogFrame.TListMenu.ClearClick(Sender: TObject);
begin
  if Assigned(FFrame.FEvents.Clear) then
  begin
    FFrame.FEvents.Clear();
  end;
end;

{ TAtlasDebugEventLogFrame }

procedure TAtlasDebugEventLogFrame.CreateList;
begin
  FList := TAtlasListView.Create(Self);
  FList.Parent := Self;
  FList.Align := alClient;
  FList.AlignWithMargins := True;
  FList.ViewStyle := vsReport;
  FList.OwnerData := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  FList.ReadOnly := True;
  FList.MultiSelect := False;
  FList.ColumnClick := False;
  FList.PopupMenu := FMenu;
  TAtlasListView.AddColumnTo(FList,
    TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogColumnTime), cTimeWidth);
  TAtlasListView.AddColumnTo(FList,
    TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogColumnKind), cKindWidth);
  TAtlasListView.AddColumnTo(FList,
    TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogColumnThread), cThreadWidth);
  TAtlasListView.AddColumnTo(FList,
    TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogColumnText), cTextMinWidth);
  FList.FillColumn(cTextColumn, cTextMinWidth);
  FList.OnData := ListData;
  FList.OnDblClick := ListDblClick;
  FList.OnKeyDown := ListKeyDown;
  FList.OnCustomDrawItem := ListCustomDrawItem;
  FList.OnCustomDrawSubItem := ListCustomDrawSubItem;
end;

procedure TAtlasDebugEventLogFrame.FillKinds;
var
  mKind: TAtlasEventKind;
  mKeep: Integer;
begin
  if not HandleAllocated then
  begin
    Exit;
  end;
  mKeep := FTop.Kind.ItemIndex;
  FTop.Kind.Items.BeginUpdate;
  try
    FTop.Kind.Items.Clear;
    FTop.Kind.Items.Add(TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogKindAll));
    for mKind := Low(TAtlasEventKind) to High(TAtlasEventKind) do
    begin
      FTop.Kind.Items.Add(KindCaption(mKind));
    end;
  finally
    FTop.Kind.Items.EndUpdate;
  end;
  if mKeep < 0 then
  begin
    mKeep := 0;
  end;
  FTop.Kind.ItemIndex := mKeep;
end;

procedure TAtlasDebugEventLogFrame.FillSavedFilters;
var
  mText: string;
  mFilter: string;
  mStart, mLength: Integer;
begin
  if not HandleAllocated then
  begin
    Exit;
  end;
  mText := FTop.Filter.Text;
  mStart := FTop.Filter.SelStart;
  mLength := FTop.Filter.SelLength;
  FTop.Filter.Items.BeginUpdate;
  try
    FTop.Filter.Items.Clear;
    for mFilter in FSavedFilters do
    begin
      FTop.Filter.Items.Add(mFilter);
    end;
  finally
    FTop.Filter.Items.EndUpdate;
  end;
  FTop.Filter.Text := mText;
  // Neuer Text setzt die Schreibmarke an den Anfang; der Benutzer kann gerade tippen.
  FTop.Filter.SelStart := mStart;
  FTop.Filter.SelLength := mLength;
end;

function TAtlasDebugEventLogFrame.CurrentFilter: TAtlasEventFilter;
var
  mKinds: TAtlasEventKinds;
begin
  mKinds := cAtlasEventAllKinds;
  if FTop.Kind.ItemIndex > 0 then
  begin
    mKinds := [TAtlasEventKind(FTop.Kind.ItemIndex - 1)];
  end;
  Result := TAtlasEventFilter.Create(FTop.Filter.Text, mKinds);
end;

procedure TAtlasDebugEventLogFrame.FilterChange(Sender: TObject);
begin
  Refill(True);
end;

procedure TAtlasDebugEventLogFrame.RememberClick(Sender: TObject);
begin
  if (Trim(FTop.Filter.Text) <> '') and Assigned(FEvents.RememberFilter) then
  begin
    FEvents.RememberFilter(Trim(FTop.Filter.Text));
  end;
end;

procedure TAtlasDebugEventLogFrame.LogFilesClick(Sender: TObject);
begin
  if Assigned(FEvents.EditLogFiles) then
  begin
    FEvents.EditLogFiles();
  end;
end;

function TAtlasDebugEventLogFrame.HasSavedFilter: Boolean;
var
  mFilter: string;
begin
  Result := False;
  for mFilter in FSavedFilters do
  begin
    Result := Result or SameText(mFilter, Trim(FTop.Filter.Text));
  end;
end;

procedure TAtlasDebugEventLogFrame.ListData(Sender: TObject; Item: TListItem);
var
  mEntry: TAtlasEventEntry;
  mTexts: TArray<string>;
  mPart: Integer;
begin
  if not FRows.TryEntry(FLog, Item.Index, mEntry) then
  begin
    Exit;
  end;
  mTexts := Cells(Debug, mEntry);
  Item.Caption := mTexts[0];
  for mPart := 1 to High(mTexts) do
  begin
    Item.SubItems.Add(mTexts[mPart]);
  end;
  if (FList.Columns.Count > cSiteColumn) and Assigned(FEvents.SiteText) then
  begin
    Item.SubItems.Add(FEvents.SiteText(mEntry));
  end;
end;

procedure TAtlasDebugEventLogFrame.ListDblClick(Sender: TObject);
begin
  OpenSelected;
end;

procedure TAtlasDebugEventLogFrame.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  TAtlasControls.OpenOrCopyKey(Key, Shift, OpenSelected, CopySelected);
end;

procedure TAtlasDebugEventLogFrame.ListCustomDrawItem(Sender: TCustomListView; Item: TListItem;
  State: TCustomDrawState; var DefaultDraw: Boolean);
begin
  DefaultDraw := True;
  RowColor(Item);
end;

procedure TAtlasDebugEventLogFrame.ListCustomDrawSubItem(Sender: TCustomListView; Item: TListItem;
  SubItem: Integer; State: TCustomDrawState; var DefaultDraw: Boolean);
begin
  DefaultDraw := True;
  RowColor(Item);
end;

procedure TAtlasDebugEventLogFrame.RowColor(AItem: TListItem);
var
  mEntry: TAtlasEventEntry;
  mColor: Cardinal;
begin
  if AItem = nil then
  begin
    Exit;
  end;
  // Fläche und Schrift über den Stil (TAtlasUiTheme.RowColors): Sobald der Handler die Canvas anfasst, malt die
  // Liste mit Canvas.Brush; eine Systemfarbe dort wäre im dunklen IDE-Thema weiß.
  TAtlasUiTheme.RowColors(FList.Canvas, FList, AItem.Selected, False);
  if AItem.Selected or not FRows.TryEntry(FLog, AItem.Index, mEntry) then
  begin
    Exit;
  end;
  if Debug.StopLogic.EventLog.EventColorOf(FColors, mEntry.Text, mColor) then
  begin
    FList.Canvas.Font.Color := TColor(mColor);
  end;
end;

procedure TAtlasDebugEventLogFrame.SetLog(const ALog: IAtlasEventLog; const AColors: TAtlasEventColors;
  const ASavedFilters: TArray<string>);
var
  mNewFilters: Boolean;
begin
  FLog := ALog;
  FColors := AColors;
  // Läuft bei jeder neuen Zeile: Das Feld, in dem der Benutzer tippt, nur anfassen, wenn sich etwas geändert hat.
  mNewFilters := string.Join(#10, ASavedFilters) <> string.Join(#10, FSavedFilters);
  FSavedFilters := ASavedFilters;
  if mNewFilters then
  begin
    FillSavedFilters;
  end;
  Refill(False);
end;

procedure TAtlasDebugEventLogFrame.Refill(AShowSelected: Boolean);
var
  mFilter: TAtlasEventFilter;
  mSelected, mRow, mTop, mTotal: Integer;
  mShow: Boolean;
begin
  // Die leere Liste ist ausgeblendet und bekommt nach dem Andocken von selbst kein neues Fenster (#4571).
  if HandleAllocated then
  begin
    FList.HandleNeeded;
  end;
  // Items.Count der virtuellen Liste braucht ein Fenster (CreateWnd ruft erneut), die Summe die Dienste (DebugChanged).
  if not FList.HandleAllocated or (Debug = nil) then
  begin
    Exit;
  end;
  mSelected := -1;
  mShow := AShowSelected;
  if FList.Selected <> nil then
  begin
    mRow := FList.Selected.Index;
    mSelected := FRows.IndexOf(FLog, mRow);
    // Weggerollt bleibt weggerollt, auch wenn laufend Zeilen dazukommen.
    mTop := ListView_GetTopIndex(FList.Handle);
    mShow := mShow or ((mRow >= mTop) and (mRow < mTop + ListView_GetCountPerPage(FList.Handle)));
  end;
  mFilter := CurrentFilter;
  FRows.Fill(FLog, mFilter);
  mTotal := 0;
  if FLog <> nil then
  begin
    mTotal := FLog.Count;
  end;
  SetRowCount(FList, Length(FRows.Indexes));
  FList.FitColumns;
  FRows.Select(FList, mSelected, mShow);
  FList.Invalidate;
  FEmpty.Visible := mTotal = 0;
  FList.Visible := mTotal > 0;
  if not Debug.StopLogic.EventLog.EventFilterValid(mFilter) then
  begin
    FSummary.Caption := TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogInvalidRegex);
  end
  else
  begin
    FSummary.Caption := TAtlasEventLogStrings.Fmt(TAtlasEventLogTextId.DebugEventLogSummary, [Length(FRows.Indexes),
      mTotal]);
  end;
end;

function TAtlasDebugEventLogFrame.TrySelected(out AEntry: TAtlasEventEntry): Boolean;
begin
  AEntry := Default(TAtlasEventEntry);
  Result := (FList.Selected <> nil) and FRows.TryEntry(FLog, FList.Selected.Index, AEntry);
end;

function TAtlasDebugEventLogFrame.SelectEntry(AElapsedMs: Int64; const AText: string): Boolean;
var
  mIndex: Integer;
  mEntry: TAtlasEventEntry;
begin
  Result := False;
  if (FLog = nil) or not FList.HandleAllocated then
  begin
    Exit;
  end;
  for mIndex := High(FRows.Indexes) downto 0 do
  begin
    if FRows.TryEntry(FLog, mIndex, mEntry) and (mEntry.ElapsedMs = AElapsedMs) and (mEntry.Text = AText) then
    begin
      ListView_SetItemState(FList.Handle, -1, 0, LVIS_SELECTED);
      FList.Items[mIndex].Selected := True;
      FList.Items[mIndex].Focused := True;
      FList.Items[mIndex].MakeVisible(False);
      Exit(True);
    end;
  end;
end;

procedure TAtlasDebugEventLogFrame.OpenSelected;
var
  mEntry: TAtlasEventEntry;
begin
  if TrySelected(mEntry) and Assigned(FEvents.Open) then
  begin
    FEvents.Open(mEntry);
  end;
end;

procedure TAtlasDebugEventLogFrame.CopySelected;
var
  mEntry: TAtlasEventEntry;
begin
  if TrySelected(mEntry) then
  begin
    Clipboard.AsText := mEntry.Text;
  end;
end;

procedure TAtlasDebugEventLogFrame.ShowSites(AVisible: Boolean);
begin
  if AVisible = (FList.Columns.Count > cSiteColumn) then
  begin
    Exit;
  end;
  if AVisible then
  begin
    FList.AddColumn(TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogColumnSite), cSiteWidth);
  end
  else
  begin
    FList.Columns.Delete(cSiteColumn);
  end;
  FList.FitColumns;
  RedrawSites;
end;

procedure TAtlasDebugEventLogFrame.RedrawSites;
begin
  // Die virtuelle Liste holt die Texte sichtbarer Zeilen beim Zeichnen neu.
  FList.Invalidate;
end;

function TAtlasDebugEventLogFrame.SelectedPoint: TPoint;
var
  mRow: TRect;
begin
  Result := Mouse.CursorPos;
  if FList.Selected = nil then
  begin
    Exit;
  end;
  mRow := FList.Selected.DisplayRect(drBounds);
  if not mRow.Contains(FList.ScreenToClient(Result)) then
  begin
    Result := FList.ClientToScreen(TPoint.Create(mRow.Left + MulDiv(cMenuIndent, CurrentPPI, 96), mRow.Bottom));
  end;
end;

end.
