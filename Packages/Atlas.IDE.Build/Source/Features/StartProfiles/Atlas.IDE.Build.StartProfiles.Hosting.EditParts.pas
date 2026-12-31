/// <summary>Bausteine des Dialogs „Startprofile bearbeiten“: Liste der Profile und Felder des gewählten
/// Profils.</summary>
/// <remarks>
/// Bausteine des Dialogs „Startprofile bearbeiten“ (#2300): die Liste der Profile (Name, Quelle, Aufgabe vor dem
/// Start, Aufgabe nach dem Ende) und die Felder des gewählten Profils (fünf Eingabefelder, zwei Auswahllisten mit den
/// Projektaufgaben). Beide lesen den Stand aus IAtlasStartEditModel; die Felder schreiben Änderungen dorthin und
/// melden sie (OnEdited), die Liste meldet die gewählte Zeile (OnPick). Den Rahmen, die Knöpfe und das Zusammenspiel
/// baut TAtlasStartEditDialog (Atlas.IDE.Build.StartProfiles.Hosting.EditDialog).</remarks>
unit Atlas.IDE.Build.StartProfiles.Hosting.EditParts;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Vcl.Controls.ListView,
  Atlas.IDE.Build.StartProfiles.Edit.Contract;

type
  /// <summary>Zeile AIndex der Liste ist gewählt; -1, wenn es keine Zeile gibt.</summary>
  TAtlasStartEditPick = procedure(AIndex: Integer) of object;

  /// <summary>Liste der Profile des Projekts: Name, Quelle, Aufgabe vor dem Start, Aufgabe nach dem Ende. Die Zeilen
  /// folgen dem Modell Zeile für Zeile.</summary>
  TAtlasStartEditList = class(TAtlasListView)
  public const
    cHeight = 150;
    cNameColumn = 170;
    cSourceColumn = 90;
    cBeforeColumn = 200;
    cAfterColumnMin = 120;
  private
    FModel: IAtlasStartEditModel;
    FTexts: TAtlasStartEditDialogTexts;
    /// <summary>Die Liste setzt Zeilen und Auswahl selbst: Dann geht keine Wahl nach außen.</summary>
    FUpdating: Boolean;
    FOnPick: TAtlasStartEditPick;
    /// <summary>Meldet die gewählte Zeile über OnPick, außer während die Liste sich füllt.</summary>
    procedure ItemSelected(Sender: TObject; AItem: TListItem; ASelected: Boolean);
    /// <summary>Hängt eine leere Zeile mit allen Spalten an.</summary>
    procedure AppendItem;
  public
    /// <summary>Liste unter ADialog an der Oberkante ATop (Gerätepixel, ADialog.NextTop), mit Spalten.</summary>
    constructor CreateList(ADialog: TAtlasDialog; ATop: Integer; const AModel: IAtlasStartEditModel;
      const ATexts: TAtlasStartEditDialogTexts);
    /// <summary>Alle Zeilen des Modells anlegen und die erste wählen.</summary>
    procedure Fill;
    /// <summary>Spalten der Zeile AIndex aus dem Modell.</summary>
    procedure UpdateRow(AIndex: Integer);
    /// <summary>Zeile AIndex, die das Modell eben angelegt hat, ans Ende setzen (ohne sie zu wählen).</summary>
    procedure AppendRow(AIndex: Integer);
    /// <summary>Entfernt die Zeile AIndex, ohne OnPick auszulösen.</summary>
    procedure RemoveRow(AIndex: Integer);
    /// <summary>Zeile AIndex wählen und OnPick rufen; -1 ruft nur OnPick (keine Zeile).</summary>
    procedure Pick(AIndex: Integer);
    /// <summary>Gewählte Zeile; -1 ohne.</summary>
    function Current: Integer;
    /// <summary>Meldet die gewählte Zeile.</summary>
    property OnPick: TAtlasStartEditPick read FOnPick write FOnPick;
  end;

  /// <summary>Felder des gewählten Profils unter der Liste: Name, Parameter, Arbeitsordner, Host-Anwendung, Umgebung,
  /// Aufgaben vor dem Start und nach dem Ende, Logdateien. Ein gemeinsames Profil zeigt sie gesperrt.</summary>
  TAtlasStartEditFields = class(TComponent)
  public const
    cRowHeight = 28;
    cComboWidth = 250;
    cLabelGap = 8;
  private
    FDialog: TAtlasDialog;
    FModel: IAtlasStartEditModel;
    FTexts: TAtlasStartEditDialogTexts;
    FName: TEdit;
    FParameters: TEdit;
    FWorkingDir: TEdit;
    FHost: TEdit;
    FEnvironment: TEdit;
    FBefore: TComboBox;
    FAfter: TComboBox;
    /// <summary>Feld „Logdateien“.</summary>
    FLogFiles: TEdit;
    FLabelWidth: Integer;
    /// <summary>Gezeigte Zeile; -1 ohne.</summary>
    FIndex: Integer;
    FEditable: Boolean;
    /// <summary>Die Felder setzen sich selbst: Änderungsmeldungen gehen dann nicht ans Modell.</summary>
    FUpdating: Boolean;
    FOnEdited: TNotifyEvent;
    procedure MeasureLabels;
    function NewRow(const ACaption: string): TPanel;
    /// <summary>Neue Zeile mit Beschriftung ACaption und Eingabefeld, auf Wunsch in Festbreitenschrift.</summary>
    function NewEdit(const ACaption: string; AMonospace: Boolean): TEdit;
    /// <summary>Neue Zeile mit Beschriftung ACaption und Auswahlliste der Projektaufgaben.</summary>
    function NewTaskCombo(const ACaption: string): TComboBox;
    procedure FillTasks(ACombo: TComboBox; const AValue: string; AMissing: Boolean);
    function TaskValue(ACombo: TComboBox; const ACurrent: string): string;
    /// <summary>Schreibt das geänderte Eingabefeld ins Modell und meldet die Änderung.</summary>
    procedure EditChange(Sender: TObject);
    /// <summary>Schreibt die geänderte Aufgabe vor dem Start bzw. nach dem Ende ins Modell und meldet die
    /// Änderung.</summary>
    procedure TaskChange(Sender: TObject);
  public
    /// <summary>Die acht Zeilen unter dem bisher Untersten von ADialog anlegen.</summary>
    constructor CreateFields(ADialog: TAtlasDialog; const AModel: IAtlasStartEditModel;
      const ATexts: TAtlasStartEditDialogTexts);
    /// <summary>Felder für die Zeile AIndex setzen (-1 = keine: leer und gesperrt).</summary>
    procedure ShowRow(AIndex: Integer);
    /// <summary>Cursor in den Namen setzen und ihn markieren, wenn er sich ändern lässt.</summary>
    procedure FocusName;
    /// <summary>Die gezeigte Zeile ist persönlich und lässt sich ändern.</summary>
    property Editable: Boolean read FEditable;
    /// <summary>Eingabefeld des Namens.</summary>
    property NameEdit: TEdit read FName;
    /// <summary>Eingabefeld der Parameter.</summary>
    property ParametersEdit: TEdit read FParameters;
    /// <summary>Eingabefeld des Arbeitsordners.</summary>
    property WorkingDirEdit: TEdit read FWorkingDir;
    /// <summary>Eingabefeld der Host-Anwendung.</summary>
    property HostEdit: TEdit read FHost;
    /// <summary>Eingabefeld der Umgebung.</summary>
    property EnvironmentEdit: TEdit read FEnvironment;
    /// <summary>Auswahl der Aufgabe vor dem Start.</summary>
    property BeforeCombo: TComboBox read FBefore;
    /// <summary>Auswahl der Aufgabe nach dem Ende.</summary>
    property AfterCombo: TComboBox read FAfter;
    /// <summary>Eingabefeld der Logdateien (#4002).</summary>
    property LogFilesEdit: TEdit read FLogFiles;
    /// <summary>Der Anwender hat ein Feld geändert; das Modell steht schon.</summary>
    property OnEdited: TNotifyEvent read FOnEdited write FOnEdited;
  end;

implementation

uses
  System.SysUtils;

const
  cMonospaceFont = 'Consolas';
  // Schriftgröße der Felder mit Programmtext in Punkt.
  cMonospaceSize = 9;
  // Stellung des Eintrags „keine Aufgabe“ in den Auswahllisten.
  cNoTaskIndex = 0;
  // Zahl der Spalten rechts vom Namen (Quelle, vor dem Start, nach dem Ende).
  cSubItemCount = 3;
  cAfterColumn = 3;

{ Texte der Liste }

function SourceText(const ATexts: TAtlasStartEditDialogTexts; const ARow: TAtlasStartEditRow): string;
begin
  if ARow.Team then
  begin
    Result := ATexts.SourceTeam;
  end
  else
  begin
    Result := ATexts.SourcePersonal;
  end;
end;

function TaskText(const ATexts: TAtlasStartEditDialogTexts; const AName: string): string;
begin
  Result := AName;
  if Result = '' then
  begin
    Result := ATexts.Empty;
  end;
end;

{ TAtlasStartEditList }

constructor TAtlasStartEditList.CreateList(ADialog: TAtlasDialog; ATop: Integer;
  const AModel: IAtlasStartEditModel; const ATexts: TAtlasStartEditDialogTexts);
begin
  inherited Create(ADialog);
  FModel := AModel;
  FTexts := ATexts;
  // Lage vor Align und Parent: Sonst ordnet die VCL alTop-Zeilen beim Anlegen des Fensters nach der vorläufigen
  // Lage und kann die Reihenfolge vertauschen.
  Top := ATop;
  Height := ScaleValue(cHeight);
  AlignWithMargins := True;
  Margins.SetBounds(ScaleValue(TAtlasDialog.cRowGap), ScaleValue(TAtlasDialog.cRowGap div 2),
    ScaleValue(TAtlasDialog.cRowGap), 0);
  Align := alTop;
  Parent := ADialog;
  ViewStyle := vsReport;
  ReadOnly := True;
  RowSelect := True;
  HideSelection := False;
  AddColumn(ATexts.ColumnName, cNameColumn);
  AddColumn(ATexts.ColumnSource, cSourceColumn);
  AddColumn(ATexts.ColumnBefore, cBeforeColumn);
  AddColumn(ATexts.ColumnAfter, cAfterColumnMin);
  FillColumn(cAfterColumn, cAfterColumnMin);
end;

procedure TAtlasStartEditList.AppendItem;
var
  mIndex: Integer;
  mItem: TListItem;
begin
  mItem := Items.Add;
  for mIndex := 1 to cSubItemCount do
  begin
    mItem.SubItems.Add('');
  end;
end;

procedure TAtlasStartEditList.Fill;
var
  mIndex: Integer;
begin
  FUpdating := True;
  try
    Items.BeginUpdate;
    try
      for mIndex := 0 to FModel.Count - 1 do
      begin
        AppendItem;
        UpdateRow(mIndex);
      end;
    finally
      Items.EndUpdate;
    end;
  finally
    FUpdating := False;
  end;
  OnSelectItem := ItemSelected;
  if Items.Count > 0 then
  begin
    Pick(0);
  end
  else
  begin
    Pick(-1);
  end;
end;

procedure TAtlasStartEditList.UpdateRow(AIndex: Integer);
var
  mItem: TListItem;
  mRow: TAtlasStartEditRow;
begin
  mItem := Items[AIndex];
  mRow := FModel.Row(AIndex);
  mItem.Caption := mRow.Name;
  mItem.SubItems[0] := SourceText(FTexts, mRow);
  mItem.SubItems[1] := TaskText(FTexts, mRow.Before);
  mItem.SubItems[2] := TaskText(FTexts, mRow.After);
end;

procedure TAtlasStartEditList.AppendRow(AIndex: Integer);
begin
  FUpdating := True;
  try
    AppendItem;
    UpdateRow(AIndex);
  finally
    FUpdating := False;
  end;
end;

procedure TAtlasStartEditList.RemoveRow(AIndex: Integer);
begin
  FUpdating := True;
  try
    Items.Delete(AIndex);
  finally
    FUpdating := False;
  end;
end;

procedure TAtlasStartEditList.Pick(AIndex: Integer);
begin
  if AIndex >= 0 then
  begin
    // Die Auswahl löst OnSelectItem aus; gemeldet wird nur einmal, unten.
    FUpdating := True;
    try
      Items[AIndex].Selected := True;
      Items[AIndex].Focused := True;
      Items[AIndex].MakeVisible(False);
    finally
      FUpdating := False;
    end;
  end;
  if Assigned(FOnPick) then
  begin
    FOnPick(AIndex);
  end;
end;

function TAtlasStartEditList.Current: Integer;
begin
  Result := -1;
  if Selected <> nil then
  begin
    Result := Selected.Index;
  end;
end;

procedure TAtlasStartEditList.ItemSelected(Sender: TObject; AItem: TListItem; ASelected: Boolean);
begin
  if ASelected and not FUpdating and Assigned(FOnPick) then
  begin
    FOnPick(AItem.Index);
  end;
end;

{ TAtlasStartEditFields }

constructor TAtlasStartEditFields.CreateFields(ADialog: TAtlasDialog; const AModel: IAtlasStartEditModel;
  const ATexts: TAtlasStartEditDialogTexts);
begin
  inherited Create(ADialog);
  FDialog := ADialog;
  FModel := AModel;
  FTexts := ATexts;
  FIndex := -1;
  MeasureLabels;
  FName := NewEdit(ATexts.LabelName, False);
  FParameters := NewEdit(ATexts.LabelParameters, True);
  FWorkingDir := NewEdit(ATexts.LabelWorkingDir, True);
  FHost := NewEdit(ATexts.LabelHost, True);
  FEnvironment := NewEdit(ATexts.LabelEnvironment, True);
  FBefore := NewTaskCombo(ATexts.LabelBefore);
  FAfter := NewTaskCombo(ATexts.LabelAfter);
  FLogFiles := NewEdit(ATexts.LabelLogFiles, True);
  FLogFiles.TextHint := ATexts.HintLogFiles;
  FLogFiles.Hint := ATexts.HintLogFiles;
  FLogFiles.ShowHint := True;
end;

/// <summary>Beschriftungsspalte so breit wie die längste Beschriftung.</summary>
procedure TAtlasStartEditFields.MeasureLabels;
var
  mCaption: string;
begin
  FLabelWidth := 0;
  for mCaption in TArray<string>.Create(FTexts.LabelName, FTexts.LabelParameters, FTexts.LabelWorkingDir,
    FTexts.LabelHost, FTexts.LabelEnvironment, FTexts.LabelBefore, FTexts.LabelAfter, FTexts.LabelLogFiles) do
  begin
    if TAtlasDialog.TextWidth(FDialog.Font, mCaption) > FLabelWidth then
    begin
      FLabelWidth := TAtlasDialog.TextWidth(FDialog.Font, mCaption);
    end;
  end;
end;

/// <summary>Zeile mit Beschriftung rechtsbündig in der Beschriftungsspalte.</summary>
function TAtlasStartEditFields.NewRow(const ACaption: string): TPanel;
var
  mLabel: TLabel;
begin
  Result := FDialog.AddRow(cRowHeight);
  mLabel := FDialog.AddLabel(Result, ACaption);
  mLabel.ShowAccelChar := False;
  mLabel.AutoSize := False;
  mLabel.Alignment := taRightJustify;
  mLabel.Width := FLabelWidth;
end;

function TAtlasStartEditFields.NewEdit(const ACaption: string; AMonospace: Boolean): TEdit;
var
  mRow: TPanel;
begin
  mRow := NewRow(ACaption);
  Result := TEdit.Create(FDialog);
  Result.Parent := mRow;
  Result.Left := FLabelWidth + FDialog.ScaleValue(cLabelGap);
  Result.Top := 0;
  if AMonospace then
  begin
    Result.Font.Name := cMonospaceFont;
    Result.Font.Size := cMonospaceSize;
  end;
  Result.OnChange := EditChange;
  FDialog.FitRight(Result);
end;

function TAtlasStartEditFields.NewTaskCombo(const ACaption: string): TComboBox;
var
  mRow: TPanel;
begin
  mRow := NewRow(ACaption);
  Result := TComboBox.Create(FDialog);
  Result.Parent := mRow;
  Result.Style := csDropDownList;
  Result.Left := FLabelWidth + FDialog.ScaleValue(cLabelGap);
  Result.Top := 0;
  Result.Width := FDialog.ScaleValue(cComboWidth);
  Result.OnChange := TaskChange;
end;

/// <summary>Auswahlliste mit „keine“, den Projektaufgaben und, wenn AValue keine davon ist, AValue als fehlende
/// Aufgabe am Ende; AValue steht gewählt.</summary>
procedure TAtlasStartEditFields.FillTasks(ACombo: TComboBox; const AValue: string; AMissing: Boolean);
var
  mTasks: TArray<string>;
  mTask: string;
  mIndex: Integer;
begin
  mTasks := FModel.Tasks;
  ACombo.Items.BeginUpdate;
  try
    ACombo.Items.Clear;
    ACombo.Items.Add(FTexts.NoTask);
    for mTask in mTasks do
    begin
      ACombo.Items.Add(mTask);
    end;
    if AMissing then
    begin
      ACombo.Items.Add(Format(FTexts.MissingEntry, [AValue]));
    end;
  finally
    ACombo.Items.EndUpdate;
  end;
  ACombo.ItemIndex := cNoTaskIndex;
  if AMissing then
  begin
    ACombo.ItemIndex := ACombo.Items.Count - 1;
    Exit;
  end;
  for mIndex := 0 to High(mTasks) do
  begin
    if SameText(mTasks[mIndex], AValue) then
    begin
      ACombo.ItemIndex := mIndex + 1;
    end;
  end;
end;

/// <summary>Aufgabe der gewählten Zeile der Auswahlliste; bei der fehlenden Aufgabe am Ende bleibt ACurrent.
/// </summary>
function TAtlasStartEditFields.TaskValue(ACombo: TComboBox; const ACurrent: string): string;
var
  mTasks: TArray<string>;
begin
  mTasks := FModel.Tasks;
  Result := ACurrent;
  if ACombo.ItemIndex = cNoTaskIndex then
  begin
    Result := '';
  end
  else if (ACombo.ItemIndex > 0) and (ACombo.ItemIndex <= Length(mTasks)) then
  begin
    Result := mTasks[ACombo.ItemIndex - 1];
  end;
end;

procedure TAtlasStartEditFields.ShowRow(AIndex: Integer);
var
  mRow: TAtlasStartEditRow;
begin
  FUpdating := True;
  try
    FIndex := AIndex;
    mRow := Default(TAtlasStartEditRow);
    if AIndex >= 0 then
    begin
      mRow := FModel.Row(AIndex);
    end;
    FName.Text := mRow.Name;
    FParameters.Text := mRow.Parameters;
    FWorkingDir.Text := mRow.WorkingDir;
    FHost.Text := mRow.Host;
    FEnvironment.Text := mRow.Environment;
    FillTasks(FBefore, mRow.Before, mRow.BeforeMissing);
    FillTasks(FAfter, mRow.After, mRow.AfterMissing);
    FLogFiles.Text := mRow.LogFiles;
    FEditable := (AIndex >= 0) and not mRow.Team;
    FName.Enabled := FEditable;
    FParameters.Enabled := FEditable;
    FWorkingDir.Enabled := FEditable;
    FHost.Enabled := FEditable;
    FEnvironment.Enabled := FEditable;
    FBefore.Enabled := FEditable;
    FAfter.Enabled := FEditable;
    FLogFiles.Enabled := FEditable;
  finally
    FUpdating := False;
  end;
end;

procedure TAtlasStartEditFields.FocusName;
begin
  if FName.Enabled and FName.CanFocus and FDialog.Showing then
  begin
    FName.SetFocus;
    FName.SelectAll;
  end;
end;

procedure TAtlasStartEditFields.EditChange(Sender: TObject);
var
  mField: TAtlasStartEditField;
begin
  if FUpdating or (FIndex < 0) then
  begin
    Exit;
  end;
  if Sender = FName then
  begin
    mField := TAtlasStartEditField.Name;
  end
  else if Sender = FParameters then
  begin
    mField := TAtlasStartEditField.Parameters;
  end
  else if Sender = FWorkingDir then
  begin
    mField := TAtlasStartEditField.WorkingDir;
  end
  else if Sender = FHost then
  begin
    mField := TAtlasStartEditField.Host;
  end
  else if Sender = FLogFiles then
  begin
    mField := TAtlasStartEditField.LogFiles;
  end
  else
  begin
    mField := TAtlasStartEditField.Environment;
  end;
  FModel.SetField(FIndex, mField, (Sender as TEdit).Text);
  if Assigned(FOnEdited) then
  begin
    FOnEdited(Self);
  end;
end;

procedure TAtlasStartEditFields.TaskChange(Sender: TObject);
var
  mRow: TAtlasStartEditRow;
begin
  if FUpdating or (FIndex < 0) then
  begin
    Exit;
  end;
  mRow := FModel.Row(FIndex);
  if Sender = FBefore then
  begin
    FModel.SetField(FIndex, TAtlasStartEditField.Before, TaskValue(FBefore, mRow.Before));
  end
  else
  begin
    FModel.SetField(FIndex, TAtlasStartEditField.After, TaskValue(FAfter, mRow.After));
  end;
  if Assigned(FOnEdited) then
  begin
    FOnEdited(Self);
  end;
end;

end.
