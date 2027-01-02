/// <summary>Eingaben im Dialog „Issue anlegen“ für GitHub: Felder einer Issue-Vorlage und weitere Felder, reine
/// VCL.</summary>
/// <remarks>
/// Eingaben im Dialog „Issue anlegen“ für GitHub (#2137), reine VCL:
/// - TAtlasNewIssueFormPanel: die Felder einer Issue-Vorlage untereinander in
///   einem rollbaren Bereich, je Feld die Beschriftung (Pflichtfelder mit „*“)
///   und darunter die Eingabe: input als Eingabefeld, textarea mehrzeilig (mit
///   render in Consolas), dropdown als Klappliste bzw. mit multiple als
///   Kontrollkästchen, checkboxes als Kontrollkästchen, markdown als
///   schreibgeschützter Hinweistext. Beschreibung und Platzhalter der Vorlage
///   stehen im Tooltip.
/// - TAtlasNewIssueFieldRows: die Issue-Felder des Repositorys (Text, Zahl,
///   Datum, Einfachauswahl) als Zeilen wie die übrigen des Dialogs.
/// Lesen, Vorbelegen, Prüfen und Beschreibung macht IAtlasNewIssueRules (Issues.Contract.NewIssue);
/// hier stehen nur Aufbau, Werte setzen und Werte lesen. Die Steuerelemente
/// brauchen beim Aufbau kein Fenster (Klapplisten über TAtlasNewIssueBox).</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.NewIssueForm;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.Tracker.Issues.Contract.IssueForms,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue,
  Atlas.IDE.Tracker.Issues.Hosting.NewIssueBox;

type
  /// <summary>Eingabe zu einem Feld der Vorlage: genau eines von Edit, Memo, Box bzw. Checks ist gesetzt.</summary>
  TAtlasNewIssueFormInput = record
    Edit: TEdit;
    Memo: TMemo;
    Box: TAtlasNewIssueBox;
    /// <summary>Box mit leerem ersten Eintrag (Feld ohne Pflicht): Option = Choice - 1.</summary>
    BoxOffset: Integer;
    Checks: TArray<TCheckBox>;
    /// <summary>Erstes Steuerelement für den Fokus; nil bei markdown.</summary>
    Focus: TWinControl;
    /// <summary>Beschriftung über der Eingabe; nil bei markdown.</summary>
    Caption: TLabel;
  end;

  /// <summary>Felder einer Issue-Vorlage in einem rollbaren Bereich.</summary>
  TAtlasNewIssueFormPanel = class(TScrollBox)
  private
    FForm: TAtlasIssueForm;
    FHost: TPanel;
    FInputs: TArray<TAtlasNewIssueFormInput>;
    FNote: TMemo;
    FOnInput: TNotifyEvent;
    /// <summary>AValue auf die Bildschirmauflösung skaliert.</summary>
    function Scaled(AValue: Integer): Integer;
    /// <summary>Zeile der Höhe AHeight anlegen.</summary>
    function AddRow(AHeight: Integer): TPanel;
    /// <summary>Beschriftung des Feldes AField in ARow anlegen, Pflichtfelder mit Stern.</summary>
    function AddCaption(ARow: TPanel; const AField: TAtlasIssueFormField): TLabel;
    /// <summary>Ein- oder mehrzeilige Eingabe in ARow bei ATop anlegen.</summary>
    function AddText(ARow: TPanel; ATop, AHeight: Integer; AMultiLine: Boolean): TCustomEdit;
    /// <summary>Häkchen der Optionen AOptions in ARow bei ATop anlegen.</summary>
    procedure AddChecks(ARow: TPanel; ATop: Integer; const AOptions: TArray<string>;
      var AInput: TAtlasNewIssueFormInput);
    /// <summary>Klappliste des Feldes AField in ARow bei ATop anlegen.</summary>
    procedure AddChoice(ARow: TPanel; ATop: Integer; const AField: TAtlasIssueFormField;
      var AInput: TAtlasNewIssueFormInput);
    /// <summary>Eingabe für das Feld AField anlegen.</summary>
    function BuildField(const AField: TAtlasIssueFormField): TAtlasNewIssueFormInput;
    /// <summary>Antwort AAnswer in die Eingabe AInput übernehmen.</summary>
    procedure SetAnswer(const AInput: TAtlasNewIssueFormInput; const AAnswer: TAtlasIssueFormAnswer);
    /// <summary>Antwort aus der Eingabe AInput.</summary>
    function AnswerOf(const AInput: TAtlasNewIssueFormInput): TAtlasIssueFormAnswer;
    /// <summary>Änderungen an der Eingabe AInput über FOnInput melden.</summary>
    procedure Connect(const AInput: TAtlasNewIssueFormInput);
    /// <summary>Bereich leeren.</summary>
    procedure ClearHost;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Felder von AForm mit den Werten AAnswers aufbauen; AWidth: Breite des Inhalts, ANote: Zeile über den
    /// Feldern ('' = keine).</summary>
    procedure ShowForm(const AForm: TAtlasIssueForm; const AAnswers: TAtlasIssueFormAnswers; AWidth: Integer;
      const ANote: string);
    /// <summary>Eingaben je Feld der Vorlage (markdown leer).</summary>
    function Answers: TAtlasIssueFormAnswers;
    /// <summary>Texte aus AAnswers in die Textfelder übernehmen, je Feld mit „Rückgängig“ (#2646); die übrigen
    /// Eingaben bleiben. Fokus auf das erste geänderte.</summary>
    procedure ChangeTexts(const AAnswers: TAtlasIssueFormAnswers);
    /// <summary>Beschriftungen der Felder bzw. Optionen ACaptions (leere Pflichtfelder, #2646) als Warnung zeigen,
    /// alle übrigen wie gewohnt.</summary>
    procedure MarkEmpty(const ACaptions: TArray<string>);
    /// <summary>Fokus auf das erste Feld mit der Beschriftung bzw. Option ACaption.</summary>
    procedure FocusCaption(const ACaption: string);
    /// <summary>Gezeigte Vorlage.</summary>
    property Form: TAtlasIssueForm read FForm;
    /// <summary>Eingaben je Feld.</summary>
    property Inputs: TArray<TAtlasNewIssueFormInput> read FInputs;
    /// <summary>Zeile über den Feldern (Labels, Zuständige, Projekte der Vorlage bzw. Hinweis).</summary>
    property Note: TMemo read FNote;
    /// <summary>Eine Eingabe hat sich geändert, von Hand oder durch ChangeTexts; vor ShowForm setzen.</summary>
    property OnInput: TNotifyEvent read FOnInput write FOnInput;
  end;

  /// <summary>Issue-Felder des Repositorys als Zeilen mit Beschriftung links.</summary>
  TAtlasNewIssueFieldRows = class(TPanel)
  private
    FFields: TArray<TAtlasGitHubIssueField>;
    FEdits: TArray<TEdit>;
    FBoxes: TArray<TAtlasNewIssueBox>;
    /// <summary>AValue auf die Bildschirmauflösung skaliert.</summary>
    function Scaled(AValue: Integer): Integer;
  public
    destructor Destroy; override;
    /// <summary>Zeilen für AFields aufbauen (alte entfallen); Höhe danach = Zeilen × ARowHeight.</summary>
    procedure ShowFields(const AFields: TArray<TAtlasGitHubIssueField>; ALabelWidth, ARowHeight: Integer);
    /// <summary>Werte der ausgefüllten Felder.</summary>
    function Values: TArray<TAtlasGitHubFieldValue>;
    /// <summary>Name des ersten Felds, dessen Wert nach ARules nicht zu seiner Art passt; '' wenn alle passen.
    /// </summary>
    function InvalidField(const ARules: IAtlasNewIssueRules): string;
    /// <summary>Felder.</summary>
    property Fields: TArray<TAtlasGitHubIssueField> read FFields;
    /// <summary>Eingaben der Textfelder.</summary>
    property Edits: TArray<TEdit> read FEdits;
    /// <summary>Klapplisten der Auswahlfelder.</summary>
    property Boxes: TArray<TAtlasNewIssueBox> read FBoxes;
  end;

implementation

uses
  System.Math,
  System.StrUtils,
  Vcl.Graphics,
  Atlas.IDE.Tracker.Issues.Hosting.NewIssueHints,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service;

const
  cGap = 8;
  cCaptionHeight = 20;
  cEditHeight = 24;
  cMemoHeight = 72;
  cNoteHeight = 52;
  cCheckHeight = 22;
  cCodeFontName = 'Consolas';
  cRequiredMark = ' *';
  cControlTop = 4;

{ TAtlasNewIssueFormPanel }

constructor TAtlasNewIssueFormPanel.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BorderStyle := bsNone;
  HorzScrollBar.Visible := False;
  VertScrollBar.Tracking := True;
  FForm := TAtlasIssueForm.Empty;
end;

destructor TAtlasNewIssueFormPanel.Destroy;
begin
  FInputs := nil;
  FForm := TAtlasIssueForm.Empty;
  inherited Destroy;
end;

function TAtlasNewIssueFormPanel.Scaled(AValue: Integer): Integer;
begin
  Result := ScaleValue(AValue);
end;

function TAtlasNewIssueFormPanel.AddRow(AHeight: Integer): TPanel;
begin
  Result := TPanel.Create(FHost);
  Result.Top := FHost.Height;
  Result.Height := AHeight;
  Result.Align := alTop;
  Result.Parent := FHost;
  Result.BevelOuter := bvNone;
  FHost.Height := FHost.Height + AHeight;
end;

function TAtlasNewIssueFormPanel.AddCaption(ARow: TPanel; const AField: TAtlasIssueFormField): TLabel;
begin
  Result := TLabel.Create(FHost);
  Result.Parent := ARow;
  Result.Left := 0;
  Result.Top := Scaled(cControlTop);
  Result.ShowAccelChar := False;
  Result.Caption := AField.Caption;
  if AField.Required then
  begin
    Result.Caption := AField.Caption + cRequiredMark;
  end;
  Result.Hint := AField.Description;
  Result.ShowHint := AField.Description <> '';
end;

function TAtlasNewIssueFormPanel.AddText(ARow: TPanel; ATop, AHeight: Integer; AMultiLine: Boolean): TCustomEdit;
begin
  if AMultiLine then
  begin
    Result := TMemo.Create(FHost);
    TMemo(Result).ScrollBars := ssVertical;
    TMemo(Result).WantReturns := True;
  end
  else
  begin
    Result := TEdit.Create(FHost);
  end;
  Result.Parent := ARow;
  Result.Left := 0;
  Result.Top := ATop;
  Result.Width := ARow.ClientWidth - Scaled(cGap);
  Result.Height := AHeight;
  Result.Anchors := [akLeft, akTop, akRight];
end;

procedure TAtlasNewIssueFormPanel.AddChecks(ARow: TPanel; ATop: Integer; const AOptions: TArray<string>;
  var AInput: TAtlasNewIssueFormInput);
var
  mIndex: Integer;
  mCheck: TCheckBox;
begin
  for mIndex := 0 to High(AOptions) do
  begin
    mCheck := TCheckBox.Create(FHost);
    mCheck.Parent := ARow;
    mCheck.Left := 0;
    mCheck.Top := ATop + mIndex * Scaled(cCheckHeight);
    mCheck.Width := ARow.ClientWidth - Scaled(cGap);
    mCheck.Anchors := [akLeft, akTop, akRight];
    // „&“ gilt in der Beschriftung sonst als Tastenkürzel.
    mCheck.Caption := AOptions[mIndex].Replace('&', '&&');
    AInput.Checks := AInput.Checks + [mCheck];
  end;
  if Length(AInput.Checks) > 0 then
  begin
    AInput.Focus := AInput.Checks[0];
  end;
end;

/// <summary>Klappliste mit einer Auswahl; ohne Pflicht zuerst ein leerer Eintrag (BoxOffset 1).</summary>
procedure TAtlasNewIssueFormPanel.AddChoice(ARow: TPanel; ATop: Integer; const AField: TAtlasIssueFormField;
  var AInput: TAtlasNewIssueFormInput);
var
  mValues: TArray<string>;
begin
  AInput.Box := TAtlasNewIssueBox.Create(FHost);
  AInput.Box.Style := csDropDownList;
  AInput.Box.Parent := ARow;
  AInput.Box.Left := 0;
  AInput.Box.Top := ATop;
  AInput.Box.Width := ARow.ClientWidth - Scaled(cGap);
  AInput.Box.Anchors := [akLeft, akTop, akRight];
  mValues := AField.Options;
  // Ohne Pflicht lässt GitHub die Auswahl leer („None“).
  if not AField.Required then
  begin
    mValues := TArray<string>.Create('') + mValues;
    AInput.BoxOffset := 1;
  end;
  AInput.Box.SetValues(mValues);
  AInput.Focus := AInput.Box;
end;

/// <summary>Höhe der Zeile eines Felds ohne Beschriftung.</summary>
function InputHeight(const AField: TAtlasIssueFormField): Integer;
begin
  case AField.Kind of
    TAtlasIssueFormKind.Markdown:
      Result := cNoteHeight;
    TAtlasIssueFormKind.Textarea:
      Result := cMemoHeight;
    TAtlasIssueFormKind.Checkboxes:
      Result := Max(1, Length(AField.Options)) * cCheckHeight;
    TAtlasIssueFormKind.Dropdown:
      begin
        Result := cEditHeight;
        if AField.Multiple then
        begin
          Result := Max(1, Length(AField.Options)) * cCheckHeight;
        end;
      end;
  else
    Result := cEditHeight;
  end;
end;

/// <summary>Hinweistext (markdown) bzw. Zeile über den Feldern: schreibgeschützt, ohne Rahmen.</summary>
procedure StyleNote(AMemo: TMemo);
begin
  AMemo.ReadOnly := True;
  AMemo.BorderStyle := bsNone;
  AMemo.ParentColor := True;
  AMemo.TabStop := False;
  AMemo.ScrollBars := ssNone;
end;

function TAtlasNewIssueFormPanel.BuildField(const AField: TAtlasIssueFormField): TAtlasNewIssueFormInput;
var
  mRow: TPanel;
  mTop: Integer;
begin
  Result := Default(TAtlasNewIssueFormInput);
  Result.Checks := nil;
  mTop := 0;
  mRow := AddRow(Scaled(InputHeight(AField) + cGap));
  if AField.Editable then
  begin
    mRow.Height := mRow.Height + Scaled(cCaptionHeight);
    FHost.Height := FHost.Height + Scaled(cCaptionHeight);
    Result.Caption := AddCaption(mRow, AField);
    mTop := Scaled(cCaptionHeight);
  end;
  case AField.Kind of
    TAtlasIssueFormKind.Markdown:
      begin
        Result.Memo := TMemo(AddText(mRow, mTop, Scaled(cNoteHeight), True));
        StyleNote(Result.Memo);
        Result.Memo.Text := StringReplace(AField.Value, #10, sLineBreak, [rfReplaceAll]);
      end;
    TAtlasIssueFormKind.Input:
      begin
        Result.Edit := TEdit(AddText(mRow, mTop, Scaled(cEditHeight), False));
        Result.Edit.TextHint := AField.Placeholder;
        Result.Focus := Result.Edit;
      end;
    TAtlasIssueFormKind.Textarea:
      begin
        Result.Memo := TMemo(AddText(mRow, mTop, Scaled(cMemoHeight), True));
        if AField.Render <> '' then
        begin
          Result.Memo.Font.Name := cCodeFontName;
          Result.Memo.WordWrap := False;
          Result.Memo.ScrollBars := ssBoth;
        end;
        Result.Focus := Result.Memo;
      end;
    TAtlasIssueFormKind.Dropdown:
      begin
        if AField.Multiple then
        begin
          AddChecks(mRow, mTop, AField.Options, Result);
        end
        else
        begin
          AddChoice(mRow, mTop, AField, Result);
        end;
      end;
    TAtlasIssueFormKind.Checkboxes:
      AddChecks(mRow, mTop, AField.Options, Result);
  end;
  // Beschreibung und Platzhalter der Vorlage als Tooltip (ein Memo kennt keinen Platzhaltertext).
  if (Result.Focus <> nil) and (Trim(AField.Description + AField.Placeholder) <> '') then
  begin
    Result.Focus.Hint := Trim(AField.Description + sLineBreak + AField.Placeholder);
    Result.Focus.ShowHint := True;
  end;
end;

procedure TAtlasNewIssueFormPanel.SetAnswer(const AInput: TAtlasNewIssueFormInput;
  const AAnswer: TAtlasIssueFormAnswer);
var
  mIndex: Integer;
begin
  if AInput.Edit <> nil then
  begin
    AInput.Edit.Text := AAnswer.Text;
  end
  else if (AInput.Memo <> nil) and (AInput.Focus <> nil) then
  begin
    AInput.Memo.Text := StringReplace(AAnswer.Text, #10, sLineBreak, [rfReplaceAll]);
  end
  else if AInput.Box <> nil then
  begin
    AInput.Box.Choice := AInput.BoxOffset - 1;
    if Length(AAnswer.Chosen) > 0 then
    begin
      AInput.Box.Choice := AAnswer.Chosen[0] + AInput.BoxOffset;
    end;
  end;
  for mIndex := 0 to High(AInput.Checks) do
  begin
    AInput.Checks[mIndex].Checked := AAnswer.Has(mIndex);
  end;
end;

function TAtlasNewIssueFormPanel.AnswerOf(const AInput: TAtlasNewIssueFormInput): TAtlasIssueFormAnswer;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasIssueFormAnswer);
  Result.Chosen := nil;
  if AInput.Edit <> nil then
  begin
    Result.Text := AInput.Edit.Text;
  end
  else if (AInput.Memo <> nil) and (AInput.Focus <> nil) then
  begin
    Result.Text := StringReplace(AInput.Memo.Text, sLineBreak, #10, [rfReplaceAll]);
  end
  else if (AInput.Box <> nil) and (AInput.Box.Choice - AInput.BoxOffset >= 0) then
  begin
    Result.Chosen := [AInput.Box.Choice - AInput.BoxOffset];
  end;
  for mIndex := 0 to High(AInput.Checks) do
  begin
    if AInput.Checks[mIndex].Checked then
    begin
      Result.Chosen := Result.Chosen + [mIndex];
    end;
  end;
end;

procedure TAtlasNewIssueFormPanel.Connect(const AInput: TAtlasNewIssueFormInput);
var
  mCheck: TCheckBox;
begin
  if AInput.Edit <> nil then
  begin
    AInput.Edit.OnChange := FOnInput;
  end;
  if AInput.Memo <> nil then
  begin
    AInput.Memo.OnChange := FOnInput;
  end;
  if AInput.Box <> nil then
  begin
    AInput.Box.OnChange := FOnInput;
  end;
  for mCheck in AInput.Checks do
  begin
    mCheck.OnClick := FOnInput;
  end;
end;

procedure TAtlasNewIssueFormPanel.ClearHost;
begin
  FInputs := nil;
  FNote := nil;
  // Die Steuerelemente gehören FHost; mit ihm gehen sie.
  FreeAndNil(FHost);
end;

procedure TAtlasNewIssueFormPanel.ShowForm(const AForm: TAtlasIssueForm; const AAnswers: TAtlasIssueFormAnswers;
  AWidth: Integer; const ANote: string);
var
  mIndex: Integer;
begin
  ClearHost;
  FForm := AForm;
  FHost := TPanel.Create(Self);
  FHost.BevelOuter := bvNone;
  FHost.Left := 0;
  FHost.Top := 0;
  FHost.Width := AWidth;
  FHost.Height := 0;
  FHost.Parent := Self;
  FHost.Anchors := [akLeft, akTop, akRight];
  if ANote <> '' then
  begin
    FNote := TMemo(AddText(AddRow(Scaled(cNoteHeight)), 0, Scaled(cNoteHeight - cGap), True));
    StyleNote(FNote);
    FNote.Text := ANote;
  end;
  SetLength(FInputs, Length(AForm.Fields));
  for mIndex := 0 to High(AForm.Fields) do
  begin
    FInputs[mIndex] := BuildField(AForm.Fields[mIndex]);
    if mIndex <= High(AAnswers) then
    begin
      SetAnswer(FInputs[mIndex], AAnswers[mIndex]);
    end;
    Connect(FInputs[mIndex]);
  end;
  VertScrollBar.Position := 0;
end;

procedure TAtlasNewIssueFormPanel.ChangeTexts(const AAnswers: TAtlasIssueFormAnswers);
var
  mIndex: Integer;
  mEdit, mFirst: TCustomEdit;
begin
  mFirst := nil;
  for mIndex := 0 to Min(High(FInputs), High(AAnswers)) do
  begin
    mEdit := FInputs[mIndex].Edit;
    if (mEdit = nil) and (FInputs[mIndex].Focus <> nil) then
    begin
      mEdit := FInputs[mIndex].Memo;
    end;
    if (mEdit <> nil) and (TAtlasUndoableText.Get(mEdit) <> AAnswers[mIndex].Text) then
    begin
      TAtlasUndoableText.Replace(mEdit, AAnswers[mIndex].Text);
      if mFirst = nil then
      begin
        mFirst := mEdit;
      end;
    end;
  end;
  if mFirst <> nil then
  begin
    ScrollInView(mFirst);
    TAtlasUndoableText.Focus(mFirst);
  end;
end;

procedure TAtlasNewIssueFormPanel.MarkEmpty(const ACaptions: TArray<string>);
var
  mIndex, mOption: Integer;
  mEmpty: Boolean;
  mColor: TColor;
begin
  for mIndex := 0 to Min(High(FInputs), High(FForm.Fields)) do
  begin
    mEmpty := MatchText(FForm.Fields[mIndex].Caption, ACaptions);
    for mOption := 0 to High(FInputs[mIndex].Checks) do
    begin
      mEmpty := mEmpty or MatchText(FForm.Fields[mIndex].Options[mOption], ACaptions);
    end;
    mColor := clDefault;
    if mEmpty then
    begin
      mColor := TAtlasUiTheme.TextColor(TAtlasSignalKind.Warn);
    end;
    if FInputs[mIndex].Caption <> nil then
    begin
      TAtlasUiTheme.UseFontColor(FInputs[mIndex].Caption, mColor);
    end;
  end;
end;

function TAtlasNewIssueFormPanel.Answers: TAtlasIssueFormAnswers;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(FInputs));
  for mIndex := 0 to High(FInputs) do
  begin
    Result[mIndex] := AnswerOf(FInputs[mIndex]);
  end;
end;

procedure TAtlasNewIssueFormPanel.FocusCaption(const ACaption: string);
var
  mIndex, mOption: Integer;
  mTarget: TWinControl;
begin
  mTarget := nil;
  for mIndex := 0 to Min(High(FInputs), High(FForm.Fields)) do
  begin
    if SameText(FForm.Fields[mIndex].Caption, ACaption) then
    begin
      mTarget := FInputs[mIndex].Focus;
    end;
    for mOption := 0 to High(FInputs[mIndex].Checks) do
    begin
      if (mTarget = nil) and SameText(FForm.Fields[mIndex].Options[mOption], ACaption) then
      begin
        mTarget := FInputs[mIndex].Checks[mOption];
      end;
    end;
    if mTarget <> nil then
    begin
      Break;
    end;
  end;
  if mTarget = nil then
  begin
    Exit;
  end;
  ScrollInView(mTarget);
  TAtlasUndoableText.Focus(mTarget);
end;

{ TAtlasNewIssueFieldRows }

destructor TAtlasNewIssueFieldRows.Destroy;
begin
  FFields := nil;
  FEdits := nil;
  FBoxes := nil;
  inherited Destroy;
end;

function TAtlasNewIssueFieldRows.Scaled(AValue: Integer): Integer;
begin
  Result := ScaleValue(AValue);
end;

procedure TAtlasNewIssueFieldRows.ShowFields(const AFields: TArray<TAtlasGitHubIssueField>;
  ALabelWidth, ARowHeight: Integer);
var
  mIndex: Integer;
  mLabel: TLabel;
  mControl: TWinControl;
begin
  while ControlCount > 0 do
  begin
    Controls[0].Free;
  end;
  FFields := AFields;
  SetLength(FEdits, Length(AFields));
  SetLength(FBoxes, Length(AFields));
  Height := Length(AFields) * Scaled(ARowHeight);
  for mIndex := 0 to High(AFields) do
  begin
    FEdits[mIndex] := nil;
    FBoxes[mIndex] := nil;
    if AFields[mIndex].Kind = TAtlasIssueFieldKind.SingleSelect then
    begin
      FBoxes[mIndex] := TAtlasNewIssueBox.Create(Self);
      FBoxes[mIndex].Style := csDropDownList;
      FBoxes[mIndex].SetValues(TArray<string>.Create('') + AFields[mIndex].Options);
      mControl := FBoxes[mIndex];
    end
    else
    begin
      FEdits[mIndex] := TEdit.Create(Self);
      if AFields[mIndex].Kind = TAtlasIssueFieldKind.Date then
      begin
        FEdits[mIndex].TextHint := TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueDateHint);
      end;
      mControl := FEdits[mIndex];
    end;
    mControl.Parent := Self;
    mControl.Left := Scaled(cGap) + Scaled(ALabelWidth);
    mControl.Top := mIndex * Scaled(ARowHeight) + Scaled(cControlTop);
    mControl.Width := ClientWidth - mControl.Left - Scaled(cGap);
    mControl.Anchors := [akLeft, akTop, akRight];
    mLabel := TLabel.Create(Self);
    mLabel.Parent := Self;
    mLabel.Left := Scaled(cGap);
    mLabel.Top := mIndex * Scaled(ARowHeight) + Scaled(cGap);
    mLabel.ShowAccelChar := False;
    mLabel.Caption := AFields[mIndex].Name + ':';
    mLabel.FocusControl := mControl;
  end;
end;

function TAtlasNewIssueFieldRows.Values: TArray<TAtlasGitHubFieldValue>;
var
  mIndex: Integer;
  mText: string;
begin
  Result := nil;
  for mIndex := 0 to High(FFields) do
  begin
    mText := '';
    if FEdits[mIndex] <> nil then
    begin
      mText := Trim(FEdits[mIndex].Text);
    end
    else if (FBoxes[mIndex] <> nil) and (FBoxes[mIndex].Choice > 0) then
    begin
      mText := FFields[mIndex].Options[FBoxes[mIndex].Choice - 1];
    end;
    if mText <> '' then
    begin
      Result := Result + [TAtlasGitHubFieldValue.Create(FFields[mIndex], mText)];
    end;
  end;
end;

function TAtlasNewIssueFieldRows.InvalidField(const ARules: IAtlasNewIssueRules): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to High(FFields) do
  begin
    if (FEdits[mIndex] <> nil) and not ARules.ValidValue(FFields[mIndex], FEdits[mIndex].Text) then
    begin
      Exit(FFields[mIndex].Name);
    end;
  end;
end;

end.
