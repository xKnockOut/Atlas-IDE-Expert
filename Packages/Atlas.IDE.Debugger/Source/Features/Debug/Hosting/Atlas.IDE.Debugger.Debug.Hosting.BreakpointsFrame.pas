/// <summary>Inhalt des Haltepunktfensters: Suche, Gruppierung, Filter, Etiketten, Liste und Zusammenfassung.</summary>
/// <remarks>
/// Inhalt des Haltepunktfensters (#863): oben die Suche über die ganze Breite,
/// darunter Gruppierung, Filterchips und „Zähler zurücksetzen“, dann die Zeile
/// für Etiketten (mit Vervollständigung der schon benutzten), dann die Liste mit
/// auf- und zuklappbaren Gruppen, unten die Zusammenfassung.
/// Die beiden mittleren Leisten fließen: Bei schmalem Fenster brechen ihre
/// Bedienelemente in weitere Zeilen um, statt rechts abgeschnitten zu werden;
/// Knöpfe und Chips sind so breit wie ihr Text.
/// Die Liste zeigt, was die IDE-Schicht mit SetRows liefert; Suche, Chips und
/// Gruppierung wendet der Frame selbst an (IAtlasBreakpointListLogic).
/// Befehle gehen mit den gewählten Zeilen an die IDE-Schicht (On…), die die
/// Haltepunkte der IDE ändert und danach SetRows mit dem neuen Stand ruft.
/// Tasten in der Liste: Enter Eigenschaften der IDE, Leertaste ein/aus, Entf
/// löschen, Strg+Z rückgängig; Doppelklick springt zur Stelle.
/// Spalten: ein- und ausblendbar (Kontextmenü „Spalten“), Breite und
/// Reihenfolge (Kopf ziehen) liest Columns für die IDE-Schicht zurück.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.BreakpointsFrame;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Menus,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointList,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointColumns,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointRules,
  Atlas.IDE.Debugger.Debug.Hosting.LogicFrame;

type
  TAtlasBreakpointRowsEvent = reference to procedure(const ARows: TArray<TAtlasBreakpointRow>);
  TAtlasBreakpointToggleEvent = reference to procedure(const ARows: TArray<TAtlasBreakpointRow>; AEnable: Boolean);
  TAtlasBreakpointTagEvent = reference to procedure(const ARows: TArray<TAtlasBreakpointRow>; const ATag: string;
    AAdd: Boolean);

  /// <summary>Texte der Zellen und Gruppen, ohne Steuerelemente (testbar).</summary>
  TAtlasBreakpointTexts = class
  public
    /// <summary>Text der Zelle in Spalte AColumn für ARow; AHasRun sagt, ob die Sitzung schon lief.</summary>
    class function Cell(const ARow: TAtlasBreakpointRow; AColumn: TAtlasBreakpointColumn; AHasRun: Boolean): string;
      static;
    /// <summary>Überschrift der Spalte AColumn.</summary>
    class function ColumnCaption(AColumn: TAtlasBreakpointColumn): string; static;
    /// <summary>Regel (#864) als kurzer Text wie „ab 3. Treffer · Hauptthread · nach Kunde.pas:42“;
    /// ATriggerText ist die Stelle des auslösenden Haltepunkts.</summary>
    class function RuleText(const ARule: TAtlasBreakpointRule; const ATriggerText: string): string; static;
    /// <summary>Überschrift einer Gruppe; leere Überschrift als „(ohne Etikett)“ bzw. „(ohne Gruppe)“.</summary>
    class function GroupCaption(const ACaption: string; AGrouping: TAtlasBreakpointGrouping; ACount: Integer): string;
      static;
    /// <summary>Zusammenfassung „AShown von ATotal“, ohne Sitzung mit Hinweis auf fehlende Trefferzahlen.</summary>
    class function Summary(AShown, ATotal: Integer; AHasRun: Boolean): string; static;
  end;

  /// <summary>Befehle des Haltepunktfensters an die IDE-Schicht; die Ereignisse bekommen die gewählten
  /// Haltepunkte.</summary>
  TAtlasBreakpointsFrameEvents = class
  private
    FToggle: TAtlasBreakpointToggleEvent;
    FDelete: TAtlasBreakpointRowsEvent;
    FOpen: TAtlasBreakpointRowsEvent;
    FProperties: TAtlasBreakpointRowsEvent;
    FTag: TAtlasBreakpointTagEvent;
    FUndo: TProc;
    FResetHits: TProc;
  public
    /// <summary>Haltepunkt ein- oder ausschalten.</summary>
    property OnToggle: TAtlasBreakpointToggleEvent read FToggle write FToggle;
    /// <summary>Haltepunkte löschen.</summary>
    property OnDelete: TAtlasBreakpointRowsEvent read FDelete write FDelete;
    /// <summary>Haltepunkt im Editor öffnen.</summary>
    property OnOpen: TAtlasBreakpointRowsEvent read FOpen write FOpen;
    /// <summary>Eigenschaften eines Haltepunkts zeigen.</summary>
    property OnProperties: TAtlasBreakpointRowsEvent read FProperties write FProperties;
    /// <summary>Etikett hinzufügen oder entfernen.</summary>
    property OnTag: TAtlasBreakpointTagEvent read FTag write FTag;
    /// <summary>Letztes Löschen rückgängig machen.</summary>
    property OnUndo: TProc read FUndo write FUndo;
    /// <summary>Trefferzahlen zurücksetzen.</summary>
    property OnResetHits: TProc read FResetHits write FResetHits;
  end;

  TAtlasDebugBreakpointsFrame = class(TAtlasDebugLogicFrame)
  private type
    TControls = record
      Search: TEdit;
      Grouping: TComboBox;
      ResetHits: TButton;
      Chips: array[TAtlasBreakpointFilter] of TCheckBox;
      Tag: TComboBox;
      AddTag: TButton;
      RemoveTag: TButton;
      List: TListView;
      Summary: TLabel;
      Menu: TPopupMenu;
      UndoItem: TMenuItem;
      ColumnItems: array[TAtlasBreakpointColumn] of TMenuItem;
    end;
    TState = record
      Rows: TArray<TAtlasBreakpointRow>;
      Columns: TAtlasBreakpointColumns;
      HasRun: Boolean;
      UndoCount: Integer;
      Filling: Boolean;
    end;
  private
    FControls: TControls;
    FEvents: TAtlasBreakpointsFrameEvents;
    FState: TState;
    /// <summary>Legt die Spalten nach der Anordnung neu an.</summary>
    procedure BuildColumns;
    /// <summary>Merkt Reihenfolge und Breite der Spalten aus der Liste.</summary>
    procedure CaptureColumns;
    /// <summary>Hat die Liste ein Fensterhandle? Legt es bei Bedarf an.</summary>
    function ListReady: Boolean;
    /// <summary>Füllt die Liste neu und behält die Auswahl.</summary>
    procedure Fill;
    /// <summary>Füllt die Liste neu und wählt die Zeilen mit den Schlüsseln ASelected wieder; gibt ASelected
    /// frei.</summary>
    procedure FillKeeping(ASelected: TStrings);
    /// <summary>Fügt die Zeilen von AEntry in die Gruppe AGroupId ein und wählt die aus ASelected.</summary>
    procedure AddItems(const AEntry: TAtlasBreakpointGroupEntry; AGroupId: Integer; ASelected: TStrings);
    /// <summary>Gibt die Etikett-Knöpfe nur bei Auswahl frei.</summary>
    procedure UpdateCommands;
    /// <summary>Schlüssel der gewählten Zeilen, sortiert; der Aufrufer gibt die Liste frei.</summary>
    function SelectedKeys: TStrings;
    /// <summary>Eingeschaltete Filterchips.</summary>
    function CurrentFilters: TAtlasBreakpointFilters;
    /// <summary>Filter oder Gruppierung geändert: neu füllen.</summary>
    procedure FilterChanged(Sender: TObject);
    /// <summary>Auswahl geändert: Knöpfe anpassen, außer beim Füllen.</summary>
    procedure ListSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    /// <summary>Aktuelle Anordnung der Spalten.</summary>
    function GetColumns: TAtlasBreakpointColumns;
    /// <summary>Übernimmt die Anordnung AValue und füllt neu.</summary>
    procedure SetColumns(const AValue: TAtlasBreakpointColumns);
  protected
    /// <inheritdoc/>
    procedure DebugChanged; override;
    procedure CreateWnd; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Neuer Stand der Haltepunkte; AHasRun: Lief schon eine Sitzung (sonst bleibt „Treffer“ leer)?
    /// Die Auswahl bleibt erhalten, soweit die Haltepunkte noch da sind.</summary>
    procedure SetRows(const ARows: TArray<TAtlasBreakpointRow>; AHasRun: Boolean);
    /// <summary>Schon benutzte Etiketten für die Vervollständigung.</summary>
    procedure SetKnownTags(const ATags: TArray<string>);
    /// <summary>Zahl der gelöschten Haltepunkte, die „Rückgängig“ zurückholt; 0 = nichts.</summary>
    procedure SetUndoCount(ACount: Integer);
    /// <summary>Gewählte Zeilen (ohne Doppel, wenn eine Zeile in zwei Gruppen steht).</summary>
    function SelectedRows: TArray<TAtlasBreakpointRow>;
    /// <summary>Zeilen, die Suche und Chips gerade zeigen (in der Reihenfolge von SetRows).</summary>
    function ShownRows: TArray<Integer>;
    /// <summary>Gewählte Gruppierung.</summary>
    function CurrentGrouping: TAtlasBreakpointGrouping;
    /// <summary>Stellt die Gruppierung AGrouping ein und füllt neu.</summary>
    procedure SetGrouping(AGrouping: TAtlasBreakpointGrouping);
    /// <summary>Etikett aus dem Feld an den gewählten Haltepunkten setzen (AAdd) bzw. entfernen.</summary>
    procedure TagSelected(AAdd: Boolean);
    /// <summary>Filterchip ein- oder ausschalten; die Liste folgt sofort.</summary>
    procedure SetChip(AFilter: TAtlasBreakpointFilter; AChecked: Boolean);
    /// <summary>Suchfeld.</summary>
    property Search: TEdit read FControls.Search;
    /// <summary>Auswahl der Gruppierung.</summary>
    property Grouping: TComboBox read FControls.Grouping;
    /// <summary>Feld für Etiketten.</summary>
    property TagBox: TComboBox read FControls.Tag;
    /// <summary>Liste der Haltepunkte.</summary>
    property List: TListView read FControls.List;
    /// <summary>Zeile mit der Zusammenfassung.</summary>
    property SummaryLabel: TLabel read FControls.Summary;
    /// <summary>Spalten mit Breite und Reihenfolge, wie sie gerade stehen.</summary>
    property Columns: TAtlasBreakpointColumns read GetColumns write SetColumns;
    /// <summary>Ereignisse an die IDE-Schicht.</summary>
    property Events: TAtlasBreakpointsFrameEvents read FEvents;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Vcl.Controls.ListView,
  Winapi.Windows,
  Winapi.CommCtrl,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Vcl.Controls.BarCustomizer,
  Atlas.Vcl.Controls.FilterBar,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsTexts;

{$R *.dfm}

const
  cEnabledMark = '✓';
  cPartSeparator = ' · ';
  cDisabledMark = '–';
  cTagSeparator = ', ';
  cBarHeight = 30;
  // Höhe der Knöpfe und Chips einer Leiste (Chips gleich hoch, damit ihr Text mittig zu den Knöpfen steht).
  cControlHeight = 25;
  // Rand rechts und links des Knopftexts, Platz für Kästchen und Abstand vor dem Chiptext.
  cButtonPadding = 24;
  cCheckBoxGlyph = 24;
  cGroupingWidth = 140;
  cTagWidth = 160;
  cDefaultPpi = 96;
  // Trennlinie im Menü.
  cLine = '-';
  cColumnTexts: array[TAtlasBreakpointColumn] of TAtlasBreakpointsTextId = (
    TAtlasBreakpointsTextId.BreakpointsColumnEnabled,
    TAtlasBreakpointsTextId.BreakpointsColumnLocation, TAtlasBreakpointsTextId.BreakpointsColumnCondition,
    TAtlasBreakpointsTextId.BreakpointsColumnPassCount, TAtlasBreakpointsTextId.BreakpointsColumnHits,
    TAtlasBreakpointsTextId.BreakpointsColumnTags, TAtlasBreakpointsTextId.BreakpointsColumnGroup,
    TAtlasBreakpointsTextId.BreakpointsColumnSet, TAtlasBreakpointsTextId.BreakpointsColumnRules);
  /// <summary>Kennungen der Filterchips für „Leiste anpassen“ (#3546).</summary>
  cChipIds: array[TAtlasBreakpointFilter] of string = ('active', 'condition', 'neverHit', 'notEffective');
  cChipTexts: array[TAtlasBreakpointFilter] of TAtlasBreakpointsTextId = (TAtlasBreakpointsTextId.BreakpointsChipActive,
    TAtlasBreakpointsTextId.BreakpointsChipCondition, TAtlasBreakpointsTextId.BreakpointsChipNeverHit,
    TAtlasBreakpointsTextId.BreakpointsChipNotEffective);
  cGroupingTexts: array[TAtlasBreakpointGrouping] of TAtlasBreakpointsTextId = (
    TAtlasBreakpointsTextId.BreakpointsGroupNone,
    TAtlasBreakpointsTextId.BreakpointsGroupByTag, TAtlasBreakpointsTextId.BreakpointsGroupByFile,
    TAtlasBreakpointsTextId.BreakpointsGroupByGroup);

function RowKey(const ARow: TAtlasBreakpointRow): string;
begin
  Result := TPathKeys.LineKey(ARow.FileName, ARow.Line);
end;

{ TAtlasBreakpointTexts }

class function TAtlasBreakpointTexts.Cell(const ARow: TAtlasBreakpointRow; AColumn: TAtlasBreakpointColumn;
  AHasRun: Boolean): string;
begin
  case AColumn of
    TAtlasBreakpointColumn.Enabled:
      begin
        Result := cDisabledMark;
        if ARow.Enabled then
        begin
          Result := cEnabledMark;
        end;
      end;
    TAtlasBreakpointColumn.Location:
      Result := ARow.Location;
    TAtlasBreakpointColumn.Condition:
      Result := ARow.Condition;
    TAtlasBreakpointColumn.PassCount:
      begin
        Result := '';
        if ARow.PassCount > 0 then
        begin
          Result := IntToStr(ARow.PassCount);
        end;
      end;
    TAtlasBreakpointColumn.Hits:
      begin
        Result := '';
        if AHasRun then
        begin
          Result := IntToStr(ARow.Hits);
        end;
      end;
    TAtlasBreakpointColumn.Tags:
      Result := string.Join(cTagSeparator, ARow.Tags);
    TAtlasBreakpointColumn.Group:
      Result := ARow.Group;
    TAtlasBreakpointColumn.SetName:
      Result := ARow.SetName;
  else
    Result := ARow.Rules;
  end;
end;

function HitPart(const ARule: TAtlasBreakpointRule): string;
begin
  case ARule.Hit of
    TAtlasHitMode.Exactly:
      Result := TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointsRuleExactly, [ARule.HitCount]);
    TAtlasHitMode.AtLeast:
      Result := TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointsRuleAtLeast, [ARule.HitCount]);
    TAtlasHitMode.EveryNth:
      Result := TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointsRuleEvery, [ARule.HitCount]);
  else
    Result := '';
  end;
end;

function ThreadPart(const ARule: TAtlasBreakpointRule): string;
begin
  case ARule.Thread of
    TAtlasThreadFilter.NameContains:
      Result := TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointsRuleThreadName, [ARule.ThreadText]);
    TAtlasThreadFilter.ThreadId:
      Result := TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointsRuleThreadId, [ARule.ThreadId]);
    TAtlasThreadFilter.MainThread:
      Result := TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointsRuleMain);
  else
    Result := '';
  end;
end;

function DependPart(const ARule: TAtlasBreakpointRule; const ATriggerText: string): string;
begin
  Result := '';
  if not ARule.HasTrigger then
  begin
    Exit;
  end;
  case ARule.Depend of
    TAtlasDependMode.UntilEnd:
      Result := TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointsRuleAfter, [ATriggerText]);
    TAtlasDependMode.Once:
      Result := TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointsRuleAfterOnce, [ATriggerText]);
  else
    Result := '';
  end;
end;

function CallerPart(const ARule: TAtlasBreakpointRule): string;
begin
  Result := '';
  if not ARule.HasCaller then
  begin
    Exit;
  end;
  if ARule.CallerDirect then
  begin
    Result := TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointsRuleCallerDirect, [ARule.Caller]);
  end
  else
  begin
    Result := TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointsRuleCaller, [ARule.Caller]);
  end;
end;

{ TAtlasBreakpointTexts }

class function TAtlasBreakpointTexts.ColumnCaption(AColumn: TAtlasBreakpointColumn): string;
begin
  Result := TAtlasBreakpointsStrings.Text(cColumnTexts[AColumn]);
end;

class function TAtlasBreakpointTexts.RuleText(const ARule: TAtlasBreakpointRule; const ATriggerText: string): string;
var
  mParts: TArray<string>;
  mPart: string;
begin
  mParts := nil;
  for mPart in TArray<string>.Create(HitPart(ARule), ThreadPart(ARule), CallerPart(ARule),
    DependPart(ARule, ATriggerText)) do
  begin
    if mPart <> '' then
    begin
      mParts := mParts + [mPart];
    end;
  end;
  Result := string.Join(cPartSeparator, mParts);
end;

class function TAtlasBreakpointTexts.GroupCaption(const ACaption: string; AGrouping: TAtlasBreakpointGrouping;
  ACount: Integer): string;
begin
  Result := ACaption;
  if Result = '' then
  begin
    Result := TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointsWithoutGroup);
    if AGrouping = TAtlasBreakpointGrouping.ByTag then
    begin
      Result := TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointsWithoutTag);
    end;
  end;
  Result := Format('%s (%d)', [Result, ACount]);
end;

class function TAtlasBreakpointTexts.Summary(AShown, ATotal: Integer; AHasRun: Boolean): string;
begin
  Result := TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointsSummary, [AShown, ATotal]);
  if not AHasRun then
  begin
    Result := Result + ' · ' + TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointsHitsNoSession);
  end;
end;

type
  /// <summary>Knöpfe, Menü und Tasten der Liste; gehört dem Frame (Besitzer) und gibt Befehle an dessen
  /// Ereignisse weiter.</summary>
  TBreakpointsActions = class(TComponent)
  private
    FFrame: TAtlasDebugBreakpointsFrame;
    procedure SendRows(const AEvent: TAtlasBreakpointRowsEvent);
    procedure SendToggle(AEnable: Boolean);
  public
    constructor CreateFor(AFrame: TAtlasDebugBreakpointsFrame);
    procedure ResetHitsClick(Sender: TObject);
    procedure AddTagClick(Sender: TObject);
    procedure RemoveTagClick(Sender: TObject);
    procedure EnableClick(Sender: TObject);
    procedure DisableClick(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
    procedure UndoClick(Sender: TObject);
    procedure OpenClick(Sender: TObject);
    procedure PropertiesClick(Sender: TObject);
    procedure ColumnItemClick(Sender: TObject);
    procedure MenuPopup(Sender: TObject);
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  end;

{ Aufbau }

function ScaleLogical(AFrame: TCustomFrame; AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, AFrame.CurrentPPI, cDefaultPpi);
end;

/// <summary>Leiste, deren Bedienelemente bei schmalem Fenster in weitere Zeilen umbrechen; ihre Höhe folgt den
/// Zeilen. Die Elemente stehen in der Reihenfolge, in der sie angelegt werden.</summary>
function AddFlowBar(AFrame: TAtlasDebugBreakpointsFrame; ATop: Integer): TFlowPanel;
begin
  Result := TFlowPanel.Create(AFrame);
  // Top vor Align und Parent: alTop ordnet nach Top.
  Result.Top := ATop;
  Result.Height := ScaleLogical(AFrame, cBarHeight);
  Result.Align := alTop;
  Result.Parent := AFrame;
  Result.BevelOuter := bvNone;
  Result.ShowCaption := False;
  Result.ParentBackground := True;
  Result.AutoWrap := True;
  Result.AutoSize := True;
end;

function AddButton(AFrame: TAtlasDebugBreakpointsFrame; AParent: TWinControl; AText: TAtlasBreakpointsTextId;
  AClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(AFrame);
  Result.Parent := AParent;
  Result.AlignWithMargins := True;
  Result.Height := ScaleLogical(AFrame, cControlHeight);
  Result.Caption := TAtlasBreakpointsStrings.Text(AText);
  Result.OnClick := AClick;
end;

type
  /// <summary>Zugriff auf das protected TControl.Font (E2362).</summary>
  TControlAccess = class(TControl);

/// <summary>Knöpfe und Chips in ABar so breit wie ihr Text in der Schrift von AFrame.</summary>
/// <remarks>Erst mit Fenster (CreateWnd): Vorher hat der Frame noch nicht die Schrift seines Fensters. Ein
/// DPI-Wechsel skaliert die Breiten danach mit.</remarks>
procedure FitWidths(AFrame: TCustomFrame; ABar: TWinControl);
var
  mIndex: Integer;
  mControl: TControl;
begin
  for mIndex := 0 to ABar.ControlCount - 1 do
  begin
    mControl := ABar.Controls[mIndex];
    if mControl is TButton then
    begin
      mControl.Width := TAtlasDialog.TextWidth(TControlAccess(AFrame).Font, TButton(mControl).Caption) +
        ScaleLogical(AFrame, cButtonPadding);
    end
    else if mControl is TCheckBox then
    begin
      mControl.Width := TAtlasDialog.TextWidth(TControlAccess(AFrame).Font, TCheckBox(mControl).Caption) +
        ScaleLogical(AFrame, cCheckBoxGlyph);
    end;
  end;
end;

function AddMenuItem(AFrame: TAtlasDebugBreakpointsFrame; AParent: TMenuItem; const ACaption: string;
  AClick: TNotifyEvent): TMenuItem;
begin
  Result := TMenuItem.Create(AFrame);
  Result.Caption := ACaption;
  Result.OnClick := AClick;
  AParent.Add(Result);
end;

/// <summary>Suche über die ganze Breite (Filterleiste, filtert sofort).</summary>
procedure CreateSearchBar(AFrame: TAtlasDebugBreakpointsFrame);
var
  mBar: TAtlasFilterBar;
begin
  mBar := TAtlasFilterBar.Create(AFrame);
  mBar.Top := 0;
  mBar.Height := ScaleLogical(AFrame, cBarHeight);
  mBar.Align := alTop;
  mBar.Parent := AFrame;
  mBar.Delay := 0;
  mBar.OnFilter := AFrame.FilterChanged;
  AFrame.FControls.Search := mBar.Edit;
  AFrame.FControls.Search.TextHint := TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointsSearchHint);
end;

/// <summary>Gruppierung, Filterchips und „Zähler zurücksetzen“ in einer fließenden Leiste.</summary>
procedure CreateFilterBar(AFrame: TAtlasDebugBreakpointsFrame; AActions: TBreakpointsActions);
var
  mBar: TFlowPanel;
  mFilter: TAtlasBreakpointFilter;
  mChip: TCheckBox;
begin
  mBar := AddFlowBar(AFrame, ScaleLogical(AFrame, cBarHeight));
  AFrame.FControls.Grouping := TComboBox.Create(AFrame);
  AFrame.FControls.Grouping.Parent := mBar;
  AFrame.FControls.Grouping.AlignWithMargins := True;
  AFrame.FControls.Grouping.Width := ScaleLogical(AFrame, cGroupingWidth);
  AFrame.FControls.Grouping.Style := csDropDownList;
  AFrame.FControls.Grouping.OnChange := AFrame.FilterChanged;
  // Einträge erst mit Fenster (CreateWnd); bis dahin merkt Tag die Wahl.
  AFrame.FControls.Grouping.Tag := Ord(TAtlasBreakpointGrouping.None);
  for mFilter := High(TAtlasBreakpointFilter) downto Low(TAtlasBreakpointFilter) do
  begin
    mChip := TCheckBox.Create(AFrame);
    mChip.Parent := mBar;
    mChip.AlignWithMargins := True;
    mChip.Height := ScaleLogical(AFrame, cControlHeight);
    mChip.Caption := TAtlasBreakpointsStrings.Text(cChipTexts[mFilter]);
    mChip.OnClick := AFrame.FilterChanged;
    AFrame.FControls.Chips[mFilter] := mChip;
  end;
  AFrame.FControls.ResetHits := AddButton(AFrame, mBar, TAtlasBreakpointsTextId.BreakpointsResetHits,
    AActions.ResetHitsClick);
end;

/// <summary>Etikett und seine Knöpfe in einer fließenden Leiste.</summary>
procedure CreateTagBar(AFrame: TAtlasDebugBreakpointsFrame; AActions: TBreakpointsActions;
  out ATag: TComboBox; out AAddTag, ARemoveTag: TButton);
var
  mBar: TFlowPanel;
begin
  mBar := AddFlowBar(AFrame, 2 * ScaleLogical(AFrame, cBarHeight));
  ATag := TComboBox.Create(AFrame);
  ATag.Parent := mBar;
  ATag.AlignWithMargins := True;
  ATag.Width := ScaleLogical(AFrame, cTagWidth);
  ATag.Style := csDropDown;
  ATag.AutoComplete := True;
  ATag.TextHint := TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointsTagHint);
  AAddTag := AddButton(AFrame, mBar, TAtlasBreakpointsTextId.BreakpointsAddTag, AActions.AddTagClick);
  ARemoveTag := AddButton(AFrame, mBar, TAtlasBreakpointsTextId.BreakpointsRemoveTag,
    AActions.RemoveTagClick);
end;

procedure CreateList(AFrame: TAtlasDebugBreakpointsFrame; AActions: TBreakpointsActions);
begin
  AFrame.FControls.Summary := TLabel.Create(AFrame);
  AFrame.FControls.Summary.Parent := AFrame;
  AFrame.FControls.Summary.Align := alBottom;
  AFrame.FControls.Summary.AlignWithMargins := True;
  AFrame.FControls.Summary.ShowAccelChar := False;
  AFrame.FControls.List := TAtlasListView.Create(AFrame);
  AFrame.FControls.List.Parent := AFrame;
  AFrame.FControls.List.Align := alClient;
  AFrame.FControls.List.AlignWithMargins := True;
  AFrame.FControls.List.ViewStyle := vsReport;
  AFrame.FControls.List.RowSelect := True;
  AFrame.FControls.List.MultiSelect := True;
  AFrame.FControls.List.ReadOnly := True;
  AFrame.FControls.List.HideSelection := False;
  // Klick auf den Spaltenkopf sortiert (#3878); die Zeilen tragen ihren Haltepunkt in Data.
  TAtlasListView.MakeSortable(AFrame.FControls.List);
  // Spalten am Kopf verschieben (LVS_EX_HEADERDRAGDROP).
  AFrame.FControls.List.FullDrag := True;
  AFrame.FControls.List.OnKeyDown := AActions.ListKeyDown;
  AFrame.FControls.List.OnDblClick := AActions.OpenClick;
  AFrame.FControls.List.OnSelectItem := AFrame.ListSelectItem;
end;

procedure CreateMenu(AFrame: TAtlasDebugBreakpointsFrame; AActions: TBreakpointsActions);
var
  mColumn: TAtlasBreakpointColumn;
  mItems, mColumns: TMenuItem;
begin
  AFrame.FControls.Menu := TPopupMenu.Create(AFrame);
  AFrame.FControls.Menu.OnPopup := AActions.MenuPopup;
  mItems := AFrame.FControls.Menu.Items;
  AddMenuItem(AFrame, mItems, TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointsGoTo),
    AActions.OpenClick);
  AddMenuItem(AFrame, mItems, TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointsProperties),
    AActions.PropertiesClick);
  AddMenuItem(AFrame, mItems, cLine, nil);
  AddMenuItem(AFrame, mItems, TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointsEnable),
    AActions.EnableClick);
  AddMenuItem(AFrame, mItems, TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointsDisable),
    AActions.DisableClick);
  AddMenuItem(AFrame, mItems, TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointsDelete),
    AActions.DeleteClick);
  AFrame.FControls.UndoItem := AddMenuItem(AFrame, mItems, '', AActions.UndoClick);
  AddMenuItem(AFrame, mItems, cLine, nil);
  mColumns := AddMenuItem(AFrame, mItems, TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointsColumns),
    nil);
  for mColumn := Low(TAtlasBreakpointColumn) to High(TAtlasBreakpointColumn) do
  begin
    AFrame.FControls.ColumnItems[mColumn] := AddMenuItem(AFrame, mColumns,
      TAtlasBreakpointTexts.ColumnCaption(mColumn), AActions.ColumnItemClick);
    AFrame.FControls.ColumnItems[mColumn].Tag := Ord(mColumn);
  end;
  AFrame.FControls.List.PopupMenu := AFrame.FControls.Menu;
end;

{ TBreakpointsActions }

constructor TBreakpointsActions.CreateFor(AFrame: TAtlasDebugBreakpointsFrame);
begin
  inherited Create(AFrame);
  FFrame := AFrame;
end;

procedure TBreakpointsActions.SendRows(const AEvent: TAtlasBreakpointRowsEvent);
var
  mRows: TArray<TAtlasBreakpointRow>;
begin
  mRows := FFrame.SelectedRows;
  if (Length(mRows) > 0) and Assigned(AEvent) then
  begin
    AEvent(mRows);
  end;
end;

procedure TBreakpointsActions.SendToggle(AEnable: Boolean);
var
  mRows: TArray<TAtlasBreakpointRow>;
  mEvent: TAtlasBreakpointToggleEvent;
begin
  mRows := FFrame.SelectedRows;
  mEvent := FFrame.Events.OnToggle;
  if (Length(mRows) > 0) and Assigned(mEvent) then
  begin
    mEvent(mRows, AEnable);
  end;
end;

procedure TBreakpointsActions.ResetHitsClick(Sender: TObject);
var
  mEvent: TProc;
begin
  mEvent := FFrame.Events.OnResetHits;
  if Assigned(mEvent) then
  begin
    mEvent();
  end;
end;

procedure TBreakpointsActions.AddTagClick(Sender: TObject);
begin
  FFrame.TagSelected(True);
end;

procedure TBreakpointsActions.RemoveTagClick(Sender: TObject);
begin
  FFrame.TagSelected(False);
end;

procedure TBreakpointsActions.EnableClick(Sender: TObject);
begin
  SendToggle(True);
end;

procedure TBreakpointsActions.DisableClick(Sender: TObject);
begin
  SendToggle(False);
end;

procedure TBreakpointsActions.DeleteClick(Sender: TObject);
begin
  SendRows(FFrame.Events.OnDelete);
end;

procedure TBreakpointsActions.UndoClick(Sender: TObject);
var
  mEvent: TProc;
begin
  mEvent := FFrame.Events.OnUndo;
  if (FFrame.FState.UndoCount > 0) and Assigned(mEvent) then
  begin
    mEvent();
  end;
end;

procedure TBreakpointsActions.OpenClick(Sender: TObject);
begin
  SendRows(FFrame.Events.OnOpen);
end;

procedure TBreakpointsActions.PropertiesClick(Sender: TObject);
begin
  SendRows(FFrame.Events.OnProperties);
end;

procedure TBreakpointsActions.ColumnItemClick(Sender: TObject);
var
  mColumn: TAtlasBreakpointColumn;
begin
  FFrame.CaptureColumns;
  mColumn := TAtlasBreakpointColumn(TMenuItem(Sender).Tag);
  FFrame.FState.Columns.SetVisible(mColumn, not FFrame.FState.Columns.IsVisible(mColumn));
  FFrame.BuildColumns;
  FFrame.Fill;
end;

procedure TBreakpointsActions.MenuPopup(Sender: TObject);
var
  mColumn: TAtlasBreakpointColumn;
begin
  for mColumn := Low(TAtlasBreakpointColumn) to High(TAtlasBreakpointColumn) do
  begin
    FFrame.FControls.ColumnItems[mColumn].Checked := FFrame.FState.Columns.IsVisible(mColumn);
  end;
end;

procedure TBreakpointsActions.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  mRows: TArray<TAtlasBreakpointRow>;
begin
  case Key of
    VK_RETURN:
      PropertiesClick(Sender);
    VK_DELETE:
      DeleteClick(Sender);
    VK_SPACE:
      begin
        mRows := FFrame.SelectedRows;
        if Length(mRows) > 0 then
        begin
          SendToggle(not mRows[0].Enabled);
        end;
      end;
    Ord('Z'):
      begin
        if ssCtrl in Shift then
        begin
          UndoClick(Sender);
        end;
        Exit;
      end;
  else
    Exit;
  end;
  Key := 0;
end;

/// <summary>Ausgeblendeter Filterchip: nicht angekreuzt, filtert also nicht.</summary>
function UncheckChip(AChip: TCheckBox): TProc;
begin
  Result :=
    procedure
    begin
      AChip.Checked := False;
    end;
end;

/// <summary>Leiste anpassen (#3546): Suche, Gruppierung, Filterchips, Zähler, Etiketten und Zusammenfassung einzeln
/// ausblenden; leere Leisten verschwinden. Ein ausgeblendeter Filter filtert nicht.</summary>
procedure CustomizeBar(AFrame: TFrame; const AControls: TAtlasDebugBreakpointsFrame.TControls);
var
  mBars: TAtlasBarCustomizer;
  mFilter: TAtlasBreakpointFilter;
  mSearch: TEdit;
begin
  mBars := TAtlasBarCustomizer.Create(AFrame, 'debugger.breakpoints');
  mSearch := AControls.Search;
  mBars.Add('search', TAtlasBarCustomizer.Text(TAtlasBarTextId.SearchField), [mSearch]);
  mBars.SetOnHide('search',
    procedure
    begin
      mSearch.Text := '';
    end);
  mBars.EndGroup;
  mBars.Add('grouping', TAtlasBarCustomizer.Text(TAtlasBarTextId.Grouping), [AControls.Grouping]);
  for mFilter := Low(TAtlasBreakpointFilter) to High(TAtlasBreakpointFilter) do
  begin
    mBars.AddControl(cChipIds[mFilter], AControls.Chips[mFilter]);
    mBars.SetOnHide(cChipIds[mFilter], UncheckChip(AControls.Chips[mFilter]));
  end;
  mBars.AddControl('resetHits', AControls.ResetHits);
  mBars.EndGroup;
  mBars.Add('tags', TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointsColumnTags),
    [AControls.Tag, AControls.AddTag, AControls.RemoveTag]);
  mBars.EndGroup;
  mBars.Add('status', TAtlasBarCustomizer.Text(TAtlasBarTextId.StatusLine), [AControls.Summary]);
  mBars.AddBars([mSearch.Parent, AControls.Grouping.Parent, AControls.Tag.Parent]);
  mBars.AttachMenu(AControls.Summary);
  mBars.AddToMenu(AControls.Menu, -1);
  mBars.Load;
end;

{ TAtlasDebugBreakpointsFrame }

constructor TAtlasDebugBreakpointsFrame.Create(AOwner: TComponent);
var
  mActions: TBreakpointsActions;
begin
  inherited Create(AOwner);
  // Der Name aus der DFM stört, wenn mehrere Frames denselben Besitzer haben.
  Name := '';
  FState.Columns := TAtlasBreakpointColumns.Default;
  FEvents := TAtlasBreakpointsFrameEvents.Create;
  mActions := TBreakpointsActions.CreateFor(Self);
  // Von oben nach unten (alTop ordnet nach Top); die Liste füllt den Rest.
  CreateSearchBar(Self);
  CreateFilterBar(Self, mActions);
  CreateTagBar(Self, mActions, FControls.Tag, FControls.AddTag, FControls.RemoveTag);
  CreateList(Self, mActions);
  CreateMenu(Self, mActions);
  CustomizeBar(Self, FControls);
  SetUndoCount(0);
end;

procedure TAtlasDebugBreakpointsFrame.DebugChanged;
begin
  Fill;
end;

destructor TAtlasDebugBreakpointsFrame.Destroy;
begin
  FreeAndNil(FEvents);
  inherited Destroy;
end;

function TAtlasDebugBreakpointsFrame.GetColumns: TAtlasBreakpointColumns;
begin
  CaptureColumns;
  Result := FState.Columns;
end;

procedure TAtlasDebugBreakpointsFrame.SetColumns(const AValue: TAtlasBreakpointColumns);
begin
  FState.Columns := TAtlasBreakpointColumns.Parse(AValue.ToText);
  BuildColumns;
  Fill;
end;

procedure TAtlasDebugBreakpointsFrame.CreateWnd;
var
  mGrouping: TAtlasBreakpointGrouping;
begin
  inherited CreateWnd;
  FitWidths(Self, FControls.Grouping.Parent);
  FitWidths(Self, FControls.Tag.Parent);
  // Combobox und Liste brauchen ein Fenster.
  if FControls.Grouping.Items.Count = 0 then
  begin
    FControls.Grouping.Items.BeginUpdate;
    try
      for mGrouping := Low(TAtlasBreakpointGrouping) to High(TAtlasBreakpointGrouping) do
      begin
        FControls.Grouping.Items.Add(TAtlasBreakpointsStrings.Text(cGroupingTexts[mGrouping]));
      end;
    finally
      FControls.Grouping.Items.EndUpdate;
    end;
    FControls.Grouping.ItemIndex := FControls.Grouping.Tag;
  end;
  BuildColumns;
  Fill;
end;

/// <summary>Fenster der Liste anlegen, sobald der Frame eines hat.</summary>
/// <remarks>Kindfenster entstehen erst beim Zeigen; ohne das blieben Spalten und Zeilen auf einem
/// nicht gezeigten Formular bzw. Reiter still leer (CreateWnd des Frames läuft vor dem der Liste).</remarks>
function TAtlasDebugBreakpointsFrame.ListReady: Boolean;
begin
  if not FControls.List.HandleAllocated and HandleAllocated then
  begin
    FControls.List.HandleNeeded;
  end;
  Result := FControls.List.HandleAllocated;
end;

procedure TAtlasDebugBreakpointsFrame.BuildColumns;
var
  mInfo: TAtlasBreakpointColumnInfo;
  mColumn: TListColumn;
begin
  if not ListReady then
  begin
    Exit;
  end;
  FControls.List.Columns.BeginUpdate;
  try
    FControls.List.Columns.Clear;
    for mInfo in FState.Columns.Items do
    begin
      if mInfo.Visible then
      begin
        mColumn := FControls.List.Columns.Add;
        mColumn.Caption := TAtlasBreakpointTexts.ColumnCaption(mInfo.Column);
        mColumn.Width := ScaleLogical(Self, mInfo.Width);
        mColumn.Tag := Ord(mInfo.Column);
      end;
    end;
  finally
    FControls.List.Columns.EndUpdate;
  end;
end;

procedure TAtlasDebugBreakpointsFrame.CaptureColumns;
var
  mOrder: array of Integer;
  mIndex: Integer;
  mColumn: TListColumn;
  mKind: TAtlasBreakpointColumn;
begin
  if not FControls.List.HandleAllocated or (FControls.List.Columns.Count = 0) then
  begin
    Exit;
  end;
  SetLength(mOrder, FControls.List.Columns.Count);
  if not ListView_GetColumnOrderArray(FControls.List.Handle, Length(mOrder), @mOrder[0]) then
  begin
    Exit;
  end;
  // Sichtbare Spalten in der Reihenfolge am Kopf nach vorn, mit ihrer Breite (logische Pixel).
  for mIndex := 0 to High(mOrder) do
  begin
    mColumn := FControls.List.Columns[mOrder[mIndex]];
    mKind := TAtlasBreakpointColumn(mColumn.Tag);
    FState.Columns.SetWidth(mKind, MulDiv(mColumn.Width, cDefaultPpi, CurrentPPI));
    FState.Columns.MoveTo(mKind, mIndex);
  end;
end;

procedure TAtlasDebugBreakpointsFrame.Fill;
begin
  FillKeeping(SelectedKeys);
end;

/// <summary>Liste neu aufbauen; ASelected (Schlüssel der gewählten Haltepunkte) gibt sie danach frei.</summary>
procedure TAtlasDebugBreakpointsFrame.FillKeeping(ASelected: TStrings);
var
  mGroups: TArray<TAtlasBreakpointGroupEntry>;
  mGrouping: TAtlasBreakpointGrouping;
  mShown: TArray<Integer>;
  mIndex: Integer;
  mGroup: TListGroup;
begin
  // Ohne Dienste (noch nicht verbunden) füllt DebugChanged.
  if not ListReady or (Debug = nil) then
  begin
    ASelected.Free;
    Exit;
  end;
  mGrouping := CurrentGrouping;
  mShown := ShownRows;
  mGroups := Debug.BreakpointLogic.BreakpointTags.List.Group(FState.Rows, mShown, mGrouping);
  FState.Filling := True;
  FControls.List.Items.BeginUpdate;
  try
    FControls.List.Items.Clear;
    FControls.List.Groups.Clear;
    FControls.List.GroupView := mGrouping <> TAtlasBreakpointGrouping.None;
    for mIndex := 0 to High(mGroups) do
    begin
      if FControls.List.GroupView then
      begin
        mGroup := FControls.List.Groups.Add;
        mGroup.GroupID := mIndex;
        mGroup.Header := TAtlasBreakpointTexts.GroupCaption(mGroups[mIndex].Caption, mGrouping,
          Length(mGroups[mIndex].Rows));
        mGroup.State := [lgsNormal, lgsCollapsible];
      end;
      AddItems(mGroups[mIndex], mIndex, ASelected);
    end;
  finally
    FControls.List.Items.EndUpdate;
    TAtlasListView.ResortList(FControls.List);
    FState.Filling := False;
    ASelected.Free;
  end;
  FControls.Summary.Caption := TAtlasBreakpointTexts.Summary(Length(mShown), Length(FState.Rows), FState.HasRun);
  UpdateCommands;
end;

procedure TAtlasDebugBreakpointsFrame.AddItems(const AEntry: TAtlasBreakpointGroupEntry; AGroupId: Integer;
  ASelected: TStrings);
var
  mRow, mIndex: Integer;
  mItem: TListItem;
  mColumn: TListColumn;
  mText: string;
begin
  for mRow in AEntry.Rows do
  begin
    mItem := FControls.List.Items.Add;
    mItem.Data := Pointer(NativeInt(mRow));
    mItem.GroupID := AGroupId;
    for mIndex := 0 to FControls.List.Columns.Count - 1 do
    begin
      mColumn := FControls.List.Columns[mIndex];
      mText := TAtlasBreakpointTexts.Cell(FState.Rows[mRow], TAtlasBreakpointColumn(mColumn.Tag), FState.HasRun);
      if mIndex = 0 then
      begin
        mItem.Caption := mText;
      end
      else
      begin
        mItem.SubItems.Add(mText);
      end;
    end;
    mItem.Selected := ASelected.IndexOf(RowKey(FState.Rows[mRow])) >= 0;
  end;
end;

procedure TAtlasDebugBreakpointsFrame.UpdateCommands;
var
  mAny: Boolean;
begin
  mAny := FControls.List.HandleAllocated and (FControls.List.SelCount > 0);
  FControls.AddTag.Enabled := mAny;
  FControls.RemoveTag.Enabled := mAny;
end;

function TAtlasDebugBreakpointsFrame.SelectedKeys: TStrings;
var
  mItem: TListItem;
begin
  Result := TStringList.Create;
  TStringList(Result).Sorted := True;
  TStringList(Result).Duplicates := dupIgnore;
  if not FControls.List.HandleAllocated then
  begin
    Exit;
  end;
  mItem := FControls.List.Selected;
  while mItem <> nil do
  begin
    Result.Add(RowKey(FState.Rows[Integer(NativeInt(mItem.Data))]));
    mItem := FControls.List.GetNextItem(mItem, sdAll, [isSelected]);
  end;
end;

function TAtlasDebugBreakpointsFrame.CurrentFilters: TAtlasBreakpointFilters;
var
  mFilter: TAtlasBreakpointFilter;
begin
  Result := [];
  for mFilter := Low(TAtlasBreakpointFilter) to High(TAtlasBreakpointFilter) do
  begin
    if FControls.Chips[mFilter].Checked then
    begin
      Include(Result, mFilter);
    end;
  end;
end;

procedure TAtlasDebugBreakpointsFrame.FilterChanged(Sender: TObject);
begin
  if Sender = FControls.Grouping then
  begin
    FControls.Grouping.Tag := FControls.Grouping.ItemIndex;
  end;
  Fill;
end;

procedure TAtlasDebugBreakpointsFrame.ListSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if not FState.Filling then
  begin
    UpdateCommands;
  end;
end;

procedure TAtlasDebugBreakpointsFrame.SetRows(const ARows: TArray<TAtlasBreakpointRow>; AHasRun: Boolean);
var
  mSelected: TStrings;
begin
  // Auswahl vor dem Tausch merken: Die Einträge zeigen noch auf die alten Zeilen.
  mSelected := SelectedKeys;
  FState.Rows := Copy(ARows);
  FState.HasRun := AHasRun;
  FillKeeping(mSelected);
end;

procedure TAtlasDebugBreakpointsFrame.SetKnownTags(const ATags: TArray<string>);
var
  mText: string;
  mTag: string;
begin
  mText := FControls.Tag.Text;
  FControls.Tag.Items.BeginUpdate;
  try
    FControls.Tag.Items.Clear;
    for mTag in ATags do
    begin
      FControls.Tag.Items.Add(mTag);
    end;
  finally
    FControls.Tag.Items.EndUpdate;
  end;
  FControls.Tag.Text := mText;
end;

procedure TAtlasDebugBreakpointsFrame.SetUndoCount(ACount: Integer);
begin
  FState.UndoCount := ACount;
  FControls.UndoItem.Caption := TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointsUndo, [ACount]);
  FControls.UndoItem.Enabled := ACount > 0;
end;

function TAtlasDebugBreakpointsFrame.SelectedRows: TArray<TAtlasBreakpointRow>;
var
  mKeys: TStrings;
  mRow: TAtlasBreakpointRow;
begin
  Result := nil;
  mKeys := SelectedKeys;
  try
    for mRow in FState.Rows do
    begin
      if mKeys.IndexOf(RowKey(mRow)) >= 0 then
      begin
        Result := Result + [mRow];
      end;
    end;
  finally
    mKeys.Free;
  end;
end;

function TAtlasDebugBreakpointsFrame.ShownRows: TArray<Integer>;
begin
  Result := Debug.BreakpointLogic.BreakpointTags.List.Filter(FState.Rows, FControls.Search.Text, CurrentFilters);
end;

function TAtlasDebugBreakpointsFrame.CurrentGrouping: TAtlasBreakpointGrouping;
var
  mIndex: Integer;
begin
  mIndex := FControls.Grouping.ItemIndex;
  if mIndex < 0 then
  begin
    mIndex := FControls.Grouping.Tag;
  end;
  Result := TAtlasBreakpointGrouping(mIndex);
end;

procedure TAtlasDebugBreakpointsFrame.SetGrouping(AGrouping: TAtlasBreakpointGrouping);
begin
  FControls.Grouping.Tag := Ord(AGrouping);
  if FControls.Grouping.Items.Count > Ord(AGrouping) then
  begin
    FControls.Grouping.ItemIndex := Ord(AGrouping);
  end;
  Fill;
end;

procedure TAtlasDebugBreakpointsFrame.TagSelected(AAdd: Boolean);
var
  mRows: TArray<TAtlasBreakpointRow>;
  mTag: string;
  mEvent: TAtlasBreakpointTagEvent;
begin
  mTag := Trim(FControls.Tag.Text);
  mRows := SelectedRows;
  mEvent := FEvents.OnTag;
  if (mTag = '') or (Length(mRows) = 0) or not Assigned(mEvent) then
  begin
    Exit;
  end;
  mEvent(mRows, mTag, AAdd);
end;

procedure TAtlasDebugBreakpointsFrame.SetChip(AFilter: TAtlasBreakpointFilter; AChecked: Boolean);
begin
  FControls.Chips[AFilter].Checked := AChecked;
end;

end.
