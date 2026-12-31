/// <summary>Modaler Dialog „Suchpfad-Doktor“ (#2624), reine VCL, im Code gebaut.</summary>
/// <remarks>
/// - Oben die Zusammenfassung (Zahl der Auffälligkeiten, Hinweis „unsicher“), darunter je Fundort einer Unit eine Zeile
///   in der Reihenfolge des Compilers: Unit, Rolle (gewinnt, sonst außerdem), Ordner, .pas und .dcu mit Datum und
///   Größe, bei der ersten Zeile der Unit die Auffälligkeiten.
/// - Zeilen in Fläche und Schrift der Liste, die gewählte in den Farben der Auswahl (TAtlasUiTheme.RowColors): Ohne
///   das setzte die Liste beim selbst gezeichneten Fett clWindow und clWindowText, im dunklen IDE-Thema also weiße
///   Zeilen mit schwarzer Schrift (#3884). Fett nur „gewinnt“, wenn die Unit noch andere Fundorte hat.
/// - Spalten nach Inhalt, die Spalte Hinweis nimmt die übrige Breite; der Tooltip zeigt die ganze Zeile.
/// - Aktionen für die gewählte Zeile: Ordner öffnen, aus dem Suchpfad nehmen, nach vorn und hinten schieben (über die
///   Projektoptionen der IDE, rückgängig machbar), veraltete .dcu löschen (mit Rückfrage), Aktualisieren.
/// Den Bericht holt der Server (atlas.server.unitSources); der Dialog ändert nichts selbst, er ruft die Haken der
/// Shell.</remarks>
unit Atlas.IDE.Build.UnitSources.Hosting.Dialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Atlas.IDE.Build.UnitSources.Contract,
  Atlas.IDE.Build.UnitSources.Hosting.Rows,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Forms.Dialog;

type
  /// <summary>Bericht neu holen; AAll: auch Units ohne Auffälligkeit. Die Antwort setzt SetReport.</summary>
  TAtlasUnitSourcesReload = reference to procedure(AAll: Boolean);

  /// <summary>Was der Dialog tun lässt; setzt der Dienst.</summary>
  TAtlasUnitSourcesDialogHooks = record
    OpenFolder: TAtlasUnitSourcesOpenFolder;
    ChangePath: TAtlasUnitSourcesChangePath;
    DeleteFile: TAtlasUnitSourcesDeleteFile;
    /// <summary>Rückfrage mit Ja und Nein; nil: die Meldung der VCL.</summary>
    Confirm: TFunc<string, Boolean>;
    Reload: TAtlasUnitSourcesReload;
  end;

  TAtlasUnitSourcesDialog = class(TAtlasDialog)
  private
    FProject: string;
    FReport: TAtlasUnitSourcesReport;
    FRows: TArray<TAtlasUnitRow>;
    FHooks: TAtlasUnitSourcesDialogHooks;
    FSummary: TAtlasNoteLabel;
    FList: TAtlasListView;
    FNote: TAtlasNoteLabel;
    FAll: TCheckBox;
    FOpen: TButton;
    FRemove: TButton;
    FFirst: TButton;
    FLast: TButton;
    FDelete: TButton;
    FRefresh: TButton;
    /// <summary>Legt Zusammenfassung, Liste, Knöpfe und Hinweis an.</summary>
    procedure BuildControls;
    /// <summary>Legt die Spalten der Liste an.</summary>
    procedure FillColumns;
    /// <summary>Füllt die Liste mit einer Zeile je Fundort.</summary>
    procedure FillRows;
    /// <summary>Zeigt die Zusammenfassung mit der Zahl der Auffälligkeiten.</summary>
    procedure ShowSummary;
    /// <summary>Schaltet die Knöpfe nach der gewählten Zeile frei.</summary>
    procedure UpdateButtons;
    /// <summary>Gewählte Zeile in ARow; False ohne Auswahl.</summary>
    function SelectedRow(out ARow: TAtlasUnitRow): Boolean;
    /// <summary>Text der Spalte Rolle für die Zeile ARow.</summary>
    function RoleOf(const ARow: TAtlasUnitRow): string;
    /// <summary>Auswahl geändert: Knöpfe anpassen.</summary>
    procedure SelectionChanged(Sender: TObject; AItem: TListItem; ASelected: Boolean);
    procedure DrawCell(Sender: TCustomListView; AItem: TListItem; ASubItem: Integer; AState: TCustomDrawState;
      var ADefaultDraw: Boolean);
    procedure ListInfoTip(Sender: TObject; AItem: TListItem; var AInfoTip: string);
    /// <summary>Öffnet den Ordner der gewählten Zeile.</summary>
    procedure OpenClick(Sender: TObject);
    procedure ChangeClick(Sender: TObject);
    /// <summary>Löscht die kompilierte Datei der gewählten Zeile.</summary>
    procedure DeleteClick(Sender: TObject);
    /// <summary>Holt den Bericht neu (mit „alle Units“ nach Haken).</summary>
    procedure RefreshClick(Sender: TObject);
  public
    /// <summary>Dialog zum Bericht AReport des Projekts AProject mit den Diensten AHooks.</summary>
    constructor CreateDialog(AOwner: TComponent; const AProject: string; const AReport: TAtlasUnitSourcesReport;
      const AHooks: TAtlasUnitSourcesDialogHooks);
    /// <summary>Zeigt einen neuen Bericht (nach „Aktualisieren“); die Auswahl geht verloren.</summary>
    procedure SetReport(const AReport: TAtlasUnitSourcesReport);
    /// <summary>Zeigt den Fehler AText (misslungenes „Aktualisieren“) statt „wird gelesen“; die Zeilen bleiben
    /// stehen.</summary>
    procedure ShowError(const AText: string);
    /// <summary>Zeile AIndex wählen.</summary>
    procedure SelectRow(AIndex: Integer);
    /// <summary>Ordner der gewählten Zeile öffnen wie durch „Ordner öffnen“.</summary>
    procedure OpenSelected;
    /// <summary>Ordner der gewählten Zeile im Suchpfad nehmen oder verschieben (mit Rückfrage beim Entfernen).
    /// </summary>
    procedure ChangeSelected(AAction: TAtlasSearchPathAction);
    /// <summary>.dcu der gewählten Zeile nach Rückfrage löschen.</summary>
    procedure DeleteSelected;
    /// <summary>Kann der Suchpfad für die gewählte Zeile geändert werden?</summary>
    function CanChangeSelected: Boolean;
    /// <summary>Kann die kompilierte Datei der gewählten Zeile gelöscht werden?</summary>
    function CanDeleteSelected: Boolean;
    /// <summary>Rolle der Zeile als Text („gewinnt“, „außerdem“, „nicht gefunden“).</summary>
    function RoleText(AIndex: Integer): string;
    /// <summary>Angezeigter Bericht.</summary>
    property Report: TAtlasUnitSourcesReport read FReport;
    /// <summary>Zeilen der Liste.</summary>
    property Rows: TArray<TAtlasUnitRow> read FRows;
  end;

implementation

uses
  System.Math,
  Vcl.Graphics,
  System.UITypes,
  Vcl.ExtCtrls,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Build.UnitSources.Hosting.Texts;

const
  // Logische Pixel bei 96 dpi.
  cDialogWidth = 980;
  cListHeight = 360;
  cNoteHeight = 20;
  cCheckHeight = 24;
  cUnitColumnWidth = 220;
  cRoleColumnWidth = 90;
  cFolderColumnWidth = 300;
  cFileColumnWidth = 150;
  cNoteColumnWidth = 260;
  /// <summary>Spalten nach Inhalt höchstens so breit; der volle Text steht im Tooltip.</summary>
  cColumnMaxWidth = 360;
  /// <summary>Die Spalte Hinweis wird nie schmaler; darunter rollt die Liste waagerecht.</summary>
  cNoteMinWidth = 160;
  cRoleColumn = 1;
  cNoteColumn = 5;
  cListSeparator = '; ';

/// <summary>Auffälligkeiten der Unit AEntry als Text.</summary>
function IssuesOf(const AEntry: TAtlasUnitEntry): string;
var
  mTexts: TArray<string>;
begin
  mTexts := nil;
  if TAtlasUnitIssue.Multiple in AEntry.Issues then
  begin
    mTexts := mTexts + [TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.IssueMultiple)];
  end;
  if TAtlasUnitIssue.CompiledWithoutSource in AEntry.Issues then
  begin
    mTexts := mTexts + [TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.IssueCompiledWithoutSource)];
  end;
  if TAtlasUnitIssue.CompiledOlder in AEntry.Issues then
  begin
    mTexts := mTexts + [TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.IssueCompiledOlder)];
  end;
  Result := string.Join(cListSeparator, mTexts);
end;

{ TAtlasUnitSourcesDialog }

constructor TAtlasUnitSourcesDialog.CreateDialog(AOwner: TComponent; const AProject: string;
  const AReport: TAtlasUnitSourcesReport; const AHooks: TAtlasUnitSourcesDialogHooks);
begin
  FProject := AProject;
  FReport := AReport;
  FHooks := AHooks;
  FRows := TAtlasUnitSourcesRows.Build(FReport);
  inherited CreateDialog(AOwner, TAtlasUnitSourcesStrings.Fmt(TAtlasUnitSourcesTextId.Title,
    [ExtractFileName(AProject)]), cDialogWidth);
  BuildControls;
  FillColumns;
  FillRows;
  ShowSummary;
  UpdateButtons;
  ActiveControl := FList;
end;

procedure TAtlasUnitSourcesDialog.BuildControls;
var
  mList, mCheck: TPanel;
  mButtons: TAtlasButtonRow;
begin
  FSummary := AddNote(cNoteHeight);
  FSummary.ShowAccelChar := False;
  mList := AddRow(cListHeight);
  FList := TAtlasListView.Create(Self);
  FList.Sortable := True;
  FList.ViewStyle := vsReport;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  FList.Align := alClient;
  FList.Parent := mList;
  FList.OnSelectItem := SelectionChanged;
  FList.OnCustomDrawSubItem := DrawCell;
  FList.ShowHint := True;
  FList.OnInfoTip := ListInfoTip;
  FNote := AddNote(cNoteHeight);
  FNote.ShowAccelChar := False;
  mCheck := AddRow(cCheckHeight);
  FAll := TCheckBox.Create(Self);
  FAll.Align := alClient;
  FAll.Caption := TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.ShowAll);
  FAll.Parent := mCheck;
  FAll.OnClick := RefreshClick;
  mButtons := AddButtonRow;
  FOpen := mButtons.AddButton(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.OpenFolder));
  FRemove := mButtons.AddButton(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.RemoveFromPath));
  FFirst := mButtons.AddButton(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.MoveFirst));
  FLast := mButtons.AddButton(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.MoveLast));
  FDelete := mButtons.AddButton(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.DeleteCompiled));
  FRefresh := mButtons.AddButton(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.Refresh));
  mButtons.AddButton(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.Close), TAtlasButtonKind.Cancel);
  FOpen.OnClick := OpenClick;
  FRemove.Tag := Ord(TAtlasSearchPathAction.Remove);
  FFirst.Tag := Ord(TAtlasSearchPathAction.MoveFirst);
  FLast.Tag := Ord(TAtlasSearchPathAction.MoveLast);
  FRemove.OnClick := ChangeClick;
  FFirst.OnClick := ChangeClick;
  FLast.OnClick := ChangeClick;
  FDelete.OnClick := DeleteClick;
  FRefresh.OnClick := RefreshClick;
  FitHeight;
  // Größer ziehen: Die Liste nimmt die Höhe auf.
  AllowResize(mList);
end;

procedure TAtlasUnitSourcesDialog.FillColumns;
begin
  FList.HandleNeeded;
  FList.Columns.BeginUpdate;
  try
    FList.Columns.Clear;
    FList.AddColumn(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.ColumnUnit), cUnitColumnWidth);
    FList.AddColumn(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.ColumnRole), cRoleColumnWidth);
    FList.AddColumn(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.ColumnFolder), cFolderColumnWidth);
    FList.AddColumn(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.ColumnSource), cFileColumnWidth);
    FList.AddColumn(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.ColumnCompiled), cFileColumnWidth);
    FList.AddColumn(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.ColumnNote), cNoteColumnWidth);
  finally
    FList.Columns.EndUpdate;
  end;
  FList.FillColumn(cNoteColumn, cNoteMinWidth);
end;

function TAtlasUnitSourcesDialog.RoleOf(const ARow: TAtlasUnitRow): string;
begin
  if ARow.HitIndex < 0 then
  begin
    Result := TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.RoleNone);
  end
  else if ARow.Winner then
  begin
    Result := TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.RoleWins);
  end
  else
  begin
    Result := TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.RoleAlso);
  end;
end;

function TAtlasUnitSourcesDialog.RoleText(AIndex: Integer): string;
begin
  Result := '';
  if (AIndex >= 0) and (AIndex <= High(FRows)) then
  begin
    Result := RoleOf(FRows[AIndex]);
  end;
end;

procedure TAtlasUnitSourcesDialog.FillRows;
var
  mIndex: Integer;
  mItem: TListItem;
  mHit: TAtlasUnitHit;
  mEntry: TAtlasUnitEntry;
begin
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mIndex := 0 to High(FRows) do
    begin
      mEntry := FReport.Entries[FRows[mIndex].EntryIndex];
      mHit := TAtlasUnitSourcesRows.HitOf(FReport, FRows[mIndex]);
      mItem := FList.Items.Add;
      mItem.Caption := mEntry.UnitName;
      mItem.SubItems.Add(RoleOf(FRows[mIndex]));
      mItem.SubItems.Add(mHit.Folder);
      mItem.SubItems.Add(TAtlasUnitSourcesRows.Describe(mHit.Source));
      mItem.SubItems.Add(TAtlasUnitSourcesRows.Describe(mHit.Compiled));
      mItem.SubItems.Add(IssuesOf(mEntry));
    end;
  finally
    FList.Items.EndUpdate;
    FList.Resort;
  end;
  FList.FitColumnsToContent(cColumnMaxWidth);
end;

procedure TAtlasUnitSourcesDialog.ShowSummary;
var
  mText: string;
begin
  if FReport.IssueCount = 0 then
  begin
    FSummary.ShowNote(TAtlasUnitSourcesStrings.Fmt(TAtlasUnitSourcesTextId.SummaryNone, [FReport.Examined]),
      TAtlasSignalKind.Ok);
  end
  else
  begin
    FSummary.ShowNote(TAtlasUnitSourcesStrings.Fmt(TAtlasUnitSourcesTextId.Summary,
      [FReport.IssueCount, FReport.Examined]), TAtlasSignalKind.Warn);
  end;
  if FReport.Uncertain then
  begin
    mText := TAtlasUnitSourcesStrings.Fmt(TAtlasUnitSourcesTextId.Uncertain, [Length(FReport.OpenFolders)]);
    FNote.ShowNote(mText, TAtlasSignalKind.Warn);
  end;
end;

function TAtlasUnitSourcesDialog.SelectedRow(out ARow: TAtlasUnitRow): Boolean;
begin
  ARow := Default(TAtlasUnitRow);
  Result := (FList.Selected <> nil) and (FList.SelectedRow >= 0) and (FList.SelectedRow <= High(FRows));
  if Result then
  begin
    ARow := FRows[FList.SelectedRow];
  end;
end;

function TAtlasUnitSourcesDialog.CanChangeSelected: Boolean;
var
  mRow: TAtlasUnitRow;
begin
  Result := SelectedRow(mRow) and Assigned(FHooks.ChangePath) and
    TAtlasUnitSourcesRows.CanChangePath(TAtlasUnitSourcesRows.HitOf(FReport, mRow));
end;

function TAtlasUnitSourcesDialog.CanDeleteSelected: Boolean;
var
  mRow: TAtlasUnitRow;
begin
  Result := SelectedRow(mRow) and Assigned(FHooks.DeleteFile) and
    TAtlasUnitSourcesRows.CanDeleteCompiled(TAtlasUnitSourcesRows.HitOf(FReport, mRow));
end;

procedure TAtlasUnitSourcesDialog.UpdateButtons;
var
  mRow: TAtlasUnitRow;
begin
  FOpen.Enabled := SelectedRow(mRow) and (TAtlasUnitSourcesRows.HitOf(FReport, mRow).Folder <> '') and
    Assigned(FHooks.OpenFolder);
  FRemove.Enabled := CanChangeSelected;
  FFirst.Enabled := FRemove.Enabled;
  FLast.Enabled := FRemove.Enabled;
  FDelete.Enabled := CanDeleteSelected;
  FRefresh.Enabled := Assigned(FHooks.Reload);
end;

procedure TAtlasUnitSourcesDialog.SetReport(const AReport: TAtlasUnitSourcesReport);
begin
  FReport := AReport;
  FRows := TAtlasUnitSourcesRows.Build(FReport);
  FillRows;
  FNote.ShowNote('', TAtlasSignalKind.Info);
  ShowSummary;
  UpdateButtons;
end;

procedure TAtlasUnitSourcesDialog.ShowError(const AText: string);
begin
  FNote.ShowNote(AText, TAtlasSignalKind.Error);
end;

procedure TAtlasUnitSourcesDialog.SelectRow(AIndex: Integer);
begin
  FList.SelectRow(AIndex);
  UpdateButtons;
end;

procedure TAtlasUnitSourcesDialog.SelectionChanged(Sender: TObject; AItem: TListItem; ASelected: Boolean);
begin
  UpdateButtons;
end;

/// <summary>Farben der Zeile aus dem Stil der Liste (Auswahl aus Item.Selected, nie aus cdsSelected); fett nur
/// „gewinnt“ in der Spalte Rolle, wenn die Unit noch andere Fundorte hat.</summary>
procedure TAtlasUnitSourcesDialog.DrawCell(Sender: TCustomListView; AItem: TListItem; ASubItem: Integer;
  AState: TCustomDrawState; var ADefaultDraw: Boolean);
var
  mRow: Integer;
begin
  ADefaultDraw := True;
  TAtlasUiTheme.RowColors(Sender.Canvas, Sender, AItem.Selected, False);
  mRow := FList.RowOf(AItem);
  if (ASubItem = cRoleColumn) and (mRow >= 0) and (mRow <= High(FRows)) and FRows[mRow].StandsOut then
  begin
    Sender.Canvas.Font.Style := [fsBold];
  end
  else
  begin
    Sender.Canvas.Font.Style := [];
  end;
end;

/// <summary>Jede Spalte mit Text als eigene Zeile „Überschrift: Text“, auch wenn die Spalte gekürzt ist.</summary>
procedure TAtlasUnitSourcesDialog.ListInfoTip(Sender: TObject; AItem: TListItem; var AInfoTip: string);
var
  mLines: TArray<string>;
  mCells: TArray<string>;
  mColumn: Integer;
begin
  if AItem = nil then
  begin
    Exit;
  end;
  mCells := TArray<string>.Create(AItem.Caption) + AItem.SubItems.ToStringArray;
  mLines := nil;
  for mColumn := 0 to Min(High(mCells), FList.Columns.Count - 1) do
  begin
    if mCells[mColumn] <> '' then
    begin
      mLines := mLines + [FList.Columns[mColumn].Caption + ': ' + mCells[mColumn]];
    end;
  end;
  AInfoTip := string.Join(sLineBreak, mLines);
end;

procedure TAtlasUnitSourcesDialog.OpenSelected;
var
  mRow: TAtlasUnitRow;
begin
  if SelectedRow(mRow) and Assigned(FHooks.OpenFolder) then
  begin
    FHooks.OpenFolder(TAtlasUnitSourcesRows.HitOf(FReport, mRow).Folder);
  end;
end;

procedure TAtlasUnitSourcesDialog.ChangeSelected(AAction: TAtlasSearchPathAction);
var
  mRow: TAtlasUnitRow;
  mFolder: string;
begin
  if not (CanChangeSelected and SelectedRow(mRow)) then
  begin
    Exit;
  end;
  mFolder := TAtlasUnitSourcesRows.HitOf(FReport, mRow).Folder;
  if (AAction = TAtlasSearchPathAction.Remove) and
    not TAtlasDialog.Confirmed(FHooks.Confirm,
    TAtlasUnitSourcesStrings.Fmt(TAtlasUnitSourcesTextId.ConfirmRemove, [mFolder])) then
  begin
    Exit;
  end;
  case FHooks.ChangePath(FProject, mFolder, AAction) of
    TAtlasSearchPathOutcome.Done:
      FNote.ShowNote(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.PathDone), TAtlasSignalKind.Ok);
    TAtlasSearchPathOutcome.NotInPath:
      FNote.ShowNote(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.PathNotFound), TAtlasSignalKind.Warn);
  else
    FNote.ShowNote(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.PathFailed), TAtlasSignalKind.Error);
  end;
end;

procedure TAtlasUnitSourcesDialog.DeleteSelected;
var
  mRow: TAtlasUnitRow;
  mFile: string;
begin
  if not (CanDeleteSelected and SelectedRow(mRow)) then
  begin
    Exit;
  end;
  mFile := TAtlasUnitSourcesRows.HitOf(FReport, mRow).Compiled.FileName;
  if not TAtlasDialog.Confirmed(FHooks.Confirm,
    TAtlasUnitSourcesStrings.Fmt(TAtlasUnitSourcesTextId.ConfirmDelete, [mFile])) then
  begin
    Exit;
  end;
  if FHooks.DeleteFile(mFile) then
  begin
    FNote.ShowNote(TAtlasUnitSourcesStrings.Fmt(TAtlasUnitSourcesTextId.Deleted, [mFile]), TAtlasSignalKind.Ok);
  end
  else
  begin
    FNote.ShowNote(TAtlasUnitSourcesStrings.Fmt(TAtlasUnitSourcesTextId.DeleteFailed, [mFile]),
      TAtlasSignalKind.Error);
  end;
end;

procedure TAtlasUnitSourcesDialog.OpenClick(Sender: TObject);
begin
  OpenSelected;
end;

/// <summary>Die Schaltfläche trägt in Tag die Aktion für den Suchpfad.</summary>
procedure TAtlasUnitSourcesDialog.ChangeClick(Sender: TObject);
begin
  ChangeSelected(TAtlasSearchPathAction((Sender as TButton).Tag));
end;

procedure TAtlasUnitSourcesDialog.DeleteClick(Sender: TObject);
begin
  DeleteSelected;
end;

procedure TAtlasUnitSourcesDialog.RefreshClick(Sender: TObject);
begin
  if Assigned(FHooks.Reload) then
  begin
    FNote.ShowNote(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.Reading), TAtlasSignalKind.Info);
    FHooks.Reload(FAll.Checked);
  end;
end;

end.
