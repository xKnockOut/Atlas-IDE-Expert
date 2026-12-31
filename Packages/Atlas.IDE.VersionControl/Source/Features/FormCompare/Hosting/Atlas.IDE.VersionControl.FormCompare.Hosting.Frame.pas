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
/// Aufbau, Suche, Auswahl und Tasten kommen von TAtlasListDetailsFrame, Regeln und Texte der Zeilen aus
/// Atlas.IDE.VersionControl.FormCompare.Hosting.View. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.VersionControl.FormCompare.Hosting.Frame;

interface

uses
  System.Classes,
  Vcl.StdCtrls,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Forms.ListDetailsFrame,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.IDE.VersionControl.FormCompare.Contract;

type
  /// <summary>Die Zeile AChange im Designer zeigen.</summary>
  TAtlasFormChangeEvent = procedure(Sender: TObject; const AChange: TAtlasFormChange) of object;

  /// <summary>Inhalt des Fensters „Atlas-Formularvergleich“.</summary>
  TAtlasFormCompareFrame = class(TAtlasListDetailsFrame)
  private type
    TControls = record
      TextCompare: TButton;
      Refresh: TButton;
      Base: TComboBox;
      BaseName: TComboBox;
      Note: TAtlasWrapLabel;
    end;
    TEvents = record
      Refresh: TNotifyEvent;
      TextCompare: TNotifyEvent;
      ShowComponent: TAtlasFormChangeEvent;
    end;
    /// <summary>Stand des Frames: Änderungen mit Statuszeile und Kennzeichen für geerbte Komponenten (einmal je
    /// Ergebnis bestimmt, nicht je Auswahl), gezeigte Zeilen, aufgeklappte Komponenten, Branches der Auswahl und der
    /// Hinweis hinter der Statuszeile ('' ohne).</summary>
    TData = record
      Changes: TAtlasFormChanges;
      Summary: string;
      HasInherited: Boolean;
      Rows: TAtlasFormCompareRows;
      Expanded: TArray<string>;
      Branches: TArray<string>;
      State: TAtlasFormCompareState;
      Notice: string;
    end;
  private
    FControls: TControls;
    FEvents: TEvents;
    FData: TData;
    /// <summary>Gewählte Art der Basis; vor dem Füllen der letzte Stand.</summary>
    function BaseKind: TAtlasVcsBaseKind;
    /// <summary>Auswahlliste der Branches; ein eingegebener Name bleibt stehen.</summary>
    procedure FillBranches;
    /// <summary>Andere Basis in der Auswahlliste: Namensfeld anpassen und melden.</summary>
    procedure BaseChanged(Sender: TObject);
    /// <summary>Enter im Namensfeld vergleicht mit dem eingetippten Branch bzw. der Revision.</summary>
    procedure BaseNameKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Meldet OnRefresh.</summary>
    procedure RefreshClick(Sender: TObject);
    /// <summary>Meldet OnTextCompare.</summary>
    procedure TextCompareClick(Sender: TObject);
  protected
    /// <inheritdoc/>
    procedure CreateWnd; override;
    /// <inheritdoc/>
    procedure BuildHeader; override;
    /// <inheritdoc/>
    procedure BuildNotes; override;
    /// <inheritdoc/>
    function Columns: TArray<TAtlasListDetailsColumn>; override;
    /// <inheritdoc/>
    function RowsFor(const ASearch: string): TArray<TAtlasListDetailsRow>; override;
    /// <inheritdoc/>
    function DetailsText(AIndex: Integer): string; override;
    /// <inheritdoc/>
    function EmptyText: string; override;
    /// <summary>Positionen auf- oder zuklappen, jede andere Zeile im Designer zeigen.</summary>
    procedure RunRow(AIndex: Integer); override;
    /// <inheritdoc/>
    procedure UpdateDisplay; override;
  public
    /// <inheritdoc/>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Gewählte Basis; False, solange Branch oder Revision fehlt.</summary>
    function SelectedBase(out ABase: TAtlasVcsBase): Boolean;
    /// <summary>Zustand ohne Ergebnis mit dem Grund AMessage; AFormFile für die Überschrift ('' ohne Formular).
    /// </summary>
    procedure ShowState(AState: TAtlasFormCompareState; const AFormFile, AMessage: string);
    /// <summary>Ergebnis des Vergleichs; Auswahl und aufgeklappte Komponenten bleiben.</summary>
    procedure SetChanges(const AChanges: TAtlasFormChanges);
    /// <summary>Ist „Branch“ gewählt, aber noch keine Liste da? Dann fragt das Fenster beim Aktualisieren danach.
    /// </summary>
    function NeedsBranches: Boolean;
    /// <summary>Branches für die Auswahl der Basis.</summary>
    procedure SetBranches(const ABranches: TArray<string>);
    /// <summary>Hinweis hinter der Statuszeile bis zum nächsten Ergebnis.</summary>
    procedure ShowNotice(const AText: string);
    /// <summary>Auswahl der Basis (letzter Stand, Branch, Revision).</summary>
    property BaseBox: TComboBox read FControls.Base;
    /// <summary>Branch oder Revision; nur bei diesen Arten sichtbar.</summary>
    property NameBox: TComboBox read FControls.BaseName;
    /// <summary>Hinweis zu geerbten Komponenten.</summary>
    property Note: TAtlasWrapLabel read FControls.Note;
    /// <summary>Schaltfläche „Textvergleich …“.</summary>
    property TextCompareButton: TButton read FControls.TextCompare;
    /// <summary>Schaltfläche „Aktualisieren“.</summary>
    property RefreshButton: TButton read FControls.Refresh;
    /// <summary>Vergleicht neu mit der gewählten Basis.</summary>
    property OnRefresh: TNotifyEvent read FEvents.Refresh write FEvents.Refresh;
    /// <summary>Zeigt beide Fassungen als Text.</summary>
    property OnTextCompare: TNotifyEvent read FEvents.TextCompare write FEvents.TextCompare;
    /// <summary>Zeigt die Komponente der gewählten Zeile im Designer.</summary>
    property OnShowComponent: TAtlasFormChangeEvent read FEvents.ShowComponent write FEvents.ShowComponent;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Math,
  Vcl.ExtCtrls,
  Vcl.Menus,
  Atlas.Plugin.Style.Scaling,
  Atlas.IDE.VersionControl.FormCompare.Hosting.View,
  Atlas.IDE.VersionControl.FormCompare.Hosting.Texts;

const
  // Logische Pixel bei 96 dpi.
  cBaseWidth = 170;
  cNameWidth = 190;
  cComponentWidth = 150;
  cChangeWidth = 130;
  cValueWidth = 140;
  cSeparator = ' · ';
  /// <summary>Arten der Basis in der Reihenfolge der Auswahlliste.</summary>
  cBaseKinds: array[0..2] of TAtlasVcsBaseKind = (TAtlasVcsBaseKind.WorkingCopy, TAtlasVcsBaseKind.Branch,
    TAtlasVcsBaseKind.Revision);
  cBaseTexts: array[0..2] of TAtlasFormCompareTextId = (TAtlasFormCompareTextId.BaseWorkingCopy,
    TAtlasFormCompareTextId.BaseBranch, TAtlasFormCompareTextId.BaseRevision);

function UiText(AId: TAtlasFormCompareTextId): string;
begin
  Result := TAtlasFormCompareTexts.Text(AId);
end;

procedure Fire(AFrame: TAtlasFormCompareFrame; const AEvent: TNotifyEvent);
begin
  if Assigned(AEvent) then
  begin
    AEvent(AFrame);
  end;
end;

{ Aufbau }

constructor TAtlasFormCompareFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Search.Edit.TextHint := UiText(TAtlasFormCompareTextId.SearchHint);
  Keys.Caption := UiText(TAtlasFormCompareTextId.Keys);
  ShowState(TAtlasFormCompareState.Empty, '', UiText(TAtlasFormCompareTextId.NoForm));
end;

procedure TAtlasFormCompareFrame.BuildHeader;
var
  mFilters: TFlowPanel;
begin
  FControls.TextCompare := AddCommand(UiText(TAtlasFormCompareTextId.TextCompare),
    Vcl.Menus.ShortCut(Ord('T'), [ssCtrl]), TextCompareClick);
  FControls.Refresh := AddCommand(UiText(TAtlasFormCompareTextId.Refresh), VK_F5, RefreshClick);
  mFilters := AddRow;
  FControls.Base := TComboBox.Create(Self);
  FControls.Base.Style := csDropDownList;
  FControls.Base.Width := TAtlasScaling.ToDevice(cBaseWidth, CurrentPPI);
  FControls.Base.OnChange := BaseChanged;
  FControls.Base.Parent := mFilters;
  FControls.BaseName := TComboBox.Create(Self);
  FControls.BaseName.Style := csDropDown;
  FControls.BaseName.Width := TAtlasScaling.ToDevice(cNameWidth, CurrentPPI);
  FControls.BaseName.TextHint := UiText(TAtlasFormCompareTextId.NameHint);
  FControls.BaseName.Visible := False;
  FControls.BaseName.OnSelect := RefreshClick;
  FControls.BaseName.OnKeyDown := BaseNameKeyDown;
  FControls.BaseName.Parent := mFilters;
end;

procedure TAtlasFormCompareFrame.BuildNotes;
begin
  FControls.Note := AddNote(UiText(TAtlasFormCompareTextId.InheritedNote));
  FControls.Note.Visible := False;
end;

procedure TAtlasFormCompareFrame.FillBranches;
var
  mText: string;
begin
  if not FControls.BaseName.HandleAllocated then
  begin
    Exit;
  end;
  mText := FControls.BaseName.Text;
  FControls.BaseName.Items.BeginUpdate;
  try
    FControls.BaseName.Items.Clear;
    if BaseKind = TAtlasVcsBaseKind.Branch then
    begin
      FControls.BaseName.Items.AddStrings(FData.Branches);
    end;
  finally
    FControls.BaseName.Items.EndUpdate;
  end;
  FControls.BaseName.Text := mText;
end;

procedure TAtlasFormCompareFrame.CreateWnd;
var
  mText: TAtlasFormCompareTextId;
begin
  inherited CreateWnd;
  // Auswahllisten brauchen ein Fenster.
  if FControls.Base.Items.Count = 0 then
  begin
    for mText in cBaseTexts do
    begin
      FControls.Base.Items.Add(UiText(mText));
    end;
    FControls.Base.ItemIndex := 0;
  end;
  FillBranches;
end;

{ Zeilen }

function TAtlasFormCompareFrame.Columns: TArray<TAtlasListDetailsColumn>;
begin
  Result := TArray<TAtlasListDetailsColumn>.Create(
    TAtlasListDetailsColumn.Make(UiText(TAtlasFormCompareTextId.ColComponent), cComponentWidth),
    TAtlasListDetailsColumn.Make(UiText(TAtlasFormCompareTextId.ColChange), cChangeWidth),
    TAtlasListDetailsColumn.Make(UiText(TAtlasFormCompareTextId.ColOld), cValueWidth),
    TAtlasListDetailsColumn.Make(UiText(TAtlasFormCompareTextId.ColNew), cValueWidth));
end;

function TAtlasFormCompareFrame.RowsFor(const ASearch: string): TArray<TAtlasListDetailsRow>;
var
  mIndex: Integer;
begin
  FData.Rows := TAtlasFormCompareView.Rows(FData.Changes, FData.Expanded, ASearch);
  Result := nil;
  SetLength(Result, Length(FData.Rows));
  for mIndex := 0 to High(FData.Rows) do
  begin
    Result[mIndex] := TAtlasListDetailsRow.Make(TAtlasFormCompareView.Key(FData.Rows[mIndex]),
      TAtlasFormCompareView.Cells(FData.Rows[mIndex]));
  end;
end;

function TAtlasFormCompareFrame.DetailsText(AIndex: Integer): string;
begin
  Result := TAtlasFormCompareView.Details(FData.Rows[AIndex]);
end;

function TAtlasFormCompareFrame.EmptyText: string;
begin
  Result := UiText(TAtlasFormCompareTextId.NoMatch);
  if FData.Changes = nil then
  begin
    Result := UiText(TAtlasFormCompareTextId.NoChanges);
  end;
end;

procedure TAtlasFormCompareFrame.RunRow(AIndex: Integer);
var
  mRow: TAtlasFormCompareRow;
begin
  mRow := FData.Rows[AIndex];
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

{ Zustand }

function TAtlasFormCompareFrame.BaseKind: TAtlasVcsBaseKind;
begin
  Result := TAtlasVcsBaseKind.WorkingCopy;
  // ItemIndex fragt das Fenster.
  if FControls.Base.HandleAllocated then
  begin
    Result := cBaseKinds[EnsureRange(FControls.Base.ItemIndex, 0, High(cBaseKinds))];
  end;
end;

function TAtlasFormCompareFrame.SelectedBase(out ABase: TAtlasVcsBase): Boolean;
begin
  Result := TAtlasFormCompareView.BaseOf(BaseKind, FControls.BaseName.Text, ABase);
end;

procedure TAtlasFormCompareFrame.UpdateDisplay;
var
  mReady: Boolean;
begin
  inherited UpdateDisplay;
  mReady := FData.State = TAtlasFormCompareState.Ready;
  Status.Caption := string.Join(cSeparator, [FData.Summary, FData.Notice]).Trim([' ', '·']);
  FControls.Note.Visible := FData.HasInherited;
  FControls.TextCompare.Enabled := mReady or (FData.State = TAtlasFormCompareState.Unreadable);
  FControls.Refresh.Enabled := FData.State <> TAtlasFormCompareState.Loading;
end;

procedure TAtlasFormCompareFrame.ShowState(AState: TAtlasFormCompareState; const AFormFile, AMessage: string);
var
  mBase: TAtlasVcsBase;
begin
  FData.State := AState;
  FData.Notice := '';
  FData.Changes := nil;
  FData.Summary := '';
  FData.HasInherited := False;
  Heading.Caption := '';
  if (AFormFile <> '') and SelectedBase(mBase) then
  begin
    Heading.Caption := TAtlasFormCompareView.Heading(AFormFile, mBase);
  end;
  ShowMessage(AMessage);
end;

procedure TAtlasFormCompareFrame.SetChanges(const AChanges: TAtlasFormChanges);
begin
  FData.State := TAtlasFormCompareState.Ready;
  FData.Notice := '';
  FData.Changes := AChanges;
  FData.Summary := TAtlasFormCompareView.Summary(AChanges);
  FData.HasInherited := TAtlasFormCompareView.HasInherited(AChanges);
  ShowRows;
end;

function TAtlasFormCompareFrame.NeedsBranches: Boolean;
begin
  Result := (BaseKind = TAtlasVcsBaseKind.Branch) and (FData.Branches = nil);
end;

procedure TAtlasFormCompareFrame.SetBranches(const ABranches: TArray<string>);
begin
  FData.Branches := ABranches;
  FillBranches;
end;

procedure TAtlasFormCompareFrame.ShowNotice(const AText: string);
begin
  FData.Notice := AText;
  UpdateDisplay;
end;

{ Ereignisse }

procedure TAtlasFormCompareFrame.BaseChanged(Sender: TObject);
begin
  FControls.BaseName.Visible := BaseKind <> TAtlasVcsBaseKind.WorkingCopy;
  FControls.BaseName.Text := '';
  FillBranches;
  // Ohne Branch bzw. Revision nennt der Vergleich, was noch fehlt.
  Fire(Self, FEvents.Refresh);
end;

procedure TAtlasFormCompareFrame.BaseNameKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_RETURN) and not FControls.BaseName.DroppedDown then
  begin
    Key := 0;
    Fire(Self, FEvents.Refresh);
  end;
end;

procedure TAtlasFormCompareFrame.RefreshClick(Sender: TObject);
begin
  Fire(Self, FEvents.Refresh);
end;

procedure TAtlasFormCompareFrame.TextCompareClick(Sender: TObject);
begin
  Fire(Self, FEvents.TextCompare);
end;

end.
