/// <summary>Modaler Dialog „Alle Kombinationen bauen“ (VCL, im Code gebaut): Ergebnis je Kombination und ihre Meldungen
/// mit Sprung.</summary>
/// <remarks>
/// Modaler Dialog „Alle Kombinationen bauen“ (#553), reine VCL, im Code gebaut:
/// - Oben eine Zeile je Kombination: Ergebnis, Dauer, Zahl der Fehler, Warnungen und Hinweise und wie viele Meldungen
///   nur in dieser Kombination vorkommen.
/// - Darunter die Meldungen der gewählten Kombination; eine Meldung, die nur dort vorkommt, trägt vorn eine Marke.
///   Doppelklick oder „Zur Stelle“ schließt den Dialog und springt zur Stelle der Meldung.</remarks>
unit Atlas.IDE.Build.Matrix.Hosting.Dialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Framework.MatrixRows.Matrix,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasMatrixDialog = class(TAtlasDialog)
  private
    FRows: TArray<TAtlasMatrixRow>;
    FResults: TAtlasListView;
    FMessages: TAtlasListView;
    FNote: TAtlasNoteLabel;
    FJump: TButton;
    FJumpTo: TAtlasCompilerMessage;
    FHasJump: Boolean;
    /// <summary>Legt die Liste der Ergebnisse und die der Meldungen an.</summary>
    procedure BuildLists;
    /// <summary>Legt die Spalten der Ergebnisliste an.</summary>
    procedure FillResultColumns;
    /// <summary>Legt die Spalten der Meldungsliste an.</summary>
    procedure FillMessageColumns;
    /// <summary>Füllt die Ergebnisliste mit einer Zeile je Kombination.</summary>
    procedure FillResults;
    /// <summary>Füllt die Meldungen der Kombination ARow; Meldungen, die nur dort vorkommen, tragen die
    /// Marke.</summary>
    procedure FillMessages(ARow: Integer);
    /// <summary>Zeigt zur Kombination ARow den Grund, warum sie nicht gebaut wurde, oder die Zahl der Meldungen nur
    /// dort.</summary>
    procedure ShowNote(ARow: Integer);
    /// <summary>Schaltet „Zur Stelle“ nach der gewählten Meldung frei.</summary>
    procedure UpdateJump;
    /// <summary>Merkt die gewählte Meldung als Sprungziel und schließt den Dialog.</summary>
    procedure JumpSelected;
    /// <summary>Springt zur gewählten Meldung.</summary>
    procedure JumpClick(Sender: TObject);
    /// <summary>Kombination gewählt: zeigt ihre Meldungen und den Hinweis.</summary>
    procedure ResultSelected(Sender: TObject; AItem: TListItem; ASelected: Boolean);
    /// <summary>Meldung gewählt: „Zur Stelle“ neu freischalten.</summary>
    procedure MessageSelected(Sender: TObject; AItem: TListItem; ASelected: Boolean);
    /// <summary>Doppelklick springt zur gewählten Meldung.</summary>
    procedure MessageDblClick(Sender: TObject);
    /// <summary>Gewählte Meldung in AMessage; False ohne Auswahl.</summary>
    function SelectedMessage(out AMessage: TAtlasCompilerMessage): Boolean;
    /// <summary>Index der gewählten Kombination; -1 ohne Auswahl.</summary>
    function ShownRow: Integer;
  public
    /// <summary>Baut den Dialog mit den Ergebnissen ARows.</summary>
    constructor CreateDialog(AOwner: TComponent; const ARows: TArray<TAtlasMatrixRow>);
    /// <summary>Kombination AIndex wählen wie durch einen Klick.</summary>
    procedure SelectRow(AIndex: Integer);
    /// <summary>Meldung AIndex der gewählten Kombination wählen.</summary>
    procedure SelectMessage(AIndex: Integer);
    /// <summary>Zur gewählten Meldung springen (schließt den Dialog).</summary>
    procedure PressJump;
    /// <summary>Wurde ein Sprungziel gewählt?</summary>
    function HasJump: Boolean;
    /// <summary>Meldung, zu der Atlas nach dem Schließen springt; nur mit HasJump.</summary>
    function JumpTarget: TAtlasCompilerMessage;
    /// <summary>Zahl der Kombinationen in der oberen Liste.</summary>
    function RowCount: Integer;
    /// <summary>Zahl der Meldungen in der unteren Liste.</summary>
    function MessageCount: Integer;
    /// <summary>Ist die Meldung AIndex der unteren Liste als „nur hier“ markiert?</summary>
    function MessageMarked(AIndex: Integer): Boolean;
    /// <summary>Gezeigter Hinweis unter den Listen.</summary>
    function NoteText: string;
    /// <summary>Text der Spalte AColumn der Kombination AIndex (0 = Kombination).</summary>
    function ResultText(AIndex, AColumn: Integer): string;
  end;

implementation

uses
  Atlas.Vcl.Controls.ListView.Rows,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Build.Matrix.Hosting.Texts;

const
  cNone = -1;
  cMarkedColumn = 0;
  // Logische Pixel bei 96 dpi.
  cDialogWidth = 860;
  cResultsHeight = 150;
  cMessagesHeight = 230;
  cNoteHeight = 40;
  cNameColumnWidth = 150;
  cStateColumnWidth = 110;
  cNumberColumnWidth = 80;
  cMarkColumnWidth = 40;
  cKindColumnWidth = 80;
  cFileColumnWidth = 160;
  cLineColumnWidth = 60;
  cTextColumnWidth = 440;
  cMark = '●';

{ TAtlasMatrixDialog }

constructor TAtlasMatrixDialog.CreateDialog(AOwner: TComponent; const ARows: TArray<TAtlasMatrixRow>);
var
  mButtons: TAtlasButtonRow;
begin
  FRows := ARows;
  inherited CreateDialog(AOwner, TAtlasMatrixStrings.Text(TAtlasMatrixTextId.Title), cDialogWidth);
  BuildLists;
  FNote := AddNote(cNoteHeight);
  FNote.ShowAccelChar := False;
  mButtons := AddButtonRow;
  FJump := mButtons.AddButton(TAtlasMatrixStrings.Text(TAtlasMatrixTextId.Jump), TAtlasButtonKind.Default);
  FJump.OnClick := JumpClick;
  mButtons.AddButton(TAtlasMatrixStrings.Text(TAtlasMatrixTextId.Close), TAtlasButtonKind.Cancel);
  FitHeight;
  AllowResize(FMessages.Parent);
  FillResultColumns;
  FillMessageColumns;
  FillResults;
  if Length(FRows) > 0 then
  begin
    SelectRow(0);
  end;
  ShowNote(ShownRow);
  UpdateJump;
  ActiveControl := FResults;
end;

procedure TAtlasMatrixDialog.BuildLists;
var
  mResultsRow, mMessagesRow: TWinControl;
begin
  mResultsRow := AddRow(cResultsHeight);
  FResults := TAtlasListView.Create(Self);
  FResults.Sortable := True;
  FResults.ViewStyle := vsReport;
  FResults.ReadOnly := True;
  FResults.RowSelect := True;
  FResults.HideSelection := False;
  FResults.Align := alClient;
  FResults.Parent := mResultsRow;
  FResults.OnSelectItem := ResultSelected;
  mMessagesRow := AddRow(cMessagesHeight);
  FMessages := TAtlasListView.Create(Self);
  FMessages.ViewStyle := vsReport;
  FMessages.ReadOnly := True;
  FMessages.RowSelect := True;
  FMessages.HideSelection := False;
  FMessages.Align := alClient;
  FMessages.Parent := mMessagesRow;
  FMessages.OnSelectItem := MessageSelected;
  FMessages.OnDblClick := MessageDblClick;
end;

procedure TAtlasMatrixDialog.FillResultColumns;
begin
  FResults.HandleNeeded;
  FResults.Columns.BeginUpdate;
  try
    FResults.Columns.Clear;
    FResults.AddColumn(TAtlasMatrixStrings.Text(TAtlasMatrixTextId.ColumnCombination), cNameColumnWidth);
    FResults.AddColumn(TAtlasMatrixStrings.Text(TAtlasMatrixTextId.ColumnResult), cStateColumnWidth);
    FResults.AddColumn(TAtlasMatrixStrings.Text(TAtlasMatrixTextId.ColumnDuration), cNumberColumnWidth);
    FResults.AddColumn(TAtlasMatrixStrings.Text(TAtlasMatrixTextId.ColumnErrors), cNumberColumnWidth);
    FResults.AddColumn(TAtlasMatrixStrings.Text(TAtlasMatrixTextId.ColumnWarnings), cNumberColumnWidth);
    FResults.AddColumn(TAtlasMatrixStrings.Text(TAtlasMatrixTextId.ColumnHints), cNumberColumnWidth);
    FResults.AddColumn(TAtlasMatrixStrings.Text(TAtlasMatrixTextId.ColumnOnlyHere), cNumberColumnWidth);
  finally
    FResults.Columns.EndUpdate;
  end;
end;

procedure TAtlasMatrixDialog.FillMessageColumns;
begin
  FMessages.HandleNeeded;
  FMessages.Columns.BeginUpdate;
  try
    FMessages.Columns.Clear;
    FMessages.AddColumn(TAtlasMatrixStrings.Text(TAtlasMatrixTextId.ColumnMark), cMarkColumnWidth);
    FMessages.AddColumn(TAtlasMatrixStrings.Text(TAtlasMatrixTextId.ColumnSeverity), cKindColumnWidth);
    FMessages.AddColumn(TAtlasMatrixStrings.Text(TAtlasMatrixTextId.ColumnFile), cFileColumnWidth);
    FMessages.AddColumn(TAtlasMatrixStrings.Text(TAtlasMatrixTextId.ColumnLine), cLineColumnWidth);
    FMessages.AddColumn(TAtlasMatrixStrings.Text(TAtlasMatrixTextId.ColumnText), cTextColumnWidth);
  finally
    FMessages.Columns.EndUpdate;
  end;
end;

procedure TAtlasMatrixDialog.FillResults;
var
  mIndex: Integer;
  mItem: TListItem;
begin
  FResults.HandleNeeded;
  FResults.Items.BeginUpdate;
  try
    FResults.Items.Clear;
    for mIndex := 0 to High(FRows) do
    begin
      mItem := FResults.Items.Add;
      mItem.Caption := TAtlasBuildMatrix.Caption(FRows[mIndex].Combo);
      mItem.SubItems.Add(TAtlasMatrixStrings.StateText(FRows[mIndex].State));
      mItem.SubItems.Add(TAtlasMatrixStrings.DurationText(FRows[mIndex].DurationMs));
      mItem.SubItems.Add(IntToStr(FRows[mIndex].Errors));
      mItem.SubItems.Add(IntToStr(FRows[mIndex].Warnings));
      mItem.SubItems.Add(IntToStr(FRows[mIndex].Hints));
      mItem.SubItems.Add(IntToStr(FRows[mIndex].OnlyHereCount));
    end;
  finally
    FResults.Items.EndUpdate;
    FResults.Resort;
  end;
end;

function TAtlasMatrixDialog.ShownRow: Integer;
begin
  Result := FResults.SelectedRow;
  if (Result < 0) or (Result > High(FRows)) then
  begin
    Result := cNone;
  end;
end;

procedure TAtlasMatrixDialog.FillMessages(ARow: Integer);
var
  mIndex: Integer;
  mItem: TListItem;
  mMessage: TAtlasCompilerMessage;
  mMark: string;
begin
  FMessages.HandleNeeded;
  FMessages.Items.BeginUpdate;
  try
    FMessages.Items.Clear;
    if ARow = cNone then
    begin
      Exit;
    end;
    for mIndex := 0 to High(FRows[ARow].Messages) do
    begin
      mMessage := FRows[ARow].Messages[mIndex];
      // Info (etwa „Compiling“) gehört nicht in die Liste.
      if TAtlasMatrixStrings.SeverityText(mMessage.Severity) = '' then
      begin
        Continue;
      end;
      mMark := '';
      if (mIndex <= High(FRows[ARow].OnlyHere)) and FRows[ARow].OnlyHere[mIndex] then
      begin
        mMark := cMark;
      end;
      mItem := FMessages.Items.Add;
      mItem.Caption := mMark;
      mItem.SubItems.Add(TAtlasMatrixStrings.SeverityText(mMessage.Severity));
      mItem.SubItems.Add(ExtractFileName(mMessage.FileName.Replace('/', PathDelim)));
      mItem.SubItems.Add(IntToStr(mMessage.Line));
      mItem.SubItems.Add(mMessage.Text);
      mItem.Data := Pointer(NativeInt(mIndex));
    end;
  finally
    FMessages.Items.EndUpdate;
  end;
end;

procedure TAtlasMatrixDialog.ShowNote(ARow: Integer);
begin
  if (ARow <> cNone) and (FRows[ARow].State = TAtlasMatrixState.NotBuilt) then
  begin
    FNote.ShowNote(FRows[ARow].Reason, TAtlasSignalKind.Warn);
  end
  else if (ARow <> cNone) and (FRows[ARow].OnlyHereCount > 0) then
  begin
    FNote.ShowNote(TAtlasMatrixStrings.Fmt(TAtlasMatrixTextId.NoteOnlyHere, [FRows[ARow].OnlyHereCount]),
      TAtlasSignalKind.Warn);
  end
  else
  begin
    FNote.ShowNote(TAtlasMatrixStrings.Text(TAtlasMatrixTextId.Note), TAtlasSignalKind.Info);
  end;
end;

function TAtlasMatrixDialog.NoteText: string;
begin
  Result := FNote.Caption;
end;

function TAtlasMatrixDialog.SelectedMessage(out AMessage: TAtlasCompilerMessage): Boolean;
var
  mRow, mIndex: Integer;
begin
  AMessage := Default(TAtlasCompilerMessage);
  Result := False;
  mRow := ShownRow;
  if (mRow = cNone) or (FMessages.Selected = nil) then
  begin
    Exit;
  end;
  mIndex := Integer(NativeInt(FMessages.Selected.Data));
  if (mIndex >= 0) and (mIndex <= High(FRows[mRow].Messages)) then
  begin
    AMessage := FRows[mRow].Messages[mIndex];
    Result := AMessage.FileName <> '';
  end;
end;

procedure TAtlasMatrixDialog.UpdateJump;
var
  mMessage: TAtlasCompilerMessage;
begin
  FJump.Enabled := SelectedMessage(mMessage);
end;

procedure TAtlasMatrixDialog.JumpSelected;
begin
  if SelectedMessage(FJumpTo) then
  begin
    FHasJump := True;
    ModalResult := mrOk;
  end;
end;

procedure TAtlasMatrixDialog.SelectRow(AIndex: Integer);
begin
  FResults.HandleNeeded;
  if (AIndex >= 0) and (AIndex < FResults.Items.Count) then
  begin
    FResults.SelectDataRow(AIndex);
  end;
  FillMessages(ShownRow);
  ShowNote(ShownRow);
  UpdateJump;
end;

procedure TAtlasMatrixDialog.SelectMessage(AIndex: Integer);
begin
  FMessages.HandleNeeded;
  if (AIndex >= 0) and (AIndex < FMessages.Items.Count) then
  begin
    FMessages.ItemIndex := AIndex;
  end;
  UpdateJump;
end;

procedure TAtlasMatrixDialog.PressJump;
begin
  JumpSelected;
end;

function TAtlasMatrixDialog.HasJump: Boolean;
begin
  Result := FHasJump;
end;

function TAtlasMatrixDialog.JumpTarget: TAtlasCompilerMessage;
begin
  Result := FJumpTo;
end;

function TAtlasMatrixDialog.RowCount: Integer;
begin
  Result := FResults.Items.Count;
end;

function TAtlasMatrixDialog.MessageCount: Integer;
begin
  Result := FMessages.Items.Count;
end;

function TAtlasMatrixDialog.MessageMarked(AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex < FMessages.Items.Count) and
    (FMessages.Items[AIndex].Caption = cMark);
end;

function TAtlasMatrixDialog.ResultText(AIndex, AColumn: Integer): string;
var
  mItem: TListItem;
begin
  // AIndex ist die Zeile der Daten, nicht die Anzeigeposition der sortierten Liste (#3878).
  Result := '';
  mItem := TAtlasListRows.FindRow(FResults, AIndex);
  if mItem = nil then
  begin
    Exit;
  end;
  if AColumn = cMarkedColumn then
  begin
    Result := mItem.Caption;
  end
  else if AColumn <= mItem.SubItems.Count then
  begin
    Result := mItem.SubItems[AColumn - 1];
  end;
end;

procedure TAtlasMatrixDialog.JumpClick(Sender: TObject);
begin
  JumpSelected;
end;

procedure TAtlasMatrixDialog.ResultSelected(Sender: TObject; AItem: TListItem; ASelected: Boolean);
begin
  if ASelected then
  begin
    FillMessages(ShownRow);
    ShowNote(ShownRow);
    UpdateJump;
  end;
end;

procedure TAtlasMatrixDialog.MessageSelected(Sender: TObject; AItem: TListItem; ASelected: Boolean);
begin
  UpdateJump;
end;

procedure TAtlasMatrixDialog.MessageDblClick(Sender: TObject);
begin
  JumpSelected;
end;

end.
