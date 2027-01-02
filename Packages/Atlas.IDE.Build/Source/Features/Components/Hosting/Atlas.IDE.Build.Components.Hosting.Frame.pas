/// <summary>Inhalt des Fensters „Atlas Components“ (VCL, im Code gebaut): Befehle, Filter, Liste mit Gruppen, Details
/// und Statuszeile (#3618).</summary>
/// <remarks>Von oben nach unten: die Befehlszeile (Stückliste speichern …, CSV exportieren …, Angaben ergänzen …,
/// Aktualisieren), die Filterzeile (Herkunft, nur fehlende Angaben) mit der Suche, die Liste mit Gruppen (Embarcadero,
/// Bibliotheken, Projektgruppe, Laufzeitdateien), der Detailbereich der gewählten Zeile, die Statuszeile und die
/// Tastenzeile. Der Detailbereich gibt bei wenig Platz zuerst nach (nie unter 60, die Liste nie unter 100 logische
/// Pixel); darunter scrollt sein Inhalt. Der Frame zeigt, was die IDE-Schicht mit SetData liefert; Filter und Suche
/// wendet er selbst an (Logic). Die Befehle gehen als Ereignisse an die IDE-Schicht
/// (Atlas.IDE.Build.Components.Hosting.Service). Tasten in der Liste: Enter öffnet den Ordner, F2 ergänzt die Angaben,
/// Strg+S speichert die Stückliste, Strg+E exportiert die gezeigten Zeilen als CSV (#3886), F5 aktualisiert. Strg+S
/// und Strg+E stehen im Kontextmenü der Liste: Dessen Kürzel prüft die VCL vor denen des Fensters, sonst nähme die IDE
/// Strg+S als „Datei speichern“. Nach dem Export steht ein Hinweis (ShowNotice) hinter der Statuszeile, bis neue Daten
/// oder ein anderer Zustand kommen.</remarks>
unit Atlas.IDE.Build.Components.Hosting.Frame;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Menus,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.FilterBar,
  Atlas.Vcl.Controls.StatusLine,
  Atlas.Vcl.Controls.EmptyNote,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.IDE.Build.Components.Contract;

type
  TAtlasComponentsFrame = class(TFrame)
  private type
    TParts = record
      Commands: TFlowPanel;
      Save: TButton;
      ExportCsv: TButton;
      Complete: TButton;
      Refresh: TButton;
      Filters: TFlowPanel;
      Origin: TComboBox;
      OnlyMissing: TCheckBox;
      Search: TAtlasFilterBar;
      List: TAtlasListView;
      Empty: TAtlasEmptyNote;
      Details: TScrollBox;
      DetailsText: TAtlasWrapLabel;
      Status: TAtlasStatusLabel;
      Keys: TAtlasWrapLabel;
      Menu: TPopupMenu;
      SaveItem: TMenuItem;
      ExportItem: TMenuItem;
    end;
    TEvents = record
      Refresh: TNotifyEvent;
      Save: TNotifyEvent;
      Complete: TNotifyEvent;
      OpenFolder: TNotifyEvent;
      ExportCsv: TNotifyEvent;
    end;
    /// <summary>Stand des Frames: Stückliste, gezeigte Zeilen (Indizes in die Stückliste), Zustand, ob die Spalten
    /// stehen, der Hinweis hinter der Statuszeile (Ergebnis des CSV-Exports; '' ohne) und die Rechenschritte.</summary>
    TData = record
      Components: TAtlasComponentsSet;
      Shown: TArray<Integer>;
      State: TAtlasComponentsState;
      ColumnsBuilt: Boolean;
      Notice: string;
      /// <summary>Name der Komponente, die vor dem Laden ausgewählt war; '' ohne. Die leere Liste während des
      /// Ladens kennt ihn nicht mehr.</summary>
      Keep: string;
      Logic: IAtlasComponentsLogic;
    end;
  private
    FParts: TParts;
    FEvents: TEvents;
    FData: TData;
    /// <summary>Hat die Liste ein Handle (bei Bedarf angelegt)?</summary>
    function ListReady: Boolean;
    /// <summary>Filter aus Herkunft, „nur fehlende Angaben“ und Suchtext.</summary>
    function CurrentFilter: TAtlasComponentFilter;
    /// <summary>Füllt die Liste nach Filter neu, sobald die Daten bereit sind.</summary>
    procedure Fill;
    /// <summary>Aktualisiert Details, Statuszeile und Schaltflächen nach Zustand und Auswahl.</summary>
    procedure UpdateDisplay;
    /// <summary>Filter oder Suche geändert: füllt die Liste neu.</summary>
    procedure FilterChanged(Sender: TObject);
    /// <summary>Auswahl geändert: aktualisiert die Anzeige.</summary>
    procedure ListSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    /// <summary>Tasten der Liste: Eingabe öffnet den Ordner, F2 ergänzt die Angaben, F5 liest neu. Strg+S und
    /// Strg+E gehören dem Kontextmenü.</summary>
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Doppelklick öffnet den Ordner der gewählten Zeile.</summary>
    procedure ListDoubleClick(Sender: TObject);
    /// <summary>Knopf oder Menüeintrag eines Befehls (Tag: cCommand…) meldet das Ereignis dazu.</summary>
    procedure CommandClick(Sender: TObject);
  protected
    procedure CreateWnd; override;
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Stand des Fensters ohne Daten (kein Projekt, wird gelesen, Fehler) mit dem Hinweis AMessage.</summary>
    procedure ShowState(AState: TAtlasComponentsState; const AMessage: string);
    /// <summary>Neue Stückliste zeigen; die Auswahl bleibt bei der Komponente gleichen Namens.</summary>
    procedure SetData(const ASet: TAtlasComponentsSet);
    /// <summary>Gewählte Komponente; False ohne Auswahl.</summary>
    function SelectedRow(out ARow: TAtlasComponentRow): Boolean;
    /// <summary>Zeilen, die Filter und Suche gerade zeigen, in der Reihenfolge der Liste (für den CSV-Export).
    /// </summary>
    function ShownRows: TAtlasComponentRows;
    /// <summary>Hinweis hinter der Statuszeile, bis neue Daten oder ein anderer Zustand kommen.</summary>
    procedure ShowNotice(const AText: string);
    /// <summary>Filter und Zähler der Liste; setzt der Dienst vor SetData, ohne bleibt die Liste leer.</summary>
    property Logic: IAtlasComponentsLogic read FData.Logic write FData.Logic;
    /// <summary>Suchfeld der Filterzeile.</summary>
    property Search: TAtlasFilterBar read FParts.Search;
    /// <summary>Liste der Komponenten.</summary>
    property List: TAtlasListView read FParts.List;
    /// <summary>Text des Detailbereichs.</summary>
    property DetailsText: TAtlasWrapLabel read FParts.DetailsText;
    /// <summary>Statuszeile.</summary>
    property Status: TAtlasStatusLabel read FParts.Status;
    /// <summary>Schalter „nur fehlende Angaben“.</summary>
    property MissingBox: TCheckBox read FParts.OnlyMissing;
    /// <summary>Schaltfläche „Stückliste speichern …“.</summary>
    property SaveButton: TButton read FParts.Save;
    /// <summary>Schaltfläche „CSV exportieren …“.</summary>
    property ExportButton: TButton read FParts.ExportCsv;
    /// <summary>Schaltfläche „Angaben ergänzen …“.</summary>
    property CompleteButton: TButton read FParts.Complete;
    /// <summary>Schaltfläche „Aktualisieren“.</summary>
    property RefreshButton: TButton read FParts.Refresh;
    /// <summary>Zustand der Daten (leer, wird ermittelt, bereit, Fehler).</summary>
    property State: TAtlasComponentsState read FData.State;
    /// <summary>Liest die Stückliste neu.</summary>
    property OnRefresh: TNotifyEvent read FEvents.Refresh write FEvents.Refresh;
    /// <summary>Speichert die Stückliste.</summary>
    property OnSave: TNotifyEvent read FEvents.Save write FEvents.Save;
    /// <summary>Ergänzt die Angaben der gewählten Zeile.</summary>
    property OnComplete: TNotifyEvent read FEvents.Complete write FEvents.Complete;
    /// <summary>Öffnet den Ordner der gewählten Zeile.</summary>
    property OnOpenFolder: TNotifyEvent read FEvents.OpenFolder write FEvents.OpenFolder;
    /// <summary>Exportiert die gezeigten Zeilen als CSV.</summary>
    property OnExportCsv: TNotifyEvent read FEvents.ExportCsv write FEvents.ExportCsv;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  Vcl.Graphics,
  Atlas.Plugin.Style.Scaling,
  Atlas.Vcl.Theme.Service,
  Atlas.Vcl.Controls.Menus,
  Atlas.IDE.Build.Components.Hosting.View,
  Atlas.IDE.Build.Components.Hosting.Format,
  Atlas.IDE.Build.Components.Hosting.Texts;

{$R *.dfm}

type
  /// <summary>Zugriff auf das geschützte AutoSize von TControl (Knöpfe und Kontrollkästchen zeigen es nicht).</summary>
  TAutoSizeAccess = class(TControl);

const
  // Logische Pixel bei 96 dpi.
  cOriginWidth = 160;
  cNameWidth = 220;
  cVersionWidth = 90;
  cLicenseWidth = 140;
  cSupplierWidth = 140;
  cUsedByWidth = 70;
  cNoOrigin = 0;
  cBaseDpi = 96;
  // Reihenfolge der alTop- und alBottom-Elemente (Top ordnet; bei alBottom ist größer weiter unten).
  cFiltersTop = 100;
  cSearchTop = 200;
  cDetailsTop = 1000;
  cStatusTop = 2000;
  cKeysTop = 3000;
  cColumnSupplier = 3;
  cSeparator = ' · ';
  // Befehle der Knöpfe und Menüeinträge (Tag).
  cCommandRefresh = 1;
  cCommandSave = 2;
  cCommandExport = 3;
  cCommandComplete = 4;

{ Aufbau }

function Scaled(AFrame: TAtlasComponentsFrame; AValue: Integer): Integer;
begin
  Result := TAtlasScaling.ToDevice(AValue, AFrame.CurrentPPI);
end;

/// <summary>Knopf des Befehls ACommand in AParent, so breit wie sein Text; ein Klick ruft AOnClick.</summary>
function AddButton(AParent: TWinControl; const ACaption: string; ACommand: Integer;
  AOnClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(AParent.Owner);
  TAutoSizeAccess(Result).AutoSize := True;
  Result.Caption := ACaption;
  Result.Tag := ACommand;
  Result.OnClick := AOnClick;
  Result.Parent := AParent;
end;

/// <summary>Fließzeile mit Rand, die ihre Höhe der Zeilenzahl anpasst; ATop ordnet die Reihenfolge von oben.
/// </summary>
function AddFlowRow(AFrame: TAtlasComponentsFrame; ATop: Integer): TFlowPanel;
begin
  Result := TFlowPanel.Create(AFrame);
  // Top vor Align und Parent: alTop ordnet nach Top.
  Result.Top := ATop;
  Result.Align := alTop;
  Result.Parent := AFrame;
  Result.BevelOuter := bvNone;
  Result.ShowCaption := False;
  Result.ParentBackground := True;
  Result.AutoWrap := True;
  TAutoSizeAccess(Result).AutoSize := True;
end;

/// <summary>Befehlszeile, Filterzeile und Suche (von oben nach unten).</summary>
procedure BuildTop(AFrame: TAtlasComponentsFrame);
begin
  AFrame.FParts.Commands := AddFlowRow(AFrame, 0);
  AFrame.FParts.Save := AddButton(AFrame.FParts.Commands,
    TAtlasComponentsStrings.Text(TAtlasComponentsTextId.SaveSbom), cCommandSave, AFrame.CommandClick);
  AFrame.FParts.ExportCsv := AddButton(AFrame.FParts.Commands,
    TAtlasComponentsStrings.Text(TAtlasComponentsTextId.ExportCsv), cCommandExport, AFrame.CommandClick);
  AFrame.FParts.Complete := AddButton(AFrame.FParts.Commands,
    TAtlasComponentsStrings.Text(TAtlasComponentsTextId.Complete), cCommandComplete, AFrame.CommandClick);
  AFrame.FParts.Refresh := AddButton(AFrame.FParts.Commands,
    TAtlasComponentsStrings.Text(TAtlasComponentsTextId.Refresh), cCommandRefresh, AFrame.CommandClick);
  AFrame.FParts.Filters := AddFlowRow(AFrame, cFiltersTop);
  AFrame.FParts.Origin := TComboBox.Create(AFrame);
  AFrame.FParts.Origin.Style := csDropDownList;
  AFrame.FParts.Origin.Width := Scaled(AFrame, cOriginWidth);
  AFrame.FParts.Origin.OnChange := AFrame.FilterChanged;
  AFrame.FParts.Origin.Parent := AFrame.FParts.Filters;
  AFrame.FParts.OnlyMissing := TCheckBox.Create(AFrame);
  TAutoSizeAccess(AFrame.FParts.OnlyMissing).AutoSize := True;
  AFrame.FParts.OnlyMissing.Caption := TAtlasComponentsStrings.Text(TAtlasComponentsTextId.OnlyMissing);
  AFrame.FParts.OnlyMissing.OnClick := AFrame.FilterChanged;
  AFrame.FParts.OnlyMissing.Parent := AFrame.FParts.Filters;
  AFrame.FParts.Search := TAtlasFilterBar.Create(AFrame);
  AFrame.FParts.Search.Top := cSearchTop;
  AFrame.FParts.Search.Align := alTop;
  AFrame.FParts.Search.Parent := AFrame;
  AFrame.FParts.Search.Edit.TextHint := TAtlasComponentsStrings.Text(TAtlasComponentsTextId.SearchHint);
  AFrame.FParts.Search.OnFilter := AFrame.FilterChanged;
  AFrame.FParts.Search.FitToEdit;
end;

procedure BuildBottom(AFrame: TAtlasComponentsFrame);
begin
  // Von unten nach oben: Tastenzeile, Statuszeile, Detailbereich; alBottom ordnet nach Top (größer = weiter unten).
  AFrame.FParts.Keys := TAtlasWrapLabel.Create(AFrame);
  AFrame.FParts.Keys.AutoSize := True;
  AFrame.FParts.Keys.AlignWithMargins := True;
  AFrame.FParts.Keys.Caption := TAtlasComponentsStrings.Text(TAtlasComponentsTextId.Keys);
  AFrame.FParts.Keys.Top := cKeysTop;
  AFrame.FParts.Keys.Align := alBottom;
  AFrame.FParts.Keys.Parent := AFrame;
  TAtlasUiTheme.UseFontColor(AFrame.FParts.Keys, clGrayText);
  AFrame.FParts.Status := TAtlasStatusLabel.Create(AFrame);
  AFrame.FParts.Status.ShowFull := True;
  AFrame.FParts.Status.Top := cStatusTop;
  AFrame.FParts.Status.Align := alBottom;
  AFrame.FParts.Status.Parent := AFrame;
  AFrame.FParts.Details := TScrollBox.Create(AFrame);
  AFrame.FParts.Details.BorderStyle := bsNone;
  AFrame.FParts.Details.Height := Scaled(AFrame, TAtlasComponentsView.cDetailsHeight);
  AFrame.FParts.Details.Top := cDetailsTop;
  AFrame.FParts.Details.Align := alBottom;
  AFrame.FParts.Details.Parent := AFrame;
  AFrame.FParts.DetailsText := TAtlasWrapLabel.Create(AFrame);
  AFrame.FParts.DetailsText.AutoSize := True;
  AFrame.FParts.DetailsText.AlignWithMargins := True;
  AFrame.FParts.DetailsText.Align := alTop;
  AFrame.FParts.DetailsText.Parent := AFrame.FParts.Details;
end;

procedure BuildList(AFrame: TAtlasComponentsFrame);
begin
  // Kontextmenü der Liste: Stückliste speichern und CSV-Export (#3886) mit ihren Tastenkürzeln. Beide nur hier,
  // nicht in ListKeyDown: Dort kämen sie nie an, die VCL nimmt sie vorher für dieses Menü.
  AFrame.FParts.Menu := TPopupMenu.Create(AFrame);
  AFrame.FParts.SaveItem := TAtlasMenus.Add(AFrame.FParts.Menu,
    TAtlasComponentsStrings.Text(TAtlasComponentsTextId.SaveSbom), cCommandSave, AFrame.CommandClick);
  AFrame.FParts.SaveItem.ShortCut := ShortCut(Ord('S'), [ssCtrl]);
  AFrame.FParts.ExportItem := TAtlasMenus.Add(AFrame.FParts.Menu,
    TAtlasComponentsStrings.Text(TAtlasComponentsTextId.ExportCsv), cCommandExport, AFrame.CommandClick);
  AFrame.FParts.ExportItem.ShortCut := ShortCut(Ord('E'), [ssCtrl]);
  AFrame.FParts.List := TAtlasListView.Create(AFrame);
  AFrame.FParts.List.Sortable := True;
  AFrame.FParts.List.PopupMenu := AFrame.FParts.Menu;
  AFrame.FParts.List.ReadOnly := True;
  AFrame.FParts.List.RowSelect := True;
  AFrame.FParts.List.HideSelection := False;
  AFrame.FParts.List.Align := alClient;
  AFrame.FParts.List.Parent := AFrame;
  AFrame.FParts.List.OnSelectItem := AFrame.ListSelectItem;
  AFrame.FParts.List.OnKeyDown := AFrame.ListKeyDown;
  AFrame.FParts.List.OnDblClick := AFrame.ListDoubleClick;
  AFrame.FParts.Empty := TAtlasEmptyNote.Create(AFrame);
  AFrame.FParts.Empty.Parent := AFrame;
  AFrame.FParts.Empty.List := AFrame.FParts.List;
end;

constructor TAtlasComponentsFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  // Der Name aus der DFM stört, wenn mehrere Frames denselben Besitzer haben.
  Name := '';
  FData.State := TAtlasComponentsState.Empty;
  // Reihenfolge der Anlage = Tabulatorreihenfolge.
  BuildTop(Self);
  BuildBottom(Self);
  BuildList(Self);
  ShowState(TAtlasComponentsState.Empty, TAtlasComponentsStrings.Text(TAtlasComponentsTextId.Empty));
end;

function TAtlasComponentsFrame.ListReady: Boolean;
begin
  if not FParts.List.HandleAllocated and HandleAllocated then
  begin
    FParts.List.HandleNeeded;
  end;
  Result := FParts.List.HandleAllocated;
end;

procedure BuildColumns(AFrame: TAtlasComponentsFrame);
begin
  if AFrame.FData.ColumnsBuilt or not AFrame.ListReady then
  begin
    Exit;
  end;
  AFrame.FData.ColumnsBuilt := True;
  AFrame.FParts.List.Columns.BeginUpdate;
  try
    AFrame.FParts.List.Columns.Clear;
    AFrame.FParts.List.AddColumn(TAtlasComponentsStrings.Text(TAtlasComponentsTextId.ColName), cNameWidth);
    AFrame.FParts.List.AddColumn(TAtlasComponentsStrings.Text(TAtlasComponentsTextId.ColVersion),
      cVersionWidth);
    AFrame.FParts.List.AddColumn(TAtlasComponentsStrings.Text(TAtlasComponentsTextId.ColLicense), cLicenseWidth);
    AFrame.FParts.List.AddColumn(TAtlasComponentsStrings.Text(TAtlasComponentsTextId.ColSupplier),
      cSupplierWidth);
    AFrame.FParts.List.AddColumn(TAtlasComponentsStrings.Text(TAtlasComponentsTextId.ColUsedBy), cUsedByWidth);
  finally
    AFrame.FParts.List.Columns.EndUpdate;
  end;
  AFrame.FParts.List.FillColumn(cColumnSupplier, cSupplierWidth);
  AFrame.FParts.List.GroupView := True;
end;

procedure TAtlasComponentsFrame.CreateWnd;
var
  mOrigin: TAtlasComponentOrigin;
begin
  inherited CreateWnd;
  // Auswahlliste und Liste brauchen ein Fenster.
  if FParts.Origin.Items.Count = 0 then
  begin
    FParts.Origin.Items.BeginUpdate;
    try
      FParts.Origin.Items.Add(TAtlasComponentsStrings.Text(TAtlasComponentsTextId.OriginAll));
      for mOrigin := Low(TAtlasComponentOrigin) to High(TAtlasComponentOrigin) do
      begin
        FParts.Origin.Items.Add(TAtlasComponentsFormat.OriginCaption(mOrigin));
      end;
    finally
      FParts.Origin.Items.EndUpdate;
    end;
    FParts.Origin.ItemIndex := cNoOrigin;
  end;
  BuildColumns(Self);
  Fill;
end;

procedure TAtlasComponentsFrame.Resize;
var
  mAvailable: Integer;
begin
  inherited Resize;
  if FParts.Details = nil then
  begin
    Exit;
  end;
  // Platz für Liste und Detailbereich: was Befehls-, Filter-, Such-, Status- und Tastenzeile übrig lassen.
  mAvailable := ClientHeight - FParts.Commands.Height - FParts.Filters.Height - FParts.Search.Height -
    FParts.Status.Height - FParts.Keys.Height;
  FParts.Details.Height := Scaled(Self, TAtlasComponentsView.DetailsHeight(
    MulDiv(mAvailable, cBaseDpi, Max(CurrentPPI, 1))));
end;

{ Zustand }

function TAtlasComponentsFrame.CurrentFilter: TAtlasComponentFilter;
begin
  Result := Default(TAtlasComponentFilter);
  Result.HasOrigin := FParts.Origin.ItemIndex > cNoOrigin;
  if Result.HasOrigin then
  begin
    Result.Origin := TAtlasComponentOrigin(FParts.Origin.ItemIndex - 1);
  end;
  Result.OnlyMissing := FParts.OnlyMissing.Checked;
  Result.Search := FParts.Search.FilterText;
end;

procedure TAtlasComponentsFrame.Fill;
var
  mOrigin: TAtlasComponentOrigin;
  mGroup: TListGroup;
  mItem: TListItem;
  mIndex: Integer;
  mRow: TAtlasComponentRow;
begin
  if (FData.Logic = nil) or (FData.State <> TAtlasComponentsState.Ready) or not ListReady then
  begin
    Exit;
  end;
  BuildColumns(Self);
  FData.Shown := FData.Logic.Shown(FData.Components.Rows, CurrentFilter);
  FParts.List.Items.BeginUpdate;
  try
    FParts.List.Items.Clear;
    FParts.List.Groups.Clear;
    for mOrigin := Low(TAtlasComponentOrigin) to High(TAtlasComponentOrigin) do
    begin
      if FData.Logic.CountIn(FData.Components.Rows, FData.Shown, mOrigin) > 0 then
      begin
        mGroup := FParts.List.Groups.Add;
        mGroup.GroupID := Ord(mOrigin);
        mGroup.Header := TAtlasComponentsFormat.GroupHeader(mOrigin,
          FData.Logic.CountIn(FData.Components.Rows, FData.Shown, mOrigin));
      end;
    end;
    for mIndex in FData.Shown do
    begin
      mRow := FData.Components.Rows[mIndex];
      mItem := FParts.List.Items.Add;
      mItem.Caption := TAtlasComponentsFormat.NameCell(mRow);
      mItem.GroupID := Ord(mRow.Origin);
      mItem.SubItems.Add(TAtlasComponentsFormat.VersionCell(mRow));
      mItem.SubItems.Add(TAtlasComponentsFormat.LicenseCell(mRow));
      mItem.SubItems.Add(mRow.Supplier);
      mItem.SubItems.Add(TAtlasComponentsFormat.UsedByCell(mRow));
    end;
  finally
    FParts.List.Items.EndUpdate;
    FParts.List.Resort;
  end;
  FParts.Empty.Caption := TAtlasComponentsStrings.Text(TAtlasComponentsTextId.NoMatch);
  FParts.Empty.ShowIf(Length(FData.Shown) = 0);
  UpdateDisplay;
end;

procedure TAtlasComponentsFrame.UpdateDisplay;
var
  mRow: TAtlasComponentRow;
  mReady, mSelected: Boolean;
begin
  mReady := FData.State = TAtlasComponentsState.Ready;
  mSelected := SelectedRow(mRow);
  // Statuszeile und Detailbereich der gewählten Zeile.
  FParts.Status.Caption := '';
  if mReady then
  begin
    FParts.Status.Caption := TAtlasComponentsFormat.Status(FData.Components, Length(FData.Shown));
  end;
  if FData.Notice <> '' then
  begin
    FParts.Status.Caption := FParts.Status.Caption + cSeparator + FData.Notice;
  end;
  FParts.DetailsText.Caption := TAtlasComponentsStrings.Text(TAtlasComponentsTextId.DetailsNone);
  if mSelected then
  begin
    FParts.DetailsText.Caption := TAtlasComponentsFormat.Details(mRow);
  end;
  // Befehle.
  FParts.Save.Enabled := mReady and (Length(FData.Components.Rows) > 0);
  FParts.SaveItem.Enabled := FParts.Save.Enabled;
  FParts.ExportCsv.Enabled := mReady and (Length(FData.Shown) > 0);
  FParts.ExportItem.Enabled := FParts.ExportCsv.Enabled;
  FParts.Complete.Enabled := mReady and mSelected and mRow.CanComplete;
  FParts.Refresh.Enabled := FData.State <> TAtlasComponentsState.Loading;
end;

procedure TAtlasComponentsFrame.ShowState(AState: TAtlasComponentsState; const AMessage: string);
var
  mRow: TAtlasComponentRow;
begin
  if (FData.State = TAtlasComponentsState.Ready) and SelectedRow(mRow) then
  begin
    FData.Keep := mRow.Name;
  end;
  FData.State := AState;
  FData.Notice := '';
  if AState = TAtlasComponentsState.Ready then
  begin
    Fill;
    Exit;
  end;
  FData.Components := Default(TAtlasComponentsSet);
  FData.Shown := nil;
  if FData.ColumnsBuilt then
  begin
    FParts.List.Items.Clear;
    FParts.List.Groups.Clear;
  end;
  FParts.Empty.Caption := AMessage;
  FParts.Empty.ShowIf(True);
  UpdateDisplay;
end;

procedure TAtlasComponentsFrame.SetData(const ASet: TAtlasComponentsSet);
var
  mRow: TAtlasComponentRow;
  mKeep: string;
  mIndex: Integer;
begin
  mKeep := FData.Keep;
  FData.Keep := '';
  if SelectedRow(mRow) then
  begin
    mKeep := mRow.Name;
  end;
  FData.Components := ASet;
  FData.State := TAtlasComponentsState.Ready;
  FData.Notice := '';
  Fill;
  if (mKeep <> '') and ListReady then
  begin
    for mIndex := 0 to FParts.List.Items.Count - 1 do
    begin
      if SameText(FData.Components.Rows[FData.Shown[mIndex]].Name, mKeep) then
      begin
        FParts.List.SelectDataRow(mIndex);
        Break;
      end;
    end;
  end;
end;

function TAtlasComponentsFrame.SelectedRow(out ARow: TAtlasComponentRow): Boolean;
begin
  ARow := Default(TAtlasComponentRow);
  Result := (FParts.List <> nil) and (FParts.List.Selected <> nil) and
    (FParts.List.SelectedRow < Length(FData.Shown));
  if Result then
  begin
    ARow := FData.Components.Rows[FData.Shown[FParts.List.SelectedRow]];
  end;
end;

/// <summary>Gezeigte Zeilen in der Reihenfolge der Liste, auch nach dem Sortieren per Spaltenkopf (#3886).
/// </summary>
function TAtlasComponentsFrame.ShownRows: TAtlasComponentRows;
var
  mIndex, mRow, mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FData.Shown));
  mCount := 0;
  if (FParts.List <> nil) and (FParts.List.Items.Count = Length(FData.Shown)) then
  begin
    for mIndex := 0 to FParts.List.Items.Count - 1 do
    begin
      mRow := FParts.List.RowOf(FParts.List.Items[mIndex]);
      if (mRow >= 0) and (mRow <= High(FData.Shown)) then
      begin
        Result[mCount] := FData.Components.Rows[FData.Shown[mRow]];
        Inc(mCount);
      end;
    end;
    SetLength(Result, mCount);
    Exit;
  end;
  for mIndex := 0 to High(FData.Shown) do
  begin
    Result[mIndex] := FData.Components.Rows[FData.Shown[mIndex]];
  end;
end;

procedure TAtlasComponentsFrame.ShowNotice(const AText: string);
begin
  FData.Notice := AText;
  UpdateDisplay;
end;

{ Ereignisse }

procedure TAtlasComponentsFrame.FilterChanged(Sender: TObject);
begin
  Fill;
end;

procedure TAtlasComponentsFrame.ListSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  UpdateDisplay;
end;

procedure TAtlasComponentsFrame.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  mHandled: Boolean;
begin
  mHandled := True;
  if (Key = VK_RETURN) and Assigned(FEvents.OpenFolder) then
  begin
    FEvents.OpenFolder(Self);
  end
  else if (Key = VK_F2) and Assigned(FEvents.Complete) then
  begin
    FEvents.Complete(Self);
  end
  else if (Key = VK_F5) and Assigned(FEvents.Refresh) then
  begin
    FEvents.Refresh(Self);
  end
  else
  begin
    mHandled := False;
  end;
  if mHandled then
  begin
    Key := 0;
  end;
end;

procedure TAtlasComponentsFrame.ListDoubleClick(Sender: TObject);
begin
  if Assigned(FEvents.OpenFolder) then
  begin
    FEvents.OpenFolder(Self);
  end;
end;

procedure TAtlasComponentsFrame.CommandClick(Sender: TObject);
var
  mEvent: TNotifyEvent;
begin
  mEvent := nil;
  case (Sender as TComponent).Tag of
    cCommandRefresh:
      mEvent := FEvents.Refresh;
    cCommandSave:
      mEvent := FEvents.Save;
    cCommandComplete:
      mEvent := FEvents.Complete;
    cCommandExport:
      // Auch Taste und Kontextmenü nur, solange es gezeigte Zeilen gibt.
      if FParts.ExportCsv.Enabled then
      begin
        mEvent := FEvents.ExportCsv;
      end;
  else
    // Ohne Befehl: nichts zu melden.
  end;
  if Assigned(mEvent) then
  begin
    mEvent(Self);
  end;
end;

end.
