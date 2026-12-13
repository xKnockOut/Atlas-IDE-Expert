unit Atlas.IDE.Build.Components.Hosting.Frame;

// Inhalt des Fensters „Atlas Components“ (#3618), im Code gebaut. Von oben nach unten: die Befehlszeile (Stückliste
// speichern …, Angaben ergänzen …, Aktualisieren), die Filterzeile (Herkunft, nur fehlende Angaben) mit der Suche, die
// Liste mit Gruppen (Embarcadero, Bibliotheken, Projektgruppe, Laufzeitdateien), der Detailbereich der gewählten
// Zeile, die Statuszeile und die Tastenzeile. Der Detailbereich gibt bei wenig Platz zuerst nach (nie unter 60, die
// Liste nie unter 100 logische Pixel); darunter scrollt sein Inhalt.
// Der Frame zeigt, was die IDE-Schicht mit SetData liefert; Filter und Suche wendet er selbst an (View). Die Befehle
// gehen als Ereignisse an die IDE-Schicht (Atlas.IDE.Build.Components.Hosting.Service).
// Tasten in der Liste: Enter öffnet den Ordner, F2 ergänzt die Angaben, Strg+S speichert die Stückliste, F5
// aktualisiert.

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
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
    end;
    TEvents = record
      Refresh: TNotifyEvent;
      Save: TNotifyEvent;
      Complete: TNotifyEvent;
      OpenFolder: TNotifyEvent;
    end;
  private
    FParts: TParts;
    FEvents: TEvents;
    FSet: TAtlasComponentsSet;
    FShown: TArray<Integer>;
    FState: TAtlasComponentsState;
    FColumnsBuilt: Boolean;
    function ListReady: Boolean;
    function CurrentFilter: TAtlasComponentFilter;
    procedure Fill;
    procedure UpdateDisplay;
    procedure FilterChanged(Sender: TObject);
    procedure ListSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ListDoubleClick(Sender: TObject);
    procedure RefreshClick(Sender: TObject);
    procedure SaveClick(Sender: TObject);
    procedure CompleteClick(Sender: TObject);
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
    /// <summary>Zeilen, die Filter und Suche gerade zeigen (Indizes in die Stückliste).</summary>
    property Search: TAtlasFilterBar read FParts.Search;
    property List: TAtlasListView read FParts.List;
    property DetailsText: TAtlasWrapLabel read FParts.DetailsText;
    property Status: TAtlasStatusLabel read FParts.Status;
    property MissingBox: TCheckBox read FParts.OnlyMissing;
    property SaveButton: TButton read FParts.Save;
    property CompleteButton: TButton read FParts.Complete;
    property RefreshButton: TButton read FParts.Refresh;
    property State: TAtlasComponentsState read FState;
    property OnRefresh: TNotifyEvent read FEvents.Refresh write FEvents.Refresh;
    property OnSave: TNotifyEvent read FEvents.Save write FEvents.Save;
    property OnComplete: TNotifyEvent read FEvents.Complete write FEvents.Complete;
    property OnOpenFolder: TNotifyEvent read FEvents.OpenFolder write FEvents.OpenFolder;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  Vcl.Graphics,
  Atlas.Plugin.Style.Scaling,
  Atlas.Vcl.Theme.Service,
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

{ Aufbau }

function Scaled(AFrame: TAtlasComponentsFrame; AValue: Integer): Integer;
begin
  Result := TAtlasScaling.ToDevice(AValue, AFrame.CurrentPPI);
end;

/// <summary>Knopf in AParent, so breit wie sein Text.</summary>
function AddButton(AFrame: TAtlasComponentsFrame; AParent: TWinControl; const ACaption: string;
  AClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(AFrame);
  TAutoSizeAccess(Result).AutoSize := True;
  Result.Caption := ACaption;
  Result.OnClick := AClick;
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
  AFrame.FParts.Save := AddButton(AFrame, AFrame.FParts.Commands,
    TAtlasComponentsStrings.Text(TAtlasComponentsTextId.SaveSbom), AFrame.SaveClick);
  AFrame.FParts.Complete := AddButton(AFrame, AFrame.FParts.Commands,
    TAtlasComponentsStrings.Text(TAtlasComponentsTextId.Complete), AFrame.CompleteClick);
  AFrame.FParts.Refresh := AddButton(AFrame, AFrame.FParts.Commands,
    TAtlasComponentsStrings.Text(TAtlasComponentsTextId.Refresh), AFrame.RefreshClick);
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
  AFrame.FParts.List := TAtlasListView.Create(AFrame);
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
  FState := TAtlasComponentsState.Empty;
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
  if AFrame.FColumnsBuilt or not AFrame.ListReady then
  begin
    Exit;
  end;
  AFrame.FColumnsBuilt := True;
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
  if (FState <> TAtlasComponentsState.Ready) or not ListReady then
  begin
    Exit;
  end;
  BuildColumns(Self);
  FShown := TAtlasComponentsView.Shown(FSet.Rows, CurrentFilter);
  FParts.List.Items.BeginUpdate;
  try
    FParts.List.Items.Clear;
    FParts.List.Groups.Clear;
    for mOrigin := Low(TAtlasComponentOrigin) to High(TAtlasComponentOrigin) do
    begin
      if TAtlasComponentsView.CountIn(FSet.Rows, FShown, mOrigin) > 0 then
      begin
        mGroup := FParts.List.Groups.Add;
        mGroup.GroupID := Ord(mOrigin);
        mGroup.Header := TAtlasComponentsFormat.GroupHeader(mOrigin,
          TAtlasComponentsView.CountIn(FSet.Rows, FShown, mOrigin));
      end;
    end;
    for mIndex in FShown do
    begin
      mRow := FSet.Rows[mIndex];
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
  end;
  FParts.Empty.Caption := TAtlasComponentsStrings.Text(TAtlasComponentsTextId.NoMatch);
  FParts.Empty.ShowIf(Length(FShown) = 0);
  UpdateDisplay;
end;

procedure TAtlasComponentsFrame.UpdateDisplay;
var
  mRow: TAtlasComponentRow;
  mReady, mSelected: Boolean;
begin
  mReady := FState = TAtlasComponentsState.Ready;
  mSelected := SelectedRow(mRow);
  // Statuszeile und Detailbereich der gewählten Zeile.
  FParts.Status.Caption := '';
  if mReady then
  begin
    FParts.Status.Caption := TAtlasComponentsFormat.Status(FSet, Length(FShown));
  end;
  FParts.DetailsText.Caption := TAtlasComponentsStrings.Text(TAtlasComponentsTextId.DetailsNone);
  if mSelected then
  begin
    FParts.DetailsText.Caption := TAtlasComponentsFormat.Details(mRow);
  end;
  // Befehle.
  FParts.Save.Enabled := mReady and (Length(FSet.Rows) > 0);
  FParts.Complete.Enabled := mReady and mSelected and TAtlasComponentsView.CanComplete(mRow);
  FParts.Refresh.Enabled := FState <> TAtlasComponentsState.Loading;
end;

procedure TAtlasComponentsFrame.ShowState(AState: TAtlasComponentsState; const AMessage: string);
begin
  FState := AState;
  if AState = TAtlasComponentsState.Ready then
  begin
    Fill;
    Exit;
  end;
  FSet := Default(TAtlasComponentsSet);
  FShown := nil;
  if FColumnsBuilt then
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
  mKeep := '';
  if SelectedRow(mRow) then
  begin
    mKeep := mRow.Name;
  end;
  FSet := ASet;
  FState := TAtlasComponentsState.Ready;
  Fill;
  if (mKeep <> '') and ListReady then
  begin
    for mIndex := 0 to FParts.List.Items.Count - 1 do
    begin
      if SameText(FSet.Rows[FShown[mIndex]].Name, mKeep) then
      begin
        FParts.List.Selected := FParts.List.Items[mIndex];
        FParts.List.ItemFocused := FParts.List.Items[mIndex];
        Break;
      end;
    end;
  end;
end;

function TAtlasComponentsFrame.SelectedRow(out ARow: TAtlasComponentRow): Boolean;
begin
  ARow := Default(TAtlasComponentRow);
  Result := (FParts.List <> nil) and (FParts.List.Selected <> nil) and
    (FParts.List.Selected.Index < Length(FShown));
  if Result then
  begin
    ARow := FSet.Rows[FShown[FParts.List.Selected.Index]];
  end;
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
  else if (Key = Ord('S')) and (ssCtrl in Shift) and Assigned(FEvents.Save) then
  begin
    FEvents.Save(Self);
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

procedure TAtlasComponentsFrame.RefreshClick(Sender: TObject);
begin
  if Assigned(FEvents.Refresh) then
  begin
    FEvents.Refresh(Self);
  end;
end;

procedure TAtlasComponentsFrame.SaveClick(Sender: TObject);
begin
  if Assigned(FEvents.Save) then
  begin
    FEvents.Save(Self);
  end;
end;

procedure TAtlasComponentsFrame.CompleteClick(Sender: TObject);
begin
  if Assigned(FEvents.Complete) then
  begin
    FEvents.Complete(Self);
  end;
end;

end.
