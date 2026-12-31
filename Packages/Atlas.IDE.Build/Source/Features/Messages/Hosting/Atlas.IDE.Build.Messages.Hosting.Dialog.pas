/// <summary>Modaler Dialog „Compilermeldungen“ (VCL, im Code gebaut): gruppierte Meldungen mit Neu und Behoben, Verlauf
/// der Builds und Sprung.</summary>
/// <remarks>
/// Modaler Dialog „Compilermeldungen“ (#518), reine VCL, im Code gebaut:
/// - Oben das Projekt, die Gruppierung (nach Unit, Nummer oder Schweregrad) und die Suche, darunter die Filter nach
///   Fehlern, Warnungen und Hinweisen und „Nur Änderungen“.
/// - Eine Liste: je Gruppe ein Kopf mit der Zahl der Meldungen, darunter die Meldungen; neue stehen fett, die
///   Plattformen nennt eine Spalte (dieselbe Meldung für Win32 und Win64 steht einmal). Am Ende die Gruppe „Behoben
///   seit dem vorigen Build“. Über einer Meldung erscheint die Erklärung der Nummer (#54), Doppelklick oder „Zur
///   Stelle“ schließt den Dialog und springt dorthin.
/// - Darunter der Verlauf der letzten Builds des Projekts: Zeit, Ziel, Dauer, Ergebnis und die Zahl der Fehler,
///   Warnungen und Hinweise.
/// Die Daten liefert TAtlasBuildHistory; der Dialog ändert nichts.</remarks>
unit Atlas.IDE.Build.Messages.Hosting.Dialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Atlas.IDE.Build.Framework.BuildReport.Contract,
  Atlas.IDE.Build.Framework.BuildReport.History,
  Atlas.IDE.Build.Messages.Hosting.Chart,
  Atlas.IDE.Build.Messages.Contract,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Build.Messages.Hosting.FilterDialog;

type
  TAtlasMessagesDialog = class(TAtlasMessagesFilterDialog)
  private
    FHistory: TAtlasBuildHistory;
    FLabels: TAtlasMessagesLabels;
    FReport: TAtlasMessageReport;
    FRows: TArray<TAtlasMessageRow>;
    FJumpRow: Integer;
    FHoverRow: Integer;
    FList: TAtlasListView;
    FHistoryList: TAtlasListView;
    FChart: TAtlasBuildDurationChart;
    FNote: TAtlasNoteLabel;
    FJump: TButton;
    /// <summary>Legt die Liste der Meldungen in AMessages und den Verlauf in AHistory an.</summary>
    procedure BuildLists(AMessages, AHistory: TWinControl);
    /// <summary>Legt die Spalten der Meldungsliste an.</summary>
    procedure FillColumns;
    /// <summary>Füllt die Meldungsliste mit den Zeilen des Berichts.</summary>
    procedure FillMessages;
    /// <summary>Füllt Verlauf und Diagramm mit den Builds des gewählten Projekts.</summary>
    procedure FillHistory;
    /// <summary>Setzt die Balken des Diagramms aus den Builds ABuilds (älteste links) und den Median der
    /// vergleichbaren.</summary>
    procedure FillChart(const ABuilds: TArray<TAtlasBuildRecord>);
    /// <summary>Zeigt die Zusammenfassung des Berichts.</summary>
    procedure ShowSummary;
    /// <summary>Schaltet „Zur Stelle“ nach der gewählten Zeile frei.</summary>
    procedure UpdateJump;
    /// <summary>Index der gewählten Zeile; -1 ohne Auswahl.</summary>
    function SelectedRow: Integer;
    /// <summary>Auswahl geändert: „Zur Stelle“ neu freischalten.</summary>
    procedure SelectionChanged(Sender: TObject; AItem: TListItem; ASelected: Boolean);
    /// <summary>Springt zur gewählten Meldung.</summary>
    procedure JumpClick(Sender: TObject);
    /// <summary>Doppelklick springt zur gewählten Meldung.</summary>
    procedure ListDblClick(Sender: TObject);
    /// <summary>Eingabe springt zur gewählten Meldung.</summary>
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Zeigt über der Meldung unter der Maus die Erklärung ihrer Nummer als Hover.</summary>
    procedure ListMouseMove(Sender: TObject; Shift: TShiftState; AX, AY: Integer);
    /// <summary>Zeichnet Köpfe fett und neue Meldungen hervorgehoben.</summary>
    procedure ListCustomDrawSubItem(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
      State: TCustomDrawState; var DefaultDraw: Boolean);
  protected
    procedure Refill; override;
  public
    /// <summary>AProject: das Projekt, das zuerst gezeigt wird ('' = das mit dem jüngsten Build); AGrouping: die
    /// Gruppierung vom letzten Mal.</summary>
    constructor CreateDialog(AOwner: TComponent; AHistory: TAtlasBuildHistory;
      const AServices: TAtlasBuildMessagesServices; const AProject: string; AGrouping: TAtlasMessageGrouping);
    /// <summary>Zeile AIndex der Liste wählen.</summary>
    procedure SelectRow(AIndex: Integer);
    /// <summary>Zur Stelle der gewählten Meldung: schließt den Dialog mit mrOk; ohne Stelle tut es nichts.</summary>
    procedure JumpSelected;
    /// <summary>Hover über Zeile AIndex: Nummer, Text, Erklärung (#54) und Stand gegenüber dem vorigen Build.</summary>
    function HoverText(AIndex: Integer): string;
    /// <summary>Zahl der Zeilen im Verlauf der Builds.</summary>
    function HistoryCount: Integer;
    /// <summary>Zahl der Balken im Diagramm der Build-Dauern (#570).</summary>
    function ChartBars: Integer;
    /// <summary>Zeile der Meldung, zu der der Benutzer springen will; -1 sonst.</summary>
    property JumpRow: Integer read FJumpRow;
    /// <summary>Der gezeigte Bericht.</summary>
    property Report: TAtlasMessageReport read FReport;
    /// <summary>Die Zeilen der Meldungsliste.</summary>
    property Rows: TArray<TAtlasMessageRow> read FRows;
  end;

implementation

uses
  System.UITypes,
  Winapi.Windows,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.ExtCtrls,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Framework.BuildReport.Assessment,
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
  cChartWidth = 220;
  cNoteHeight = 20;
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
  FLabels := TAtlasMessagesStrings.Labels;
  FJumpRow := cNoSelection;
  FHoverRow := cNoSelection;
  inherited CreateFiltered(AOwner, TAtlasMessagesStrings.Fmt(TAtlasMessagesTextId.Title,
    [AServices.Logic.ProjectName(AHistory.Projects[0])]), cDialogWidth, AHistory.Projects, AServices);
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
  ShowGrouping(AGrouping);
  FillColumns;
  StartFiltering;
  ActiveControl := FList;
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
  FChart := TAtlasBuildDurationChart.Create(Self);
  FChart.Width := FChart.ScaleValue(cChartWidth);
  FChart.Align := alRight;
  FChart.Parent := AHistory;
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

procedure TAtlasMessagesDialog.Refill;
begin
  FReport := FHistory.Report(CurrentProject, CurrentGrouping, CurrentFilter);
  FRows := Services.Logic.Rows(FReport, FLabels, FollowUps);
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
  mBuilds: TArray<TAtlasBuildRecord>;
  mRows: TArray<TAtlasHistoryRow>;
  mRow: TAtlasHistoryRow;
  mItem: TListItem;
begin
  mBuilds := FHistory.Builds(CurrentProject);
  mRows := Services.Logic.HistoryRows(mBuilds, FLabels, TAtlasMessagesStrings.Decimal);
  FillChart(mBuilds);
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

procedure TAtlasMessagesDialog.FillChart(const ABuilds: TArray<TAtlasBuildRecord>);
var
  mSamples, mOldestFirst: TArray<Int64>;
  mMedian: Int64;
  mIndex: Integer;
begin
  // Verglichen wird mit der Art des jüngsten Builds; der Median ist der der Vergleichsbuilds davor (#570).
  mOldestFirst := nil;
  mMedian := 0;
  if Length(ABuilds) > 0 then
  begin
    mSamples := TAtlasSlowBuild.Durations(Copy(ABuilds, 1, Length(ABuilds) - 1), ABuilds[0]);
    mMedian := TAtlasSlowBuild.Median(mSamples);
    for mIndex := High(ABuilds) downto 0 do
    begin
      if ABuilds[mIndex].Succeeded and TAtlasSlowBuild.Comparable(ABuilds[mIndex], ABuilds[0]) then
      begin
        mOldestFirst := mOldestFirst + [ABuilds[mIndex].DurationMs];
      end;
    end;
  end;
  FChart.SetDurations(mOldestFirst, mMedian);
  FChart.Hint := TAtlasMessagesStrings.Fmt(TAtlasMessagesTextId.ChartHint,
    [Format('%d%s%d', [mMedian div 1000, TAtlasMessagesStrings.Decimal, (mMedian mod 1000) div 100])]);
  FChart.ShowHint := mMedian > 0;
end;

procedure TAtlasMessagesDialog.ShowSummary;
begin
  FNote.ShowNote(Services.Logic.Summary(FReport, FLabels, FollowUps), TAtlasSignalKind.Info);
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

procedure TAtlasMessagesDialog.SelectionChanged(Sender: TObject; AItem: TListItem; ASelected: Boolean);
begin
  UpdateJump;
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

function TAtlasMessagesDialog.ChartBars: Integer;
begin
  Result := FChart.BarCount;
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
  if (FRows[AIndex].Code <> '') and Assigned(Services.Explain) then
  begin
    mExplanation := Services.Explain(FRows[AIndex].Code);
  end;
  Result := Services.Logic.Hover(FRows[AIndex], mExplanation, FLabels);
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
