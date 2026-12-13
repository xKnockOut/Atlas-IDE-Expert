unit Atlas.IDE.Build.Tasks.Hosting.SetupDialog;

// Dialog „Projektaufgaben einrichten“ (#2298), reine VCL: ein Haken je Kandidat mit Befehl, Gruppe, Muster und
// Hinweis, darunter Gruppe und Muster des markierten Kandidaten zum Ändern, das Ziel (atlas.json der Gruppe oder des
// Projekts) und „vor dem Build: warn“; „Vorschau JSON“ klappt unten das JSON auf, das geschrieben würde.
//   Projektaufgaben einrichten · Atlas.groupproj
//   Gefunden in Tools/ (15) und .github/workflows/package-dependencies.yml
//   [x] pwsh Tools/Check-Delphi12.ps1        check   pwsh
//   [ ] pwsh Tools/Update-ConfigDoc.ps1      other   pwsh
//   Gruppe: [check v]  Muster: [pwsh v]
//   Ziel: [atlas.json neben Atlas.groupproj v]   [x] vor dem Build: warn
//                   [Vorschau JSON] [4 Aufgaben anlegen] [Abbrechen]
// Den Stand führt IAtlasTaskSetupModel (Atlas.IDE.Build.Tasks.Setup.Contract); der Dialog zeigt ihn an und gibt die
// Eingaben zurück. Die Texte kommen als TAtlasTaskSetupDialogTexts herein (Hosting kennt nur Contract). Enter legt
// an, Esc bricht ab.

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Build.Tasks.Setup.Contract;

type
  TAtlasTaskSetupDialog = class(TAtlasDialog)
  public const
    cDialogWidth = 640;
    cListHeight = 230;
    cPreviewHeight = 160;
    cCommandWidth = 330;
    cGroupWidth = 70;
    cMatcherWidth = 80;
    cComboWidth = 110;
    cRowHeight = 28;
  private
    FModel: IAtlasTaskSetupModel;
    FTexts: TAtlasTaskSetupDialogTexts;
    FList: TListView;
    FGroup: TComboBox;
    FMatcher: TComboBox;
    FTarget: TComboBox;
    FBeforeBuild: TCheckBox;
    FPreview: TMemo;
    FPreviewButton: TButton;
    FApply: TButton;
    FButtons: TAtlasButtonRow;
    FUpdating: Boolean;
    procedure BuildHeader(const AFound: string);
    procedure BuildList;
    procedure BuildEditRow;
    procedure BuildTargetRow;
    procedure BuildButtons;
    procedure BuildPreview;
    function NewCombo(AParent: TWinControl; ALeft: Integer): TComboBox;
    procedure FillRows;
    procedure ShowRow(AItem: TListItem);
    procedure UpdateRow(AIndex: Integer);
    procedure UpdateState;
    procedure ListSelectItem(Sender: TObject; AItem: TListItem; ASelected: Boolean);
    procedure ListItemChecked(Sender: TObject; AItem: TListItem);
    procedure GroupChange(Sender: TObject);
    procedure MatcherChange(Sender: TObject);
    procedure TargetChange(Sender: TObject);
    procedure BeforeBuildClick(Sender: TObject);
    procedure PreviewClick(Sender: TObject);
  public
    constructor CreateDialog(AOwner: TComponent; const AModel: IAtlasTaskSetupModel;
      const ATexts: TAtlasTaskSetupDialogTexts; const ATitle, AFound: string);
    /// <summary>Modal zeigen; True nach „Anlegen“, die Eingaben stehen dann in AModel.</summary>
    class function Execute(const AModel: IAtlasTaskSetupModel; const ATexts: TAtlasTaskSetupDialogTexts;
      const ATitle, AFound: string): Boolean; static;
    property List: TListView read FList;
    property ApplyButton: TButton read FApply;
    property PreviewButton: TButton read FPreviewButton;
    property PreviewMemo: TMemo read FPreview;
  end;

implementation

uses
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.ListView.Rows,
  Atlas.IDE.Build.Tasks.Contract;

const
  cMatcherKinds: array[0..4] of TAtlasTaskMatcherKind = (TAtlasTaskMatcherKind.Dcc, TAtlasTaskMatcherKind.Pwsh,
    TAtlasTaskMatcherKind.MsBuild, TAtlasTaskMatcherKind.Generic, TAtlasTaskMatcherKind.None);
  cGroups: array[0..3] of TAtlasTaskGroup = (TAtlasTaskGroup.Check, TAtlasTaskGroup.Build, TAtlasTaskGroup.Test,
    TAtlasTaskGroup.Other);
  // Schriftgröße der Vorschau in Punkt.
  cPreviewFontSize = 9;

function IndexOfGroup(AGroup: TAtlasTaskGroup): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := 0 to High(cGroups) do
  begin
    if cGroups[mIndex] = AGroup then
    begin
      Result := mIndex;
    end;
  end;
end;

function IndexOfMatcher(AKind: TAtlasTaskMatcherKind): Integer;
var
  mIndex: Integer;
begin
  Result := High(cMatcherKinds);
  for mIndex := 0 to High(cMatcherKinds) do
  begin
    if cMatcherKinds[mIndex] = AKind then
    begin
      Result := mIndex;
    end;
  end;
end;

{ TAtlasTaskSetupDialog }

constructor TAtlasTaskSetupDialog.CreateDialog(AOwner: TComponent; const AModel: IAtlasTaskSetupModel;
  const ATexts: TAtlasTaskSetupDialogTexts; const ATitle, AFound: string);
begin
  inherited CreateDialog(AOwner, ATitle, cDialogWidth);
  FModel := AModel;
  FTexts := ATexts;
  KeyPreview := True;
  BuildHeader(AFound);
  BuildList;
  BuildEditRow;
  BuildTargetRow;
  BuildButtons;
  BuildPreview;
  FillRows;
  UpdateState;
  ActiveControl := FList;
end;

/// <summary>Zeile mit dem Fundort; der Titel steht in der Titelleiste.</summary>
procedure TAtlasTaskSetupDialog.BuildHeader(const AFound: string);
var
  mRow: TPanel;
  mLabel: TLabel;
begin
  mRow := AddRow(cRowHeight);
  mLabel := AddLabel(mRow, AFound);
  mLabel.ShowAccelChar := False;
end;

procedure TAtlasTaskSetupDialog.BuildList;
var
  mTop: Integer;
  mColumn: TListColumn;
begin
  mTop := NextTop;
  FList := TAtlasListView.Create(Self);
  FList.Top := mTop;
  FList.Height := ScaleValue(cListHeight);
  FList.AlignWithMargins := True;
  FList.Margins.SetBounds(ScaleValue(cRowGap), ScaleValue(cRowGap div 2), ScaleValue(cRowGap), 0);
  FList.Align := alTop;
  FList.Parent := Self;
  FList.ViewStyle := vsReport;
  FList.Checkboxes := True;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  // Klick auf den Spaltenkopf sortiert (#3878); Zuordnung zum Stand über TAtlasListRows.RowIndexOf.
  TAtlasListView.MakeSortable(FList);
  mColumn := FList.Columns.Add;
  mColumn.Caption := FTexts.ColumnCommand;
  mColumn.Width := ScaleValue(cCommandWidth);
  mColumn := FList.Columns.Add;
  mColumn.Caption := FTexts.ColumnGroup;
  mColumn.Width := ScaleValue(cGroupWidth);
  mColumn := FList.Columns.Add;
  mColumn.Caption := FTexts.ColumnMatcher;
  mColumn.Width := ScaleValue(cMatcherWidth);
  mColumn := FList.Columns.Add;
  mColumn.Caption := FTexts.ColumnNote;
  mColumn.AutoSize := True;
end;

function TAtlasTaskSetupDialog.NewCombo(AParent: TWinControl; ALeft: Integer): TComboBox;
begin
  Result := TComboBox.Create(Self);
  Result.Parent := AParent;
  Result.Style := csDropDownList;
  Result.Left := ScaleValue(ALeft);
  Result.Top := 0;
  Result.Width := ScaleValue(cComboWidth);
end;

/// <summary>Gruppe und Muster des markierten Kandidaten.</summary>
procedure TAtlasTaskSetupDialog.BuildEditRow;
var
  mRow: TPanel;
  mLabel: TLabel;
  mKind: TAtlasTaskMatcherKind;
  mGroup: TAtlasTaskGroup;
begin
  mRow := AddRow(cRowHeight);
  mLabel := AddLabel(mRow, FTexts.GroupLabel);
  FGroup := NewCombo(mRow, 0);
  FGroup.Left := mLabel.Left + mLabel.Width + ScaleValue(cRowGap);
  for mGroup in cGroups do
  begin
    FGroup.Items.Add(FTexts.GroupName(mGroup));
  end;
  FGroup.OnChange := GroupChange;
  mLabel := AddLabel(mRow, FTexts.MatcherLabel);
  mLabel.Left := FGroup.Left + FGroup.Width + ScaleValue(cRowGap * 2);
  FMatcher := NewCombo(mRow, 0);
  FMatcher.Left := mLabel.Left + mLabel.Width + ScaleValue(cRowGap);
  for mKind in cMatcherKinds do
  begin
    FMatcher.Items.Add(FTexts.MatcherName(mKind));
  end;
  FMatcher.OnChange := MatcherChange;
end;

/// <summary>Ziel und „vor dem Build: warn“.</summary>
procedure TAtlasTaskSetupDialog.BuildTargetRow;
var
  mRow: TPanel;
  mLabel: TLabel;
  mCaption: string;
begin
  mRow := AddRow(cRowHeight);
  mLabel := AddLabel(mRow, FTexts.TargetLabel);
  FTarget := NewCombo(mRow, 0);
  FTarget.Left := mLabel.Left + mLabel.Width + ScaleValue(cRowGap);
  FTarget.Width := ScaleValue(cComboWidth * 2);
  FTarget.Items.BeginUpdate;
  try
    for mCaption in FTexts.TargetCaptions do
    begin
      FTarget.Items.Add(mCaption);
    end;
  finally
    FTarget.Items.EndUpdate;
  end;
  FTarget.ItemIndex := FModel.Target;
  FTarget.Enabled := FTarget.Items.Count > 1;
  FTarget.OnChange := TargetChange;
  FBeforeBuild := TCheckBox.Create(Self);
  FBeforeBuild.Parent := mRow;
  FBeforeBuild.Caption := FTexts.BeforeBuildWarn;
  FBeforeBuild.Left := FTarget.Left + FTarget.Width + ScaleValue(cRowGap * 2);
  FBeforeBuild.Top := 0;
  FBeforeBuild.Width := ScaleValue(cDialogWidth) - FBeforeBuild.Left - ScaleValue(cRowGap * 2);
  FBeforeBuild.Checked := FModel.BeforeBuildWarn;
  FBeforeBuild.OnClick := BeforeBuildClick;
end;

procedure TAtlasTaskSetupDialog.BuildButtons;
begin
  FButtons := AddButtonRow;
  FPreviewButton := FButtons.AddButton(FTexts.PreviewShow);
  FPreviewButton.OnClick := PreviewClick;
  FApply := FButtons.AddButton(FTexts.CreateCaption(FModel.SelectedCount), TAtlasButtonKind.Default);
  FApply.ModalResult := mrOk;
  FButtons.AddButton(FTexts.Cancel, TAtlasButtonKind.Cancel);
  ClientHeight := FButtons.Top + FButtons.Height + ScaleValue(cRowGap);
end;

/// <summary>JSON der gewählten Aufgaben, unter den Knöpfen; anfangs zu.</summary>
procedure TAtlasTaskSetupDialog.BuildPreview;
begin
  FPreview := TMemo.Create(Self);
  FPreview.Top := FButtons.Top + FButtons.Height + ScaleValue(cRowGap);
  FPreview.Height := ScaleValue(cPreviewHeight);
  FPreview.AlignWithMargins := True;
  FPreview.Margins.SetBounds(ScaleValue(cRowGap), 0, ScaleValue(cRowGap), 0);
  FPreview.Align := alTop;
  FPreview.Parent := Self;
  FPreview.ReadOnly := True;
  FPreview.ScrollBars := ssBoth;
  FPreview.WordWrap := False;
  FPreview.Font.Name := 'Consolas';
  FPreview.Font.Size := cPreviewFontSize;
  FPreview.Visible := False;
end;

/// <summary>Zeilen der Liste aus dem Stand.</summary>
procedure TAtlasTaskSetupDialog.FillRows;
var
  mIndex: Integer;
  mItem: TListItem;
begin
  FUpdating := True;
  try
    FList.Items.BeginUpdate;
    try
      for mIndex := 0 to FModel.Count - 1 do
      begin
        mItem := FList.Items.Add;
        mItem.SubItems.Add('');
        mItem.SubItems.Add('');
        mItem.SubItems.Add('');
        mItem.Checked := FModel.Checked(mIndex);
        UpdateRow(mIndex);
      end;
    finally
      FList.Items.EndUpdate;
    end;
    TAtlasListView.ResortList(FList);
  finally
    FUpdating := False;
  end;
  FList.OnSelectItem := ListSelectItem;
  FList.OnItemChecked := ListItemChecked;
  if FList.Items.Count > 0 then
  begin
    FList.Items[0].Selected := True;
    FList.Items[0].Focused := True;
    ShowRow(FList.Items[0]);
  end
  else
  begin
    ShowRow(nil);
  end;
end;

/// <summary>Spalten der Zeile AIndex aus dem Stand.</summary>
procedure TAtlasTaskSetupDialog.UpdateRow(AIndex: Integer);
var
  mItem: TListItem;
  mCandidate: TAtlasTaskCandidate;
begin
  mItem := TAtlasListRows.FindRow(FList, AIndex);
  if mItem = nil then
  begin
    Exit;
  end;
  mCandidate := FModel.Candidate(AIndex);
  mItem.Caption := mCandidate.CommandLine;
  mItem.SubItems[0] := FTexts.GroupName(mCandidate.Group);
  mItem.SubItems[1] := FTexts.MatcherName(mCandidate.Matcher);
  mItem.SubItems[2] := FTexts.Note(mCandidate, FModel.IsNew(AIndex));
end;

/// <summary>Gruppe und Muster des markierten Kandidaten in den Auswahllisten; nur für neue änderbar.</summary>
procedure TAtlasTaskSetupDialog.ShowRow(AItem: TListItem);
var
  mCandidate: TAtlasTaskCandidate;
  mEditable: Boolean;
begin
  mEditable := (AItem <> nil) and FModel.IsNew(TAtlasListRows.RowIndexOf(AItem));
  FGroup.Enabled := mEditable;
  FMatcher.Enabled := mEditable;
  if AItem = nil then
  begin
    FGroup.ItemIndex := -1;
    FMatcher.ItemIndex := -1;
    Exit;
  end;
  mCandidate := FModel.Candidate(TAtlasListRows.RowIndexOf(AItem));
  FGroup.ItemIndex := IndexOfGroup(mCandidate.Group);
  FMatcher.ItemIndex := IndexOfMatcher(mCandidate.Matcher);
end;

/// <summary>Knopf, Haken „vor dem Build“ und Vorschau nach jeder Änderung.</summary>
procedure TAtlasTaskSetupDialog.UpdateState;
begin
  FApply.Caption := FTexts.CreateCaption(FModel.SelectedCount);
  FApply.Enabled := FModel.CanApply;
  FBeforeBuild.Enabled := FModel.HasSelectedCheck;
  if FBeforeBuild.Enabled then
  begin
    FBeforeBuild.Hint := '';
  end
  else
  begin
    FBeforeBuild.Hint := FTexts.NoGroupCheck;
    FBeforeBuild.ShowHint := True;
  end;
  if FPreview.Visible then
  begin
    FPreview.Lines.Text := FModel.Preview;
  end;
end;

procedure TAtlasTaskSetupDialog.ListSelectItem(Sender: TObject; AItem: TListItem; ASelected: Boolean);
begin
  if ASelected and not FUpdating then
  begin
    ShowRow(AItem);
  end;
end;

procedure TAtlasTaskSetupDialog.ListItemChecked(Sender: TObject; AItem: TListItem);
begin
  if FUpdating then
  begin
    Exit;
  end;
  FModel.SetChecked(TAtlasListRows.RowIndexOf(AItem), AItem.Checked);
  // Ein vorhandener Name lässt sich nicht anhaken.
  if AItem.Checked <> FModel.Checked(TAtlasListRows.RowIndexOf(AItem)) then
  begin
    FUpdating := True;
    try
      AItem.Checked := FModel.Checked(TAtlasListRows.RowIndexOf(AItem));
    finally
      FUpdating := False;
    end;
  end;
  UpdateState;
end;

procedure TAtlasTaskSetupDialog.GroupChange(Sender: TObject);
begin
  if (FList.Selected <> nil) and (FGroup.ItemIndex >= 0) then
  begin
    FModel.SetGroup(TAtlasListRows.RowIndexOf(FList.Selected), cGroups[FGroup.ItemIndex]);
    UpdateRow(TAtlasListRows.RowIndexOf(FList.Selected));
    UpdateState;
  end;
end;

procedure TAtlasTaskSetupDialog.MatcherChange(Sender: TObject);
begin
  if (FList.Selected <> nil) and (FMatcher.ItemIndex >= 0) then
  begin
    FModel.SetMatcher(TAtlasListRows.RowIndexOf(FList.Selected), cMatcherKinds[FMatcher.ItemIndex]);
    UpdateRow(TAtlasListRows.RowIndexOf(FList.Selected));
    UpdateState;
  end;
end;

procedure TAtlasTaskSetupDialog.TargetChange(Sender: TObject);
begin
  FModel.Target := FTarget.ItemIndex;
end;

procedure TAtlasTaskSetupDialog.BeforeBuildClick(Sender: TObject);
begin
  FModel.BeforeBuildWarn := FBeforeBuild.Checked;
  UpdateState;
end;

procedure TAtlasTaskSetupDialog.PreviewClick(Sender: TObject);
begin
  FPreview.Visible := not FPreview.Visible;
  if FPreview.Visible then
  begin
    FPreviewButton.Caption := FTexts.PreviewHide;
    FPreview.Lines.Text := FModel.Preview;
    ClientHeight := FPreview.Top + FPreview.Height + ScaleValue(cRowGap);
  end
  else
  begin
    FPreviewButton.Caption := FTexts.PreviewShow;
    ClientHeight := FButtons.Top + FButtons.Height + ScaleValue(cRowGap);
  end;
end;

class function TAtlasTaskSetupDialog.Execute(const AModel: IAtlasTaskSetupModel;
  const ATexts: TAtlasTaskSetupDialogTexts; const ATitle, AFound: string): Boolean;
var
  mDialog: TAtlasTaskSetupDialog;
begin
  mDialog := TAtlasTaskSetupDialog.CreateDialog(nil, AModel, ATexts, ATitle, AFound);
  try
    Result := mDialog.ShowModal = mrOk;
  finally
    mDialog.Free;
  end;
end;

end.
