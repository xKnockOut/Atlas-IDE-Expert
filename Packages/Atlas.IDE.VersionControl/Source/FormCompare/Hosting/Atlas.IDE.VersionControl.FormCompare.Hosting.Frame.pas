/// <summary>Inhalt des Fensters „Atlas-Formularvergleich“: Basis wählen, Änderungen je Komponente, Suche und
/// Einzelheiten.</summary>
/// <remarks>
/// Inhalt des Fensters „Atlas-Formularvergleich“ (#2583), von oben nach unten: Überschrift mit Datei und beiden Seiten,
/// Befehle (Textvergleich, Aktualisieren), Filterzeile (Basis, Branch bzw. Revision, Suche), Hinweis zu geerbten
/// Komponenten, Liste (Komponente, Änderung, vorher, nachher), Einzelheiten mit den ganzen Werten, Statuszeile und
/// Tastenzeile.
/// - Positionen einer Komponente stehen in einer Zeile; Enter oder Doppelklick klappt sie auf. Auf jeder anderen Zeile
///   zeigt Enter die Komponente im Designer (OnShowComponent).
/// - Die Basis wirkt sofort: „Letzter Stand“ und ein gewählter Branch vergleichen neu, Name oder Revision mit Enter.
/// - Leer, beim Laden und bei Fehlern steht der Grund anstelle der Liste.
/// Regeln und Texte der Zeilen liegen in Atlas.IDE.VersionControl.FormCompare.Hosting.View. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.VersionControl.FormCompare.Hosting.Frame;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Atlas.Vcl.Controls.EmptyNote,
  Atlas.Vcl.Controls.FilterBar,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.StatusLine,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.IDE.VersionControl.FormCompare.Contract;

type
  /// <summary>Die Zeile AChange im Designer zeigen.</summary>
  TAtlasFormChangeEvent = procedure(Sender: TObject; const AChange: TAtlasFormChange) of object;

  TAtlasFormCompareFrame = class(TFrame)
  private type
    TParts = record
      Heading: TAtlasStatusLabel;
      Commands: TFlowPanel;
      TextCompare: TButton;
      Refresh: TButton;
      Filters: TFlowPanel;
      Base: TComboBox;
      BaseName: TComboBox;
      Search: TAtlasFilterBar;
      Note: TAtlasWrapLabel;
      List: TAtlasListView;
      Empty: TAtlasEmptyNote;
      Details: TMemo;
      Status: TAtlasStatusLabel;
      Keys: TAtlasWrapLabel;
    end;
    TEvents = record
      Refresh: TNotifyEvent;
      TextCompare: TNotifyEvent;
      BranchesWanted: TNotifyEvent;
      ShowComponent: TAtlasFormChangeEvent;
    end;
    /// <summary>Stand des Frames: Änderungen, gezeigte Zeilen, aufgeklappte Komponenten, Branches der Auswahl und der
    /// Hinweis hinter der Statuszeile ('' ohne).</summary>
    TData = record
      Changes: TAtlasFormChanges;
      Rows: TAtlasFormCompareRows;
      Expanded: TArray<string>;
      Branches: TArray<string>;
      State: TAtlasFormCompareState;
      ColumnsBuilt: Boolean;
      Notice: string;
    end;
  private
    FParts: TParts;
    FEvents: TEvents;
    FData: TData;
    /// <summary>Hat die Liste ein Fenster (bei Bedarf angelegt)?</summary>
    function ListReady: Boolean;
    /// <summary>Gewählte Art der Basis; vor dem Füllen der letzte Stand.</summary>
    function BaseKind: TAtlasVcsBaseKind;
    /// <summary>Zeilen nach Suche und aufgeklappten Komponenten neu bilden und zeigen; die Auswahl bleibt.</summary>
    procedure Fill;
    /// <summary>Einzelheiten, Statuszeile und Knöpfe nach Zustand und Auswahl.</summary>
    procedure UpdateDisplay;
    /// <summary>Gewählte Zeile aufklappen bzw. im Designer zeigen.</summary>
    procedure RunSelected;
    procedure BaseChanged(Sender: TObject);
    procedure BaseNameSelected(Sender: TObject);
    procedure BaseNameKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure SearchChanged(Sender: TObject);
    procedure ListSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ListDoubleClick(Sender: TObject);
    /// <summary>Knopf eines Befehls (Tag: cCommand…) meldet das Ereignis dazu.</summary>
    procedure CommandClick(Sender: TObject);
  protected
    procedure CreateWnd; override;
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Gewählte Basis; False, solange Branch oder Revision fehlt.</summary>
    function SelectedBase(out ABase: TAtlasVcsBase): Boolean;
    /// <summary>Zustand ohne Ergebnis mit dem Grund AMessage; AFormFile für die Überschrift ('' ohne Formular).
    /// </summary>
    procedure ShowState(AState: TAtlasFormCompareState; const AFormFile, AMessage: string);
    /// <summary>Ergebnis des Vergleichs; Auswahl und aufgeklappte Komponenten bleiben.</summary>
    procedure SetChanges(const AChanges: TAtlasFormChanges);
    /// <summary>Branches für die Auswahl der Basis.</summary>
    procedure SetBranches(const ABranches: TArray<string>);
    /// <summary>Hinweis hinter der Statuszeile bis zum nächsten Ergebnis.</summary>
    procedure ShowNotice(const AText: string);
    /// <summary>Überschrift mit Datei und Basis.</summary>
    property Heading: TAtlasStatusLabel read FParts.Heading;
    /// <summary>Auswahl der Basis (letzter Stand, Branch, Revision).</summary>
    property BaseBox: TComboBox read FParts.Base;
    /// <summary>Branch oder Revision; nur bei diesen Arten sichtbar.</summary>
    property NameBox: TComboBox read FParts.BaseName;
    /// <summary>Suchfeld der Filterzeile.</summary>
    property Search: TAtlasFilterBar read FParts.Search;
    /// <summary>Hinweis zu geerbten Komponenten.</summary>
    property Note: TAtlasWrapLabel read FParts.Note;
    /// <summary>Liste der Änderungen.</summary>
    property List: TAtlasListView read FParts.List;
    /// <summary>Text anstelle der leeren Liste.</summary>
    property Empty: TAtlasEmptyNote read FParts.Empty;
    /// <summary>Ganze Werte der gewählten Zeile.</summary>
    property Details: TMemo read FParts.Details;
    /// <summary>Statuszeile.</summary>
    property Status: TAtlasStatusLabel read FParts.Status;
    /// <summary>Schaltfläche „Textvergleich …“.</summary>
    property TextCompareButton: TButton read FParts.TextCompare;
    /// <summary>Schaltfläche „Aktualisieren“.</summary>
    property RefreshButton: TButton read FParts.Refresh;
    /// <summary>Vergleicht neu mit der gewählten Basis.</summary>
    property OnRefresh: TNotifyEvent read FEvents.Refresh write FEvents.Refresh;
    /// <summary>Zeigt beide Fassungen als Text.</summary>
    property OnTextCompare: TNotifyEvent read FEvents.TextCompare write FEvents.TextCompare;
    /// <summary>Die Auswahl „Branch“ braucht ihre Liste.</summary>
    property OnBranchesWanted: TNotifyEvent read FEvents.BranchesWanted write FEvents.BranchesWanted;
    /// <summary>Zeigt die Komponente der gewählten Zeile im Designer.</summary>
    property OnShowComponent: TAtlasFormChangeEvent read FEvents.ShowComponent write FEvents.ShowComponent;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Math,
  Vcl.Graphics,
  Atlas.Plugin.Style.Scaling,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.VersionControl.FormCompare.Hosting.View,
  Atlas.IDE.VersionControl.FormCompare.Hosting.Texts;

{$R *.dfm}

type
  /// <summary>Zugriff auf das geschützte AutoSize von TControl (Knöpfe zeigen es nicht).</summary>
  TAutoSizeAccess = class(TControl);

const
  // Logische Pixel bei 96 dpi.
  cBaseWidth = 170;
  cNameWidth = 190;
  cComponentWidth = 150;
  cChangeWidth = 130;
  cValueWidth = 140;
  cNewMinWidth = 100;
  cBaseDpi = 96;
  // Reihenfolge der alTop- und alBottom-Elemente (Top ordnet; bei alBottom ist größer weiter unten).
  cCommandsTop = 100;
  cFiltersTop = 200;
  cSearchTop = 300;
  cNoteTop = 400;
  cDetailsTop = 1000;
  cStatusTop = 2000;
  cKeysTop = 3000;
  cColumnNew = 3;
  cSeparator = ' · ';
  // Befehle der Knöpfe (Tag).
  cCommandRefresh = 1;
  cCommandTextCompare = 2;
  /// <summary>Arten der Basis in der Reihenfolge der Auswahlliste.</summary>
  cBaseKinds: array[0..2] of TAtlasVcsBaseKind = (TAtlasVcsBaseKind.WorkingCopy, TAtlasVcsBaseKind.Branch,
    TAtlasVcsBaseKind.Revision);
  cBaseTexts: array[0..2] of TAtlasFormCompareTextId = (TAtlasFormCompareTextId.BaseWorkingCopy,
    TAtlasFormCompareTextId.BaseBranch, TAtlasFormCompareTextId.BaseRevision);

{ Aufbau }

function UiText(AId: TAtlasFormCompareTextId): string;
begin
  Result := TAtlasFormCompareTexts.Text(AId);
end;

function Scaled(AFrame: TAtlasFormCompareFrame; AValue: Integer): Integer;
begin
  Result := TAtlasScaling.ToDevice(AValue, AFrame.CurrentPPI);
end;

/// <summary>Knopf des Befehls ACommand in der Befehlszeile, so breit wie sein Text.</summary>
function AddButton(AFrame: TAtlasFormCompareFrame; ACaption: TAtlasFormCompareTextId; ACommand: Integer): TButton;
begin
  Result := TButton.Create(AFrame);
  TAutoSizeAccess(Result).AutoSize := True;
  Result.Caption := UiText(ACaption);
  Result.Tag := ACommand;
  Result.OnClick := AFrame.CommandClick;
  Result.Parent := AFrame.FParts.Commands;
end;

/// <summary>Fließzeile, die umbricht und ihre Höhe der Zeilenzahl anpasst; ATop ordnet die Reihenfolge von oben.
/// </summary>
function AddFlowRow(AFrame: TAtlasFormCompareFrame; ATop: Integer): TFlowPanel;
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

/// <summary>Mehrzeiliger grauer Text an der Kante AAlign; ATop ordnet.</summary>
function AddWrapText(AFrame: TAtlasFormCompareFrame; AText: TAtlasFormCompareTextId; AAlign: TAlign;
  ATop: Integer): TAtlasWrapLabel;
begin
  Result := TAtlasWrapLabel.Create(AFrame);
  Result.AutoSize := True;
  Result.AlignWithMargins := True;
  Result.Caption := UiText(AText);
  Result.Top := ATop;
  Result.Align := AAlign;
  Result.Parent := AFrame;
  TAtlasUiTheme.UseFontColor(Result, clGrayText);
end;

/// <summary>Überschrift, Befehle, Basis und Suche von oben nach unten.</summary>
procedure BuildTop(AFrame: TAtlasFormCompareFrame);
begin
  AFrame.FParts.Heading := TAtlasStatusLabel.Create(AFrame);
  AFrame.FParts.Heading.ShowFull := True;
  AFrame.FParts.Heading.Top := 0;
  AFrame.FParts.Heading.Align := alTop;
  AFrame.FParts.Heading.Parent := AFrame;
  AFrame.FParts.Commands := AddFlowRow(AFrame, cCommandsTop);
  AFrame.FParts.TextCompare := AddButton(AFrame, TAtlasFormCompareTextId.TextCompare, cCommandTextCompare);
  AFrame.FParts.Refresh := AddButton(AFrame, TAtlasFormCompareTextId.Refresh, cCommandRefresh);
  AFrame.FParts.Filters := AddFlowRow(AFrame, cFiltersTop);
  AFrame.FParts.Base := TComboBox.Create(AFrame);
  AFrame.FParts.Base.Style := csDropDownList;
  AFrame.FParts.Base.Width := Scaled(AFrame, cBaseWidth);
  AFrame.FParts.Base.OnChange := AFrame.BaseChanged;
  AFrame.FParts.Base.Parent := AFrame.FParts.Filters;
  AFrame.FParts.BaseName := TComboBox.Create(AFrame);
  AFrame.FParts.BaseName.Style := csDropDown;
  AFrame.FParts.BaseName.Width := Scaled(AFrame, cNameWidth);
  AFrame.FParts.BaseName.TextHint := UiText(TAtlasFormCompareTextId.NameHint);
  AFrame.FParts.BaseName.Visible := False;
  AFrame.FParts.BaseName.OnSelect := AFrame.BaseNameSelected;
  AFrame.FParts.BaseName.OnKeyDown := AFrame.BaseNameKeyDown;
  AFrame.FParts.BaseName.Parent := AFrame.FParts.Filters;
  AFrame.FParts.Search := TAtlasFilterBar.Create(AFrame);
  AFrame.FParts.Search.Top := cSearchTop;
  AFrame.FParts.Search.Align := alTop;
  AFrame.FParts.Search.Parent := AFrame;
  AFrame.FParts.Search.Edit.TextHint := UiText(TAtlasFormCompareTextId.SearchHint);
  AFrame.FParts.Search.OnFilter := AFrame.SearchChanged;
  AFrame.FParts.Search.FitToEdit;
  AFrame.FParts.Note := AddWrapText(AFrame, TAtlasFormCompareTextId.InheritedNote, alTop, cNoteTop);
  AFrame.FParts.Note.Visible := False;
end;

/// <summary>Von unten nach oben: Tastenzeile, Statuszeile, Einzelheiten.</summary>
procedure BuildBottom(AFrame: TAtlasFormCompareFrame);
begin
  AFrame.FParts.Keys := AddWrapText(AFrame, TAtlasFormCompareTextId.Keys, alBottom, cKeysTop);
  AFrame.FParts.Status := TAtlasStatusLabel.Create(AFrame);
  AFrame.FParts.Status.ShowFull := True;
  AFrame.FParts.Status.Top := cStatusTop;
  AFrame.FParts.Status.Align := alBottom;
  AFrame.FParts.Status.Parent := AFrame;
  AFrame.FParts.Details := TMemo.Create(AFrame);
  AFrame.FParts.Details.ReadOnly := True;
  AFrame.FParts.Details.WordWrap := False;
  AFrame.FParts.Details.ScrollBars := ssBoth;
  AFrame.FParts.Details.Height := Scaled(AFrame, TAtlasFormCompareView.DetailsHeight(MaxInt));
  AFrame.FParts.Details.Top := cDetailsTop;
  AFrame.FParts.Details.Align := alBottom;
  AFrame.FParts.Details.Parent := AFrame;
end;

procedure BuildList(AFrame: TAtlasFormCompareFrame);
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
  AFrame.FParts.Search.ListTarget := AFrame.FParts.List;
end;

constructor TAtlasFormCompareFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  // Der Name aus der DFM stört, wenn mehrere Frames denselben Besitzer haben.
  Name := '';
  // Reihenfolge der Anlage = Tabulatorreihenfolge.
  BuildTop(Self);
  BuildList(Self);
  BuildBottom(Self);
  ShowState(TAtlasFormCompareState.Empty, '', UiText(TAtlasFormCompareTextId.NoForm));
end;

function TAtlasFormCompareFrame.ListReady: Boolean;
begin
  if not FParts.List.HandleAllocated and HandleAllocated then
  begin
    FParts.List.HandleNeeded;
  end;
  Result := FParts.List.HandleAllocated;
end;

procedure BuildColumns(AFrame: TAtlasFormCompareFrame);
begin
  if AFrame.FData.ColumnsBuilt or not AFrame.ListReady then
  begin
    Exit;
  end;
  AFrame.FData.ColumnsBuilt := True;
  AFrame.FParts.List.Columns.BeginUpdate;
  try
    AFrame.FParts.List.AddColumn(UiText(TAtlasFormCompareTextId.ColComponent), cComponentWidth);
    AFrame.FParts.List.AddColumn(UiText(TAtlasFormCompareTextId.ColChange), cChangeWidth);
    AFrame.FParts.List.AddColumn(UiText(TAtlasFormCompareTextId.ColOld), cValueWidth);
    AFrame.FParts.List.AddColumn(UiText(TAtlasFormCompareTextId.ColNew), cValueWidth);
  finally
    AFrame.FParts.List.Columns.EndUpdate;
  end;
  AFrame.FParts.List.FillColumn(cColumnNew, cNewMinWidth);
end;

/// <summary>Auswahlliste der Branches; ein eingegebener Name bleibt stehen.</summary>
procedure FillBranches(AFrame: TAtlasFormCompareFrame);
var
  mText: string;
begin
  if not AFrame.FParts.BaseName.HandleAllocated then
  begin
    Exit;
  end;
  mText := AFrame.FParts.BaseName.Text;
  AFrame.FParts.BaseName.Items.BeginUpdate;
  try
    AFrame.FParts.BaseName.Items.Clear;
    if AFrame.BaseKind = TAtlasVcsBaseKind.Branch then
    begin
      AFrame.FParts.BaseName.Items.AddStrings(AFrame.FData.Branches);
    end;
  finally
    AFrame.FParts.BaseName.Items.EndUpdate;
  end;
  AFrame.FParts.BaseName.Text := mText;
end;

procedure TAtlasFormCompareFrame.CreateWnd;
var
  mText: TAtlasFormCompareTextId;
begin
  inherited CreateWnd;
  // Auswahllisten und Liste brauchen ein Fenster.
  if FParts.Base.Items.Count = 0 then
  begin
    for mText in cBaseTexts do
    begin
      FParts.Base.Items.Add(UiText(mText));
    end;
    FParts.Base.ItemIndex := 0;
  end;
  FillBranches(Self);
  BuildColumns(Self);
  Fill;
end;

procedure TAtlasFormCompareFrame.Resize;
var
  mUsed: Integer;
begin
  inherited Resize;
  if (FParts.Details = nil) or not HandleAllocated then
  begin
    Exit;
  end;
  // Was Kopf, Filter, Status und Tasten übrig lassen, teilen sich Liste und Einzelheiten.
  mUsed := FParts.Heading.Height + FParts.Commands.Height + FParts.Filters.Height + FParts.Search.Height +
    FParts.Status.Height + FParts.Keys.Height;
  FParts.Details.Height := Scaled(Self,
    TAtlasFormCompareView.DetailsHeight(MulDiv(ClientHeight - mUsed, cBaseDpi, Max(CurrentPPI, 1))));
end;

{ Zustand }

function TAtlasFormCompareFrame.BaseKind: TAtlasVcsBaseKind;
begin
  Result := TAtlasVcsBaseKind.WorkingCopy;
  // ItemIndex fragt das Fenster.
  if FParts.Base.HandleAllocated then
  begin
    Result := cBaseKinds[EnsureRange(FParts.Base.ItemIndex, 0, High(cBaseKinds))];
  end;
end;

function TAtlasFormCompareFrame.SelectedBase(out ABase: TAtlasVcsBase): Boolean;
begin
  Result := TAtlasFormCompareView.BaseOf(BaseKind, FParts.BaseName.Text, ABase);
end;

procedure TAtlasFormCompareFrame.Fill;
var
  mRow: TAtlasFormCompareRow;
  mItem: TListItem;
  mCells: TArray<string>;
  mKeep: TAtlasFormCompareRow;
  mSelected: Integer;
begin
  if (FData.State <> TAtlasFormCompareState.Ready) or not ListReady then
  begin
    Exit;
  end;
  mSelected := FParts.List.ItemIndex;
  mKeep := Default(TAtlasFormCompareRow);
  if InRange(mSelected, 0, High(FData.Rows)) then
  begin
    mKeep := FData.Rows[mSelected];
  end;
  FData.Rows := TAtlasFormCompareView.Rows(FData.Changes, FData.Expanded, FParts.Search.FilterText);
  FParts.List.Items.BeginUpdate;
  try
    FParts.List.Items.Clear;
    for mRow in FData.Rows do
    begin
      mCells := TAtlasFormCompareView.Cells(mRow);
      mItem := FParts.List.Items.Add;
      mItem.Caption := mCells[0];
      mItem.SubItems.AddStrings(Copy(mCells, 1, cColumnNew));
    end;
  finally
    FParts.List.Items.EndUpdate;
  end;
  if mKeep.Change.Component <> '' then
  begin
    FParts.List.SelectRow(TAtlasFormCompareView.IndexOf(FData.Rows, mKeep));
  end;
  FParts.Empty.Caption := UiText(TAtlasFormCompareTextId.NoMatch);
  if FData.Changes = nil then
  begin
    FParts.Empty.Caption := UiText(TAtlasFormCompareTextId.NoChanges);
  end;
  FParts.Empty.ShowIf(FData.Rows = nil);
  UpdateDisplay;
end;

procedure TAtlasFormCompareFrame.UpdateDisplay;
var
  mReady: Boolean;
  mStatus: string;
begin
  mReady := FData.State = TAtlasFormCompareState.Ready;
  mStatus := '';
  if mReady then
  begin
    mStatus := TAtlasFormCompareView.Summary(FData.Changes);
  end;
  FParts.Status.Caption := string.Join(cSeparator, [mStatus, FData.Notice]).Trim([' ', '·']);
  FParts.Details.Text := '';
  if mReady and InRange(FParts.List.ItemIndex, 0, High(FData.Rows)) then
  begin
    FParts.Details.Text := TAtlasFormCompareView.Details(FData.Changes, FData.Rows[FParts.List.ItemIndex]);
  end;
  FParts.Note.Visible := mReady and TAtlasFormCompareView.HasInherited(FData.Changes);
  FParts.TextCompare.Enabled := mReady;
  FParts.Refresh.Enabled := FData.State <> TAtlasFormCompareState.Loading;
end;

procedure TAtlasFormCompareFrame.ShowState(AState: TAtlasFormCompareState; const AFormFile, AMessage: string);
var
  mBase: TAtlasVcsBase;
begin
  FData.State := AState;
  FData.Notice := '';
  FData.Changes := nil;
  FParts.Heading.Caption := '';
  if (AFormFile <> '') and SelectedBase(mBase) then
  begin
    FParts.Heading.Caption := TAtlasFormCompareView.Heading(AFormFile, mBase);
  end;
  FParts.Empty.Caption := AMessage;
  FParts.Empty.ShowIf(True);
  UpdateDisplay;
end;

procedure TAtlasFormCompareFrame.SetChanges(const AChanges: TAtlasFormChanges);
begin
  FData.State := TAtlasFormCompareState.Ready;
  FData.Notice := '';
  FData.Changes := AChanges;
  Fill;
end;

procedure TAtlasFormCompareFrame.SetBranches(const ABranches: TArray<string>);
begin
  FData.Branches := ABranches;
  FillBranches(Self);
end;

procedure TAtlasFormCompareFrame.ShowNotice(const AText: string);
begin
  FData.Notice := AText;
  UpdateDisplay;
end;

{ Ereignisse }

procedure Fire(AFrame: TAtlasFormCompareFrame; const AEvent: TNotifyEvent);
begin
  if Assigned(AEvent) then
  begin
    AEvent(AFrame);
  end;
end;

procedure TAtlasFormCompareFrame.BaseChanged(Sender: TObject);
begin
  FParts.BaseName.Visible := BaseKind <> TAtlasVcsBaseKind.WorkingCopy;
  FParts.BaseName.Text := '';
  FillBranches(Self);
  if (BaseKind = TAtlasVcsBaseKind.Branch) and (FData.Branches = nil) then
  begin
    Fire(Self, FEvents.BranchesWanted);
  end;
  // Ohne Branch bzw. Revision nennt der Vergleich, was noch fehlt.
  Fire(Self, FEvents.Refresh);
end;

procedure TAtlasFormCompareFrame.BaseNameSelected(Sender: TObject);
begin
  Fire(Self, FEvents.Refresh);
end;

procedure TAtlasFormCompareFrame.BaseNameKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_RETURN) and not FParts.BaseName.DroppedDown then
  begin
    Key := 0;
    Fire(Self, FEvents.Refresh);
  end;
end;

procedure TAtlasFormCompareFrame.SearchChanged(Sender: TObject);
begin
  Fill;
end;

procedure TAtlasFormCompareFrame.ListSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  UpdateDisplay;
end;

procedure TAtlasFormCompareFrame.RunSelected;
var
  mRow: TAtlasFormCompareRow;
begin
  if not InRange(FParts.List.ItemIndex, 0, High(FData.Rows)) then
  begin
    Exit;
  end;
  mRow := FData.Rows[FParts.List.ItemIndex];
  if mRow.Kind = TAtlasFormRowKind.Group then
  begin
    FData.Expanded := TAtlasFormCompareView.Toggled(FData.Expanded, mRow.Change.Component);
    Fill;
  end
  else if Assigned(FEvents.ShowComponent) then
  begin
    FEvents.ShowComponent(Self, mRow.Change);
  end;
end;

procedure TAtlasFormCompareFrame.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  mKey: Word;
begin
  mKey := Key;
  Key := 0;
  if mKey = VK_RETURN then
  begin
    RunSelected;
  end
  else if mKey = VK_F5 then
  begin
    CommandClick(FParts.Refresh);
  end
  else if (mKey = Ord('T')) and (Shift = [ssCtrl]) then
  begin
    CommandClick(FParts.TextCompare);
  end
  else
  begin
    Key := mKey;
  end;
end;

procedure TAtlasFormCompareFrame.ListDoubleClick(Sender: TObject);
begin
  RunSelected;
end;

procedure TAtlasFormCompareFrame.CommandClick(Sender: TObject);
begin
  // Auch per Taste nur, solange der Knopf gilt.
  if not (Sender as TControl).Enabled then
  begin
    Exit;
  end;
  if TControl(Sender).Tag = cCommandRefresh then
  begin
    Fire(Self, FEvents.Refresh);
  end
  else
  begin
    Fire(Self, FEvents.TextCompare);
  end;
end;

end.
