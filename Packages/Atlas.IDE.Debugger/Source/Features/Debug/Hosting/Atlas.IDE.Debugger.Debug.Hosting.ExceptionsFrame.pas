/// <summary>Inhalt des Seitenfensters „Exception-Verlauf“: Filter, Liste der Exceptions und Aufrufstapel.</summary>
/// <remarks>
/// Inhalt des Seitenfensters „Exception-Verlauf“ (#517), reine VCL: oben die
/// Auswahl der Klasse („Alle Klassen“ oder eine aus dem Verlauf) und ein
/// Textfilter (jedes Wort muss in Klasse, Meldung, Ort, Routine oder Thread
/// vorkommen), darunter die Liste mit Uhrzeit (zuletzt gesehen), Klasse,
/// Meldung, Anzahl, Ort und Thread, zuletzt gesehene zuerst. Still
/// fortgesetzte Exceptions (Ignorier-Liste) stehen grau, Klassen auf der
/// Ignorier-Liste mit „ignoriert“ hinter der Anzahl. Unten die Summe.
/// Bedienung: Klick, Doppelklick oder Enter springt zur Stelle (OnOpen, nur mit
/// Quelltext), Strg+C kopiert die Meldung (OnCopy). Kontextmenü: Springen,
/// „Klasse künftig ignorieren“ bzw. „Wieder anhalten“ (OnIgnoreClass mit
/// True/False), „Nur bei Meldungen wie dieser anhalten …“ und „Meldungen wie
/// diese ignorieren …“ (#2549, MessageRule, nur mit Meldung), „Regeln mit
/// Meldung für X entfernen“ (RemoveMessageRules, nur wenn es welche gibt),
/// „Exception-Regeln …“ (#838, ShowRules), „Meldung kopieren“, „Verlauf
/// leeren“ (OnClear). Die
/// IDE-Schicht hält den Verlauf und ruft nach jeder Änderung SetHistory.
/// Unten der Aufrufstapel des gewählten Eintrags (#578, Stack,
/// TAtlasDebugExceptionStack). Filterleiste und Meldungen an die IDE-Schicht
/// stehen in Atlas.IDE.Debugger.Debug.Hosting.ExceptionsParts. Die DFM ist leer, weil TCustomFrame.Create für
/// abgeleitete Frames eine Ressource verlangt; aufgebaut wird im Code.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ExceptionsFrame;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Menus,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionStack,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionsParts,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions,
  Atlas.IDE.Debugger.Debug.Hosting.Logic,
  Atlas.IDE.Debugger.Debug.Hosting.LogicFrame;

type
  TAtlasDebugExceptionsFrame = class(TAtlasDebugLogicFrame)
  private type
    /// <summary>Kontextmenü der Liste: Springen, Klasse ignorieren bzw. wieder anhalten, kopieren, leeren.</summary>
    TListMenu = class(TPopupMenu)
    private
      FFrame: TAtlasDebugExceptionsFrame;
      FOpenItem: TMenuItem;
      FIgnoreItem: TMenuItem;
      FStopItem: TMenuItem;
      FStopOnlyItem: TMenuItem;
      FIgnoreMessageItem: TMenuItem;
      FRemoveRulesItem: TMenuItem;
      FRulesItem: TMenuItem;
      FCopyItem: TMenuItem;
      FClearItem: TMenuItem;
      /// <summary>Neuer Menüeintrag mit Beschriftung ACaption und Klick AClick.</summary>
      function AddItem(const ACaption: string; AClick: TNotifyEvent): TMenuItem;
      /// <summary>Gibt die Einträge je nach Auswahl frei.</summary>
      procedure MenuPopup(Sender: TObject);
      /// <summary>Springt zur Stelle des gewählten Eintrags.</summary>
      procedure OpenClick(Sender: TObject);
      /// <summary>Ignoriert die Klasse des gewählten Eintrags.</summary>
      procedure IgnoreClick(Sender: TObject);
      /// <summary>Hält bei der Klasse des gewählten Eintrags wieder an.</summary>
      procedure StopClick(Sender: TObject);
      /// <summary>Regel: nur bei Meldungen wie dieser anhalten.</summary>
      procedure StopOnlyClick(Sender: TObject);
      /// <summary>Regel: Meldungen wie diese ignorieren.</summary>
      procedure IgnoreMessageClick(Sender: TObject);
      /// <summary>Entfernt die Regeln nach Meldung zur Klasse des gewählten Eintrags.</summary>
      procedure RemoveRulesClick(Sender: TObject);
      /// <summary>Öffnet das Fenster „Exception-Regeln“.</summary>
      procedure RulesClick(Sender: TObject);
      /// <summary>Legt eine Regel nach der Meldung des gewählten Eintrags an; AIgnore ignoriert statt
      /// anzuhalten.</summary>
      procedure MessageRule(AIgnore: Boolean);
      /// <summary>Kopiert den gewählten Eintrag.</summary>
      procedure CopyClick(Sender: TObject);
      /// <summary>Leert den Verlauf.</summary>
      procedure ClearClick(Sender: TObject);
    public
      /// <summary>Legt das Kontextmenü für AFrame an.</summary>
      constructor CreateFor(AFrame: TAtlasDebugExceptionsFrame);
    end;
    /// <summary>Gezeigter Verlauf: Einträge (zuletzt gesehen zuerst), Klassen und Summe aller Exceptions.</summary>
    THistoryData = record
      Entries: TAtlasDebugExceptions;
      Classes: TArray<string>;
      Total: Integer;
    end;
  private
    FFilterBar: TAtlasDebugExceptionsFilterBar;
    FList: TListView;
    FStack: TAtlasDebugExceptionStack;
    FEmpty: TLabel;
    FSummary: TLabel;
    FMenu: TListMenu;
    FHistory: THistoryData;
    FIgnore: TAtlasDebugIgnoreList;
    /// <summary>Gezeigte Einträge in der Reihenfolge der Listenzeilen.</summary>
    FShown: TAtlasDebugExceptions;
    FHooks: TAtlasDebugExceptionsHooks;
    /// <summary>Legt die Liste an.</summary>
    procedure BuildList;
    /// <summary>Füllt die Auswahl der Klassen aus dem Verlauf.</summary>
    procedure FillClasses;
    /// <summary>Füllt die Liste nach Filter neu und behält die Auswahl.</summary>
    procedure Refill;
    /// <summary>Füllt die Liste mit den gefilterten Einträgen und wählt ASelected wieder.</summary>
    procedure FillList(const ASelected: string);
    /// <summary>Zeigt den Stapel des gewählten Eintrags.</summary>
    procedure FillStack;
    /// <summary>Filter geändert: neu füllen.</summary>
    procedure FilterChange(Sender: TObject);
    /// <summary>Pfeil runter springt vom Filter in die Liste.</summary>
    procedure FilterKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Doppelklick springt zur Stelle.</summary>
    procedure ListDblClick(Sender: TObject);
    /// <summary>Verteilt die Breite auf die Spalten, bei schmalem Fenster anders.</summary>
    procedure ListResize(Sender: TObject);
    /// <summary>Enter springt, Strg+C kopiert.</summary>
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Auswahl geändert: Stapel zeigen.</summary>
    procedure ListSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    /// <summary>Zeichnet eine Zeile, ignorierte grau.</summary>
    procedure ListCustomDrawItem(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState;
      var DefaultDraw: Boolean);
    /// <summary>Zeichnet eine Teilzelle, ignorierte grau.</summary>
    procedure ListCustomDrawSubItem(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
      State: TCustomDrawState; var DefaultDraw: Boolean);
  protected
    /// <inheritdoc/>
    procedure DebugChanged; override;
    procedure CreateWnd; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Verlauf und Ignorier-Liste zeigen; Filter und Auswahl bleiben, soweit möglich.</summary>
    procedure SetHistory(const AHistory: IAtlasDebugExceptionHistory; const AIgnore: TAtlasDebugIgnoreList);
    /// <summary>Gewählter Eintrag; False ohne Auswahl.</summary>
    function TrySelected(out AException: TAtlasDebugException): Boolean;
    /// <summary>Springt zur Stelle des gewählten Eintrags, wenn er Quelltext hat.</summary>
    procedure OpenSelected;
    /// <summary>Kopiert den gewählten Eintrag.</summary>
    procedure CopySelected;
    /// <summary>Text der Spalten einer Zeile: Uhrzeit, Klasse, Meldung, Anzahl, Ort, Thread.</summary>
    class function Cells(ADebug: TAtlasDebugLogic; const AException: TAtlasDebugException;
      AIgnoredClass: Boolean): TArray<string>; static;
    /// <summary>Leiste mit Klasse und Filter.</summary>
    property FilterBar: TAtlasDebugExceptionsFilterBar read FFilterBar;
    /// <summary>Liste der Exceptions.</summary>
    property List: TListView read FList;
    /// <summary>Hinweis bei leerem Verlauf.</summary>
    property EmptyLabel: TLabel read FEmpty;
    /// <summary>Zusammenfassung.</summary>
    property SummaryLabel: TLabel read FSummary;
    /// <summary>Angezeigte Einträge.</summary>
    property Shown: TAtlasDebugExceptions read FShown;
    /// <summary>Aufrufstapel des gewählten Eintrags (#578).</summary>
    property Stack: TAtlasDebugExceptionStack read FStack;
    /// <summary>Meldungen an die IDE-Schicht: springen, kopieren, Klasse ignorieren, Verlauf leeren.</summary>
    property Hooks: TAtlasDebugExceptionsHooks read FHooks;
  end;

implementation

uses
  Atlas.Vcl.Controls.EmptyNote,
  Atlas.Vcl.Controls.StatusLine,
  System.Math,
  Winapi.Windows,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionsTexts,
  Atlas.Vcl.Controls.Helpers,
  Atlas.Vcl.Controls.Menus,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Theme.Service;

{$R *.dfm}

/// <summary>Zeile AItem ist eine still fortgesetzte Exception aus AShown.</summary>
function ShownIgnored(const AShown: TAtlasDebugExceptions; AItem: TListItem): Boolean;
begin
  Result := (AItem <> nil) and (AItem.Index <= High(AShown)) and AShown[AItem.Index].Ignored;
end;

{ TAtlasDebugExceptionsFrame.TListMenu }

constructor TAtlasDebugExceptionsFrame.TListMenu.CreateFor(AFrame: TAtlasDebugExceptionsFrame);
begin
  inherited Create(AFrame);
  FFrame := AFrame;
  OnPopup := MenuPopup;
  FOpenItem := AddItem(TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsGoTo), OpenClick);
  FOpenItem.Default := True;
  FIgnoreItem := AddItem(TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsIgnoreClass), IgnoreClick);
  FStopItem := AddItem(TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsStopAgain), StopClick);
  FStopOnlyItem := AddItem(TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsStopOnlyMessage),
    StopOnlyClick);
  FIgnoreMessageItem := AddItem(TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsIgnoreMessage),
    IgnoreMessageClick);
  FRemoveRulesItem := AddItem('', RemoveRulesClick);
  FRulesItem := AddItem(TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsRules), RulesClick);
  FCopyItem := AddItem(TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsCopy), CopyClick);
  FClearItem := AddItem(TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsClear), ClearClick);
end;

function TAtlasDebugExceptionsFrame.TListMenu.AddItem(const ACaption: string; AClick: TNotifyEvent): TMenuItem;
begin
  Result := TAtlasMenus.Add(Self, ACaption, AClick);
end;

procedure TAtlasDebugExceptionsFrame.TListMenu.MenuPopup(Sender: TObject);
var
  mEntry: TAtlasDebugException;
  mHas, mIgnored: Boolean;
begin
  mHas := FFrame.TrySelected(mEntry);
  mIgnored := mHas and FFrame.Debug.StopLogic.ExceptionRules.IgnoresClass(FFrame.FIgnore, mEntry.ExceptionClass);
  FOpenItem.Enabled := mHas and mEntry.HasSource;
  FIgnoreItem.Visible := not mIgnored;
  FIgnoreItem.Enabled := mHas;
  FStopItem.Visible := mIgnored;
  FStopOnlyItem.Visible := mHas and FFrame.FHooks.MessageRulesOn and (Trim(mEntry.Message) <> '') and
    Assigned(FFrame.FHooks.MessageRule);
  FIgnoreMessageItem.Visible := FStopOnlyItem.Visible;
  FRulesItem.Visible := Assigned(FFrame.FHooks.ShowRules);
  FRemoveRulesItem.Visible := mHas and FFrame.FHooks.MessageRulesOn and Assigned(FFrame.FHooks.RemoveMessageRules) and
    FFrame.Debug.StopLogic.ExceptionRules.HasMessageRules(FFrame.FIgnore, mEntry.ExceptionClass);
  FCopyItem.Enabled := mHas;
  FClearItem.Enabled := FFrame.FHistory.Entries <> nil;
  if mHas then
  begin
    FIgnoreItem.Caption := TAtlasExceptionsStrings.Fmt(TAtlasExceptionsTextId.DebugExceptionsIgnoreClassNamed,
      [mEntry.ExceptionClass]);
    FStopItem.Caption := TAtlasExceptionsStrings.Fmt(TAtlasExceptionsTextId.DebugExceptionsStopAgainNamed,
      [mEntry.ExceptionClass]);
    FRemoveRulesItem.Caption := TAtlasExceptionsStrings.Fmt(TAtlasExceptionsTextId.DebugExceptionsRemoveMessageRules,
      [mEntry.ExceptionClass]);
  end
  else
  begin
    FIgnoreItem.Caption := TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsIgnoreClass);
    FStopItem.Caption := TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsStopAgain);
  end;
end;

procedure TAtlasDebugExceptionsFrame.TListMenu.OpenClick(Sender: TObject);
begin
  FFrame.OpenSelected;
end;

procedure TAtlasDebugExceptionsFrame.TListMenu.IgnoreClick(Sender: TObject);
var
  mEntry: TAtlasDebugException;
begin
  if FFrame.TrySelected(mEntry) and Assigned(FFrame.FHooks.IgnoreClass) then
  begin
    FFrame.FHooks.IgnoreClass(mEntry.ExceptionClass, True);
  end;
end;

procedure TAtlasDebugExceptionsFrame.TListMenu.StopClick(Sender: TObject);
var
  mEntry: TAtlasDebugException;
begin
  if FFrame.TrySelected(mEntry) and Assigned(FFrame.FHooks.IgnoreClass) then
  begin
    FFrame.FHooks.IgnoreClass(mEntry.ExceptionClass, False);
  end;
end;

procedure TAtlasDebugExceptionsFrame.TListMenu.MessageRule(AIgnore: Boolean);
var
  mEntry: TAtlasDebugException;
begin
  if FFrame.TrySelected(mEntry) and Assigned(FFrame.FHooks.MessageRule) then
  begin
    FFrame.FHooks.MessageRule(mEntry, AIgnore);
  end;
end;

procedure TAtlasDebugExceptionsFrame.TListMenu.StopOnlyClick(Sender: TObject);
begin
  MessageRule(False);
end;

procedure TAtlasDebugExceptionsFrame.TListMenu.IgnoreMessageClick(Sender: TObject);
begin
  MessageRule(True);
end;

procedure TAtlasDebugExceptionsFrame.TListMenu.RemoveRulesClick(Sender: TObject);
var
  mEntry: TAtlasDebugException;
begin
  if FFrame.TrySelected(mEntry) and Assigned(FFrame.FHooks.RemoveMessageRules) then
  begin
    FFrame.FHooks.RemoveMessageRules(mEntry.ExceptionClass);
  end;
end;

procedure TAtlasDebugExceptionsFrame.TListMenu.RulesClick(Sender: TObject);
begin
  if Assigned(FFrame.FHooks.ShowRules) then
  begin
    FFrame.FHooks.ShowRules();
  end;
end;

procedure TAtlasDebugExceptionsFrame.TListMenu.CopyClick(Sender: TObject);
begin
  FFrame.CopySelected;
end;

procedure TAtlasDebugExceptionsFrame.TListMenu.ClearClick(Sender: TObject);
begin
  if Assigned(FFrame.FHooks.Clear) then
  begin
    FFrame.FHooks.Clear();
  end;
end;

{ TAtlasDebugExceptionsFrame }

constructor TAtlasDebugExceptionsFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  // Der Name aus der DFM stört, wenn mehrere Frames denselben Besitzer haben.
  Name := '';
  FIgnore := TAtlasDebugIgnoreList.Empty;
  FHooks := TAtlasDebugExceptionsHooks.Create;
  FFilterBar := TAtlasDebugExceptionsFilterBar.CreateIn(Self, FilterChange, FilterKeyDown);
  // Schmales Fenster: mit „…“ kürzen statt abschneiden (TAtlasStatusLabel).
  FSummary := TAtlasStatusLabel.Create(Self);
  FSummary.Parent := Self;
  // Aufrufstapel des gewählten Eintrags (#578) über der Summe.
  FStack := TAtlasDebugExceptionStack.CreateIn(Self);
  FMenu := TListMenu.CreateFor(Self);
  BuildList;
  // Ohne Exceptions: Hinweis statt leerer Liste.
  FEmpty := TAtlasEmptyNote.Create(Self);
  FEmpty.Parent := Self;
  FEmpty.Caption := TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsEmpty);
end;

procedure TAtlasDebugExceptionsFrame.DebugChanged;
begin
  FStack.Debug := Debug;
  Refill;
end;

destructor TAtlasDebugExceptionsFrame.Destroy;
begin
  FreeAndNil(FHooks);
  inherited Destroy;
end;

procedure TAtlasDebugExceptionsFrame.BuildList;
const
  // Spaltenbreiten bei 96 dpi.
  cTimeWidth = 70;
  cClassWidth = 130;
  cMessageWidth = 260;
  cCountWidth = 60;
  cLocationWidth = 170;
  cThreadWidth = 110;
var
  mList: TListView;
begin
  mList := TAtlasListView.Create(Self);
  FList := mList;
  mList.Parent := Self;
  mList.Align := alClient;
  mList.AlignWithMargins := True;
  mList.ViewStyle := vsReport;
  mList.RowSelect := True;
  mList.HideSelection := False;
  mList.ReadOnly := True;
  mList.MultiSelect := False;
  mList.ColumnClick := False;
  mList.PopupMenu := FMenu;
  TAtlasListView.AddColumnTo(mList,
    TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsColumnTime), cTimeWidth);
  TAtlasListView.AddColumnTo(mList,
    TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsColumnClass), cClassWidth);
  TAtlasListView.AddColumnTo(mList,
    TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsColumnMessage), cMessageWidth);
  TAtlasListView.AddColumnTo(mList, TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsColumnCount),
    cCountWidth).Alignment := taRightJustify;
  TAtlasListView.AddColumnTo(mList,
    TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsColumnLocation), cLocationWidth);
  TAtlasListView.AddColumnTo(mList,
    TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsColumnThread), cThreadWidth);
  mList.OnDblClick := ListDblClick;
  mList.OnSelectItem := ListSelectItem;
  mList.OnKeyDown := ListKeyDown;
  mList.OnCustomDrawItem := ListCustomDrawItem;
  mList.OnCustomDrawSubItem := ListCustomDrawSubItem;
  mList.OnResize := ListResize;
end;

procedure TAtlasDebugExceptionsFrame.ListResize(Sender: TObject);
const
  // Breiten bei 96 dpi wie in BuildList; schmal zählen nur Klasse und Meldung.
  cWide: array[0..5] of Integer = (70, 130, 260, 60, 170, 110);
  cNarrowLimit = 520;
  cMinMessage = 80;
var
  mIndex, mOthers, mMin: Integer;
  mNarrow: Boolean;
begin
  // Schmales Dockfenster: Zeit, Anzahl, Stelle und Thread ausblenden (stehen im Stapel bzw. Tooltip), die Meldung
  // füllt den Rest; breit die festen Breiten und die Meldung nimmt, was übrig ist.
  if not FList.HandleAllocated or (FList.Columns.Count <> Length(cWide)) then
  begin
    Exit;
  end;
  mNarrow := FList.ClientWidth < MulDiv(cNarrowLimit, CurrentPPI, 96);
  mOthers := 0;
  for mIndex := 0 to High(cWide) do
  begin
    if mIndex = 2 then
    begin
      Continue;
    end;
    if mNarrow and (mIndex <> 1) then
    begin
      FList.Columns[mIndex].Width := 0;
    end
    else
    begin
      FList.Columns[mIndex].Width := MulDiv(cWide[mIndex], CurrentPPI, 96);
    end;
    Inc(mOthers, FList.Columns[mIndex].Width);
  end;
  mMin := MulDiv(cMinMessage, CurrentPPI, 96);
  if not mNarrow then
  begin
    mMin := MulDiv(cWide[2], CurrentPPI, 96);
  end;
  FList.Columns[2].Width := Max(mMin, FList.ClientWidth - mOthers);
end;

procedure TAtlasDebugExceptionsFrame.CreateWnd;
begin
  inherited CreateWnd;
  // Die Auswahl der Klasse braucht ein Fenster (TComboBox.Items).
  FillClasses;
  Refill;
end;

procedure TAtlasDebugExceptionsFrame.FillClasses;
begin
  // Erst mit Fenster (CreateWnd): TComboBox.Items braucht eins.
  if HandleAllocated then
  begin
    FFilterBar.FillClasses(FHistory.Classes);
  end;
end;

procedure TAtlasDebugExceptionsFrame.Refill;
var
  mEntry, mCurrent: TAtlasDebugException;
  mWords: TArray<string>;
  mSelected, mOnlyClass: string;
begin
  // Ohne Dienste (noch nicht verbunden) füllt DebugChanged, ohne Fenster CreateWnd.
  if (Debug = nil) or not HandleAllocated then
  begin
    Exit;
  end;
  mSelected := '';
  if TrySelected(mCurrent) then
  begin
    mSelected := Debug.StopLogic.Exceptions.ExceptionKey(mCurrent);
  end;
  FShown := nil;
  mWords := Debug.StopLogic.Exceptions.FilterWords(FFilterBar.Filter.Text);
  mOnlyClass := FFilterBar.SelectedClass;
  for mEntry in FHistory.Entries do
  begin
    if Debug.StopLogic.Exceptions.ExceptionMatches(mEntry, mOnlyClass, mWords) then
    begin
      FShown := FShown + [mEntry];
    end;
  end;
  FillList(mSelected);
  FEmpty.Visible := FHistory.Entries = nil;
  FList.Visible := FHistory.Entries <> nil;
  FStack.SetShown(FHistory.Entries <> nil);
  FillStack;
  FSummary.Caption := TAtlasExceptionsStrings.Fmt(TAtlasExceptionsTextId.DebugExceptionsSummary,
    [Length(FHistory.Entries), FHistory.Total]);
end;

procedure TAtlasDebugExceptionsFrame.FillList(const ASelected: string);
var
  mEntry: TAtlasDebugException;
  mItem: TListItem;
  mTexts: TArray<string>;
  mPart: Integer;
begin
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mEntry in FShown do
    begin
      mTexts := Cells(Debug, mEntry, Debug.StopLogic.ExceptionRules.IgnoresClass(FIgnore, mEntry.ExceptionClass));
      mItem := FList.Items.Add;
      mItem.Caption := mTexts[0];
      for mPart := 1 to High(mTexts) do
      begin
        mItem.SubItems.Add(mTexts[mPart]);
      end;
      if (ASelected <> '') and (Debug.StopLogic.Exceptions.ExceptionKey(mEntry) = ASelected) then
      begin
        mItem.Selected := True;
      end;
    end;
  finally
    FList.Items.EndUpdate;
  end;
end;

procedure TAtlasDebugExceptionsFrame.FillStack;
var
  mEntry: TAtlasDebugException;
begin
  if TrySelected(mEntry) then
  begin
    FStack.ShowFor(Debug.StopLogic.Exceptions.ExceptionKey(mEntry), mEntry.Frames);
  end
  else
  begin
    FStack.ShowFor('', nil);
  end;
end;

procedure TAtlasDebugExceptionsFrame.FilterChange(Sender: TObject);
begin
  Refill;
end;

procedure TAtlasDebugExceptionsFrame.FilterKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  // ↓ führt in die Liste.
  if (Key = VK_DOWN) and (FList.Items.Count > 0) then
  begin
    FList.SetFocus;
    if FList.Selected = nil then
    begin
      FList.Items[0].Selected := True;
    end;
    Key := 0;
  end;
end;

procedure TAtlasDebugExceptionsFrame.ListDblClick(Sender: TObject);
begin
  OpenSelected;
end;

procedure TAtlasDebugExceptionsFrame.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  TAtlasControls.OpenOrCopyKey(Key, Shift, OpenSelected, CopySelected);
end;

procedure TAtlasDebugExceptionsFrame.ListSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  FillStack;
end;

procedure TAtlasDebugExceptionsFrame.ListCustomDrawItem(Sender: TCustomListView; Item: TListItem;
  State: TCustomDrawState; var DefaultDraw: Boolean);
begin
  DefaultDraw := True;
  // Still fortgesetzt: ganze Zeile grau.
  TAtlasUiTheme.RowColors(Sender.Canvas, FList, Item.Selected, ShownIgnored(FShown, Item));
end;

procedure TAtlasDebugExceptionsFrame.ListCustomDrawSubItem(Sender: TCustomListView; Item: TListItem;
  SubItem: Integer; State: TCustomDrawState; var DefaultDraw: Boolean);
begin
  DefaultDraw := True;
  TAtlasUiTheme.RowColors(Sender.Canvas, FList, Item.Selected, ShownIgnored(FShown, Item));
end;

procedure TAtlasDebugExceptionsFrame.SetHistory(const AHistory: IAtlasDebugExceptionHistory;
  const AIgnore: TAtlasDebugIgnoreList);
var
  mIndex: Integer;
begin
  FIgnore := AIgnore;
  FHistory := Default(THistoryData);
  if AHistory <> nil then
  begin
    // Reihenfolge des Verlaufs: zuletzt gesehen zuerst.
    for mIndex in AHistory.Filter('', '') do
    begin
      FHistory.Entries := FHistory.Entries + [AHistory[mIndex]];
    end;
    FHistory.Classes := AHistory.Classes;
    FHistory.Total := AHistory.Total;
  end;
  FillClasses;
  Refill;
end;

function TAtlasDebugExceptionsFrame.TrySelected(out AException: TAtlasDebugException): Boolean;
begin
  Result := (FList <> nil) and (FList.Selected <> nil) and (FList.Selected.Index <= High(FShown));
  if Result then
  begin
    AException := FShown[FList.Selected.Index];
  end
  else
  begin
    AException := Default(TAtlasDebugException);
  end;
end;

procedure TAtlasDebugExceptionsFrame.OpenSelected;
var
  mEntry: TAtlasDebugException;
begin
  if TrySelected(mEntry) and mEntry.HasSource and Assigned(FHooks.Open) then
  begin
    FHooks.Open(mEntry);
  end;
end;

procedure TAtlasDebugExceptionsFrame.CopySelected;
var
  mEntry: TAtlasDebugException;
begin
  if TrySelected(mEntry) and Assigned(FHooks.Copy) then
  begin
    FHooks.Copy(mEntry);
  end;
end;

class function TAtlasDebugExceptionsFrame.Cells(ADebug: TAtlasDebugLogic; const AException: TAtlasDebugException;
  AIgnoredClass: Boolean): TArray<string>;
var
  mCount: string;
begin
  mCount := IntToStr(AException.Count);
  if AIgnoredClass then
  begin
    mCount := mCount + ' · ' + TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsIgnored);
  end;
  // Uhrzeit für die Anzeige: im Format des Benutzers.
  Result := TArray<string>.Create(FormatDateTime('hh:nn:ss', AException.LastTime, FormatSettings),
    AException.ExceptionClass, AException.Message, mCount, ADebug.StopLogic.Exceptions.ExceptionLocation(AException),
    ADebug.StopLogic.Exceptions.ExceptionThread(AException,
      TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsThread)));
end;

end.
