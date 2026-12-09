unit Atlas.IDE.Build.Messages.Hosting.Dialog;

// Modaler Dialog „Compilermeldungen“ (#518), reine VCL, im Code gebaut:
// - Oben das Projekt, die Gruppierung (nach Unit, Nummer oder Schweregrad) und die Suche, darunter die Filter nach
//   Fehlern, Warnungen und Hinweisen und „Nur Änderungen“.
// - Eine Liste: je Gruppe ein Kopf mit der Zahl der Meldungen, darunter die Meldungen; neue stehen fett, die
//   Plattformen nennt eine Spalte (dieselbe Meldung für Win32 und Win64 steht einmal). Am Ende die Gruppe „Behoben seit
//   dem vorigen Build“. Über einer Meldung erscheint die Erklärung der Nummer (#54), Doppelklick oder „Zur Stelle“
//   schließt den Dialog und springt dorthin.
// - Darunter der Verlauf der letzten Builds des Projekts: Zeit, Ziel, Dauer, Ergebnis und die Zahl der Fehler,
//   Warnungen und Hinweise.
// Die Daten liefert TAtlasBuildHistory; der Dialog ändert nichts.

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Atlas.Plugin.Build.Contract.Report,
  Atlas.Plugin.Build.MessageReport,
  Atlas.IDE.Build.Messages.Contract,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasMessagesDialog = class(TAtlasDialog)
  private
    FHistory: TAtlasBuildHistory;
    FServices: TAtlasBuildMessagesServices;
    FProjects: TArray<string>;
    FLabels: TAtlasMessagesLabels;
    FReport: TAtlasMessageReport;
    FRows: TArray<TAtlasMessageRow>;
    FJumpRow: Integer;
    FHoverRow: Integer;
    /// <summary>Der Dialog ist aufgebaut; vorher löst das Setzen eines Kontrollkästchens keine Neuberechnung aus.
    /// </summary>
    FReady: Boolean;
    FProjectBox: TComboBox;
    FGroupBox: TComboBox;
    FSearch: TEdit;
    FErrors: TCheckBox;
    FWarnings: TCheckBox;
    FHints: TCheckBox;
    FOnlyChanges: TCheckBox;
    FDim: TCheckBox;
    FList: TAtlasListView;
    FHistoryList: TAtlasListView;
    FNote: TAtlasNoteLabel;
    FJump: TButton;
    procedure BuildTop(ARow: TWinControl);
    procedure BuildFilter(ARow: TWinControl);
    procedure BuildLists(AMessages, AHistory: TWinControl);
    function NewLabel(AParent: TWinControl; const ACaption: string; ALeft: Integer): TLabel;
    function NewBox(AParent: TWinControl; ALeft, AWidth: Integer): TComboBox;
    function NewCheck(AParent: TWinControl; const ACaption: string; ALeft: Integer): TCheckBox;
    procedure FillBoxes(const AProject: string);
    procedure FillColumns;
    procedure Refill;
    procedure FillMessages;
    procedure FillHistory;
    procedure ShowSummary;
    procedure UpdateJump;
    function CurrentProject: string;
    function CurrentFilter: TAtlasReportFilter;
    function CurrentGrouping: TAtlasMessageGrouping;
    function GetFollowUps: Boolean;
    function SelectedRow: Integer;
    procedure FilterChanged(Sender: TObject);
    procedure SelectionChanged(Sender: TObject; AItem: TListItem; ASelected: Boolean);
    procedure JumpClick(Sender: TObject);
    procedure ListDblClick(Sender: TObject);
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ListMouseMove(Sender: TObject; Shift: TShiftState; AX, AY: Integer);
    procedure ListCustomDrawSubItem(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
      State: TCustomDrawState; var DefaultDraw: Boolean);
  public
    /// <summary>AProject: das Projekt, das zuerst gezeigt wird ('' = das mit dem jüngsten Build); AGrouping: die
    /// Gruppierung vom letzten Mal.</summary>
    constructor CreateDialog(AOwner: TComponent; AHistory: TAtlasBuildHistory;
      const AServices: TAtlasBuildMessagesServices; const AProject: string; AGrouping: TAtlasMessageGrouping);
    /// <summary>Filter setzen wie durch Eingabe im Dialog.</summary>
    procedure SetFilter(const AQuery: string; AErrors, AWarnings, AHints, AOnlyChanges: Boolean);
    /// <summary>Folgefehler abschwächen (#560) wie durch das Kontrollkästchen.</summary>
    procedure SetFollowUps(AMark: Boolean);
    procedure SetGrouping(AGrouping: TAtlasMessageGrouping);
    /// <summary>Projekt AIndex (Reihenfolge der Projekte des Dialogs) wählen wie im Feld „Projekt“.</summary>
    procedure SelectProject(AIndex: Integer);
    /// <summary>Zeile AIndex der Liste wählen.</summary>
    procedure SelectRow(AIndex: Integer);
    /// <summary>Zur Stelle der gewählten Meldung: schließt den Dialog mit mrOk; ohne Stelle tut es nichts.</summary>
    procedure JumpSelected;
    /// <summary>Hover über Zeile AIndex: Nummer, Text, Erklärung (#54) und Stand gegenüber dem vorigen Build.</summary>
    function HoverText(AIndex: Integer): string;
    /// <summary>Zahl der Zeilen im Verlauf der Builds.</summary>
    function HistoryCount: Integer;
    /// <summary>Zeile der Meldung, zu der der Benutzer springen will; -1 sonst.</summary>
    property JumpRow: Integer read FJumpRow;
    property Report: TAtlasMessageReport read FReport;
    property Rows: TArray<TAtlasMessageRow> read FRows;
    property Grouping: TAtlasMessageGrouping read CurrentGrouping;
    /// <summary>Werden wahrscheinliche Folgefehler abgeschwächt gezeigt?</summary>
    property FollowUps: Boolean read GetFollowUps;
  end;

implementation

uses
  System.UITypes,
  Winapi.Windows,
  Vcl.Forms,
  Vcl.ExtCtrls,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Build.Messages.Hosting.Texts;

const
  // Logische Pixel bei 96 dpi.
  cDialogWidth = 1020;
  cTopHeight = 26;
  cListHeight = 320;
  cHistoryLabelHeight = 20;
  cHistoryHeight = 130;
  cNoteHeight = 20;
  cGap = 8;
  cProjectWidth = 220;
  cGroupWidth = 130;
  cSearchWidth = 200;
  /// <summary>Rand rechts neben dem Text eines Kontrollkästchens (Kästchen und Abstand), logische Pixel.</summary>
  cCheckBoxPadding = 32;
  cMessageColumnWidth = 470;
  cCodeColumnWidth = 70;
  cPlaceColumnWidth = 150;
  cTargetsColumnWidth = 120;
  cStateColumnWidth = 130;
  cTimeColumnWidth = 160;
  cTargetColumnWidth = 130;
  cDurationColumnWidth = 90;
  cResultColumnWidth = 110;
  cCountColumnWidth = 90;
  cNoSelection = -1;

{ TAtlasMessagesDialog }

constructor TAtlasMessagesDialog.CreateDialog(AOwner: TComponent; AHistory: TAtlasBuildHistory;
  const AServices: TAtlasBuildMessagesServices; const AProject: string; AGrouping: TAtlasMessageGrouping);
var
  mTop, mFilter, mMessages, mHistoryLabel, mHistory: TPanel;
begin
  FHistory := AHistory;
  FServices := AServices;
  FProjects := AHistory.Projects;
  FLabels := TAtlasMessagesStrings.Labels;
  FJumpRow := cNoSelection;
  FHoverRow := cNoSelection;
  inherited CreateDialog(AOwner, TAtlasMessagesStrings.Fmt(TAtlasMessagesTextId.Title,
    [FServices.Logic.ProjectName(FProjects[0])]), cDialogWidth);
  mTop := AddRow(cTopHeight);
  BuildTop(mTop);
  mFilter := AddRow(cTopHeight);
  BuildFilter(mFilter);
  mMessages := AddRow(cListHeight);
  mHistoryLabel := AddRow(cHistoryLabelHeight);
  NewLabel(mHistoryLabel, TAtlasMessagesStrings.Fmt(TAtlasMessagesTextId.HistoryLabel,
    [TAtlasBuildHistory.cMaxBuilds]), 0);
  mHistory := AddRow(cHistoryHeight);
  BuildLists(mMessages, mHistory);
  FNote := AddNote(cNoteHeight);
  FNote.ShowAccelChar := False;
  FJump := AddButtonRow.AddButton(TAtlasMessagesStrings.Text(TAtlasMessagesTextId.Jump), TAtlasButtonKind.Plain);
  FJump.OnClick := JumpClick;
  AddButtonRow.AddButton(TAtlasMessagesStrings.Text(TAtlasMessagesTextId.Close), TAtlasButtonKind.Cancel);
  FitHeight;
  // Größer ziehen: Die Meldungen nehmen die Höhe auf.
  AllowResize(mMessages);
  FillBoxes(AProject);
  FGroupBox.ItemIndex := Ord(AGrouping);
  FillColumns;
  FReady := True;
  Refill;
  ActiveControl := FList;
end;

function TAtlasMessagesDialog.NewLabel(AParent: TWinControl; const ACaption: string; ALeft: Integer): TLabel;
begin
  Result := AddLabel(AParent, ACaption);
  Result.ShowAccelChar := False;
  Result.Left := ALeft;
end;

function TAtlasMessagesDialog.NewBox(AParent: TWinControl; ALeft, AWidth: Integer): TComboBox;
begin
  Result := TComboBox.Create(Self);
  Result.Parent := AParent;
  Result.Style := csDropDownList;
  Result.Left := ALeft;
  Result.Top := 0;
  Result.Width := ScaleValue(AWidth);
  Result.OnChange := FilterChanged;
end;

function TAtlasMessagesDialog.NewCheck(AParent: TWinControl; const ACaption: string; ALeft: Integer): TCheckBox;
begin
  Result := TCheckBox.Create(Self);
  Result.Parent := AParent;
  Result.Caption := ACaption;
  Result.Left := ALeft;
  Result.Width := TextWidth(Font, ACaption) + ScaleValue(cCheckBoxPadding);
  Result.OnClick := FilterChanged;
end;

procedure TAtlasMessagesDialog.BuildTop(ARow: TWinControl);
var
  mLabel: TLabel;
begin
  mLabel := NewLabel(ARow, TAtlasMessagesStrings.Text(TAtlasMessagesTextId.ProjectLabel), 0);
  FProjectBox := NewBox(ARow, mLabel.Left + mLabel.Width + ScaleValue(cGap), cProjectWidth);
  mLabel := NewLabel(ARow, TAtlasMessagesStrings.Text(TAtlasMessagesTextId.GroupLabel),
    FProjectBox.Left + FProjectBox.Width + ScaleValue(cGap * 2));
  FGroupBox := NewBox(ARow, mLabel.Left + mLabel.Width + ScaleValue(cGap), cGroupWidth);
  mLabel := NewLabel(ARow, TAtlasMessagesStrings.Text(TAtlasMessagesTextId.SearchLabel),
    FGroupBox.Left + FGroupBox.Width + ScaleValue(cGap * 2));
  FSearch := TEdit.Create(Self);
  FSearch.Parent := ARow;
  FSearch.Left := mLabel.Left + mLabel.Width + ScaleValue(cGap);
  FSearch.Width := ScaleValue(cSearchWidth);
  FSearch.OnChange := FilterChanged;
end;

procedure TAtlasMessagesDialog.BuildFilter(ARow: TWinControl);
begin
  FErrors := NewCheck(ARow, TAtlasMessagesStrings.Text(TAtlasMessagesTextId.ShowErrors), 0);
  FWarnings := NewCheck(ARow, TAtlasMessagesStrings.Text(TAtlasMessagesTextId.ShowWarnings),
    FErrors.Left + FErrors.Width + ScaleValue(cGap));
  FHints := NewCheck(ARow, TAtlasMessagesStrings.Text(TAtlasMessagesTextId.ShowHints),
    FWarnings.Left + FWarnings.Width + ScaleValue(cGap));
  FOnlyChanges := NewCheck(ARow, TAtlasMessagesStrings.Text(TAtlasMessagesTextId.OnlyChanges),
    FHints.Left + FHints.Width + ScaleValue(cGap * 2));
  FDim := NewCheck(ARow, TAtlasMessagesStrings.Text(TAtlasMessagesTextId.DimFollowUps),
    FOnlyChanges.Left + FOnlyChanges.Width + ScaleValue(cGap * 2));
  // Anfangs alles gezeigt; „Nur Änderungen“ ist aus.
  FErrors.Checked := True;
  FWarnings.Checked := True;
  FHints.Checked := True;
  // Folgefehler abschwächen: Vorgabe aus der Einstellung build.dimFollowUpErrors (an, wenn der Dienst fehlt).
  FDim.Checked := not Assigned(FServices.DimFollowUps) or FServices.DimFollowUps();
end;

procedure TAtlasMessagesDialog.BuildLists(AMessages, AHistory: TWinControl);
begin
  FList := TAtlasListView.Create(Self);
  FList.ViewStyle := vsReport;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  FList.Align := alClient;
  FList.Parent := AMessages;
  FList.OnSelectItem := SelectionChanged;
  FList.OnDblClick := ListDblClick;
  FList.OnKeyDown := ListKeyDown;
  FList.OnMouseMove := ListMouseMove;
  FList.OnCustomDrawSubItem := ListCustomDrawSubItem;
  FHistoryList := TAtlasListView.Create(Self);
  FHistoryList.ViewStyle := vsReport;
  FHistoryList.ReadOnly := True;
  FHistoryList.RowSelect := True;
  FHistoryList.HideSelection := False;
  FHistoryList.Align := alClient;
  FHistoryList.Parent := AHistory;
end;

procedure TAtlasMessagesDialog.FillBoxes(const AProject: string);
var
  mProject: string;
  mIndex: Integer;
begin
  mIndex := 0;
  for mProject in FProjects do
  begin
    FProjectBox.Items.Add(FServices.Logic.ProjectName(mProject));
    if (AProject <> '') and AnsiSameText(mProject, AProject) then
    begin
      mIndex := FProjectBox.Items.Count - 1;
    end;
  end;
  FProjectBox.ItemIndex := mIndex;
  // Ein einziges Projekt hat nichts zu wählen.
  FProjectBox.Enabled := Length(FProjects) > 1;
  FGroupBox.Items.Add(TAtlasMessagesStrings.Text(TAtlasMessagesTextId.GroupByUnit));
  FGroupBox.Items.Add(TAtlasMessagesStrings.Text(TAtlasMessagesTextId.GroupByCode));
  FGroupBox.Items.Add(TAtlasMessagesStrings.Text(TAtlasMessagesTextId.GroupBySeverity));
end;

procedure TAtlasMessagesDialog.FillColumns;
begin
  FList.HandleNeeded;
  FList.Columns.BeginUpdate;
  try
    FList.Columns.Clear;
    FList.AddColumn(TAtlasMessagesStrings.Text(TAtlasMessagesTextId.ColumnMessage), cMessageColumnWidth);
    FList.AddColumn(TAtlasMessagesStrings.Text(TAtlasMessagesTextId.ColumnCode), cCodeColumnWidth);
    FList.AddColumn(TAtlasMessagesStrings.Text(TAtlasMessagesTextId.ColumnPlace), cPlaceColumnWidth);
    FList.AddColumn(TAtlasMessagesStrings.Text(TAtlasMessagesTextId.ColumnTargets), cTargetsColumnWidth);
    FList.AddColumn(TAtlasMessagesStrings.Text(TAtlasMessagesTextId.ColumnState), cStateColumnWidth);
  finally
    FList.Columns.EndUpdate;
  end;
  FHistoryList.HandleNeeded;
  FHistoryList.Columns.BeginUpdate;
  try
    FHistoryList.Columns.Clear;
    FHistoryList.AddColumn(TAtlasMessagesStrings.Text(TAtlasMessagesTextId.ColumnTime), cTimeColumnWidth);
    FHistoryList.AddColumn(TAtlasMessagesStrings.Text(TAtlasMessagesTextId.ColumnTarget), cTargetColumnWidth);
    FHistoryList.AddColumn(TAtlasMessagesStrings.Text(TAtlasMessagesTextId.ColumnDuration), cDurationColumnWidth);
    FHistoryList.AddColumn(TAtlasMessagesStrings.Text(TAtlasMessagesTextId.ColumnResult), cResultColumnWidth);
    FHistoryList.AddColumn(TAtlasMessagesStrings.Text(TAtlasMessagesTextId.ColumnErrors), cCountColumnWidth);
    FHistoryList.AddColumn(TAtlasMessagesStrings.Text(TAtlasMessagesTextId.ColumnWarnings), cCountColumnWidth);
    FHistoryList.AddColumn(TAtlasMessagesStrings.Text(TAtlasMessagesTextId.ColumnHints), cCountColumnWidth);
  finally
    FHistoryList.Columns.EndUpdate;
  end;
end;

function TAtlasMessagesDialog.CurrentProject: string;
begin
  Result := '';
  if (FProjectBox.ItemIndex >= 0) and (FProjectBox.ItemIndex <= High(FProjects)) then
  begin
    Result := FProjects[FProjectBox.ItemIndex];
  end;
end;

function TAtlasMessagesDialog.CurrentGrouping: TAtlasMessageGrouping;
begin
  Result := TAtlasMessageGrouping.ByUnit;
  if FGroupBox.ItemIndex = Ord(TAtlasMessageGrouping.ByCode) then
  begin
    Result := TAtlasMessageGrouping.ByCode;
  end
  else if FGroupBox.ItemIndex = Ord(TAtlasMessageGrouping.BySeverity) then
  begin
    Result := TAtlasMessageGrouping.BySeverity;
  end;
end;

function TAtlasMessagesDialog.CurrentFilter: TAtlasReportFilter;
begin
  Result := TAtlasReportFilter.All;
  Result.Severities := [TAtlasCompilerSeverity.Info];
  if FErrors.Checked then
  begin
    Result.Severities := Result.Severities + [TAtlasCompilerSeverity.Error, TAtlasCompilerSeverity.Fatal];
  end;
  if FWarnings.Checked then
  begin
    Result.Severities := Result.Severities + [TAtlasCompilerSeverity.Warning];
  end;
  if FHints.Checked then
  begin
    Result.Severities := Result.Severities + [TAtlasCompilerSeverity.Hint];
  end;
  Result.Text := FSearch.Text;
  Result.OnlyChanges := FOnlyChanges.Checked;
end;

procedure TAtlasMessagesDialog.Refill;
begin
  FReport := FHistory.Report(CurrentProject, CurrentGrouping, CurrentFilter);
  FRows := FServices.Logic.Rows(FReport, FLabels, FDim.Checked);
  FillMessages;
  FillHistory;
  UpdateJump;
  ShowSummary;
end;

procedure TAtlasMessagesDialog.FillMessages;
var
  mIndex: Integer;
  mItem: TListItem;
begin
  FList.HandleNeeded;
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mIndex := 0 to High(FRows) do
    begin
      mItem := FList.Items.Add;
      mItem.Caption := FRows[mIndex].Caption;
      if FRows[mIndex].Kind = TAtlasMessageRowKind.Item then
      begin
        mItem.SubItems.Add(FRows[mIndex].Code);
        mItem.SubItems.Add(FRows[mIndex].Place);
        mItem.SubItems.Add(FRows[mIndex].Targets);
        mItem.SubItems.Add(FRows[mIndex].State);
      end;
    end;
  finally
    FList.Items.EndUpdate;
  end;
  FHoverRow := cNoSelection;
end;

procedure TAtlasMessagesDialog.FillHistory;
var
  mRows: TArray<TAtlasHistoryRow>;
  mRow: TAtlasHistoryRow;
  mItem: TListItem;
begin
  mRows := FServices.Logic.HistoryRows(FHistory.Builds(CurrentProject), FLabels, TAtlasMessagesStrings.Decimal);
  FHistoryList.HandleNeeded;
  FHistoryList.Items.BeginUpdate;
  try
    FHistoryList.Items.Clear;
    for mRow in mRows do
    begin
      mItem := FHistoryList.Items.Add;
      mItem.Caption := mRow.Time;
      mItem.SubItems.Add(mRow.Target);
      mItem.SubItems.Add(mRow.Duration);
      mItem.SubItems.Add(mRow.Result);
      mItem.SubItems.Add(IntToStr(mRow.Errors));
      mItem.SubItems.Add(IntToStr(mRow.Warnings));
      mItem.SubItems.Add(IntToStr(mRow.Hints));
    end;
  finally
    FHistoryList.Items.EndUpdate;
  end;
end;

procedure TAtlasMessagesDialog.ShowSummary;
begin
  FNote.ShowNote(FServices.Logic.Summary(FReport, FLabels, FDim.Checked), TAtlasSignalKind.Info);
end;

function TAtlasMessagesDialog.SelectedRow: Integer;
begin
  Result := cNoSelection;
  if FList.Selected <> nil then
  begin
    Result := FList.Selected.Index;
  end;
end;

procedure TAtlasMessagesDialog.UpdateJump;
var
  mRow: Integer;
begin
  mRow := SelectedRow;
  FJump.Enabled := (mRow >= 0) and (mRow <= High(FRows)) and FRows[mRow].CanJump;
end;

procedure TAtlasMessagesDialog.FilterChanged(Sender: TObject);
begin
  if FReady then
  begin
    Refill;
  end;
end;

procedure TAtlasMessagesDialog.SelectionChanged(Sender: TObject; AItem: TListItem; ASelected: Boolean);
begin
  UpdateJump;
end;

procedure TAtlasMessagesDialog.SetFilter(const AQuery: string; AErrors, AWarnings, AHints, AOnlyChanges: Boolean);
begin
  FSearch.Text := AQuery;
  FErrors.Checked := AErrors;
  FWarnings.Checked := AWarnings;
  FHints.Checked := AHints;
  FOnlyChanges.Checked := AOnlyChanges;
  Refill;
end;

procedure TAtlasMessagesDialog.SetFollowUps(AMark: Boolean);
begin
  FDim.Checked := AMark;
  Refill;
end;

function TAtlasMessagesDialog.GetFollowUps: Boolean;
begin
  Result := FDim.Checked;
end;

procedure TAtlasMessagesDialog.SetGrouping(AGrouping: TAtlasMessageGrouping);
begin
  FGroupBox.ItemIndex := Ord(AGrouping);
  Refill;
end;

procedure TAtlasMessagesDialog.SelectProject(AIndex: Integer);
begin
  FProjectBox.ItemIndex := AIndex;
  Refill;
end;

procedure TAtlasMessagesDialog.SelectRow(AIndex: Integer);
begin
  FList.HandleNeeded;
  if (AIndex >= 0) and (AIndex < FList.Items.Count) then
  begin
    FList.Selected := FList.Items[AIndex];
  end;
  UpdateJump;
end;

procedure TAtlasMessagesDialog.JumpSelected;
var
  mRow: Integer;
begin
  mRow := SelectedRow;
  if (mRow < 0) or (mRow > High(FRows)) or not FRows[mRow].CanJump then
  begin
    Exit;
  end;
  FJumpRow := mRow;
  ModalResult := mrOk;
end;

procedure TAtlasMessagesDialog.JumpClick(Sender: TObject);
begin
  JumpSelected;
end;

procedure TAtlasMessagesDialog.ListDblClick(Sender: TObject);
begin
  JumpSelected;
end;

procedure TAtlasMessagesDialog.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    JumpSelected;
    Key := 0;
  end;
end;

function TAtlasMessagesDialog.HistoryCount: Integer;
begin
  Result := FHistoryList.Items.Count;
end;

function TAtlasMessagesDialog.HoverText(AIndex: Integer): string;
var
  mExplanation: string;
begin
  Result := '';
  if (AIndex < 0) or (AIndex > High(FRows)) then
  begin
    Exit;
  end;
  mExplanation := '';
  if (FRows[AIndex].Code <> '') and Assigned(FServices.Explain) then
  begin
    mExplanation := FServices.Explain(FRows[AIndex].Code);
  end;
  Result := FServices.Logic.Hover(FRows[AIndex], mExplanation, FLabels);
end;

procedure TAtlasMessagesDialog.ListMouseMove(Sender: TObject; Shift: TShiftState; AX, AY: Integer);
var
  mItem: TListItem;
  mRow: Integer;
  mHint: string;
begin
  mItem := FList.GetItemAt(AX, AY);
  mRow := cNoSelection;
  if mItem <> nil then
  begin
    mRow := mItem.Index;
  end;
  if mRow = FHoverRow then
  begin
    Exit;
  end;
  FHoverRow := mRow;
  mHint := HoverText(mRow);
  FList.Hint := mHint;
  FList.ShowHint := mHint <> '';
  Application.CancelHint;
  if mHint = '' then
  begin
    ShowSummary;
  end
  else
  begin
    FNote.ShowNote(mHint.Replace(sLineBreak, '  ·  '), TAtlasSignalKind.Info);
  end;
end;

procedure TAtlasMessagesDialog.ListCustomDrawSubItem(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
  State: TCustomDrawState; var DefaultDraw: Boolean);
var
  mRow: Integer;
begin
  DefaultDraw := True;
  TAtlasUiTheme.RowColors(Sender.Canvas, FList, Item.Selected, False);
  mRow := Item.Index;
  if (mRow < 0) or (mRow > High(FRows)) then
  begin
    Exit;
  end;
  if FRows[mRow].Kind = TAtlasMessageRowKind.Header then
  begin
    Sender.Canvas.Font.Style := [fsBold];
    Exit;
  end;
  if Item.Selected then
  begin
    Exit;
  end;
  // Wahrscheinliche Folgefehler abgeschwächt: Die Ursache fällt so auf.
  if FRows[mRow].FollowUp then
  begin
    Sender.Canvas.Font.Style := [fsItalic];
    Sender.Canvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Idle);
    Exit;
  end;
  // Fehler rot, neue Meldungen fett in der Warnfarbe, behobene in der Farbe für „in Ordnung“.
  if FRows[mRow].Severity >= TAtlasCompilerSeverity.Error then
  begin
    Sender.Canvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Error);
  end;
  if FRows[mRow].Change = TAtlasMessageChange.Added then
  begin
    Sender.Canvas.Font.Style := [fsBold];
    Sender.Canvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Warn);
  end
  else if FRows[mRow].Change = TAtlasMessageChange.Fixed then
  begin
    Sender.Canvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Ok);
  end;
end;

end.
