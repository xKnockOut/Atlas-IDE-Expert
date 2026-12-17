/// <summary>Dialog „Signatur ändern“: Parameterliste, Felder der gewählten Zeile, Vorschau und Fehler.</summary>
/// <remarks>
/// Dialog „Signatur ändern“ (#100): Liste der Parameter mit Name, Typ,
/// Modifizierer und Standardwert bzw. Wert für die bisherigen Aufrufer,
/// Knöpfe zum Hinzufügen, Entfernen und Verschieben, Felder für die gewählte
/// Zeile (bei vorhandenen Parametern nur der Name), die Wahl für neue Parameter
/// (Überladung oder alle Aufrufer) und die Vorschau der neuen Signatur. Fehler
/// zeigt die Zeile über den Knöpfen; „Vorschau …“ geht erst ohne Fehler.
/// Reine VCL; das Modell kommt als IAtlasSignatureModel.</remarks>
unit Atlas.IDE.Editor.Refactoring.Hosting.ChangeSignatureDialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Atlas.IDE.Editor.Refactoring.Contract.Signature,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasChangeSignatureDialog = class(TAtlasDialog)
  private
    FModel: IAtlasSignatureModel;
    FList: TListView;
    FName: TEdit;
    FType: TEdit;
    FModifier: TComboBox;
    FValue: TEdit;
    FAdd: TButton;
    FRemove: TButton;
    FUp: TButton;
    FDown: TButton;
    FOverload: TRadioButton;
    FCallers: TRadioButton;
    FVirtual: TCheckBox;
    FPreview: TLabel;
    FError: TLabel;
    FNotes: TLabel;
    FOk: TButton;
    FCancel: TButton;
    FUpdating: Boolean;
    /// <summary>Knöpfe unten, darüber Hinweise, Fehler und Vorschau.</summary>
    procedure CreateBottom;
    /// <summary>Wahl für neue Parameter (Überladung oder alle Aufrufer).</summary>
    procedure CreateOptions;
    /// <summary>Felder der gewählten Zeile.</summary>
    procedure CreateFields;
    /// <summary>Knöpfe rechts neben der Liste.</summary>
    procedure CreateSide;
    /// <summary>Index der gewählten Zeile; -1 ohne.</summary>
    function Selected: Integer;
    /// <summary>Liste aus dem Modell füllen und die Zeile ASelect wählen.</summary>
    procedure FillList(ASelect: Integer);
    /// <summary>Felder mit der gewählten Zeile füllen; ohne Auswahl leer und gesperrt.</summary>
    procedure ShowRow;
    /// <summary>Vorschau, Fehler und Freigabe von OK nachziehen.</summary>
    procedure Refresh;
    /// <summary>Neuen Parameter hinter der gewählten Zeile anlegen und seinen Namen zum Bearbeiten wählen.</summary>
    procedure AddClick(Sender: TObject);
    /// <summary>Gewählten Parameter entfernen.</summary>
    procedure RemoveClick(Sender: TObject);
    /// <summary>Gewählten Parameter nach oben schieben.</summary>
    procedure UpClick(Sender: TObject);
    /// <summary>Gewählten Parameter nach unten schieben.</summary>
    procedure DownClick(Sender: TObject);
    /// <summary>Feld geändert: Name, Typ, Modifizierer und Wert der gewählten Zeile übernehmen.</summary>
    procedure FieldChange(Sender: TObject);
    /// <summary>Überladung bzw. virtual geändert: ins Modell übernehmen.</summary>
    procedure ModeClick(Sender: TObject);
    /// <summary>Andere Zeile gewählt: Felder füllen.</summary>
    procedure ListSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
    /// <summary>OK schließt nur ohne Fehler.</summary>
    procedure OkClick(Sender: TObject);
  protected
    procedure DoShow; override;
  public
    /// <summary>Dialog über dem Modell AModel.</summary>
    constructor CreateDialog(AOwner: TComponent; const AModel: IAtlasSignatureModel);
    /// <summary>True, wenn der Benutzer „Vorschau …“ gewählt hat; das Modell enthält dann die neue Liste.</summary>
    class function Execute(const AModel: IAtlasSignatureModel): Boolean; static;
  end;

implementation

uses
  Vcl.Graphics,
  Atlas.IDE.Editor.Refactoring.Hosting.Texts,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Theme.Scaling;

const
  // Breiten der Spalten Name, Typ, Modifizierer und Vorgabewert in der Parameterliste.
  cSigNameWidth = 130;
  cSigTypeWidth = 140;
  cSigModifierWidth = 80;
  cSigValueWidth = 140;

const
  cGap = 8;
  cDialogWidth = 640;
  cDialogHeight = 520;
  /// <summary>Zeile mit Beschriftung: Höhe, Beschriftung (Versatz, Breite, Höhe), Eingabe (Beginn, Höhe).</summary>
  cRowHeight = 28;
  cLabelTop = 3;
  cLabelWidth = 190;
  cLineHeight = 20;
  cFieldLeft = 200;
  cFieldHeight = 23;
  /// <summary>Optionen: erste Zeile, Zeilenabstand, Einzug; Felder: erste Zeile; Knöpfe rechts: Höhe und Abstand.
  /// </summary>
  cOptionTop = 4;
  cOptionStep = 22;
  cOptionIndent = 16;
  cFieldsTop = 4;
  cButtonHeight = 28;
  cButtonGap = 4;
  // Höhen der Leisten unten (Knöpfe, Optionen, Felder) und Breite der Knopfspalte rechts.
  cButtonBarHeight = 44;
  cOptionsHeight = 72;
  cFieldsHeight = 118;
  cSideWidth = 120;

/// <summary>Panel ohne Rahmen in AParent, an AAlign ausgerichtet; ASize ist Höhe bzw. Breite in logischen Pixeln
/// (96 dpi), skaliert über das Panel.</summary>
function AddPanel(AParent: TWinControl; AAlign: TAlign; ASize: Integer): TPanel;
begin
  Result := TPanel.Create(AParent);
  Result.Parent := AParent;
  Result.Align := AAlign;
  if AAlign in [alLeft, alRight] then
  begin
    Result.Width := Result.ScaleValue(ASize);
  end
  else
  begin
    Result.Height := Result.ScaleValue(ASize);
  end;
  Result.BevelOuter := bvNone;
end;

/// <summary>Mehrzeilige Beschriftung unten in AForm mit den Rändern Gap und oben ATopMargin.</summary>
function AddNoteLabel(AForm: TForm; ATopMargin: Integer): TLabel;
begin
  Result := TAtlasWrapLabel.Create(AForm);
  Result.Parent := AForm;
  Result.Align := alBottom;
  Result.AlignWithMargins := True;
  Result.Margins.SetBounds(Result.ScaleValue(cGap), ATopMargin, Result.ScaleValue(cGap), Result.ScaleValue(cGap div 2));
  Result.ShowAccelChar := False;
end;

function AddButton(ADialog: TAtlasChangeSignatureDialog; AParent: TWinControl; const ACaption: string;
  AClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(ADialog);
  Result.Parent := AParent;
  Result.Caption := ACaption;
  Result.OnClick := AClick;
  Result.Width := ADialog.ScaleValue(100);
  Result.Top := ADialog.ScaleValue(cGap);
  Result.Height := ADialog.ScaleValue(cButtonHeight);
  Result.Anchors := [akTop, akRight];
end;

/// <summary>Beschriftung ACaption und AControl in einer Zeile ab ATop; liefert den Beginn der nächsten Zeile.
/// </summary>
function AddLabeled(ADialog: TAtlasChangeSignatureDialog; AParent: TWinControl; const ACaption: string;
  ATop: Integer; AControl: TWinControl): Integer;
var
  mCaption: TLabel;
begin
  mCaption := TLabel.Create(ADialog);
  mCaption.Parent := AParent;
  mCaption.Caption := ACaption;
  mCaption.SetBounds(ADialog.ScaleValue(cGap), ATop + ADialog.ScaleValue(cLabelTop), ADialog.ScaleValue(cLabelWidth),
    ADialog.ScaleValue(cLineHeight));
  mCaption.FocusControl := AControl;
  AControl.Parent := AParent;
  AControl.SetBounds(ADialog.ScaleValue(cFieldLeft), ATop, ADialog.ScaleValue(cDialogWidth - cFieldLeft - cGap),
    ADialog.ScaleValue(cFieldHeight));
  AControl.Anchors := [akLeft, akTop, akRight];
  Result := ATop + ADialog.ScaleValue(cRowHeight);
end;

{ TAtlasChangeSignatureDialog }

constructor TAtlasChangeSignatureDialog.CreateDialog(AOwner: TComponent; const AModel: IAtlasSignatureModel);
begin
  inherited CreateDialog(AOwner, '', cDialogWidth);
  FModel := AModel;
  Caption := TAtlasRefactoringUiStrings.Fmt(TAtlasRefactoringUiTextId.SigTitle, [AModel.Name]);
  BorderStyle := bsSizeable;
  BorderIcons := [biSystemMenu];
  ClientHeight := ScaleValue(cDialogHeight);
  // Reihenfolge zählt: Was zuerst unten ausgerichtet wird, steht zuunterst.
  CreateBottom;
  CreateOptions;
  CreateFields;
  CreateSide;
  FList := TAtlasListView.Create(Self);
  FList.Parent := Self;
  FList.Align := alClient;
  FList.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FList, cGap, cGap, 0, 0);
  FList.ViewStyle := vsReport;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  FList.OnSelectItem := ListSelect;
  TAtlasListView.AddColumnTo(FList, TAtlasRefactoringUiStrings.Text(TAtlasRefactoringUiTextId.SigColName),
    cSigNameWidth);
  TAtlasListView.AddColumnTo(FList, TAtlasRefactoringUiStrings.Text(TAtlasRefactoringUiTextId.SigColType),
    cSigTypeWidth);
  TAtlasListView.AddColumnTo(FList, TAtlasRefactoringUiStrings.Text(TAtlasRefactoringUiTextId.SigColModifier),
    cSigModifierWidth);
  TAtlasListView.AddColumnTo(FList, TAtlasRefactoringUiStrings.Text(TAtlasRefactoringUiTextId.SigColValue),
    cSigValueWidth);
  ActiveControl := FList;
end;

procedure TAtlasChangeSignatureDialog.DoShow;
begin
  inherited;
  // Liste und Auswahlfeld brauchen ein Fenster: erst hier füllen.
  if FModifier.Items.Count = 0 then
  begin
    FModifier.Items.Add('');
    FModifier.Items.Add('const');
    FModifier.Items.Add('var');
    FModifier.Items.Add('out');
    FModifier.Items.Add('constref');
  end;
  FillList(0);
end;

procedure TAtlasChangeSignatureDialog.CreateBottom;
var
  mBottom: TPanel;
begin
  mBottom := AddPanel(Self, alBottom, cButtonBarHeight);
  FCancel := AddButton(Self, mBottom, TAtlasRefactoringUiStrings.Text(TAtlasRefactoringUiTextId.SigCancel), nil);
  FCancel.Cancel := True;
  FCancel.ModalResult := mrCancel;
  FCancel.Left := mBottom.ClientWidth - FCancel.Width - ScaleValue(cGap);
  FOk := AddButton(Self, mBottom, TAtlasRefactoringUiStrings.Text(TAtlasRefactoringUiTextId.SigPreviewButton), OkClick);
  FOk.Default := True;
  FOk.Left := FCancel.Left - FOk.Width - ScaleValue(cGap);
  FNotes := AddNoteLabel(Self, 0);
  FNotes.Caption := FModel.Notes;
  FError := AddNoteLabel(Self, 0);
  FError.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Error);
  // Mit seFont übergeht der Stil Font.Color.
  FError.StyleElements := FError.StyleElements - [seFont];
  FPreview := AddNoteLabel(Self, cGap div 2);
  FPreview.Font.Name := 'Consolas';
end;

procedure TAtlasChangeSignatureDialog.CreateOptions;
var
  mOptions: TPanel;
begin
  mOptions := AddPanel(Self, alBottom, cOptionsHeight);
  FOverload := TRadioButton.Create(Self);
  FOverload.Parent := mOptions;
  FOverload.SetBounds(ScaleValue(cGap), ScaleValue(cOptionTop), ScaleValue(cDialogWidth - 2 * cGap),
    ScaleValue(cLineHeight));
  FOverload.Caption := TAtlasRefactoringUiStrings.Text(TAtlasRefactoringUiTextId.SigModeOverload);
  FOverload.OnClick := ModeClick;
  FCallers := TRadioButton.Create(Self);
  FCallers.Parent := mOptions;
  FCallers.SetBounds(ScaleValue(cGap), ScaleValue(cOptionTop + cOptionStep), ScaleValue(cDialogWidth - 2 * cGap),
    ScaleValue(cLineHeight));
  FCallers.Caption := TAtlasRefactoringUiStrings.Text(TAtlasRefactoringUiTextId.SigModeCallers);
  FCallers.OnClick := ModeClick;
  FVirtual := TCheckBox.Create(Self);
  FVirtual.Parent := mOptions;
  FVirtual.SetBounds(ScaleValue(cGap + cOptionIndent), ScaleValue(cOptionTop + 2 * cOptionStep),
    ScaleValue(cDialogWidth - 2 * cGap - cOptionIndent), ScaleValue(cLineHeight));
  FVirtual.Caption := TAtlasRefactoringUiStrings.Text(TAtlasRefactoringUiTextId.SigVirtual);
  FVirtual.Checked := FModel.VirtualOverload;
  FVirtual.OnClick := ModeClick;
  if not FModel.OverloadPossible then
  begin
    FOverload.Enabled := False;
    FOverload.Caption := FOverload.Caption + ' – ' +
      TAtlasRefactoringUiStrings.Text(TAtlasRefactoringUiTextId.SigModeForced);
  end;
  FOverload.Checked := FModel.UseOverload;
  FCallers.Checked := not FModel.UseOverload;
end;

procedure TAtlasChangeSignatureDialog.CreateFields;
var
  mFields: TPanel;
  mTop: Integer;
begin
  mFields := AddPanel(Self, alBottom, cFieldsHeight);
  FName := TEdit.Create(Self);
  FType := TEdit.Create(Self);
  FModifier := TComboBox.Create(Self);
  FValue := TEdit.Create(Self);
  mTop := ScaleValue(cFieldsTop);
  mTop := AddLabeled(Self, mFields, TAtlasRefactoringUiStrings.Text(TAtlasRefactoringUiTextId.SigFieldName), mTop,
    FName);
  mTop := AddLabeled(Self, mFields, TAtlasRefactoringUiStrings.Text(TAtlasRefactoringUiTextId.SigFieldType), mTop,
    FType);
  mTop := AddLabeled(Self, mFields, TAtlasRefactoringUiStrings.Text(TAtlasRefactoringUiTextId.SigFieldModifier), mTop,
    FModifier);
  AddLabeled(Self, mFields, TAtlasRefactoringUiStrings.Text(TAtlasRefactoringUiTextId.SigFieldValue), mTop, FValue);
  FModifier.Style := csDropDownList;
  FName.OnChange := FieldChange;
  FType.OnChange := FieldChange;
  FModifier.OnChange := FieldChange;
  FValue.OnChange := FieldChange;
end;

procedure TAtlasChangeSignatureDialog.CreateSide;
var
  mRight: TPanel;
  mIndex: Integer;
begin
  mRight := AddPanel(Self, alRight, cSideWidth);
  FAdd := AddButton(Self, mRight, TAtlasRefactoringUiStrings.Text(TAtlasRefactoringUiTextId.SigAdd), AddClick);
  FRemove := AddButton(Self, mRight, TAtlasRefactoringUiStrings.Text(TAtlasRefactoringUiTextId.SigRemove), RemoveClick);
  FUp := AddButton(Self, mRight, TAtlasRefactoringUiStrings.Text(TAtlasRefactoringUiTextId.SigUp), UpClick);
  FDown := AddButton(Self, mRight, TAtlasRefactoringUiStrings.Text(TAtlasRefactoringUiTextId.SigDown), DownClick);
  FAdd.Top := ScaleValue(cGap);
  FRemove.Top := FAdd.Top + FAdd.Height + ScaleValue(cButtonGap);
  FUp.Top := FRemove.Top + FRemove.Height + ScaleValue(cGap * 2);
  FDown.Top := FUp.Top + FUp.Height + ScaleValue(cButtonGap);
  for mIndex := 0 to mRight.ControlCount - 1 do
  begin
    mRight.Controls[mIndex].Left := ScaleValue(cGap);
    mRight.Controls[mIndex].Width := mRight.Width - ScaleValue(2 * cGap);
    mRight.Controls[mIndex].Anchors := [akLeft, akTop];
  end;
end;

function TAtlasChangeSignatureDialog.Selected: Integer;
begin
  if FList.Selected = nil then
  begin
    Result := -1;
  end
  else
  begin
    Result := FList.Selected.Index;
  end;
end;

procedure TAtlasChangeSignatureDialog.FillList(ASelect: Integer);
var
  mIndex: Integer;
  mItem: TListItem;
  mRow: TAtlasSignatureRow;
begin
  FUpdating := True;
  try
    FList.Items.BeginUpdate;
    try
      FList.Items.Clear;
      for mIndex := 0 to FModel.Count - 1 do
      begin
        mRow := FModel[mIndex];
        mItem := FList.Items.Add;
        mItem.Caption := mRow.Name;
        mItem.SubItems.Add(mRow.TypeName);
        mItem.SubItems.Add(mRow.Modifier);
        if mRow.IsNew then
        begin
          mItem.SubItems.Add(mRow.Value);
        end
        else if mRow.DefaultValue <> '' then
        begin
          mItem.SubItems.Add('= ' + mRow.DefaultValue);
        end
        else
        begin
          mItem.SubItems.Add('');
        end;
      end;
    finally
      FList.Items.EndUpdate;
    end;
    if (ASelect >= 0) and (ASelect < FList.Items.Count) then
    begin
      FList.Items[ASelect].Selected := True;
    end;
  finally
    FUpdating := False;
  end;
  ShowRow;
  Refresh;
end;

procedure TAtlasChangeSignatureDialog.ShowRow;
var
  mIndex: Integer;
  mRow: TAtlasSignatureRow;
  mHasRow: Boolean;
begin
  mIndex := Selected;
  mHasRow := mIndex >= 0;
  mRow := Default(TAtlasSignatureRow);
  FUpdating := True;
  try
    if mHasRow then
    begin
      mRow := FModel[mIndex];
      FName.Text := mRow.Name;
      FType.Text := mRow.TypeName;
      FModifier.ItemIndex := FModifier.Items.IndexOf(mRow.Modifier);
      FValue.Text := mRow.Value;
      if not mRow.IsNew then
      begin
        FValue.Text := mRow.DefaultValue;
      end;
    end
    else
    begin
      FName.Text := '';
      FType.Text := '';
      FModifier.ItemIndex := -1;
      FValue.Text := '';
    end;
    // Vorhandene Parameter behalten Typ und Modifizierer; nur neue bekommen einen Wert für die Aufrufer.
    FName.Enabled := mHasRow;
    FType.Enabled := mHasRow and mRow.IsNew;
    FModifier.Enabled := mHasRow and mRow.IsNew;
    FValue.Enabled := mHasRow and mRow.IsNew;
    FRemove.Enabled := mHasRow;
    FUp.Enabled := mHasRow and (mIndex > 0);
    FDown.Enabled := mHasRow and (mIndex < FModel.Count - 1);
  finally
    FUpdating := False;
  end;
end;

/// <summary>Meldung zum Fehler der Liste in der Sprache der Oberfläche; '' ohne Fehler.</summary>
function ProblemText(AProblem: TAtlasSignatureProblem; const AName: string): string;
begin
  case AProblem of
    TAtlasSignatureProblem.BadName:
      Result := TAtlasRefactoringUiStrings.Fmt(TAtlasRefactoringUiTextId.SigBadName, [AName]);
    TAtlasSignatureProblem.Duplicate:
      Result := TAtlasRefactoringUiStrings.Fmt(TAtlasRefactoringUiTextId.SigDuplicate, [AName]);
    TAtlasSignatureProblem.MissingType:
      Result := TAtlasRefactoringUiStrings.Fmt(TAtlasRefactoringUiTextId.SigMissingType, [AName]);
    TAtlasSignatureProblem.MissingValue:
      Result := TAtlasRefactoringUiStrings.Fmt(TAtlasRefactoringUiTextId.SigMissingValue, [AName]);
    TAtlasSignatureProblem.AfterDefault:
      Result := TAtlasRefactoringUiStrings.Fmt(TAtlasRefactoringUiTextId.SigAfterDefault, [AName]);
    TAtlasSignatureProblem.TypesFixed:
      Result := TAtlasRefactoringUiStrings.Fmt(TAtlasRefactoringUiTextId.SigTypesFixed, [AName]);
  else
    Result := '';
  end;
end;

procedure TAtlasChangeSignatureDialog.Refresh;
var
  mProblem: TAtlasSignatureProblem;
  mSubject: string;
begin
  FVirtual.Enabled := FOverload.Checked and FOverload.Enabled;
  FPreview.Caption := FModel.Preview;
  mProblem := FModel.Validate(mSubject);
  FError.Caption := ProblemText(mProblem, mSubject);
  FOk.Enabled := (mProblem = TAtlasSignatureProblem.None) and FModel.Changed;
end;

procedure TAtlasChangeSignatureDialog.AddClick(Sender: TObject);
var
  mIndex: Integer;
begin
  mIndex := FModel.Add(Selected,
    TAtlasRefactoringUiStrings.Text(TAtlasRefactoringUiTextId.SigNewName) + IntToStr(FModel.Count + 1), 'Integer',
    '', '0');
  FillList(mIndex);
  FName.SetFocus;
  FName.SelectAll;
end;

procedure TAtlasChangeSignatureDialog.RemoveClick(Sender: TObject);
var
  mIndex: Integer;
begin
  mIndex := Selected;
  FModel.Remove(mIndex);
  if mIndex >= FModel.Count then
  begin
    mIndex := FModel.Count - 1;
  end;
  FillList(mIndex);
end;

procedure TAtlasChangeSignatureDialog.UpClick(Sender: TObject);
begin
  if FModel.MoveRow(Selected, -1) then
  begin
    FillList(Selected - 1);
  end;
end;

procedure TAtlasChangeSignatureDialog.DownClick(Sender: TObject);
begin
  if FModel.MoveRow(Selected, 1) then
  begin
    FillList(Selected + 1);
  end;
end;

procedure TAtlasChangeSignatureDialog.FieldChange(Sender: TObject);
var
  mIndex: Integer;
  mItem: TListItem;
  mRow: TAtlasSignatureRow;
begin
  if FUpdating then
  begin
    Exit;
  end;
  mIndex := Selected;
  if mIndex < 0 then
  begin
    Exit;
  end;
  FModel.Rename(mIndex, FName.Text);
  FModel.Change(mIndex, FType.Text, FModifier.Text, FValue.Text);
  // Nur die Zeile auffrischen, damit der Fokus im Feld bleibt.
  mRow := FModel[mIndex];
  mItem := FList.Items[mIndex];
  mItem.Caption := mRow.Name;
  mItem.SubItems[0] := mRow.TypeName;
  mItem.SubItems[1] := mRow.Modifier;
  if mRow.IsNew then
  begin
    mItem.SubItems[2] := mRow.Value;
  end;
  Refresh;
end;

procedure TAtlasChangeSignatureDialog.ModeClick(Sender: TObject);
begin
  FModel.UseOverload := FOverload.Checked;
  FModel.VirtualOverload := FVirtual.Checked;
  Refresh;
end;

procedure TAtlasChangeSignatureDialog.ListSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if not FUpdating then
  begin
    ShowRow;
  end;
end;

procedure TAtlasChangeSignatureDialog.OkClick(Sender: TObject);
begin
  if FModel.Validate = TAtlasSignatureProblem.None then
  begin
    ModalResult := mrOk;
  end;
end;

class function TAtlasChangeSignatureDialog.Execute(const AModel: IAtlasSignatureModel): Boolean;
var
  mDialog: TAtlasChangeSignatureDialog;
begin
  mDialog := TAtlasChangeSignatureDialog.CreateDialog(nil, AModel);
  try
    Result := mDialog.ShowModal = mrOk;
  finally
    mDialog.Free;
  end;
end;

end.
