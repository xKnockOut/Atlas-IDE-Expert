/// <summary>Eingabe einer persönlichen Notiz, reine VCL: Text, Speichern, Abbrechen, Löschen und optional die
/// Erinnerung.</summary>
/// <remarks>
/// Eingabe einer persönlichen Notiz (#545): Hinweis, mehrzeiliges Textfeld und
/// die Knöpfe „Speichern“, „Abbrechen“ und (nur bei einer vorhandenen Notiz)
/// „Löschen“. Enter beginnt eine neue Zeile, Strg+Enter speichert, Esc bricht
/// ab. Wer den ganzen Text löscht und speichert, löscht die Notiz (bzw. legt
/// keine an). Darunter optional die Erinnerung (#2553): Art (keine, Tag, Issue geschlossen, Branch gemergt), Wert
/// und der Stand („Fällig: …“, „Wartet: … Tracker läuft nicht“). Reine VCL; gespeichert wird vom Aufrufer.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Hosting.NoteDialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Bookmarks.Marks.Contract;

type
  TAtlasNoteDialog = class(TAtlasDialog)
  private
    FHint: TLabel;
    FMemo: TMemo;
    FSave: TButton;
    FCancel: TButton;
    FDelete: TButton;
    FCanDelete: Boolean;
    FChoice: TAtlasNoteChoice;
    FRemindRow: TPanel;
    FRemindKind: TComboBox;
    FRemindValue: TEdit;
    FRemindState: TLabel;
    FRemind: TAtlasNoteRemind;
    /// <summary>„Speichern“: wie Accept (mit Text Save, ohne Text Delete bzw. Cancel).</summary>
    procedure SaveClick(Sender: TObject);
    /// <summary>„Abbrechen“: schließt mit mrCancel ohne Änderung.</summary>
    procedure CancelClick(Sender: TObject);
    /// <summary>„Löschen“: schließt mit der Wahl Delete.</summary>
    procedure DeleteClick(Sender: TObject);
    /// <summary>Art der Erinnerung gewechselt: das Wertfeld nur mit einer Art.</summary>
    procedure RemindKindChange(Sender: TObject);
    /// <summary>Baut die Zeile der Erinnerung (Art, Wert) und die Angabe zum Stand darunter.</summary>
    procedure BuildRemind;
  public
    /// <summary>ACanDelete: Es gibt die Notiz schon („Löschen“ sichtbar).</summary>
    constructor CreateDialog(AOwner: TComponent; const ATitle, AText: string; ACanDelete: Boolean);
    /// <summary>Wie „Speichern“: mit Text Save, ohne Text Delete bzw. (neue Notiz) Cancel.</summary>
    procedure Accept;
    /// <summary>Text ohne Leerraum am Rand, Zeilen mit #10 getrennt.</summary>
    function NoteText: string;
    /// <summary>Zeile „Erinnern“ zeigen und mit ARemind füllen; AState: Stand darunter ('' = keiner).</summary>
    procedure ShowRemind(const ARemind: TAtlasNoteRemind; const AState: string);
    /// <summary>Erinnerung, wie eingegeben (Wert ohne Leerraum am Rand); ohne Zeile die übergebene.</summary>
    function NoteRemind: TAtlasNoteRemind;
    /// <summary>Zeigt den Dialog modal; nach „Speichern“ stehen Text und Erinnerung in AAsk.</summary>
    class function Execute(const ATitle: string; var AAsk: TAtlasNoteAsk): TAtlasNoteChoice; static;
    /// <summary>Text ohne Leerraum am Rand, CRLF und CR zu #10.</summary>
    class function CleanText(const AText: string): string; static;
    /// <summary>Mehrzeiliges Textfeld der Notiz.</summary>
    property Memo: TMemo read FMemo;
    /// <summary>Hinweis über dem Textfeld.</summary>
    property HintLabel: TLabel read FHint;
    /// <summary>Knopf „Speichern“.</summary>
    property SaveButton: TButton read FSave;
    /// <summary>Knopf „Abbrechen“.</summary>
    property CancelButton: TButton read FCancel;
    /// <summary>Knopf „Löschen“ (nur bei einer vorhandenen Notiz sichtbar).</summary>
    property DeleteButton: TButton read FDelete;
    /// <summary>Zeile der Erinnerung.</summary>
    property RemindRow: TPanel read FRemindRow;
    /// <summary>Auswahl der Art der Erinnerung.</summary>
    property RemindKind: TComboBox read FRemindKind;
    /// <summary>Wert der Erinnerung (Tag, Issue oder Branch).</summary>
    property RemindValue: TEdit read FRemindValue;
    /// <summary>Stand der Erinnerung („Fällig: …“, „Wartet: …“).</summary>
    property RemindState: TLabel read FRemindState;
    /// <summary>Wahl, mit der der Dialog geschlossen wurde.</summary>
    property Choice: TAtlasNoteChoice read FChoice;
  end;

implementation

uses
  Atlas.IDE.Bookmarks.Marks.Hosting.Texts,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Theme.Scaling;

const
  cGap = 8;
  // Höhe der Knopfleiste unten, logische Pixel.
  cBottomHeight = 44;
  cDialogWidth = 520;
  cDialogHeight = 300;
  // Zeile „Erinnern“ (#2553), logische Pixel.
  cRemindHeight = 32;
  cRemindKindWidth = 200;

{ TAtlasNoteDialog }

constructor TAtlasNoteDialog.CreateDialog(AOwner: TComponent; const ATitle, AText: string; ACanDelete: Boolean);
var
  mBottom: TPanel;
begin
  inherited CreateDialog(AOwner, '', cDialogWidth);
  FCanDelete := ACanDelete;
  FChoice := TAtlasNoteChoice.Cancel;
  Caption := ATitle;
  BorderStyle := bsSizeable;
  BorderIcons := [biSystemMenu];
  ClientHeight := ScaleValue(cDialogHeight);
  KeyPreview := False;

  FHint := TAtlasWrapLabel.Create(Self);
  FHint.Parent := Self;
  FHint.Align := alTop;
  FHint.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FHint, cGap, cGap, cGap, cGap div 2);
  FHint.ShowAccelChar := False;
  FHint.Caption := TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.NotesDialogHint);

  mBottom := TPanel.Create(Self);
  mBottom.Parent := Self;
  mBottom.Align := alBottom;
  mBottom.Height := ScaleValue(cBottomHeight);
  mBottom.BevelOuter := bvNone;
  // Rechts „Abbrechen“, links davon „Speichern“; „Löschen“ links außen.
  FCancel := NewFooterButton(mBottom, TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.NotesDialogCancel),
    CancelClick);
  FCancel.Cancel := True;
  FCancel.Left := mBottom.ClientWidth - FCancel.Width - ScaleValue(cGap);
  FSave := NewFooterButton(mBottom, TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.NotesDialogSave), SaveClick);
  FSave.Left := FCancel.Left - FSave.Width - ScaleValue(cGap);
  FDelete := NewFooterButton(mBottom, TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.NotesDialogDelete),
    DeleteClick);
  FDelete.Left := ScaleValue(cGap);
  FDelete.Anchors := [akLeft, akTop];
  FDelete.Visible := ACanDelete;
  BuildRemind;

  FMemo := TMemo.Create(Self);
  FMemo.Parent := Self;
  FMemo.Align := alClient;
  FMemo.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FMemo, cGap, 0, cGap, 0);
  FMemo.ScrollBars := ssVertical;
  FMemo.WantReturns := True;
  FMemo.WantTabs := False;
  AcceptOnCtrlEnter(FMemo, Accept);
  FMemo.Lines.Text := AText.Replace(#13#10, #10).Replace(#10, #13#10);
  FHint.FocusControl := FMemo;
  ActiveControl := FMemo;
end;

procedure TAtlasNoteDialog.BuildRemind;
var
  mLabel: TLabel;
begin
  // Über der Knopfleiste: zuerst der Stand, darüber die Zeile (alBottom stapelt nach oben).
  FRemindState := TAtlasWrapLabel.Create(Self);
  FRemindState.Top := 0;
  FRemindState.Align := alBottom;
  FRemindState.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FRemindState, cGap, 0, cGap, 0);
  FRemindState.ShowAccelChar := False;
  FRemindState.Visible := False;
  FRemindState.Parent := Self;

  FRemindRow := TPanel.Create(Self);
  FRemindRow.Top := 0;
  FRemindRow.Height := ScaleValue(cRemindHeight);
  FRemindRow.Align := alBottom;
  FRemindRow.BevelOuter := bvNone;
  FRemindRow.Visible := False;
  FRemindRow.Parent := Self;

  mLabel := TLabel.Create(Self);
  mLabel.Parent := FRemindRow;
  mLabel.Left := ScaleValue(cGap);
  mLabel.Top := ScaleValue(cGap);
  mLabel.Caption := TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.NotesDialogRemind);

  FRemindKind := TComboBox.Create(Self);
  FRemindKind.Parent := FRemindRow;
  FRemindKind.Style := csDropDownList;
  FRemindKind.Left := mLabel.Left + mLabel.Width + ScaleValue(cGap);
  FRemindKind.Top := ScaleValue(cGap div 2);
  FRemindKind.Width := ScaleValue(cRemindKindWidth);
  FRemindKind.Items.Add(TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.NotesRemindNone));
  FRemindKind.Items.Add(TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.NotesRemindDate));
  FRemindKind.Items.Add(TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.NotesRemindIssue));
  FRemindKind.Items.Add(TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.NotesRemindMerged));
  FRemindKind.ItemIndex := 0;
  FRemindKind.OnChange := RemindKindChange;
  mLabel.FocusControl := FRemindKind;

  FRemindValue := TEdit.Create(Self);
  FRemindValue.Parent := FRemindRow;
  FRemindValue.Left := FRemindKind.Left + FRemindKind.Width + ScaleValue(cGap);
  FRemindValue.Top := FRemindKind.Top;
  FRemindValue.Width := FRemindRow.ClientWidth - FRemindValue.Left - ScaleValue(cGap);
  FRemindValue.Anchors := [akLeft, akTop, akRight];
  FRemindValue.TextHint := TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.NotesRemindValueHint);
  FRemindValue.Enabled := False;
end;

procedure TAtlasNoteDialog.RemindKindChange(Sender: TObject);
begin
  FRemindValue.Enabled := FRemindKind.ItemIndex > 0;
end;

procedure TAtlasNoteDialog.ShowRemind(const ARemind: TAtlasNoteRemind; const AState: string);
begin
  FRemind := ARemind;
  FRemindKind.ItemIndex := Ord(ARemind.Kind);
  FRemindValue.Text := ARemind.Value;
  RemindKindChange(nil);
  FRemindRow.Visible := True;
  FRemindState.Caption := AState;
  FRemindState.Visible := AState <> '';
  // Grau, wenn die Bedingung wartet oder offen bleibt; der Text sagt warum.
  FRemindState.Enabled := False;
end;

function TAtlasNoteDialog.NoteRemind: TAtlasNoteRemind;
begin
  Result := FRemind;
  if not FRemindRow.Visible then
  begin
    Exit;
  end;
  Result.Kind := TAtlasNoteRemindKind.None;
  if FRemindKind.ItemIndex > 0 then
  begin
    Result.Kind := TAtlasNoteRemindKind(FRemindKind.ItemIndex);
  end;
  Result.Value := Trim(FRemindValue.Text);
  if Result.Kind = TAtlasNoteRemindKind.None then
  begin
    Result.Value := '';
  end;
end;

procedure TAtlasNoteDialog.SaveClick(Sender: TObject);
begin
  Accept;
end;

procedure TAtlasNoteDialog.CancelClick(Sender: TObject);
begin
  FChoice := TAtlasNoteChoice.Cancel;
  ModalResult := mrCancel;
end;

procedure TAtlasNoteDialog.DeleteClick(Sender: TObject);
begin
  FChoice := TAtlasNoteChoice.Delete;
  ModalResult := mrOk;
end;

procedure TAtlasNoteDialog.Accept;
begin
  if NoteText <> '' then
  begin
    FChoice := TAtlasNoteChoice.Save;
  end
  else if FCanDelete then
  begin
    FChoice := TAtlasNoteChoice.Delete;
  end
  else
  begin
    FChoice := TAtlasNoteChoice.Cancel;
  end;
  ModalResult := mrOk;
end;

function TAtlasNoteDialog.NoteText: string;
begin
  Result := CleanText(FMemo.Lines.Text);
end;

class function TAtlasNoteDialog.Execute(const ATitle: string; var AAsk: TAtlasNoteAsk): TAtlasNoteChoice;
var
  mDialog: TAtlasNoteDialog;
begin
  mDialog := TAtlasNoteDialog.CreateDialog(nil, ATitle, AAsk.Text, AAsk.Existing);
  try
    if AAsk.WithRemind then
    begin
      mDialog.ShowRemind(AAsk.Remind, AAsk.State);
    end;
    mDialog.ShowModal;
    Result := mDialog.Choice;
    if Result = TAtlasNoteChoice.Save then
    begin
      AAsk.Text := mDialog.NoteText;
      AAsk.Remind := mDialog.NoteRemind;
    end;
  finally
    mDialog.Free;
  end;
end;

class function TAtlasNoteDialog.CleanText(const AText: string): string;
begin
  Result := AText.Replace(#13#10, #10).Replace(#13, #10).Trim;
end;

end.
