/// <summary>Inhalt des Fensters „Atlas-Branches“ (#2586), reine VCL: Befehle, Filterzeile, Liste der Branches, Status-
/// und Tastenzeile.</summary>
/// <remarks>
/// Oben „Umschalten“, „Gemergte löschen …“, „Auswahl löschen …“ und „Aktualisieren“, darunter Basis, Anzeige und Suche
/// (beide Zeilen brechen bei schmalem Fenster um), dann die Liste mit Mehrfachauswahl. Doppelklick oder Enter schaltet
/// um. Die Tasten stehen als Kürzel im Kontextmenü der Liste, weil die IDE sonst ihre eigenen vorzieht. Was gezeigt
/// wird und was erlaubt ist, entscheidet IAtlasBranchOverviewPlan, die Texte liefert Hosting.Cells; ausgeführt wird
/// über die Rückrufe (Hosting.Flow). Die DFM ist leer, weil TCustomFrame.Create für abgeleitete Frames eine Ressource
/// verlangt. Auswahllisten und Liste halten ihre Einträge im Fenster: gefüllt wird erst mit Fenster
/// (CreateWnd).</remarks>
unit Atlas.IDE.VersionControl.BranchOverview.Hosting.Frame;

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
  Atlas.VersionControl.Repository.Contract.Branches,
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.Vcl.Controls.EmptyNote,
  Atlas.Vcl.Controls.FilterBar,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.StatusLine,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.IDE.VersionControl.BranchOverview.Contract;

type
  /// <summary>Was das Fenster auslöst; setzt der Ablauf. Indizes meinen TAtlasBranchOverviewData.Branches.</summary>
  TAtlasBranchOverviewHandlers = record
    /// <summary>„Aktualisieren“.</summary>
    Refresh: TProc;
    /// <summary>Andere Basis gewählt.</summary>
    BaseChanged: TProc<string>;
    /// <summary>Auf einen Branch umschalten.</summary>
    Switch: TProc<Integer>;
    /// <summary>„Gemergte löschen …“ bzw. „Auswahl löschen …“ mit den dafür löschbaren Branches.</summary>
    Delete: TProc<TArray<Integer>>;
    /// <summary>„Wiederherstellungsliste öffnen“.</summary>
    OpenRestoreList: TProc;
  end;

  /// <summary>Frame des Fensters „Atlas-Branches“.</summary>
  TAtlasBranchOverviewFrame = class(TFrame)
  private type
    /// <summary>Steuerelemente des Frames.</summary>
    TParts = record
      Commands: TFlowPanel;
      Switch: TButton;
      DeleteMerged: TButton;
      DeleteSelected: TButton;
      Refresh: TButton;
      Filters: TFlowPanel;
      /// <summary>Beschriftung und Auswahl der Basis; brechen zusammen um.</summary>
      BasePanel: TPanel;
      BaseLabel: TLabel;
      Base: TComboBox;
      Filter: TComboBox;
      Search: TAtlasFilterBar;
      List: TAtlasListView;
      Empty: TAtlasEmptyNote;
      Status: TAtlasStatusLabel;
      Keys: TAtlasWrapLabel;
      Menu: TPopupMenu;
      MenuSwitch: TMenuItem;
      MenuDelete: TMenuItem;
      MenuMerged: TMenuItem;
      MenuCopy: TMenuItem;
      MenuRefresh: TMenuItem;
    end;

    /// <summary>Gezeigte Daten.</summary>
    TState = record
      Data: TAtlasBranchOverviewData;
      /// <summary>Rolle je Branch aus Data; einmal je Daten gerechnet, weil jede Zelle sie braucht.</summary>
      Roles: TArray<TAtlasBranchRole>;
      /// <summary>Name des Projekts für die Statuszeile.</summary>
      Name: string;
      /// <summary>Text statt der Liste; '' zeigt die Liste.</summary>
      Notice: string;
      /// <summary>Abstände werden noch ermittelt.</summary>
      Pending: Boolean;
      /// <summary>Umschalten oder Löschen läuft: Knöpfe gesperrt.</summary>
      Busy: Boolean;
      /// <summary>Gezeigte Zeilen als Indizes der Branches, in der Reihenfolge des Anfügens.</summary>
      Rows: TArray<Integer>;
      /// <summary>Die Liste bzw. eine Auswahl wird gerade gefüllt; Ereignisse zählen nicht.</summary>
      Updating: Boolean;
    end;

    /// <summary>Ereignisse der Steuerelemente; gehört dem Frame.</summary>
    TEvents = class(TComponent)
    private
      FFrame: TAtlasBranchOverviewFrame;
    public
      /// <summary>Erzeugt die Ereignisse des Frames AFrame; der Frame ist Besitzer.</summary>
      constructor Create(AFrame: TAtlasBranchOverviewFrame); reintroduce;
      /// <summary>„Umschalten“, Doppelklick und Kontextmenü.</summary>
      procedure SwitchClick(Sender: TObject);
      /// <summary>„Gemergte löschen …“.</summary>
      procedure MergedClick(Sender: TObject);
      /// <summary>„Auswahl löschen …“.</summary>
      procedure SelectedClick(Sender: TObject);
      /// <summary>„Aktualisieren“.</summary>
      procedure RefreshClick(Sender: TObject);
      /// <summary>„Namen kopieren“: die Namen der Auswahl, einer je Zeile.</summary>
      procedure CopyClick(Sender: TObject);
      /// <summary>„Wiederherstellungsliste öffnen“.</summary>
      procedure RestoreClick(Sender: TObject);
      /// <summary>Andere Basis: Der Ablauf misst neu.</summary>
      procedure BaseChange(Sender: TObject);
      /// <summary>Andere Anzeige oder Suche: Liste neu füllen.</summary>
      procedure FilterChange(Sender: TObject);
      /// <summary>Auswahl geändert: Knöpfe und Menü nachführen.</summary>
      procedure ListSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
      /// <summary>Enter schaltet um.</summary>
      procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
      /// <summary>Kurzinfo: warum sich der Branch nicht löschen lässt, dazu der Titel des Issues.</summary>
      procedure ListInfoTip(Sender: TObject; Item: TListItem; var InfoTip: string);
      /// <summary>„gemergt“ in der Farbe für gut, „gleichwertig“ in der für Achtung.</summary>
      procedure DrawCell(Sender: TCustomListView; Item: TListItem; SubItem: Integer; State: TCustomDrawState;
        var DefaultDraw: Boolean);
    end;
  private
    FParts: TParts;
    FState: TState;
    FPlan: IAtlasBranchOverviewPlan;
    FHandlers: TAtlasBranchOverviewHandlers;
  protected
    /// <summary>Füllt Auswahllisten und Liste, die ihre Einträge im Fenster halten.</summary>
    procedure CreateWnd; override;
  public
    /// <summary>Baut die Steuerelemente; ohne Bind bleibt das Fenster leer.</summary>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Entscheidungen und Rückrufe des Ablaufs einsetzen.</summary>
    procedure Bind(const APlan: IAtlasBranchOverviewPlan; const AHandlers: TAtlasBranchOverviewHandlers);
    /// <summary>Rückrufe lösen (beim Anhalten des Moduls); danach bewirkt kein Klick mehr etwas.</summary>
    procedure Unbind;
    /// <summary>Statt der Liste nur den Text ANotice zeigen (lädt, Fehler, keine Arbeitskopie).</summary>
    procedure ShowNotice(const AName, ANotice: string);
    /// <summary>Neue Daten des Projekts AName zeigen; die Auswahl bleibt nach Name. APending: Abstände werden noch
    /// ermittelt.</summary>
    procedure SetData(const AData: TAtlasBranchOverviewData; const AName: string; APending: Boolean);
    /// <summary>Gemessenen Branch AIndex nachtragen; APending: Es folgen weitere.</summary>
    procedure SetBranch(AIndex: Integer; const ABranch: TAtlasVcsBranchStatus; APending: Boolean);
    /// <summary>Issues je Branch nachreichen (der Tracker fragt unbekannte im Hintergrund nach); die Auswahl bleibt.
    /// </summary>
    procedure SetIssues(const AIssues: TArray<TAtlasIssueWorkInfo>);
    /// <summary>Knöpfe sperren, solange umgeschaltet oder gelöscht wird.</summary>
    procedure SetBusy(ABusy: Boolean);
    /// <summary>Gewählte Branches (Indizes).</summary>
    function SelectedBranches: TArray<Integer>;
    /// <summary>Fokus in die Liste, wenn möglich.</summary>
    procedure FocusList;
    /// <summary>Gezeigte Daten.</summary>
    property Data: TAtlasBranchOverviewData read FState.Data;
    /// <summary>Liste der Branches.</summary>
    property List: TAtlasListView read FParts.List;
    /// <summary>Knopf „Umschalten“.</summary>
    property SwitchButton: TButton read FParts.Switch;
    /// <summary>Knopf „Gemergte löschen …“.</summary>
    property MergedButton: TButton read FParts.DeleteMerged;
    /// <summary>Knopf „Auswahl löschen …“.</summary>
    property SelectedButton: TButton read FParts.DeleteSelected;
    /// <summary>Text statt der Liste.</summary>
    property EmptyNote: TAtlasEmptyNote read FParts.Empty;
    /// <summary>Auswahl „Anzeige“.</summary>
    property FilterBox: TComboBox read FParts.Filter;
    /// <summary>Statuszeile.</summary>
    property StatusLabel: TAtlasStatusLabel read FParts.Status;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  System.UITypes,
  Vcl.Clipbrd,
  Vcl.Graphics,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service,
  Atlas.Vcl.Controls.BarCustomizer,
  Atlas.Vcl.Controls.Helpers,
  Atlas.Vcl.Controls.ListView.Rows,
  Atlas.Vcl.Controls.Menus,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.Cells,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.Texts;

{$R *.dfm}

const
  /// <summary>Breiten der Knöpfe bei 96 dpi: längster Text beider Sprachen plus Rand.</summary>
  cSwitchWidth = 95;
  cMergedWidth = 145;
  cSelectedWidth = 135;
  cRefreshWidth = 105;
  /// <summary>Breiten der Filterzeile bei 96 dpi.</summary>
  cBaseWidth = 150;
  cBaseGap = 4;
  cFilterWidth = 125;
  cSearchWidth = 200;
  /// <summary>Spaltenbreiten bei 96 dpi; die erste Spalte nimmt den Rest, mindestens cNameWidth.</summary>
  cNameWidth = 180;
  cStateWidth = 170;
  cCountWidth = 56;
  cCommitWidth = 110;
  cAuthorWidth = 80;
  cIssueWidth = 70;
  /// <summary>Spalte „Stand“.</summary>
  cStateColumn = 1;
  /// <summary>Lage der Zeilen: alTop und alBottom ordnen nach Top.</summary>
  cFiltersTop = 100;
  cStatusTop = 2000;
  cKeysTop = 3000;

type
  TBranchFrame = TAtlasBranchOverviewFrame;

/// <summary>Kurzform für den Text AId.</summary>
function T(AId: TAtlasBranchOverviewTextId): string;
begin
  Result := TAtlasBranchOverviewTexts.Text(AId);
end;

{ Aufbau }

/// <summary>Zeile, die bei schmalem Fenster umbricht und ihre Höhe anpasst.</summary>
function NewFlowRow(AFrame: TBranchFrame; ATop: Integer): TFlowPanel;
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
end;

/// <summary>Knopf AText mit AWidth96 logischen Pixeln in der Befehlszeile.</summary>
function NewButton(AFrame: TBranchFrame; AText: TAtlasBranchOverviewTextId; AWidth96: Integer;
  const AClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(AFrame);
  Result.AlignWithMargins := True;
  Result.Caption := T(AText);
  Result.Width := Result.ScaleValue(AWidth96);
  Result.OnClick := AClick;
  Result.Parent := AFrame.FParts.Commands;
end;

/// <summary>Auswahlliste mit AWidth96 logischen Pixeln in AParent.</summary>
function NewCombo(AFrame: TBranchFrame; AParent: TWinControl; AWidth96: Integer;
  const AChange: TNotifyEvent): TComboBox;
begin
  Result := TComboBox.Create(AFrame);
  Result.Style := csDropDownList;
  Result.Width := Result.ScaleValue(AWidth96);
  Result.OnChange := AChange;
  Result.Parent := AParent;
end;

/// <summary>Befehlszeile: Umschalten, beide Löschbefehle, Aktualisieren.</summary>
procedure BuildCommands(AFrame: TBranchFrame; AEvents: TBranchFrame.TEvents);
begin
  AFrame.FParts.Commands := NewFlowRow(AFrame, 0);
  AFrame.FParts.Switch := NewButton(AFrame, TAtlasBranchOverviewTextId.Switch, cSwitchWidth, AEvents.SwitchClick);
  AFrame.FParts.DeleteMerged := NewButton(AFrame, TAtlasBranchOverviewTextId.DeleteMerged, cMergedWidth,
    AEvents.MergedClick);
  AFrame.FParts.DeleteSelected := NewButton(AFrame, TAtlasBranchOverviewTextId.DeleteSelected, cSelectedWidth,
    AEvents.SelectedClick);
  AFrame.FParts.Refresh := NewButton(AFrame, TAtlasBranchOverviewTextId.Refresh, cRefreshWidth,
    AEvents.RefreshClick);
end;

/// <summary>Beschriftung und Auswahl der Basis in einem gemeinsamen Feld.</summary>
procedure BuildBase(AFrame: TBranchFrame; AEvents: TBranchFrame.TEvents);
var
  mPanel: TPanel;
begin
  mPanel := TPanel.Create(AFrame);
  mPanel.AlignWithMargins := True;
  mPanel.BevelOuter := bvNone;
  mPanel.ShowCaption := False;
  mPanel.Parent := AFrame.FParts.Filters;
  AFrame.FParts.BasePanel := mPanel;
  AFrame.FParts.BaseLabel := TLabel.Create(AFrame);
  AFrame.FParts.BaseLabel.Caption := T(TAtlasBranchOverviewTextId.BaseCaption);
  AFrame.FParts.BaseLabel.Layout := tlCenter;
  AFrame.FParts.BaseLabel.Parent := mPanel;
  AFrame.FParts.Base := NewCombo(AFrame, mPanel, cBaseWidth, AEvents.BaseChange);
  AFrame.FParts.Base.Hint := T(TAtlasBranchOverviewTextId.BaseHint);
  AFrame.FParts.Base.ShowHint := True;
  AFrame.FParts.BaseLabel.FocusControl := AFrame.FParts.Base;
  AFrame.FParts.Base.Left := AFrame.FParts.BaseLabel.Width + mPanel.ScaleValue(cBaseGap);
  mPanel.Height := AFrame.FParts.Base.Height;
  mPanel.Width := AFrame.FParts.Base.Left + AFrame.FParts.Base.Width;
  AFrame.FParts.BaseLabel.Top := (mPanel.Height - AFrame.FParts.BaseLabel.Height) div 2;
end;

/// <summary>Filterzeile: Basis, Anzeige, Suche.</summary>
procedure BuildFilters(AFrame: TBranchFrame; AEvents: TBranchFrame.TEvents);
begin
  AFrame.FParts.Filters := NewFlowRow(AFrame, cFiltersTop);
  BuildBase(AFrame, AEvents);
  AFrame.FParts.Filter := NewCombo(AFrame, AFrame.FParts.Filters, cFilterWidth, AEvents.FilterChange);
  AFrame.FParts.Filter.AlignWithMargins := True;
  AFrame.FParts.Search := TAtlasFilterBar.Create(AFrame);
  AFrame.FParts.Search.Parent := AFrame.FParts.Filters;
  AFrame.FParts.Search.FitToEdit;
  // Feste Breite statt alClient, damit das Feld in der Fließzeile umbrechen kann.
  AFrame.FParts.Search.Width := AFrame.FParts.Search.ScaleValue(cSearchWidth);
  AFrame.FParts.Search.Edit.TextHint := T(TAtlasBranchOverviewTextId.SearchHint);
  AFrame.FParts.Search.OnFilter := AEvents.FilterChange;
end;

/// <summary>Status- und Tastenzeile, von unten nach oben.</summary>
procedure BuildBottom(AFrame: TBranchFrame);
begin
  AFrame.FParts.Keys := TAtlasWrapLabel.Create(AFrame);
  AFrame.FParts.Keys.AutoSize := True;
  AFrame.FParts.Keys.AlignWithMargins := True;
  AFrame.FParts.Keys.Caption := T(TAtlasBranchOverviewTextId.Keys);
  AFrame.FParts.Keys.Top := cKeysTop;
  AFrame.FParts.Keys.Align := alBottom;
  AFrame.FParts.Keys.Parent := AFrame;
  TAtlasUiTheme.UseFontColor(AFrame.FParts.Keys, clGrayText);
  AFrame.FParts.Status := TAtlasStatusLabel.Create(AFrame);
  AFrame.FParts.Status.ShowFull := True;
  AFrame.FParts.Status.ShowAccelChar := False;
  AFrame.FParts.Status.Top := cStatusTop;
  AFrame.FParts.Status.Align := alBottom;
  AFrame.FParts.Status.Parent := AFrame;
end;

/// <summary>Kontextmenü; seine Kürzel gelten in der Liste vor denen der IDE.</summary>
procedure BuildMenu(AFrame: TBranchFrame; AEvents: TBranchFrame.TEvents);
var
  mMenu: TPopupMenu;
begin
  mMenu := TPopupMenu.Create(AFrame);
  AFrame.FParts.Menu := mMenu;
  AFrame.FParts.MenuSwitch := TAtlasMenus.Add(mMenu, T(TAtlasBranchOverviewTextId.MenuSwitch), AEvents.SwitchClick);
  AFrame.FParts.MenuSwitch.Default := True;
  AFrame.FParts.MenuDelete := TAtlasMenus.Add(mMenu, T(TAtlasBranchOverviewTextId.MenuDelete),
    AEvents.SelectedClick);
  AFrame.FParts.MenuDelete.ShortCut := ShortCut(VK_DELETE, []);
  AFrame.FParts.MenuMerged := TAtlasMenus.Add(mMenu, T(TAtlasBranchOverviewTextId.DeleteMerged),
    AEvents.MergedClick);
  AFrame.FParts.MenuMerged.ShortCut := ShortCut(Ord('G'), [ssCtrl]);
  AFrame.FParts.MenuCopy := TAtlasMenus.Add(mMenu, T(TAtlasBranchOverviewTextId.MenuCopy), AEvents.CopyClick);
  AFrame.FParts.MenuCopy.ShortCut := ShortCut(Ord('C'), [ssCtrl]);
  AFrame.FParts.MenuRefresh := TAtlasMenus.Add(mMenu, T(TAtlasBranchOverviewTextId.Refresh), AEvents.RefreshClick);
  AFrame.FParts.MenuRefresh.ShortCut := ShortCut(VK_F5, []);
  TAtlasMenus.Add(mMenu, T(TAtlasBranchOverviewTextId.MenuRestore), AEvents.RestoreClick);
end;

/// <summary>Liste mit ihren Spalten und dem Text, der sie vertritt.</summary>
procedure BuildList(AFrame: TBranchFrame; AEvents: TBranchFrame.TEvents);
var
  mList: TAtlasListView;
begin
  mList := TAtlasListView.Create(AFrame);
  AFrame.FParts.List := mList;
  mList.Align := alClient;
  mList.Parent := AFrame;
  mList.ViewStyle := vsReport;
  mList.ReadOnly := True;
  mList.RowSelect := True;
  mList.MultiSelect := True;
  mList.HideSelection := False;
  mList.ShowHint := True;
  mList.Sortable := True;
  mList.PopupMenu := AFrame.FParts.Menu;
  mList.AddColumn(T(TAtlasBranchOverviewTextId.ColumnBranch), cNameWidth);
  mList.AddColumn(T(TAtlasBranchOverviewTextId.ColumnState), cStateWidth);
  mList.AddColumn(T(TAtlasBranchOverviewTextId.ColumnAhead), cCountWidth, taRightJustify);
  mList.AddColumn(T(TAtlasBranchOverviewTextId.ColumnBehind), cCountWidth, taRightJustify);
  mList.AddColumn(T(TAtlasBranchOverviewTextId.ColumnCommit), cCommitWidth);
  mList.AddColumn(T(TAtlasBranchOverviewTextId.ColumnAuthor), cAuthorWidth);
  mList.AddColumn(T(TAtlasBranchOverviewTextId.ColumnIssue), cIssueWidth);
  mList.FillColumn(0, cNameWidth);
  mList.OnSelectItem := AEvents.ListSelect;
  mList.OnDblClick := AEvents.SwitchClick;
  mList.OnKeyDown := AEvents.ListKeyDown;
  mList.OnInfoTip := AEvents.ListInfoTip;
  mList.OnCustomDrawSubItem := AEvents.DrawCell;
  AFrame.FParts.Search.ListTarget := mList;
  AFrame.FParts.Empty := TAtlasEmptyNote.Create(AFrame);
  AFrame.FParts.Empty.Parent := AFrame;
  AFrame.FParts.Empty.List := mList;
end;

/// <summary>Leiste anpassen (#3546): jeder Knopf, die Filter und die beiden unteren Zeilen lassen sich ausblenden.
/// </summary>
procedure CustomizeBar(AFrame: TBranchFrame);
var
  mBars: TAtlasBarCustomizer;
begin
  mBars := TAtlasBarCustomizer.Create(AFrame, 'vcs.branches');
  mBars.AddControl('switch', AFrame.FParts.Switch);
  mBars.AddControl('deleteMerged', AFrame.FParts.DeleteMerged);
  mBars.AddControl('deleteSelected', AFrame.FParts.DeleteSelected);
  mBars.AddControl('refresh', AFrame.FParts.Refresh);
  mBars.EndGroup;
  mBars.Add('base', T(TAtlasBranchOverviewTextId.BaseCaption), [AFrame.FParts.BasePanel]);
  mBars.Add('filter', T(TAtlasBranchOverviewTextId.FilterCaption), [AFrame.FParts.Filter]);
  mBars.SetOnHide('filter',
    procedure
    begin
      if AFrame.FParts.Filter.HandleAllocated then
      begin
        AFrame.FParts.Filter.ItemIndex := 0;
      end;
    end);
  mBars.Add('search', TAtlasBarCustomizer.Text(TAtlasBarTextId.SearchField), [AFrame.FParts.Search]);
  mBars.SetOnHide('search',
    procedure
    begin
      AFrame.FParts.Search.Edit.Text := '';
    end);
  mBars.EndGroup;
  mBars.Add('status', TAtlasBarCustomizer.Text(TAtlasBarTextId.StatusLine), [AFrame.FParts.Status]);
  mBars.Add('keys', TAtlasBarCustomizer.Text(TAtlasBarTextId.KeyLine), [AFrame.FParts.Keys]);
  mBars.AddBars([AFrame.FParts.Commands, AFrame.FParts.Filters]);
  mBars.AttachMenu(AFrame.FParts.Status);
  mBars.AddToMenu(AFrame.FParts.Menu, -1);
  mBars.Load;
end;

{ Anzeige }

/// <summary>Hat AControl ein Fenster (oder bekommt eines), sodass seine Einträge bleiben?</summary>
function CanFill(AControl: TWinControl): Boolean;
begin
  Result := AControl.HandleAllocated or (GetParentForm(AControl) <> nil);
end;

/// <summary>Gewählte Anzeige; ohne Fenster alle. SVN kennt nur „Alle“ und „Nur gemergte“.</summary>
function FilterOf(AFrame: TBranchFrame): TAtlasBranchFilter;
begin
  Result := TAtlasBranchFilter.All;
  if AFrame.FParts.Filter.HandleAllocated and (AFrame.FParts.Filter.ItemIndex > 0) then
  begin
    Result := TAtlasBranchFilter(Integer(NativeInt(
      AFrame.FParts.Filter.Items.Objects[AFrame.FParts.Filter.ItemIndex])));
  end;
end;

/// <summary>Auswahl „Anzeige“ für die Art der Arbeitskopie füllen; die Wahl bleibt, wenn es sie noch gibt.</summary>
procedure FillFilter(AFrame: TBranchFrame);
const
  cTexts: array[TAtlasBranchFilter] of TAtlasBranchOverviewTextId = (TAtlasBranchOverviewTextId.FilterAll,
    TAtlasBranchOverviewTextId.FilterLocal, TAtlasBranchOverviewTextId.FilterRemote,
    TAtlasBranchOverviewTextId.FilterMerged);
var
  mBox: TComboBox;
  mFilter, mOld: TAtlasBranchFilter;
begin
  mBox := AFrame.FParts.Filter;
  if not CanFill(mBox) then
  begin
    Exit;
  end;
  mOld := FilterOf(AFrame);
  mBox.Items.BeginUpdate;
  try
    mBox.Items.Clear;
    for mFilter := Low(TAtlasBranchFilter) to High(TAtlasBranchFilter) do
    begin
      if (AFrame.FState.Data.Kind = TAtlasVcsKind.Svn) and
        (mFilter in [TAtlasBranchFilter.Local, TAtlasBranchFilter.Remote]) then
      begin
        Continue;
      end;
      mBox.Items.AddObject(T(cTexts[mFilter]), TObject(NativeInt(Ord(mFilter))));
    end;
  finally
    mBox.Items.EndUpdate;
  end;
  mBox.ItemIndex := Max(0, mBox.Items.IndexOf(T(cTexts[mOld])));
end;

/// <summary>Auswahl „Basis“ füllen und die gewählte zeigen.</summary>
procedure FillBase(AFrame: TBranchFrame);
var
  mBox: TComboBox;
  mName: string;
begin
  mBox := AFrame.FParts.Base;
  if (AFrame.FPlan = nil) or not CanFill(mBox) then
  begin
    Exit;
  end;
  mBox.Items.BeginUpdate;
  try
    mBox.Items.Clear;
    for mName in AFrame.FPlan.Bases(AFrame.FState.Data) do
    begin
      mBox.Items.Add(mName);
    end;
  finally
    mBox.Items.EndUpdate;
  end;
  mBox.ItemIndex := mBox.Items.IndexOf(AFrame.FState.Data.Base);
  mBox.Enabled := not AFrame.FState.Busy and (mBox.Items.Count > 1);
end;

/// <summary>Rollen der Branches neu bestimmen (neue Daten).</summary>
procedure ReadRoles(AFrame: TBranchFrame);
begin
  AFrame.FState.Roles := nil;
  if AFrame.FPlan <> nil then
  begin
    AFrame.FState.Roles := AFrame.FPlan.Roles(AFrame.FState.Data);
  end;
end;

/// <summary>Zellen des Branchs AIndex.</summary>
function CellsOf(AFrame: TBranchFrame; AIndex: Integer): TArray<string>;
begin
  Result := TAtlasBranchOverviewCells.Cells(AFrame.FState.Data, AIndex, AFrame.FState.Roles[AIndex],
    AFrame.FState.Pending);
end;

/// <summary>Zeile für den Branch AIndex anfügen.</summary>
procedure AddRow(AFrame: TBranchFrame; AIndex: Integer; ASelected: Boolean);
var
  mCells: TArray<string>;
  mColumn: Integer;
  mItem: TListItem;
begin
  mCells := CellsOf(AFrame, AIndex);
  mItem := AFrame.FParts.List.Items.Add;
  mItem.Caption := mCells[0];
  for mColumn := 1 to High(mCells) do
  begin
    mItem.SubItems.Add(mCells[mColumn]);
  end;
  mItem.Selected := ASelected;
end;

/// <summary>Knöpfe und Menü nach Auswahl und Zustand sperren.</summary>
procedure UpdateCommands(AFrame: TBranchFrame);
var
  mSelected: TArray<Integer>;
  mFree, mSwitch, mMerged, mDelete: Boolean;
begin
  mFree := (AFrame.FPlan <> nil) and not AFrame.FState.Busy;
  mSelected := AFrame.SelectedBranches;
  mSwitch := mFree and (Length(mSelected) = 1) and AFrame.FPlan.CanSwitch(AFrame.FState.Data, mSelected[0]);
  mMerged := mFree and (Length(AFrame.FPlan.Merged(AFrame.FState.Data)) > 0);
  mDelete := mFree and (Length(AFrame.FPlan.Selected(AFrame.FState.Data, mSelected)) > 0);
  AFrame.FParts.Switch.Enabled := mSwitch;
  AFrame.FParts.MenuSwitch.Enabled := mSwitch;
  AFrame.FParts.DeleteMerged.Enabled := mMerged;
  AFrame.FParts.MenuMerged.Enabled := mMerged;
  AFrame.FParts.DeleteSelected.Enabled := mDelete;
  AFrame.FParts.MenuDelete.Enabled := mDelete;
  AFrame.FParts.MenuCopy.Enabled := Length(mSelected) > 0;
  AFrame.FParts.Refresh.Enabled := not AFrame.FState.Busy;
  AFrame.FParts.MenuRefresh.Enabled := not AFrame.FState.Busy;
end;

/// <summary>Statuszeile: Zahlen der Branches, ohne Liste nur der Name des Projekts.</summary>
procedure UpdateStatus(AFrame: TBranchFrame);
begin
  if (AFrame.FPlan = nil) or (AFrame.FState.Notice <> '') then
  begin
    AFrame.FParts.Status.Caption := AFrame.FState.Name;
  end
  else
  begin
    AFrame.FParts.Status.Caption := TAtlasBranchOverviewCells.Status(AFrame.FState.Data, AFrame.FState.Name,
      AFrame.FPlan.Counts(AFrame.FState.Data), AFrame.FState.Pending);
  end;
end;

/// <summary>Liste nach Anzeige und Suche neu füllen; ASelected sind die Namen der gewählten Branches.</summary>
procedure FillList(AFrame: TBranchFrame; const ASelected: TArray<string>);
var
  mList: TAtlasListView;
  mIndex: Integer;
  mName: string;
  mNames: TStringList;
begin
  mList := AFrame.FParts.List;
  if (AFrame.FPlan = nil) or not CanFill(mList) then
  begin
    Exit;
  end;
  AFrame.FState.Rows := AFrame.FPlan.Shown(AFrame.FState.Data, FilterOf(AFrame),
    AFrame.FParts.Search.FilterText);
  mNames := TStringList.Create;
  AFrame.FState.Updating := True;
  mList.Items.BeginUpdate;
  try
    mNames.CaseSensitive := True;
    for mName in ASelected do
    begin
      mNames.Add(mName);
    end;
    mList.Items.Clear;
    for mIndex in AFrame.FState.Rows do
    begin
      AddRow(AFrame, mIndex, mNames.IndexOf(AFrame.FState.Data.Branches[mIndex].Name) >= 0);
    end;
    mList.Resort;
  finally
    mList.Items.EndUpdate;
    AFrame.FState.Updating := False;
    mNames.Free;
  end;
  mList.FitColumns;
  AFrame.FParts.Empty.Caption := AFrame.FState.Notice;
  if AFrame.FState.Notice = '' then
  begin
    AFrame.FParts.Empty.Caption := TAtlasBranchOverviewCells.EmptyText(AFrame.FState.Data);
  end;
  AFrame.FParts.Empty.ShowIf(Length(AFrame.FState.Rows) = 0);
  UpdateCommands(AFrame);
  UpdateStatus(AFrame);
end;

/// <summary>Zeigt die Liste schon genau die Branches AWanted?</summary>
function ShowsRows(AFrame: TBranchFrame; const AWanted: TArray<Integer>): Boolean;
var
  mRow: Integer;
begin
  Result := Length(AWanted) = Length(AFrame.FState.Rows);
  for mRow := 0 to High(AWanted) do
  begin
    Result := Result and (AWanted[mRow] = AFrame.FState.Rows[mRow]);
  end;
end;

/// <summary>Namen der gewählten Branches.</summary>
function SelectedNames(AFrame: TBranchFrame): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex in AFrame.SelectedBranches do
  begin
    Result := Result + [AFrame.FState.Data.Branches[mIndex].Name];
  end;
end;

/// <summary>Branch der Zeile AItem; -1 ohne.</summary>
function BranchOf(AFrame: TBranchFrame; AItem: TListItem): Integer;
var
  mRow: Integer;
begin
  Result := -1;
  mRow := TAtlasListRows.RowIndexOf(AItem);
  if (mRow >= 0) and (mRow <= High(AFrame.FState.Rows)) then
  begin
    Result := AFrame.FState.Rows[mRow];
  end;
end;

{ TAtlasBranchOverviewFrame.TEvents }

constructor TAtlasBranchOverviewFrame.TEvents.Create(AFrame: TAtlasBranchOverviewFrame);
begin
  inherited Create(AFrame);
  FFrame := AFrame;
end;

procedure TAtlasBranchOverviewFrame.TEvents.SwitchClick(Sender: TObject);
var
  mSelected: TArray<Integer>;
begin
  mSelected := FFrame.SelectedBranches;
  if FFrame.FParts.MenuSwitch.Enabled and (Length(mSelected) = 1) and Assigned(FFrame.FHandlers.Switch) then
  begin
    FFrame.FHandlers.Switch(mSelected[0]);
  end;
end;

procedure TAtlasBranchOverviewFrame.TEvents.MergedClick(Sender: TObject);
begin
  if FFrame.FParts.MenuMerged.Enabled and Assigned(FFrame.FHandlers.Delete) then
  begin
    FFrame.FHandlers.Delete(FFrame.FPlan.Merged(FFrame.FState.Data));
  end;
end;

procedure TAtlasBranchOverviewFrame.TEvents.SelectedClick(Sender: TObject);
begin
  if FFrame.FParts.MenuDelete.Enabled and Assigned(FFrame.FHandlers.Delete) then
  begin
    FFrame.FHandlers.Delete(FFrame.FPlan.Selected(FFrame.FState.Data, FFrame.SelectedBranches));
  end;
end;

procedure TAtlasBranchOverviewFrame.TEvents.RefreshClick(Sender: TObject);
begin
  TAtlasControls.Call(FFrame.FHandlers.Refresh);
end;

procedure TAtlasBranchOverviewFrame.TEvents.CopyClick(Sender: TObject);
begin
  if Length(FFrame.SelectedBranches) > 0 then
  begin
    Clipboard.AsText := string.Join(sLineBreak, SelectedNames(FFrame));
  end;
end;

procedure TAtlasBranchOverviewFrame.TEvents.RestoreClick(Sender: TObject);
begin
  if Assigned(FFrame.FHandlers.OpenRestoreList) then
  begin
    FFrame.FHandlers.OpenRestoreList();
  end;
end;

procedure TAtlasBranchOverviewFrame.TEvents.BaseChange(Sender: TObject);
begin
  if (FFrame.FParts.Base.ItemIndex >= 0) and Assigned(FFrame.FHandlers.BaseChanged) then
  begin
    FFrame.FHandlers.BaseChanged(FFrame.FParts.Base.Items[FFrame.FParts.Base.ItemIndex]);
  end;
end;

procedure TAtlasBranchOverviewFrame.TEvents.FilterChange(Sender: TObject);
begin
  FillList(FFrame, SelectedNames(FFrame));
end;

procedure TAtlasBranchOverviewFrame.TEvents.ListSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if not FFrame.FState.Updating then
  begin
    UpdateCommands(FFrame);
  end;
end;

procedure TAtlasBranchOverviewFrame.TEvents.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  TAtlasControls.ReturnKey(Key,
    procedure
    begin
      SwitchClick(Sender);
    end);
end;

procedure TAtlasBranchOverviewFrame.TEvents.ListInfoTip(Sender: TObject; Item: TListItem; var InfoTip: string);
var
  mBranch: Integer;
  mReason: string;
begin
  mBranch := BranchOf(FFrame, Item);
  if (mBranch < 0) or (FFrame.FPlan = nil) then
  begin
    Exit;
  end;
  InfoTip := string.Join(' · ', CellsOf(FFrame, mBranch), 0, cStateColumn + 1);
  if FFrame.FState.Data.IssueOf(mBranch).Title <> '' then
  begin
    InfoTip := InfoTip + sLineBreak + FFrame.FState.Data.IssueOf(mBranch).Key + ' ' +
      FFrame.FState.Data.IssueOf(mBranch).Title;
  end;
  mReason := TAtlasBranchOverviewCells.BlockText(FFrame.FPlan.Block(FFrame.FState.Data, mBranch));
  if mReason <> '' then
  begin
    InfoTip := InfoTip + sLineBreak + mReason;
  end;
end;

procedure TAtlasBranchOverviewFrame.TEvents.DrawCell(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
  State: TCustomDrawState; var DefaultDraw: Boolean);
var
  mBranch: Integer;
begin
  DefaultDraw := True;
  TAtlasUiTheme.RowColors(Sender.Canvas, Sender, Item.Selected, False);
  mBranch := BranchOf(FFrame, Item);
  if (SubItem <> cStateColumn) or Item.Selected or (mBranch < 0) or (FFrame.FPlan = nil) or
    (FFrame.FState.Roles[mBranch] <> TAtlasBranchRole.Branch) then
  begin
    Exit;
  end;
  if FFrame.FState.Data.Branches[mBranch].State = TAtlasVcsBranchMergeState.Contained then
  begin
    Sender.Canvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Ok);
  end
  else if FFrame.FState.Data.Branches[mBranch].State = TAtlasVcsBranchMergeState.Equivalent then
  begin
    Sender.Canvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Warn);
  end;
end;

{ TAtlasBranchOverviewFrame }

constructor TAtlasBranchOverviewFrame.Create(AOwner: TComponent);
var
  mEvents: TEvents;
begin
  inherited Create(AOwner);
  // Der Name aus der DFM stört, wenn mehrere Frames denselben Besitzer haben.
  Name := '';
  mEvents := TEvents.Create(Self);
  // Reihenfolge der Anlage = Tabulatorreihenfolge.
  BuildCommands(Self, mEvents);
  BuildFilters(Self, mEvents);
  BuildBottom(Self);
  BuildMenu(Self, mEvents);
  BuildList(Self, mEvents);
  CustomizeBar(Self);
  UpdateCommands(Self);
end;

procedure TAtlasBranchOverviewFrame.CreateWnd;
begin
  inherited CreateWnd;
  FillFilter(Self);
  FillBase(Self);
  FillList(Self, SelectedNames(Self));
end;

procedure TAtlasBranchOverviewFrame.Bind(const APlan: IAtlasBranchOverviewPlan;
  const AHandlers: TAtlasBranchOverviewHandlers);
begin
  FPlan := APlan;
  FHandlers := AHandlers;
  ReadRoles(Self);
  FillFilter(Self);
  FillBase(Self);
  FillList(Self, nil);
end;

procedure TAtlasBranchOverviewFrame.Unbind;
begin
  FHandlers := Default(TAtlasBranchOverviewHandlers);
end;

procedure TAtlasBranchOverviewFrame.ShowNotice(const AName, ANotice: string);
begin
  FState.Name := AName;
  FState.Notice := ANotice;
  FState.Pending := False;
  FState.Data.Branches := nil;
  FState.Data.Issues := nil;
  ReadRoles(Self);
  FillBase(Self);
  FillList(Self, nil);
end;

procedure TAtlasBranchOverviewFrame.SetData(const AData: TAtlasBranchOverviewData; const AName: string;
  APending: Boolean);
var
  mSelected: TArray<string>;
begin
  mSelected := SelectedNames(Self);
  FState.Data := AData;
  // Eigene Kopie: Der Ablauf schreibt seine Daten weiter.
  FState.Data.Branches := Copy(AData.Branches);
  ReadRoles(Self);
  FState.Name := AName;
  FState.Notice := '';
  FState.Pending := APending;
  FillFilter(Self);
  FillBase(Self);
  FillList(Self, mSelected);
end;

procedure TAtlasBranchOverviewFrame.SetBranch(AIndex: Integer; const ABranch: TAtlasVcsBranchStatus;
  APending: Boolean);
var
  mRow, mColumn: Integer;
  mCells: TArray<string>;
begin
  if (FPlan = nil) or (AIndex < 0) or (AIndex > High(FState.Data.Branches)) then
  begin
    Exit;
  end;
  FState.Data.Branches[AIndex] := ABranch;
  FState.Pending := APending;
  if (FilterOf(Self) = TAtlasBranchFilter.Merged) and
    not ShowsRows(Self, FPlan.Shown(FState.Data, TAtlasBranchFilter.Merged, FParts.Search.FilterText)) then
  begin
    // Der gemessene Branch gehört jetzt dazu. Sonst bleibt die Liste stehen, samt Lage und Fokus.
    FillList(Self, SelectedNames(Self));
    Exit;
  end;
  mCells := CellsOf(Self, AIndex);
  for mRow := 0 to High(FState.Rows) do
  begin
    if (FState.Rows[mRow] = AIndex) and FParts.List.HandleAllocated then
    begin
      for mColumn := 1 to High(mCells) do
      begin
        TAtlasListRows.SetRowCell(FParts.List, mRow, mColumn, mCells[mColumn]);
      end;
    end;
  end;
  UpdateCommands(Self);
  UpdateStatus(Self);
end;

procedure TAtlasBranchOverviewFrame.SetIssues(const AIssues: TArray<TAtlasIssueWorkInfo>);
begin
  FState.Data.Issues := AIssues;
  FillList(Self, SelectedNames(Self));
end;

procedure TAtlasBranchOverviewFrame.SetBusy(ABusy: Boolean);
begin
  FState.Busy := ABusy;
  FillBase(Self);
  UpdateCommands(Self);
end;

function TAtlasBranchOverviewFrame.SelectedBranches: TArray<Integer>;
var
  mItem: TListItem;
begin
  Result := nil;
  if not FParts.List.HandleAllocated then
  begin
    Exit;
  end;
  mItem := FParts.List.Selected;
  while mItem <> nil do
  begin
    if BranchOf(Self, mItem) >= 0 then
    begin
      Result := Result + [BranchOf(Self, mItem)];
    end;
    mItem := FParts.List.GetNextItem(mItem, sdAll, [isSelected]);
  end;
end;

procedure TAtlasBranchOverviewFrame.FocusList;
begin
  if TAtlasControls.CanFocusNow(FParts.List) then
  begin
    FParts.List.SetFocus;
  end;
end;

end.
