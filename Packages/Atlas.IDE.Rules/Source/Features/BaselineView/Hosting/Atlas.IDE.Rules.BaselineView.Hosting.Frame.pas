/// <summary>Inhalt des Seitenfensters „Atlas-Baseline“, reine VCL: Knöpfe, Summen, Abbauplan und Statuszeile.</summary>
/// <remarks>
/// Inhalt des Seitenfensters „Atlas-Baseline“ (#2606), reine VCL: oben „Aktualisieren“, die Wahl des Projekts (nur bei
/// einer Projektgruppe), „Alle aufklappen“, „Alle zuklappen“, „Alle automatischen beheben“, „Einträge ohne Treffer
/// entfernen“ und „Als Aufgaben aufteilen“ (ohne Baseline „Baseline anlegen“); darunter die Kopfzeile mit den Summen,
/// zwei Reiter und unten die Statuszeile:
/// - Abbauplan: die Baseline je Regel, aufklappbar nach Datei und Routine; Spalten Einträge, automatisch behebbar,
///   Dateien und geschätzter Aufwand; unter der Tabelle die Einzelheiten der Zeile (die Schätzung in Zahlen),
/// - Verlauf: die Größe der Baseline der gewählten Regel (ohne Auswahl die Gesamtzahl) über die Messpunkte des
///   Projektverlaufs.
/// Enter oder Doppelklick klappt eine Regel auf bzw. zu und springt bei Datei und Routine zum Treffer; Pfeil rechts
/// und links klappen auf und zu. Das Fenster liest die Auswertung nur über IAtlasBaselineView und löst Klicks über
/// TAtlasBaselineViewActions aus. Die DFM ist leer, weil TCustomFrame.Create für abgeleitete Frames eine Ressource
/// verlangt; aufgebaut wird im Code. Listen und Auswahl brauchen ein Fenster: gefüllt wird erst mit Fenster
/// (CreateWnd).</remarks>
unit Atlas.IDE.Rules.BaselineView.Hosting.Frame;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Forms,
  Vcl.Menus,
  Atlas.IDE.Rules.BaselineView.Contract;

type
  TAtlasBaselineFrame = class(TFrame)
  private type
    /// <summary>Steuerelemente des Frames.</summary>
    TParts = record
      Top: TFlowPanel;
      Refresh: TButton;
      ProjectLabel: TLabel;
      Projects: TComboBox;
      Expand: TButton;
      Collapse: TButton;
      FixAll: TButton;
      Prune: TButton;
      Tasks: TButton;
      Make: TButton;
      Summary: TLabel;
      Pages: TPageControl;
      /// <summary>Reiter in Reihenfolge; CreateWnd hängt sie ein (das braucht das Fenster des PageControls).
      /// </summary>
      Sheets: TArray<TTabSheet>;
      PlanSheet: TTabSheet;
      HistorySheet: TTabSheet;
      List: TListView;
      Detail: TMemo;
      History: TMemo;
      Status: TLabel;
      Menu: TPopupMenu;
      MenuOpen: TMenuItem;
      MenuToggle: TMenuItem;
      MenuFix: TMenuItem;
      MenuTasks: TMenuItem;
    end;

    /// <summary>Gezeigte Auswertung und Zustand.</summary>
    TState = record
      Session: TAtlasBaselineSession;
      Updating: Boolean;
    end;

    /// <summary>Ereignisse der Steuerelemente; gehört dem Frame.</summary>
    TEvents = class(TComponent)
    private
      FFrame: TAtlasBaselineFrame;
    public
      /// <summary>Ereignisse für den Frame AFrame.</summary>
      constructor Create(AFrame: TAtlasBaselineFrame); reintroduce;
      /// <summary>Knopf „Aktualisieren“.</summary>
      procedure RefreshClick(Sender: TObject);
      /// <summary>Anderes Projekt gewählt: an die Sitzung melden.</summary>
      procedure ProjectChange(Sender: TObject);
      /// <summary>Knopf „Alle aufklappen“.</summary>
      procedure ExpandClick(Sender: TObject);
      /// <summary>Knopf „Alle zuklappen“.</summary>
      procedure CollapseClick(Sender: TObject);
      /// <summary>Knopf „Alle automatischen beheben“.</summary>
      procedure FixAllClick(Sender: TObject);
      /// <summary>Knopf „Einträge ohne Treffer entfernen“.</summary>
      procedure PruneClick(Sender: TObject);
      /// <summary>Knopf „Als Aufgaben aufteilen“: Text der Aufgaben in die Zwischenablage.</summary>
      procedure TasksClick(Sender: TObject);
      /// <summary>Knopf „Baseline anlegen“.</summary>
      procedure MakeClick(Sender: TObject);
      /// <summary>Zeile gewählt: Einzelheiten und Verlauf zeigen.</summary>
      procedure ListSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
      /// <summary>Doppelklick: Zeile öffnen bzw. auf- oder zuklappen.</summary>
      procedure ListDblClick(Sender: TObject);
      /// <summary>Tasten in der Liste: Eingabe öffnet, Pfeile klappen auf und zu.</summary>
      procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
      /// <summary>Kontextmenü öffnet sich: Einträge nach der gewählten Zeile freigeben.</summary>
      procedure MenuPopup(Sender: TObject);
      /// <summary>Kontextmenü: Datei der Zeile öffnen.</summary>
      procedure MenuOpenClick(Sender: TObject);
      /// <summary>Kontextmenü: Zeile auf- oder zuklappen.</summary>
      procedure MenuToggleClick(Sender: TObject);
      /// <summary>Kontextmenü: automatisch behebbare Einträge der Regel beheben.</summary>
      procedure MenuFixClick(Sender: TObject);
      /// <summary>Kontextmenü: Regel als Aufgaben in die Zwischenablage.</summary>
      procedure MenuTasksClick(Sender: TObject);
    end;
  private
    FParts: TParts;
    FState: TState;
    /// <summary>Aufgeklappte Zeilen der letzten Auswertung (Schlüssel aus Art, Regel und Pfad), damit „Aktualisieren“
    /// sie wieder aufklappt.</summary>
    FOpenKeys: TStringList;
  protected
    procedure CreateWnd; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Auswertung, Hinweis oder Fehler zeigen; aufgeklappt bleibt, was vorher aufgeklappt war.</summary>
    procedure ShowSession(const ASession: TAtlasBaselineSession);
    /// <summary>Zeile wählen (Nummer in der Tabelle); -1 hebt die Auswahl auf.</summary>
    procedure SelectRow(AIndex: Integer);
    /// <summary>Zeile bedienen wie Enter: Regel auf- bzw. zuklappen, Datei und Routine öffnen.</summary>
    procedure ActivateRow(AIndex: Integer);
    /// <summary>Regeln der gewählten Zeilen (jede einmal); ohne Auswahl leer, das heißt alle Regeln.</summary>
    function SelectedRules: TArray<string>;
    /// <summary>Zeile für Zeile der Text der Tabelle (für Tests und Bildschirmleser).</summary>
    function RowText: TArray<string>;
    /// <summary>Angezeigte Sitzung mit Auswertung, Projekten und Aktionen.</summary>
    property Session: TAtlasBaselineSession read FState.Session;
    /// <summary>Tabelle des Abbauplans.</summary>
    property List: TListView read FParts.List;
    /// <summary>Reiter des Fensters.</summary>
    property Pages: TPageControl read FParts.Pages;
    /// <summary>Knopf „Aktualisieren“.</summary>
    property RefreshButton: TButton read FParts.Refresh;
    /// <summary>Wahl des Projekts (nur bei einer Projektgruppe).</summary>
    property ProjectBox: TComboBox read FParts.Projects;
    /// <summary>Knopf „Alle aufklappen“.</summary>
    property ExpandButton: TButton read FParts.Expand;
    /// <summary>Knopf „Alle zuklappen“.</summary>
    property CollapseButton: TButton read FParts.Collapse;
    /// <summary>Knopf „Alle automatischen beheben“.</summary>
    property FixAllButton: TButton read FParts.FixAll;
    /// <summary>Knopf „Einträge ohne Treffer entfernen“.</summary>
    property PruneButton: TButton read FParts.Prune;
    /// <summary>Knopf „Als Aufgaben aufteilen“.</summary>
    property TasksButton: TButton read FParts.Tasks;
    /// <summary>Knopf „Baseline anlegen“.</summary>
    property MakeButton: TButton read FParts.Make;
    /// <summary>Kopfzeile mit den Summen.</summary>
    property SummaryLabel: TLabel read FParts.Summary;
    /// <summary>Einzelheiten der gewählten Zeile.</summary>
    property DetailMemo: TMemo read FParts.Detail;
    /// <summary>Verlauf der Größe der gewählten Regel.</summary>
    property HistoryMemo: TMemo read FParts.History;
    /// <summary>Statuszeile.</summary>
    property StatusLabel: TLabel read FParts.Status;
    /// <summary>Kontextmenü der Tabelle.</summary>
    property Menu: TPopupMenu read FParts.Menu;
  end;

implementation

uses
  Winapi.Windows,
  Atlas.Text.PathKeys,
  Atlas.Vcl.Theme.Scaling,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.Menus,
  Atlas.Vcl.Controls.Helpers,
  Atlas.Vcl.Controls.BarCustomizer,
  Atlas.IDE.Rules.BaselineView.Hosting.Texts;

{$R *.dfm}

type
  /// <summary>Zugriff auf das geschützte AutoSize von TControl (Knöpfe und Kontrollkästchen zeigen es nicht).</summary>
  TAutoSizeAccess = class(TControl);

const
  /// <summary>Spaltenbreiten der Tabelle bei 96 dpi; die erste Spalte nimmt den Rest, mindestens cNameWidth.</summary>
  cNameWidth = 260;
  cEntriesWidth = 70;
  cFixableWidth = 140;
  cFilesWidth = 70;
  cEffortWidth = 220;
  /// <summary>Breite der Wahl des Projekts und Höhe der Einzelheiten bei 96 dpi.</summary>
  cProjectWidth = 220;
  cDetailHeight = 64;
  /// <summary>Einrückung je Ebene in Leerzeichen.</summary>
  cIndent = 4;
  cOpenMark = #$25BE;
  cClosedMark = #$25B8;

type
  TBaselineFrame = TAtlasBaselineFrame;

function View(AFrame: TBaselineFrame): IAtlasBaselineView;
begin
  Result := AFrame.FState.Session.View;
end;

function CanFill(AControl: TWinControl): Boolean;
begin
  // nil: CreateWnd kam, bevor der Konstruktor das Steuerelement angelegt hat.
  Result := (AControl <> nil) and (AControl.HandleAllocated or (GetParentForm(AControl) <> nil));
end;

function RowCountOf(AFrame: TBaselineFrame): Integer;
begin
  Result := 0;
  if View(AFrame) <> nil then
  begin
    Result := View(AFrame).RowCount;
  end;
end;

function ValidRow(AFrame: TBaselineFrame; AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex < RowCountOf(AFrame));
end;

function NewSheet(AFrame: TBaselineFrame; AText: TAtlasBaselineWindowTextId): TTabSheet;
begin
  // Ohne Reiter einhängen; CreateWnd zeigt ihn.
  Result := TAtlasControls.NewHiddenSheet(AFrame, AFrame.FParts.Pages, TAtlasBaselineWindowStrings.Text(AText));
  AFrame.FParts.Sheets := AFrame.FParts.Sheets + [Result];
end;

function NewButton(AFrame: TBaselineFrame; AText: TAtlasBaselineWindowTextId; const AOnClick: TNotifyEvent)
  : TButton;
begin
  Result := TButton.Create(AFrame);
  Result.Parent := AFrame.FParts.Top;
  Result.AlignWithMargins := True;
  Result.Caption := TAtlasBaselineWindowStrings.Text(AText);
  TAutoSizeAccess(Result).AutoSize := True;
  Result.OnClick := AOnClick;
end;

{ Aufbau }

procedure BuildTop(AFrame: TBaselineFrame; AEvents: TBaselineFrame.TEvents);
var
  mTop: TFlowPanel;
begin
  // Fließende Leiste: bei schmalem Fenster brechen die Bedienelemente in weitere Zeilen um.
  mTop := TFlowPanel.Create(AFrame);
  mTop.Parent := AFrame;
  mTop.Align := alTop;
  mTop.BevelOuter := bvNone;
  mTop.ShowCaption := False;
  mTop.AutoWrap := True;
  mTop.AutoSize := True;
  TAtlasControlScaling.SetPadding(mTop, 2, 2, 2, 2);
  AFrame.FParts.Top := mTop;
  AFrame.FParts.Refresh := NewButton(AFrame, TAtlasBaselineWindowTextId.Refresh, AEvents.RefreshClick);
  AFrame.FParts.ProjectLabel := TLabel.Create(AFrame);
  AFrame.FParts.ProjectLabel.Parent := mTop;
  AFrame.FParts.ProjectLabel.AlignWithMargins := True;
  AFrame.FParts.ProjectLabel.Caption := TAtlasBaselineWindowStrings.Text(TAtlasBaselineWindowTextId.ProjectCaption);
  AFrame.FParts.Projects := TComboBox.Create(AFrame);
  AFrame.FParts.Projects.Parent := mTop;
  AFrame.FParts.Projects.AlignWithMargins := True;
  AFrame.FParts.Projects.Style := csDropDownList;
  AFrame.FParts.Projects.Width := AFrame.FParts.Projects.ScaleValue(cProjectWidth);
  AFrame.FParts.Projects.OnChange := AEvents.ProjectChange;
  AFrame.FParts.Expand := NewButton(AFrame, TAtlasBaselineWindowTextId.ExpandAll, AEvents.ExpandClick);
  AFrame.FParts.Collapse := NewButton(AFrame, TAtlasBaselineWindowTextId.CollapseAll, AEvents.CollapseClick);
  AFrame.FParts.FixAll := NewButton(AFrame, TAtlasBaselineWindowTextId.FixAll, AEvents.FixAllClick);
  AFrame.FParts.FixAll.Hint := TAtlasBaselineWindowStrings.Text(TAtlasBaselineWindowTextId.FixAllHint);
  AFrame.FParts.FixAll.ShowHint := True;
  AFrame.FParts.Prune := NewButton(AFrame, TAtlasBaselineWindowTextId.Prune, AEvents.PruneClick);
  AFrame.FParts.Tasks := NewButton(AFrame, TAtlasBaselineWindowTextId.Tasks, AEvents.TasksClick);
  AFrame.FParts.Make := NewButton(AFrame, TAtlasBaselineWindowTextId.CreateBaseline, AEvents.MakeClick);
end;

procedure BuildSummaryAndStatus(AFrame: TBaselineFrame);
begin
  AFrame.FParts.Summary := TLabel.Create(AFrame);
  AFrame.FParts.Summary.Parent := AFrame;
  AFrame.FParts.Summary.Align := alTop;
  AFrame.FParts.Summary.AlignWithMargins := True;
  AFrame.FParts.Summary.ShowAccelChar := False;
  AFrame.FParts.Summary.EllipsisPosition := epEndEllipsis;
  AFrame.FParts.Status := TLabel.Create(AFrame);
  AFrame.FParts.Status.Parent := AFrame;
  AFrame.FParts.Status.Align := alBottom;
  AFrame.FParts.Status.AlignWithMargins := True;
  AFrame.FParts.Status.ShowAccelChar := False;
  AFrame.FParts.Status.EllipsisPosition := epEndEllipsis;
end;

function NewMenuItem(AMenu: TPopupMenu; AText: TAtlasBaselineWindowTextId; const AOnClick: TNotifyEvent): TMenuItem;
begin
  Result := TAtlasMenus.Add(AMenu, TAtlasBaselineWindowStrings.Text(AText), AOnClick);
end;

procedure BuildMenu(AFrame: TBaselineFrame; AEvents: TBaselineFrame.TEvents);
var
  mMenu: TPopupMenu;
begin
  mMenu := TPopupMenu.Create(AFrame);
  mMenu.OnPopup := AEvents.MenuPopup;
  AFrame.FParts.Menu := mMenu;
  AFrame.FParts.MenuOpen := NewMenuItem(mMenu, TAtlasBaselineWindowTextId.MenuOpen, AEvents.MenuOpenClick);
  AFrame.FParts.MenuOpen.Default := True;
  AFrame.FParts.MenuToggle := NewMenuItem(mMenu, TAtlasBaselineWindowTextId.MenuToggle, AEvents.MenuToggleClick);
  AFrame.FParts.MenuFix := NewMenuItem(mMenu, TAtlasBaselineWindowTextId.MenuFixRule, AEvents.MenuFixClick);
  AFrame.FParts.MenuTasks := NewMenuItem(mMenu, TAtlasBaselineWindowTextId.MenuTasksRule, AEvents.MenuTasksClick);
end;

procedure BuildList(AFrame: TBaselineFrame; AEvents: TBaselineFrame.TEvents);
var
  mList: TAtlasListView;
begin
  mList := TAtlasListView.Create(AFrame);
  mList.Parent := AFrame.FParts.PlanSheet;
  mList.Align := alClient;
  mList.ViewStyle := vsReport;
  mList.RowSelect := True;
  mList.ReadOnly := True;
  mList.HideSelection := False;
  mList.MultiSelect := True;
  mList.ColumnClick := False;
  mList.PopupMenu := AFrame.FParts.Menu;
  mList.OnSelectItem := AEvents.ListSelect;
  mList.OnDblClick := AEvents.ListDblClick;
  mList.OnKeyDown := AEvents.ListKeyDown;
  mList.AddColumn(TAtlasBaselineWindowStrings.Text(TAtlasBaselineWindowTextId.ColName), cNameWidth);
  mList.AddColumn(TAtlasBaselineWindowStrings.Text(TAtlasBaselineWindowTextId.ColEntries), cEntriesWidth,
    taRightJustify);
  mList.AddColumn(TAtlasBaselineWindowStrings.Text(TAtlasBaselineWindowTextId.ColFixable), cFixableWidth,
    taRightJustify);
  mList.AddColumn(TAtlasBaselineWindowStrings.Text(TAtlasBaselineWindowTextId.ColFiles), cFilesWidth,
    taRightJustify);
  mList.AddColumn(TAtlasBaselineWindowStrings.Text(TAtlasBaselineWindowTextId.ColEffort), cEffortWidth);
  mList.FillColumn(0, cNameWidth);
  AFrame.FParts.List := mList;
end;

function NewMemo(AFrame: TBaselineFrame; AParent: TWinControl): TMemo;
begin
  Result := TMemo.Create(AFrame);
  Result.Parent := AParent;
  Result.ReadOnly := True;
  Result.ScrollBars := ssVertical;
  Result.BorderStyle := bsNone;
  Result.ParentColor := True;
end;

procedure BuildSheets(AFrame: TBaselineFrame; AEvents: TBaselineFrame.TEvents);
begin
  AFrame.FParts.Pages := TPageControl.Create(AFrame);
  AFrame.FParts.Pages.Parent := AFrame;
  AFrame.FParts.Pages.Align := alClient;
  AFrame.FParts.PlanSheet := NewSheet(AFrame, TAtlasBaselineWindowTextId.TabPlan);
  AFrame.FParts.HistorySheet := NewSheet(AFrame, TAtlasBaselineWindowTextId.TabHistory);
  // Die Einzelheiten zuerst anlegen: alBottom nimmt den Platz vor der Liste.
  AFrame.FParts.Detail := NewMemo(AFrame, AFrame.FParts.PlanSheet);
  AFrame.FParts.Detail.Align := alBottom;
  AFrame.FParts.Detail.Height := AFrame.FParts.Detail.ScaleValue(cDetailHeight);
  BuildList(AFrame, AEvents);
  AFrame.FParts.History := NewMemo(AFrame, AFrame.FParts.HistorySheet);
  AFrame.FParts.History.Align := alClient;
end;

/// <summary>Leiste anpassen (#3546): obere Leiste und Statuszeile.</summary>
procedure CustomizeBar(AFrame: TBaselineFrame);
var
  mBars: TAtlasBarCustomizer;
begin
  mBars := TAtlasBarCustomizer.Create(AFrame, 'rules.baseline');
  mBars.AddControl('refresh', AFrame.FParts.Refresh);
  mBars.Add('project', TAtlasBaselineWindowStrings.Text(TAtlasBaselineWindowTextId.BarProject),
    [AFrame.FParts.ProjectLabel, AFrame.FParts.Projects]);
  mBars.EndGroup;
  mBars.Add('expand', TAtlasBaselineWindowStrings.Text(TAtlasBaselineWindowTextId.BarExpand),
    [AFrame.FParts.Expand, AFrame.FParts.Collapse]);
  mBars.EndGroup;
  mBars.AddControl('fixAll', AFrame.FParts.FixAll);
  mBars.AddControl('prune', AFrame.FParts.Prune);
  mBars.AddControl('tasks', AFrame.FParts.Tasks);
  mBars.EndGroup;
  mBars.Add('status', TAtlasBarCustomizer.Text(TAtlasBarTextId.StatusLine), [AFrame.FParts.Status]);
  mBars.AddBars([AFrame.FParts.Top]);
  mBars.AttachMenu(AFrame.FParts.Status);
  mBars.AddToMenu(AFrame.FParts.Menu, -1);
  mBars.Load;
end;

{ Füllen }

function MarkOf(const ARow: TAtlasBaselineRow): string;
begin
  Result := '  ';
  if ARow.Expandable and ARow.Expanded then
  begin
    Result := cOpenMark + ' ';
  end
  else if ARow.Expandable then
  begin
    Result := cClosedMark + ' ';
  end;
end;

procedure AddRowItem(AList: TListView; const ARow: TAtlasBaselineRow);
var
  mItem: TListItem;
begin
  mItem := AList.Items.Add;
  mItem.Caption := StringOfChar(Char(' '), ARow.Level * cIndent) + MarkOf(ARow) + ARow.Name;
  mItem.SubItems.Add(ARow.Entries);
  mItem.SubItems.Add(ARow.Fixable);
  mItem.SubItems.Add(ARow.Files);
  mItem.SubItems.Add(ARow.Effort);
end;

/// <summary>Die Zeilen der Tabelle neu schreiben; ASelect: Zeilen, die danach gewählt sind.</summary>
procedure FillList(AFrame: TBaselineFrame; const ASelect: TArray<Integer>);
var
  mList: TListView;
  mIndex: Integer;
begin
  mList := AFrame.FParts.List;
  if not CanFill(mList) then
  begin
    Exit;
  end;
  AFrame.FState.Updating := True;
  mList.Items.BeginUpdate;
  try
    mList.Items.Clear;
    for mIndex := 0 to RowCountOf(AFrame) - 1 do
    begin
      AddRowItem(mList, View(AFrame).Row(mIndex));
    end;
    for mIndex in ASelect do
    begin
      if mIndex < mList.Items.Count then
      begin
        mList.Items[mIndex].Selected := True;
      end;
    end;
  finally
    mList.Items.EndUpdate;
    AFrame.FState.Updating := False;
  end;
end;

function SelectedRows(AFrame: TBaselineFrame): TArray<Integer>;
var
  mItem: TListItem;
begin
  Result := nil;
  mItem := AFrame.FParts.List.Selected;
  while mItem <> nil do
  begin
    Result := Result + [mItem.Index];
    mItem := AFrame.FParts.List.GetNextItem(mItem, sdAll, [isSelected]);
  end;
end;

procedure FillProjects(AFrame: TBaselineFrame);
var
  mBox: TComboBox;
  mLabel: string;
  mIndex: Integer;
begin
  mBox := AFrame.FParts.Projects;
  if not CanFill(mBox) then
  begin
    Exit;
  end;
  AFrame.FState.Updating := True;
  try
    mBox.Items.BeginUpdate;
    try
      mBox.Items.Clear;
      for mLabel in AFrame.FState.Session.ProjectLabels do
      begin
        mBox.Items.Add(mLabel);
      end;
    finally
      mBox.Items.EndUpdate;
    end;
    mBox.ItemIndex := -1;
    for mIndex := 0 to High(AFrame.FState.Session.Projects) do
    begin
      if TPathKeys.Same(AFrame.FState.Session.Projects[mIndex], AFrame.FState.Session.Project) then
      begin
        mBox.ItemIndex := mIndex;
      end;
    end;
  finally
    AFrame.FState.Updating := False;
  end;
end;

procedure UpdateButtons(AFrame: TBaselineFrame);
var
  mHas: Boolean;
  mGroup: Boolean;
begin
  mHas := View(AFrame) <> nil;
  mGroup := Length(AFrame.FState.Session.Projects) > 1;
  AFrame.FParts.ProjectLabel.Visible := mGroup;
  AFrame.FParts.Projects.Visible := mGroup;
  AFrame.FParts.Expand.Enabled := mHas;
  AFrame.FParts.Collapse.Enabled := mHas;
  AFrame.FParts.Tasks.Enabled := mHas;
  AFrame.FParts.FixAll.Enabled := mHas and (View(AFrame).Totals.Fixable > 0);
  AFrame.FParts.Prune.Enabled := mHas and (View(AFrame).Totals.Absent > 0);
  AFrame.FParts.Make.Visible := (not mHas) and AFrame.FState.Session.CanCreate;
end;

/// <summary>Verlauf der Regel der gewählten Zeile (ohne Auswahl die Gesamtzahl).</summary>
procedure FillHistory(AFrame: TBaselineFrame);
var
  mRules: TArray<string>;
  mRule: string;
  mLines: TArray<string>;
  mHead: string;
begin
  AFrame.FParts.History.Lines.Clear;
  if View(AFrame) = nil then
  begin
    Exit;
  end;
  mRules := AFrame.SelectedRules;
  mRule := '';
  mHead := TAtlasBaselineWindowStrings.Text(TAtlasBaselineWindowTextId.HistoryTotalCaption);
  if Length(mRules) = 1 then
  begin
    mRule := mRules[0];
    mHead := TAtlasBaselineWindowStrings.Fmt(TAtlasBaselineWindowTextId.HistoryRuleCaption, [mRule]);
  end;
  mLines := View(AFrame).History(mRule);
  AFrame.FParts.History.Lines.Add(mHead);
  AFrame.FParts.History.Lines.Add('');
  AFrame.FParts.History.Lines.AddStrings(mLines);
end;

procedure FillDetail(AFrame: TBaselineFrame);
var
  mRows: TArray<Integer>;
begin
  AFrame.FParts.Detail.Text := '';
  mRows := SelectedRows(AFrame);
  if (View(AFrame) <> nil) and (Length(mRows) = 1) and ValidRow(AFrame, mRows[0]) then
  begin
    AFrame.FParts.Detail.Text := View(AFrame).Detail(mRows[0]);
  end;
end;

procedure FillStatus(AFrame: TBaselineFrame);
begin
  AFrame.FParts.Status.Caption := AFrame.FState.Session.Message;
  AFrame.FParts.Summary.Caption := '';
  if View(AFrame) <> nil then
  begin
    AFrame.FParts.Summary.Caption := View(AFrame).Summary;
    if View(AFrame).RowCount = 0 then
    begin
      AFrame.FParts.Status.Caption := TAtlasBaselineWindowStrings.Text(TAtlasBaselineWindowTextId.StatusEmpty);
    end;
  end;
end;

procedure FillAll(AFrame: TBaselineFrame; const ASelect: TArray<Integer>);
begin
  FillList(AFrame, ASelect);
  FillProjects(AFrame);
  UpdateButtons(AFrame);
  FillStatus(AFrame);
  FillDetail(AFrame);
  FillHistory(AFrame);
end;

{ Aufgeklappt merken }

function OpenKey(const ARow: TAtlasBaselineRow): string;
begin
  Result := IntToStr(Ord(ARow.Kind)) + #1 + LowerCase(ARow.Rule) + #1 + TPathKeys.KeyOf(ARow.Path);
end;

procedure RememberOpen(AFrame: TBaselineFrame);
var
  mIndex: Integer;
  mRow: TAtlasBaselineRow;
begin
  AFrame.FOpenKeys.Clear;
  for mIndex := 0 to RowCountOf(AFrame) - 1 do
  begin
    mRow := View(AFrame).Row(mIndex);
    if mRow.Expanded then
    begin
      AFrame.FOpenKeys.Add(OpenKey(mRow));
    end;
  end;
end;

/// <summary>Klappt auf, was vor der neuen Auswertung aufgeklappt war; Dateien einer Regel erst, wenn die Regel auf ist.
/// </summary>
procedure RestoreOpen(AFrame: TBaselineFrame);
var
  mIndex: Integer;
  mRow: TAtlasBaselineRow;
begin
  if (View(AFrame) = nil) or (AFrame.FOpenKeys.Count = 0) then
  begin
    Exit;
  end;
  mIndex := 0;
  while mIndex < View(AFrame).RowCount do
  begin
    mRow := View(AFrame).Row(mIndex);
    if mRow.Expandable and not mRow.Expanded and (AFrame.FOpenKeys.IndexOf(OpenKey(mRow)) >= 0) then
    begin
      View(AFrame).Toggle(mIndex);
    end;
    Inc(mIndex);
  end;
end;

{ Bedienen }

procedure Toggle(AFrame: TBaselineFrame; AIndex: Integer);
begin
  if not ValidRow(AFrame, AIndex) or not View(AFrame).Row(AIndex).Expandable then
  begin
    Exit;
  end;
  View(AFrame).Toggle(AIndex);
  FillAll(AFrame, [AIndex]);
end;

procedure OpenRow(AFrame: TBaselineFrame; AIndex: Integer);
var
  mRow: TAtlasBaselineRow;
  mLine: Integer;
begin
  if not ValidRow(AFrame, AIndex) or not Assigned(AFrame.FState.Session.Actions.Open) then
  begin
    Exit;
  end;
  mRow := View(AFrame).Row(AIndex);
  if mRow.Path = '' then
  begin
    Exit;
  end;
  mLine := mRow.Line;
  if mLine < 1 then
  begin
    mLine := 1;
  end;
  AFrame.FState.Session.Actions.Open(mRow.Path, mLine);
end;

procedure FixSelected(AFrame: TBaselineFrame);
begin
  if Assigned(AFrame.FState.Session.Actions.FixAll) then
  begin
    AFrame.FState.Session.Actions.FixAll(AFrame.SelectedRules);
  end;
end;

procedure CopyTasks(AFrame: TBaselineFrame);
begin
  if (View(AFrame) = nil) or not Assigned(AFrame.FState.Session.Actions.CopyText) then
  begin
    Exit;
  end;
  AFrame.FState.Session.Actions.CopyText(View(AFrame).Tasks(AFrame.SelectedRules));
  AFrame.FParts.Status.Caption := TAtlasBaselineWindowStrings.Text(TAtlasBaselineWindowTextId.TasksCopied);
end;

/// <summary>Die Aktion der Sitzung ausführen, sofern sie gesetzt ist.</summary>
procedure Trigger(const AAction: TProc);
begin
  if not Assigned(AAction) then
  begin
    Exit;
  end;
  AAction();
end;

{ TAtlasBaselineFrame.TEvents }

constructor TAtlasBaselineFrame.TEvents.Create(AFrame: TAtlasBaselineFrame);
begin
  inherited Create(AFrame);
  FFrame := AFrame;
end;

procedure TAtlasBaselineFrame.TEvents.RefreshClick(Sender: TObject);
begin
  Trigger(FFrame.FState.Session.Actions.Refresh);
end;

procedure TAtlasBaselineFrame.TEvents.ProjectChange(Sender: TObject);
var
  mIndex: Integer;
begin
  mIndex := FFrame.FParts.Projects.ItemIndex;
  if FFrame.FState.Updating or (mIndex < 0) or (mIndex > High(FFrame.FState.Session.Projects))
    or not Assigned(FFrame.FState.Session.Actions.SelectProject) then
  begin
    Exit;
  end;
  FFrame.FState.Session.Actions.SelectProject(FFrame.FState.Session.Projects[mIndex]);
end;

procedure TAtlasBaselineFrame.TEvents.ExpandClick(Sender: TObject);
begin
  if View(FFrame) <> nil then
  begin
    View(FFrame).ExpandAll;
    FillAll(FFrame, nil);
  end;
end;

procedure TAtlasBaselineFrame.TEvents.CollapseClick(Sender: TObject);
begin
  if View(FFrame) <> nil then
  begin
    View(FFrame).CollapseAll;
    FillAll(FFrame, nil);
  end;
end;

procedure TAtlasBaselineFrame.TEvents.FixAllClick(Sender: TObject);
begin
  FixSelected(FFrame);
end;

procedure TAtlasBaselineFrame.TEvents.PruneClick(Sender: TObject);
begin
  Trigger(FFrame.FState.Session.Actions.Prune);
end;

procedure TAtlasBaselineFrame.TEvents.TasksClick(Sender: TObject);
begin
  CopyTasks(FFrame);
end;

procedure TAtlasBaselineFrame.TEvents.MakeClick(Sender: TObject);
begin
  Trigger(FFrame.FState.Session.Actions.CreateBaseline);
end;

procedure TAtlasBaselineFrame.TEvents.ListSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if FFrame.FState.Updating then
  begin
    Exit;
  end;
  FillDetail(FFrame);
  FillHistory(FFrame);
end;

procedure TAtlasBaselineFrame.TEvents.ListDblClick(Sender: TObject);
begin
  if FFrame.FParts.List.Selected <> nil then
  begin
    FFrame.ActivateRow(FFrame.FParts.List.Selected.Index);
  end;
end;

procedure TAtlasBaselineFrame.TEvents.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  mIndex: Integer;
begin
  if FFrame.FParts.List.Selected = nil then
  begin
    Exit;
  end;
  mIndex := FFrame.FParts.List.Selected.Index;
  case Key of
    VK_RETURN:
      FFrame.ActivateRow(mIndex);
    VK_RIGHT:
      if ValidRow(FFrame, mIndex) and not View(FFrame).Row(mIndex).Expanded then
      begin
        Toggle(FFrame, mIndex);
      end;
    VK_LEFT:
      if ValidRow(FFrame, mIndex) and View(FFrame).Row(mIndex).Expanded then
      begin
        Toggle(FFrame, mIndex);
      end;
  else
    Exit;
  end;
  Key := 0;
end;

procedure TAtlasBaselineFrame.TEvents.MenuPopup(Sender: TObject);
var
  mRows: TArray<Integer>;
  mHas: Boolean;
begin
  mRows := SelectedRows(FFrame);
  mHas := (Length(mRows) > 0) and ValidRow(FFrame, mRows[0]);
  FFrame.FParts.MenuOpen.Enabled := mHas and (View(FFrame).Row(mRows[0]).Path <> '');
  FFrame.FParts.MenuToggle.Enabled := mHas and View(FFrame).Row(mRows[0]).Expandable;
  FFrame.FParts.MenuFix.Enabled := mHas and FFrame.FParts.FixAll.Enabled;
  FFrame.FParts.MenuTasks.Enabled := mHas;
end;

procedure TAtlasBaselineFrame.TEvents.MenuOpenClick(Sender: TObject);
var
  mRows: TArray<Integer>;
begin
  mRows := SelectedRows(FFrame);
  if Length(mRows) > 0 then
  begin
    OpenRow(FFrame, mRows[0]);
  end;
end;

procedure TAtlasBaselineFrame.TEvents.MenuToggleClick(Sender: TObject);
var
  mRows: TArray<Integer>;
begin
  mRows := SelectedRows(FFrame);
  if Length(mRows) > 0 then
  begin
    Toggle(FFrame, mRows[0]);
  end;
end;

procedure TAtlasBaselineFrame.TEvents.MenuFixClick(Sender: TObject);
begin
  FixSelected(FFrame);
end;

procedure TAtlasBaselineFrame.TEvents.MenuTasksClick(Sender: TObject);
begin
  CopyTasks(FFrame);
end;

{ TAtlasBaselineFrame }

constructor TAtlasBaselineFrame.Create(AOwner: TComponent);
var
  mEvents: TEvents;
begin
  inherited Create(AOwner);
  // Der Name aus der DFM stört, wenn mehrere Frames denselben Besitzer haben.
  Name := '';
  FOpenKeys := TStringList.Create;
  mEvents := TEvents.Create(Self);
  BuildTop(Self, mEvents);
  BuildSummaryAndStatus(Self);
  BuildMenu(Self, mEvents);
  BuildSheets(Self, mEvents);
  CustomizeBar(Self);
  UpdateButtons(Self);
end;

destructor TAtlasBaselineFrame.Destroy;
begin
  FreeAndNil(FOpenKeys);
  FState.Session := Default(TAtlasBaselineSession);
  inherited Destroy;
end;

procedure TAtlasBaselineFrame.CreateWnd;
var
  mSheet: TTabSheet;
begin
  inherited CreateWnd;
  for mSheet in FParts.Sheets do
  begin
    mSheet.TabVisible := True;
  end;
  if (FParts.Pages.ActivePage = nil) and (Length(FParts.Sheets) > 0) then
  begin
    FParts.Pages.ActivePage := FParts.Sheets[0];
  end;
  // Liste und Auswahl halten ihre Einträge im Fenster: erst jetzt füllen. Kommt CreateWnd noch im
  // Konstruktor (Fenster früh angelegt), fehlen die Teile; dann füllt ShowSession.
  if (FParts.List <> nil) and (FParts.Status <> nil) then
  begin
    FillAll(Self, nil);
  end;
end;

procedure TAtlasBaselineFrame.ShowSession(const ASession: TAtlasBaselineSession);
begin
  RememberOpen(Self);
  FState.Session := ASession;
  RestoreOpen(Self);
  FillAll(Self, nil);
end;

procedure TAtlasBaselineFrame.SelectRow(AIndex: Integer);
begin
  if not ValidRow(Self, AIndex) then
  begin
    FParts.List.ClearSelection;
    FillDetail(Self);
    FillHistory(Self);
    Exit;
  end;
  FParts.List.ClearSelection;
  if AIndex < FParts.List.Items.Count then
  begin
    FParts.List.Items[AIndex].Selected := True;
    FParts.List.Items[AIndex].Focused := True;
  end;
  FillDetail(Self);
  FillHistory(Self);
end;

procedure TAtlasBaselineFrame.ActivateRow(AIndex: Integer);
begin
  if not ValidRow(Self, AIndex) then
  begin
    Exit;
  end;
  if View(Self).Row(AIndex).Kind = TAtlasBaselineRowKind.Rule then
  begin
    Toggle(Self, AIndex);
  end
  else
  begin
    OpenRow(Self, AIndex);
  end;
end;

function TAtlasBaselineFrame.SelectedRules: TArray<string>;
var
  mRow: Integer;
  mRule: string;
  mSeen: TStringList;
begin
  Result := nil;
  if View(Self) = nil then
  begin
    Exit;
  end;
  mSeen := TStringList.Create;
  try
    mSeen.CaseSensitive := False;
    mSeen.Sorted := True;
    mSeen.Duplicates := dupIgnore;
    for mRow in SelectedRows(Self) do
    begin
      if ValidRow(Self, mRow) then
      begin
        mRule := View(Self).Row(mRow).Rule;
        if mSeen.IndexOf(mRule) < 0 then
        begin
          mSeen.Add(mRule);
          Result := Result + [mRule];
        end;
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

function TAtlasBaselineFrame.RowText: TArray<string>;
begin
  Result := TAtlasListView.RowsText(FParts.List);
end;

end.
