/// <summary>Modaler Dialog der Fehler der Error Insight, die der Compiler nicht bestätigt (VCL, im Code gebaut), mit
/// Schalter für die Error Insight.</summary>
/// <remarks>
/// Modaler Dialog „Error Insight: Fehler, die der Compiler nicht bestätigt“ (#567), reine VCL, im Code gebaut:
/// - Eine Liste der Fehler der Error Insight, die der Compiler nach dem letzten Build ohne Fehler nicht hat: Datei,
///   Zeile und Meldung; Doppelklick oder „Zur Stelle“ schließt den Dialog und springt dorthin.
/// - Darunter eine Erklärung (je nach Anlass: Liste, einmaliges Angebot, Fehler der Error Insight nicht lesbar) und der
///   Schalter, die eingebaute Error Insight abzuschalten bzw. wieder einzuschalten (wirkt ab dem nächsten Start der
///   IDE). Der Schalter ändert nur den Wert der IDE; alles andere ändert der Dialog nicht.</remarks>
unit Atlas.IDE.Build.ErrorInsight.Hosting.Dialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Atlas.IDE.Build.ErrorInsight.Contract.Verdict,
  Atlas.IDE.Build.ErrorInsight.Contract,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasInsightDialog = class(TAtlasDialog)
  private
    FErrors: TArray<TAtlasInsightError>;
    FServices: TAtlasErrorInsightServices;
    FMode: TAtlasInsightMode;
    FJumpIndex: Integer;
    FList: TAtlasListView;
    FNote: TAtlasNoteLabel;
    FJump: TButton;
    FSwitch: TButton;
    /// <summary>Legt die Liste in AParent an.</summary>
    procedure BuildList(AParent: TWinControl);
    /// <summary>Füllt die Liste mit Datei, Zeile und Meldung der Fehler.</summary>
    procedure FillList;
    /// <summary>Legt die Spalten der Liste an.</summary>
    procedure FillColumns;
    /// <summary>Zeigt die Erklärung passend zum Anlass.</summary>
    procedure ShowNote;
    /// <summary>Beschriftet den Schalter nach dem Zustand der Error Insight (ab- oder wieder einschalten).</summary>
    procedure UpdateSwitch;
    /// <summary>Schaltet „Zur Stelle“ frei, wenn die gewählte Zeile eine Datei hat.</summary>
    procedure UpdateJump;
    /// <summary>Merkt die gewählte Zeile als Sprungziel und schließt den Dialog.</summary>
    procedure JumpSelected;
    /// <summary>Springt zur gewählten Zeile.</summary>
    procedure JumpClick(Sender: TObject);
    /// <summary>Schaltet die Error Insight um.</summary>
    procedure SwitchClick(Sender: TObject);
    /// <summary>Auswahl geändert: „Zur Stelle“ neu freischalten.</summary>
    procedure SelectionChanged(Sender: TObject; AItem: TListItem; ASelected: Boolean);
    /// <summary>Doppelklick springt zur gewählten Zeile.</summary>
    procedure ListDblClick(Sender: TObject);
  public
    /// <summary>Baut den Dialog mit den Fehlern AErrors, den Diensten AServices und dem Anlass AMode.</summary>
    constructor CreateDialog(AOwner: TComponent; const AErrors: TArray<TAtlasInsightError>;
      const AServices: TAtlasErrorInsightServices; AMode: TAtlasInsightMode);
    /// <summary>Eintrag AIndex der Liste wählen wie durch einen Klick.</summary>
    procedure SelectRow(AIndex: Integer);
    /// <summary>Schalter für Error Insight drücken (wie ein Klick).</summary>
    procedure PressSwitch;
    /// <summary>Zur gewählten Stelle springen (schließt den Dialog).</summary>
    procedure PressJump;
    /// <summary>Gibt es nach dem Schließen eine Stelle, zu der Atlas springen soll?</summary>
    function HasJump: Boolean;
    /// <summary>Stelle, zu der Atlas nach dem Schließen springt; nur mit HasJump.</summary>
    function JumpTarget: TAtlasInsightError;
    /// <summary>Zahl der Einträge der Liste.</summary>
    function Count: Integer;
    /// <summary>Text der Erklärung unter der Liste.</summary>
    function NoteText: string;
    /// <summary>Beschriftung des Schalters für Error Insight.</summary>
    function SwitchCaption: string;
    /// <summary>Anlass, zu dem der Dialog gezeigt wird.</summary>
    property Mode: TAtlasInsightMode read FMode;
    /// <summary>Liste der Fehler (Tests: Sortierung).</summary>
    property List: TAtlasListView read FList;
  end;

implementation

uses
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Build.ErrorInsight.Hosting.Texts;

const
  cNoSelection = -1;
  // Logische Pixel bei 96 dpi.
  cDialogWidth = 820;
  cListHeight = 260;
  cNoteHeight = 84;
  cFileColumnWidth = 190;
  cLineColumnWidth = 70;
  cTextColumnWidth = 480;

{ TAtlasInsightDialog }

constructor TAtlasInsightDialog.CreateDialog(AOwner: TComponent; const AErrors: TArray<TAtlasInsightError>;
  const AServices: TAtlasErrorInsightServices; AMode: TAtlasInsightMode);
var
  mList: TWinControl;
  mButtons: TAtlasButtonRow;
begin
  FErrors := AErrors;
  FServices := AServices;
  FMode := AMode;
  FJumpIndex := cNoSelection;
  inherited CreateDialog(AOwner, TAtlasInsightStrings.Text(TAtlasInsightTextId.Title), cDialogWidth);
  mList := AddRow(cListHeight);
  BuildList(mList);
  FNote := AddNote(cNoteHeight);
  FNote.ShowAccelChar := False;
  // Eine Knopfzeile; „Zur Stelle“ ist der Standardknopf, die Eingabetaste in der Liste springt also auch.
  mButtons := AddButtonRow;
  FJump := mButtons.AddButton(TAtlasInsightStrings.Text(TAtlasInsightTextId.Jump), TAtlasButtonKind.Default);
  FJump.OnClick := JumpClick;
  FSwitch := mButtons.AddButton(TAtlasInsightStrings.Text(TAtlasInsightTextId.SwitchOff), TAtlasButtonKind.Plain);
  FSwitch.OnClick := SwitchClick;
  mButtons.AddButton(TAtlasInsightStrings.Text(TAtlasInsightTextId.Close), TAtlasButtonKind.Cancel);
  FitHeight;
  AllowResize(mList);
  FillColumns;
  FillList;
  UpdateSwitch;
  ShowNote;
  UpdateJump;
  ActiveControl := FList;
end;

procedure TAtlasInsightDialog.BuildList(AParent: TWinControl);
begin
  FList := TAtlasListView.Create(Self);
  FList.Sortable := True;
  FList.ViewStyle := vsReport;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  FList.Align := alClient;
  FList.Parent := AParent;
  FList.OnSelectItem := SelectionChanged;
  FList.OnDblClick := ListDblClick;
end;

procedure TAtlasInsightDialog.FillColumns;
begin
  FList.HandleNeeded;
  FList.Columns.BeginUpdate;
  try
    FList.Columns.Clear;
    FList.AddColumn(TAtlasInsightStrings.Text(TAtlasInsightTextId.ColumnFile), cFileColumnWidth);
    FList.AddColumn(TAtlasInsightStrings.Text(TAtlasInsightTextId.ColumnLine), cLineColumnWidth);
    FList.AddColumn(TAtlasInsightStrings.Text(TAtlasInsightTextId.ColumnText), cTextColumnWidth);
  finally
    FList.Columns.EndUpdate;
  end;
end;

procedure TAtlasInsightDialog.FillList;
var
  mIndex: Integer;
  mItem: TListItem;
begin
  FList.HandleNeeded;
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mIndex := 0 to High(FErrors) do
    begin
      mItem := FList.Items.Add;
      mItem.Caption := ExtractFileName(FErrors[mIndex].FileName.Replace('/', PathDelim));
      mItem.SubItems.Add(IntToStr(FErrors[mIndex].Line));
      mItem.SubItems.Add(FErrors[mIndex].Text);
    end;
  finally
    FList.Items.EndUpdate;
    FList.Resort;
  end;
end;

function TAtlasInsightDialog.NoteText: string;
begin
  Result := TAtlasInsightStrings.Text(TAtlasInsightTextId.NoteList);
  if (FMode = TAtlasInsightMode.List) and Assigned(FServices.InsightOn) and not FServices.InsightOn() then
  begin
    Result := TAtlasInsightStrings.Text(TAtlasInsightTextId.NoteIsOff);
  end
  else if FMode = TAtlasInsightMode.Offer then
  begin
    Result := TAtlasInsightStrings.Text(TAtlasInsightTextId.NoteOffer);
  end
  else if FMode = TAtlasInsightMode.Unreadable then
  begin
    Result := TAtlasInsightStrings.Text(TAtlasInsightTextId.NoteUnreadable);
  end
  else if Length(FErrors) = 0 then
  begin
    Result := TAtlasInsightStrings.Text(TAtlasInsightTextId.NoteEmpty);
  end;
end;

procedure TAtlasInsightDialog.ShowNote;
begin
  FNote.ShowNote(NoteText, TAtlasSignalKind.Info);
end;

function TAtlasInsightDialog.SwitchCaption: string;
begin
  Result := FSwitch.Caption;
end;

procedure TAtlasInsightDialog.UpdateSwitch;
begin
  FSwitch.Enabled := Assigned(FServices.SetInsight);
  if Assigned(FServices.InsightOn) and not FServices.InsightOn() then
  begin
    FSwitch.Caption := TAtlasInsightStrings.Text(TAtlasInsightTextId.SwitchOn);
  end
  else
  begin
    FSwitch.Caption := TAtlasInsightStrings.Text(TAtlasInsightTextId.SwitchOff);
  end;
end;

procedure TAtlasInsightDialog.UpdateJump;
var
  mIndex: Integer;
begin
  mIndex := FList.SelectedRow;
  FJump.Enabled := (mIndex >= 0) and (mIndex <= High(FErrors)) and (FErrors[mIndex].FileName <> '');
end;

procedure TAtlasInsightDialog.SelectRow(AIndex: Integer);
begin
  FList.HandleNeeded;
  if (AIndex >= 0) and (AIndex < FList.Items.Count) then
  begin
    FList.SelectDataRow(AIndex);
  end;
  UpdateJump;
end;

procedure TAtlasInsightDialog.JumpSelected;
var
  mIndex: Integer;
begin
  mIndex := FList.SelectedRow;
  if (mIndex < 0) or (mIndex > High(FErrors)) or (FErrors[mIndex].FileName = '') then
  begin
    Exit;
  end;
  FJumpIndex := mIndex;
  ModalResult := mrOk;
end;

procedure TAtlasInsightDialog.PressJump;
begin
  JumpSelected;
end;

procedure TAtlasInsightDialog.PressSwitch;
var
  mTurnOn: Boolean;
  mDone: Boolean;
begin
  if not Assigned(FServices.SetInsight) then
  begin
    Exit;
  end;
  mTurnOn := Assigned(FServices.InsightOn) and not FServices.InsightOn();
  mDone := FServices.SetInsight(mTurnOn);
  UpdateSwitch;
  if not mDone then
  begin
    FNote.ShowNote(TAtlasInsightStrings.Text(TAtlasInsightTextId.SwitchFailed), TAtlasSignalKind.Warn);
  end
  else if mTurnOn then
  begin
    FNote.ShowNote(TAtlasInsightStrings.Text(TAtlasInsightTextId.SwitchedOn), TAtlasSignalKind.Ok);
  end
  else
  begin
    FNote.ShowNote(TAtlasInsightStrings.Text(TAtlasInsightTextId.SwitchedOff), TAtlasSignalKind.Ok);
  end;
end;

function TAtlasInsightDialog.HasJump: Boolean;
begin
  Result := (FJumpIndex >= 0) and (FJumpIndex <= High(FErrors));
end;

function TAtlasInsightDialog.JumpTarget: TAtlasInsightError;
begin
  Result := Default(TAtlasInsightError);
  if HasJump then
  begin
    Result := FErrors[FJumpIndex];
  end;
end;

function TAtlasInsightDialog.Count: Integer;
begin
  Result := FList.Items.Count;
end;

procedure TAtlasInsightDialog.JumpClick(Sender: TObject);
begin
  JumpSelected;
end;

procedure TAtlasInsightDialog.SwitchClick(Sender: TObject);
begin
  PressSwitch;
end;

procedure TAtlasInsightDialog.SelectionChanged(Sender: TObject; AItem: TListItem; ASelected: Boolean);
begin
  UpdateJump;
end;

procedure TAtlasInsightDialog.ListDblClick(Sender: TObject);
begin
  JumpSelected;
end;

end.
