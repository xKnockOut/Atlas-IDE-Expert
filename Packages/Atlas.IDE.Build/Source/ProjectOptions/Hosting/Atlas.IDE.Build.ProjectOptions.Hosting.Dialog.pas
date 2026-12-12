unit Atlas.IDE.Build.ProjectOptions.Hosting.Dialog;

// Modaler Dialog „Projektoptionen“ (#525), reine VCL, im Code gebaut:
// - Oben das Projekt, optional ein zweites zum Vergleichen (Projekte der Gruppe), „nur Abweichungen“, die Spalte
//   „Basis“ und ein Suchfeld.
// - Eine Tabelle: eine Zeile je Option (Gruppe, Name), eine Spalte je Konfiguration und Plattform; abweichende Zellen
//   stehen fett in der Warnfarbe. Über einer Zelle erscheinen Wert und Herkunft (Hover und Hinweiszeile).
// - Nur lesen: Ändern bleibt in den Projektoptionen der IDE.
// Die Tabelle holt der Server (atlas.server.projectOptions); beim Wechsel des Projekts oder der Basisspalte ruft der
// Dialog OnLoad, die Antwort kommt über ShowView.

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Atlas.IDE.Build.ProjectOptions.Contract,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Forms.Dialog;

type
  /// <summary>Tabelle für diese Projekte neu holen; die Antwort kommt über ShowView.</summary>
  TAtlasProjectOptionsLoad = reference to procedure(const AProjects: TArray<string>; AWithBase: Boolean);

  TAtlasProjectOptionsDialog = class(TAtlasDialog)
  private
    FProjects: TArray<string>;
    FView: TAtlasProjectOptionsView;
    FShown: TAtlasProjectOptionRows;
    FOnLoad: TAtlasProjectOptionsLoad;
    FProjectBox: TComboBox;
    FCompareBox: TComboBox;
    FOnlyDifferences: TCheckBox;
    FWithBase: TCheckBox;
    FSearch: TEdit;
    FList: TAtlasListView;
    FNote: TAtlasNoteLabel;
    FHoverRow: Integer;
    FHoverColumn: Integer;
    procedure BuildTop(ARow: TWinControl);
    procedure BuildFilter(ARow: TWinControl);
    function NewLabel(AParent: TWinControl; const ACaption: string; ALeft: Integer): TLabel;
    function NewBox(AParent: TWinControl; ALeft, AWidth: Integer): TComboBox;
    procedure FillBoxes;
    procedure FillColumns;
    procedure FillRows;
    procedure ShowSummary;
    procedure Reload;
    procedure SelectionChanged(Sender: TObject);
    procedure FilterChanged(Sender: TObject);
    procedure ListMouseMove(Sender: TObject; Shift: TShiftState; AX, AY: Integer);
    procedure ListCustomDrawSubItem(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
      State: TCustomDrawState; var DefaultDraw: Boolean);
    function CellAt(AX, AY: Integer; out ARow, AColumn: Integer): Boolean;
  public
    constructor CreateDialog(AOwner: TComponent; const AProjects: TArray<string>;
      const AView: TAtlasProjectOptionsView);
    /// <summary>Antwort des Servers zur letzten Auswahl zeigen.</summary>
    procedure ShowView(const AView: TAtlasProjectOptionsView);
    /// <summary>Fehler beim Holen; die alte Tabelle bleibt stehen.</summary>
    procedure ShowError(const AText: string);
    /// <summary>Projekt AProjectIndex (Reihenfolge der Projekte des Dialogs) zum Vergleichen wählen wie im Feld
    /// „Vergleichen mit“; holt die Tabelle neu.</summary>
    procedure SelectCompare(AProjectIndex: Integer);
    /// <summary>Filter setzen wie durch Eingabe im Dialog: nur Abweichungen und Suchtext.</summary>
    procedure SetFilter(AOnlyDifferences: Boolean; const AQuery: string);
    /// <summary>Gewählte Projekte: das erste, dazu das zum Vergleichen, wenn es ein anderes ist.</summary>
    function SelectedProjects: TArray<string>;
    /// <summary>Text von Wert und Herkunft der Zelle (Zeile der Anzeige, Spalte der Tabelle).</summary>
    function CellHint(ARow, AColumn: Integer): string;
    property View: TAtlasProjectOptionsView read FView;
    property Shown: TAtlasProjectOptionRows read FShown;
    property OnLoad: TAtlasProjectOptionsLoad read FOnLoad write FOnLoad;
  end;

implementation

uses
  System.Math,
  System.Types,
  System.UITypes,
  Winapi.Windows,
  Winapi.CommCtrl,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.ExtCtrls,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Build.ProjectOptions.Hosting.Texts;

const
  // Logische Pixel bei 96 dpi.
  cDialogWidth = 960;
  cTopHeight = 26;
  cListHeight = 420;
  cNoteHeight = 20;
  cGap = 8;
  cBoxWidth = 260;
  cSearchWidth = 200;
  /// <summary>Rand rechts neben dem Text eines Kontrollkästchens (Kästchen und Abstand), logische Pixel.</summary>
  cCheckBoxPadding = 32;
  cGroupColumnWidth = 110;
  cOptionColumnWidth = 220;
  cValueColumnWidth = 180;
  /// <summary>Spalten vor den Werten: Gruppe und Option.</summary>
  cFixedColumns = 2;
  cNoSelection = -1;

  cGroupTexts: array[TAtlasProjectOptionGroup] of TAtlasProjectOptionsTextId = (
    TAtlasProjectOptionsTextId.GroupCompiler, TAtlasProjectOptionsTextId.GroupLinker,
    TAtlasProjectOptionsTextId.GroupSearchPaths, TAtlasProjectOptionsTextId.GroupDefines,
    TAtlasProjectOptionsTextId.GroupOutput, TAtlasProjectOptionsTextId.GroupVersionInfo,
    TAtlasProjectOptionsTextId.GroupOther);

{ TAtlasProjectOptionsDialog }

constructor TAtlasProjectOptionsDialog.CreateDialog(AOwner: TComponent; const AProjects: TArray<string>;
  const AView: TAtlasProjectOptionsView);
var
  mTop, mFilter, mList: TPanel;
begin
  FProjects := Copy(AProjects);
  FView := AView;
  FHoverRow := cNoSelection;
  FHoverColumn := cNoSelection;
  inherited CreateDialog(AOwner, TAtlasProjectOptionsStrings.Fmt(TAtlasProjectOptionsTextId.Title,
    [TAtlasProjectOptionsView.ProjectName(FProjects[0])]), cDialogWidth);
  mTop := AddRow(cTopHeight);
  BuildTop(mTop);
  mFilter := AddRow(cTopHeight);
  BuildFilter(mFilter);
  mList := AddRow(cListHeight);
  FList := TAtlasListView.Create(Self);
  FList.Sortable := True;
  FList.ViewStyle := vsReport;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  FList.Align := alClient;
  FList.Parent := mList;
  FList.OnMouseMove := ListMouseMove;
  FList.OnCustomDrawSubItem := ListCustomDrawSubItem;
  FNote := AddNote(cNoteHeight);
  FNote.ShowAccelChar := False;
  AddButtonRow.AddButton(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.Close),
    TAtlasButtonKind.Cancel);
  FitHeight;
  // Größer ziehen: Die Tabelle nimmt die Höhe auf.
  AllowResize(mList);
  FillBoxes;
  FillColumns;
  FillRows;
  ActiveControl := FList;
end;

function TAtlasProjectOptionsDialog.NewLabel(AParent: TWinControl; const ACaption: string; ALeft: Integer): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent := AParent;
  Result.ShowAccelChar := False;
  Result.Caption := ACaption;
  Result.Left := ALeft;
  Result.Top := ScaleValue(cRowLabelTop);
end;

function TAtlasProjectOptionsDialog.NewBox(AParent: TWinControl; ALeft, AWidth: Integer): TComboBox;
begin
  Result := TComboBox.Create(Self);
  Result.Parent := AParent;
  Result.Style := csDropDownList;
  Result.Left := ALeft;
  Result.Top := 0;
  Result.Width := ScaleValue(AWidth);
  Result.OnChange := SelectionChanged;
end;

procedure TAtlasProjectOptionsDialog.BuildTop(ARow: TWinControl);
var
  mLabel: TLabel;
begin
  mLabel := NewLabel(ARow, TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.ProjectLabel), 0);
  FProjectBox := NewBox(ARow, mLabel.Left + mLabel.Width + ScaleValue(cGap), cBoxWidth);
  mLabel := NewLabel(ARow, TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.CompareWith),
    FProjectBox.Left + FProjectBox.Width + ScaleValue(cGap * 2));
  FCompareBox := NewBox(ARow, mLabel.Left + mLabel.Width + ScaleValue(cGap), cBoxWidth);
end;

procedure TAtlasProjectOptionsDialog.BuildFilter(ARow: TWinControl);
var
  mLabel: TLabel;
begin
  FOnlyDifferences := TCheckBox.Create(Self);
  FOnlyDifferences.Parent := ARow;
  FOnlyDifferences.Caption := TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.OnlyDifferences);
  FOnlyDifferences.Left := 0;
  FOnlyDifferences.Width := TextWidth(Font, FOnlyDifferences.Caption) + ScaleValue(cCheckBoxPadding);
  FOnlyDifferences.OnClick := FilterChanged;
  FWithBase := TCheckBox.Create(Self);
  FWithBase.Parent := ARow;
  FWithBase.Caption := TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.WithBase);
  FWithBase.Left := FOnlyDifferences.Left + FOnlyDifferences.Width + ScaleValue(cGap);
  FWithBase.Width := TextWidth(Font, FWithBase.Caption) + ScaleValue(cCheckBoxPadding);
  FWithBase.OnClick := SelectionChanged;
  mLabel := NewLabel(ARow, TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.SearchLabel),
    FWithBase.Left + FWithBase.Width + ScaleValue(cGap * 2));
  FSearch := TEdit.Create(Self);
  FSearch.Parent := ARow;
  FSearch.Left := mLabel.Left + mLabel.Width + ScaleValue(cGap);
  FSearch.Width := ScaleValue(cSearchWidth);
  FSearch.OnChange := FilterChanged;
end;

procedure TAtlasProjectOptionsDialog.FillBoxes;
var
  mNames: TArray<string>;
  mProject: string;
begin
  mNames := nil;
  for mProject in FProjects do
  begin
    mNames := mNames + [TAtlasProjectOptionsView.ProjectName(mProject)];
  end;
  FProjectBox.Items.AddStrings(mNames);
  FProjectBox.ItemIndex := 0;
  FCompareBox.Items.Add(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.CompareNone));
  FCompareBox.Items.AddStrings(mNames);
  FCompareBox.ItemIndex := 0;
  // Ein einziges Projekt hat nichts zum Vergleichen.
  FCompareBox.Enabled := Length(FProjects) > 1;
  FProjectBox.Enabled := Length(FProjects) > 1;
end;

function TAtlasProjectOptionsDialog.SelectedProjects: TArray<string>;
begin
  Result := nil;
  if FProjectBox.ItemIndex >= 0 then
  begin
    Result := [FProjects[FProjectBox.ItemIndex]];
  end;
  // Eintrag 0 des zweiten Felds ist „keines“; der Rest folgt den Projekten.
  if (FCompareBox.ItemIndex > 0) and (FCompareBox.ItemIndex - 1 <> FProjectBox.ItemIndex) then
  begin
    Result := Result + [FProjects[FCompareBox.ItemIndex - 1]];
  end;
end;

procedure TAtlasProjectOptionsDialog.FillColumns;
var
  mIndex: Integer;
begin
  FList.HandleNeeded;
  FList.Columns.BeginUpdate;
  try
    FList.Columns.Clear;
    FList.AddColumn(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.ColumnGroup), cGroupColumnWidth);
    FList.AddColumn(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.ColumnOption), cOptionColumnWidth);
    for mIndex := 0 to High(FView.Columns) do
    begin
      FList.AddColumn(FView.ColumnCaption(mIndex), cValueColumnWidth);
    end;
  finally
    FList.Columns.EndUpdate;
  end;
end;

procedure TAtlasProjectOptionsDialog.FillRows;
var
  mIndex: Integer;
  mItem: TListItem;
  mCell: TAtlasProjectOptionCell;
begin
  FShown := FView.Select(FOnlyDifferences.Checked, FSearch.Text);
  FList.HandleNeeded;
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mIndex := 0 to High(FShown) do
    begin
      mItem := FList.Items.Add;
      mItem.Caption := TAtlasProjectOptionsStrings.Text(cGroupTexts[FShown[mIndex].Group]);
      mItem.SubItems.Add(FShown[mIndex].Name);
      for mCell in FShown[mIndex].Cells do
      begin
        mItem.SubItems.Add(mCell.Text);
      end;
    end;
  finally
    FList.Items.EndUpdate;
    FList.Resort;
  end;
  FHoverRow := cNoSelection;
  FHoverColumn := cNoSelection;
  ShowSummary;
end;

procedure TAtlasProjectOptionsDialog.ShowSummary;
begin
  FNote.ShowNote(TAtlasProjectOptionsStrings.Fmt(TAtlasProjectOptionsTextId.Summary,
    [Length(FShown), Length(FView.Rows), Length(FView.Deviations)]), TAtlasSignalKind.Info);
end;

procedure TAtlasProjectOptionsDialog.ShowView(const AView: TAtlasProjectOptionsView);
begin
  FView := AView;
  FillColumns;
  FillRows;
end;

procedure TAtlasProjectOptionsDialog.SelectCompare(AProjectIndex: Integer);
begin
  // Eintrag 0 des Felds ist „keines“; die Projekte folgen.
  FCompareBox.ItemIndex := AProjectIndex + 1;
  Reload;
end;

procedure TAtlasProjectOptionsDialog.SetFilter(AOnlyDifferences: Boolean; const AQuery: string);
begin
  FOnlyDifferences.Checked := AOnlyDifferences;
  FSearch.Text := AQuery;
  FillRows;
end;

procedure TAtlasProjectOptionsDialog.ShowError(const AText: string);
begin
  FNote.ShowNote(AText, TAtlasSignalKind.Error);
end;

procedure TAtlasProjectOptionsDialog.Reload;
begin
  FNote.ShowNote(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.Reading), TAtlasSignalKind.Info);
  if Assigned(FOnLoad) then
  begin
    FOnLoad(SelectedProjects, FWithBase.Checked);
  end;
end;

procedure TAtlasProjectOptionsDialog.SelectionChanged(Sender: TObject);
begin
  Reload;
end;

procedure TAtlasProjectOptionsDialog.FilterChanged(Sender: TObject);
begin
  FillRows;
end;

function TAtlasProjectOptionsDialog.CellHint(ARow, AColumn: Integer): string;
var
  mCell: TAtlasProjectOptionCell;
  mCellIndex: Integer;
  mOnlyHere: string;
begin
  Result := '';
  mCellIndex := AColumn - cFixedColumns;
  if (ARow < 0) or (ARow > High(FShown)) or (mCellIndex < 0) or (mCellIndex > High(FShown[ARow].Cells)) then
  begin
    Exit;
  end;
  mCell := FShown[ARow].Cells[mCellIndex];
  Result := TAtlasProjectOptionsStrings.Fmt(TAtlasProjectOptionsTextId.HoverCell,
    [FShown[ARow].Name, FView.ColumnCaption(mCellIndex)]);
  if not mCell.Present then
  begin
    Result := Result + sLineBreak + TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.HoverNotSet);
    Exit;
  end;
  Result := Result + sLineBreak + mCell.Text;
  if mCell.Origin <> '' then
  begin
    Result := Result + sLineBreak + TAtlasProjectOptionsStrings.Fmt(TAtlasProjectOptionsTextId.HoverOrigin,
      [mCell.Origin]);
  end;
  mOnlyHere := mCell.OnlyHereText;
  if mOnlyHere <> '' then
  begin
    Result := Result + sLineBreak + TAtlasProjectOptionsStrings.Fmt(TAtlasProjectOptionsTextId.HoverOnlyHere,
      [mOnlyHere]);
  end;
end;

function TAtlasProjectOptionsDialog.CellAt(AX, AY: Integer; out ARow, AColumn: Integer): Boolean;
var
  mInfo: TLVHitTestInfo;
begin
  mInfo := Default(TLVHitTestInfo);
  mInfo.pt := Point(AX, AY);
  ARow := cNoSelection;
  AColumn := cNoSelection;
  Result := FList.HandleAllocated and (ListView_SubItemHitTest(FList.Handle, @mInfo) >= 0);
  if Result then
  begin
    // Zeile der Daten, auch wenn die Liste umsortiert ist.
    ARow := mInfo.iItem;
    if (ARow >= 0) and (ARow < FList.Items.Count) then
    begin
      ARow := FList.RowOf(FList.Items[ARow]);
    end;
    AColumn := mInfo.iSubItem;
  end;
end;

procedure TAtlasProjectOptionsDialog.ListMouseMove(Sender: TObject; Shift: TShiftState; AX, AY: Integer);
var
  mRow, mColumn: Integer;
  mHint: string;
begin
  if not CellAt(AX, AY, mRow, mColumn) then
  begin
    mRow := cNoSelection;
    mColumn := cNoSelection;
  end;
  if (mRow = FHoverRow) and (mColumn = FHoverColumn) then
  begin
    Exit;
  end;
  FHoverRow := mRow;
  FHoverColumn := mColumn;
  mHint := CellHint(mRow, mColumn);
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

procedure TAtlasProjectOptionsDialog.ListCustomDrawSubItem(Sender: TCustomListView; Item: TListItem;
  SubItem: Integer; State: TCustomDrawState; var DefaultDraw: Boolean);
var
  mCell: Integer;
  mRow: Integer;
begin
  DefaultDraw := True;
  TAtlasUiTheme.RowColors(Sender.Canvas, FList, Item.Selected, False);
  mRow := FList.RowOf(Item);
  mCell := SubItem - cFixedColumns;
  if (mRow <= High(FShown)) and (mCell >= 0) and (mCell <= High(FShown[mRow].Cells)) and
    FShown[mRow].Cells[mCell].Differs and not Item.Selected then
  begin
    Sender.Canvas.Font.Style := [fsBold];
    Sender.Canvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Warn);
  end;
end;

end.
