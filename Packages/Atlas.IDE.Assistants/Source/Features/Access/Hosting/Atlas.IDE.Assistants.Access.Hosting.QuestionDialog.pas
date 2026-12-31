/// <summary>Fenster „KI-Assistent fragt“ (#2620), reine VCL und nicht modal.</summary>
/// <remarks>
/// Frage, Antworten zur Auswahl als Optionsfelder, bei erlaubter freier Antwort „Eigene Antwort:“ mit Eingabefeld
/// (ohne Optionen nur das Feld), darunter, wie viele Fragen danach noch warten, und „Antworten“, „Später“,
/// „Abbrechen“. Das Fenster zeigt immer eine Frage; ShowQuestion baut den Inhalt für die nächste neu, die Knöpfe
/// bleiben. Schließen über das Kreuz zählt wie „Später“. Was mit der Antwort geschieht, entscheidet der Eingang
/// (OnAnswer, OnLater, OnCancel); welche Antwort gewählt ist, sagt TAtlasQuestionChoice
/// (Atlas.IDE.Assistants.Access.Hosting.QuestionModel) über TAtlasQuestion.Chosen. Den Titel bildet der Eingang.
/// TAtlasQuestionWindow stellt das Fenster dem Eingang als IAtlasQuestionView bereit und gibt es mit der letzten
/// Referenz frei.</remarks>
unit Atlas.IDE.Assistants.Access.Hosting.QuestionDialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.Assistants.Access.Contract.Questions,
  Atlas.IDE.Assistants.Access.Hosting.QuestionModel,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Text.TestSeam;

type
  TAtlasQuestionDialog = class(TAtlasDialog)
  public const
    /// <summary>SelectedOption: nichts gewählt.</summary>
    cNoAnswer = TAtlasQuestionChoice.cNoAnswer;
  private
    FQuestion: TAtlasQuestion;
    FBody: TPanel;
    FText: TLabel;
    FOptions: TArray<TRadioButton>;
    FOwn: TRadioButton;
    FEdit: TEdit;
    FMore: TLabel;
    FButtons: TAtlasButtonRow;
    FAnswer: TButton;
    FLater: TButton;
    FCancel: TButton;
    FOnAnswer: TAtlasQuestionAnswerProc;
    FOnLater: TAtlasQuestionIdProc;
    FOnCancel: TAtlasQuestionIdProc;
    /// <summary>Inhalt für die aktuelle Frage neu aufbauen; AWaiting Fragen warten danach.</summary>
    procedure BuildBody(AWaiting: Integer);
    /// <summary>Stand der Optionsfelder und des Eingabefelds.</summary>
    function Choice: TAtlasQuestionChoice;
    /// <summary>Optionsfeld mit ACaption an ATop anlegen; ATop rückt weiter.</summary>
    function AddRadio(const ACaption: string; var ATop: Integer): TRadioButton;
    /// <summary>Auswahl geändert: Eingabefeld und „Antworten“ freigeben.</summary>
    procedure ChoiceChanged(Sender: TObject);
    /// <summary>Text getippt: eigene Antwort wählen.</summary>
    procedure EditChanged(Sender: TObject);
    /// <summary>Knopf „Antworten“: gewählte Antwort melden.</summary>
    procedure AnswerClick(Sender: TObject);
    /// <summary>Knopf „Später“: Frage zurückstellen.</summary>
    procedure LaterClick(Sender: TObject);
    /// <summary>Knopf „Abbrechen“: Frage ablehnen.</summary>
    procedure CancelClick(Sender: TObject);
    /// <summary>Schließen: nur verbergen und die Frage zurückstellen.</summary>
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
  public
    /// <summary>Fenster mit seinen Knöpfen; den Inhalt baut ShowQuestion.</summary>
    constructor CreateQuestion(AOwner: TComponent);
    /// <summary>AQuestion mit dem Titel ACaption zeigen (Inhalt neu); AWaiting: so viele Fragen warten danach noch.
    /// </summary>
    procedure ShowQuestion(const AQuestion: TAtlasQuestion; const ACaption: string; AWaiting: Integer);
    /// <summary>„Danach warten noch n Fragen“ nachführen, ohne die Auswahl anzutasten.</summary>
    procedure SetWaiting(AWaiting: Integer);
    /// <summary>Gewählte Option (ab 0), -1 die eigene Antwort, -2 nichts.</summary>
    function SelectedOption: Integer;
    /// <summary>Gewählte Antwort; False, wenn nichts gewählt ist.</summary>
    function TryAnswer(out AAnswer: string): Boolean;
    /// <summary>Angezeigte Frage.</summary>
    property Question: TAtlasQuestion read FQuestion;
    /// <summary>Text der Frage (für Tests).</summary>
    [TestSeam]
    property TextLabel: TLabel read FText;
    /// <summary>Optionsfelder der Antworten (für Tests).</summary>
    [TestSeam]
    property Options: TArray<TRadioButton> read FOptions;
    /// <summary>Optionsfeld „Eigene Antwort“ (für Tests); nil ohne freie Antwort.</summary>
    [TestSeam]
    property OwnAnswer: TRadioButton read FOwn;
    /// <summary>Eingabefeld der eigenen Antwort (für Tests); nil ohne freie Antwort.</summary>
    [TestSeam]
    property AnswerEdit: TEdit read FEdit;
    /// <summary>Zeile der wartenden Fragen (für Tests); leerer Text, wenn keine wartet.</summary>
    [TestSeam]
    property MoreLabel: TLabel read FMore;
    /// <summary>Knopf „Antworten“ (für Tests).</summary>
    [TestSeam]
    property AnswerButton: TButton read FAnswer;
    /// <summary>Knopf „Später“ (für Tests).</summary>
    [TestSeam]
    property LaterButton: TButton read FLater;
    /// <summary>Knopf „Abbrechen“ (für Tests).</summary>
    [TestSeam]
    property CancelButton: TButton read FCancel;
    /// <summary>Antwort gewählt.</summary>
    property OnAnswer: TAtlasQuestionAnswerProc read FOnAnswer write FOnAnswer;
    /// <summary>Frage zurückgestellt.</summary>
    property OnLater: TAtlasQuestionIdProc read FOnLater write FOnLater;
    /// <summary>Frage abgelehnt.</summary>
    property OnCancel: TAtlasQuestionIdProc read FOnCancel write FOnCancel;
  end;

  /// <summary>Das Fenster für den Eingang; gibt es mit der letzten Referenz frei.</summary>
  TAtlasQuestionWindow = class(TInterfacedObject, IAtlasQuestionView)
  private
    FDialog: TAtlasQuestionDialog;
  public
    /// <summary>Fenster mit den Rückmeldungen für Antwort, „Später“ und „Abbrechen“.</summary>
    constructor Create(const AOnAnswer: TAtlasQuestionAnswerProc; const AOnLater, AOnCancel: TAtlasQuestionIdProc);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure ShowQuestion(const AQuestion: TAtlasQuestion; const ACaption: string; AWaiting: Integer);
    /// <inheritdoc/>
    procedure SetWaiting(AWaiting: Integer);
    /// <inheritdoc/>
    procedure Hide;
    /// <inheritdoc/>
    function Visible: Boolean;
    /// <inheritdoc/>
    function ShownId: string;
    /// <summary>Fabrik für die Shell.</summary>
    class function Factory: TAtlasQuestionViewFactory; static;
  end;

implementation

uses
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.IDE.Assistants.Access.Hosting.Texts;

const
  // Maße in logischen Pixeln (96 dpi).
  cDialogWidth = 460;
  cGap = 8;
  cIndent = 16;
  cRadioHeight = 22;
  cEditHeight = 24;

{ TAtlasQuestionDialog }

constructor TAtlasQuestionDialog.CreateQuestion(AOwner: TComponent);
begin
  inherited CreateDialog(AOwner, '', cDialogWidth);
  BorderIcons := [biSystemMenu];
  OnClose := FormClose;
  FBody := nil;
  FMore := nil;
  // Die Knöpfe entstehen einmal; der Inhalt darüber wechselt je Frage.
  FButtons := AddButtonRow;
  FButtons.Align := alBottom;
  FAnswer := FButtons.AddButton(TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.QuestionAnswer),
    TAtlasButtonKind.Default);
  FAnswer.OnClick := AnswerClick;
  FLater := FButtons.AddButton(TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.QuestionLater));
  FLater.OnClick := LaterClick;
  FCancel := FButtons.AddButton(TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.QuestionCancel),
    TAtlasButtonKind.Cancel);
  // Nicht modal: Abbrechen schließt nicht über ModalResult, sondern lehnt ab.
  FCancel.ModalResult := mrNone;
  FCancel.OnClick := CancelClick;
end;

function TAtlasQuestionDialog.AddRadio(const ACaption: string; var ATop: Integer): TRadioButton;
begin
  Result := TRadioButton.Create(FBody);
  Result.Parent := FBody;
  Result.SetBounds(ScaleValue(cIndent), ATop, FBody.ClientWidth - ScaleValue(cIndent + cGap),
    ScaleValue(cRadioHeight));
  Result.Caption := ACaption;
  Result.OnClick := ChoiceChanged;
  ATop := ATop + Result.Height;
end;

procedure TAtlasQuestionDialog.BuildBody(AWaiting: Integer);
var
  mTop, mIndex: Integer;
begin
  // Der alte Inhalt geht ganz; die Knöpfe hängen nicht daran.
  FreeAndNil(FBody);
  FOptions := nil;
  FOwn := nil;
  FEdit := nil;
  FMore := nil;
  FBody := TPanel.Create(Self);
  FBody.BevelOuter := bvNone;
  FBody.Caption := '';
  FBody.ShowCaption := False;
  FBody.SetBounds(0, 0, ClientWidth, ScaleValue(cGap));
  FBody.Parent := Self;
  FText := TAtlasWrapLabel.Create(FBody);
  FText.Parent := FBody;
  FText.ShowAccelChar := False;
  FText.SetBounds(ScaleValue(cGap), ScaleValue(cGap), FBody.ClientWidth - 2 * ScaleValue(cGap), FText.Height);
  FText.Caption := FQuestion.Question;
  mTop := FText.Top + FText.Height + ScaleValue(cGap);
  SetLength(FOptions, Length(FQuestion.Options));
  for mIndex := 0 to High(FQuestion.Options) do
  begin
    FOptions[mIndex] := AddRadio(FQuestion.Options[mIndex], mTop);
  end;
  if FQuestion.AllowText then
  begin
    if FQuestion.Options <> nil then
    begin
      FOwn := AddRadio(TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.QuestionOwnAnswer), mTop);
    end;
    FEdit := TEdit.Create(FBody);
    FEdit.Parent := FBody;
    FEdit.SetBounds(ScaleValue(cIndent), mTop, FBody.ClientWidth - ScaleValue(cIndent + cGap),
      ScaleValue(cEditHeight));
    FEdit.OnChange := EditChanged;
    mTop := mTop + FEdit.Height + ScaleValue(cGap div 2);
  end;
  FMore := TLabel.Create(FBody);
  FMore.Parent := FBody;
  FMore.ShowAccelChar := False;
  FMore.Left := ScaleValue(cGap);
  FMore.Top := mTop + ScaleValue(cGap div 2);
  // Die Zeile bleibt auch ohne wartende Fragen stehen: SetWaiting ändert nur den Text.
  FMore.Caption := ' ';
  mTop := FMore.Top + FMore.Height;
  SetWaiting(AWaiting);
  FBody.Height := mTop + ScaleValue(cGap);
  ClientHeight := FBody.Height + FButtons.Height + FButtons.Margins.Top + FButtons.Margins.Bottom;
end;

procedure TAtlasQuestionDialog.ShowQuestion(const AQuestion: TAtlasQuestion; const ACaption: string;
  AWaiting: Integer);
begin
  FQuestion := AQuestion;
  Caption := ACaption;
  BuildBody(AWaiting);
  ChoiceChanged(nil);
end;

procedure TAtlasQuestionDialog.SetWaiting(AWaiting: Integer);
begin
  if FMore = nil then
  begin
    Exit;
  end;
  FMore.Caption := TAtlasQuestionChoice.WaitingText(AWaiting);
end;

function TAtlasQuestionDialog.Choice: TAtlasQuestionChoice;
var
  mIndex: Integer;
begin
  Result := TAtlasQuestionChoice.Make(FQuestion);
  for mIndex := High(FOptions) downto 0 do
  begin
    if FOptions[mIndex].Checked then
    begin
      Result.Checked := mIndex;
    end;
  end;
  Result.OwnChecked := (FOwn <> nil) and FOwn.Checked;
  if FEdit <> nil then
  begin
    Result.Text := FEdit.Text;
  end;
end;

function TAtlasQuestionDialog.SelectedOption: Integer;
begin
  Result := Choice.Selected;
end;

function TAtlasQuestionDialog.TryAnswer(out AAnswer: string): Boolean;
begin
  Result := Choice.TryAnswer(AAnswer);
end;

procedure TAtlasQuestionDialog.ChoiceChanged(Sender: TObject);
var
  mChoice: TAtlasQuestionChoice;
  mAnswer: string;
begin
  mChoice := Choice;
  if FEdit <> nil then
  begin
    FEdit.Enabled := mChoice.EditEnabled;
  end;
  FAnswer.Enabled := mChoice.TryAnswer(mAnswer);
end;

procedure TAtlasQuestionDialog.EditChanged(Sender: TObject);
begin
  // Wer tippt, meint die eigene Antwort.
  if Choice.TypingPicksOwn then
  begin
    FOwn.Checked := True;
  end;
  ChoiceChanged(Sender);
end;

procedure TAtlasQuestionDialog.AnswerClick(Sender: TObject);
var
  mAnswer: string;
begin
  if TryAnswer(mAnswer) and Assigned(FOnAnswer) then
  begin
    FOnAnswer(FQuestion.Id, mAnswer);
  end;
end;

procedure TAtlasQuestionDialog.LaterClick(Sender: TObject);
begin
  if Assigned(FOnLater) then
  begin
    FOnLater(FQuestion.Id);
  end;
end;

procedure TAtlasQuestionDialog.CancelClick(Sender: TObject);
begin
  if Assigned(FOnCancel) then
  begin
    FOnCancel(FQuestion.Id);
  end;
end;

{ TAtlasQuestionWindow }

constructor TAtlasQuestionWindow.Create(const AOnAnswer: TAtlasQuestionAnswerProc;
  const AOnLater, AOnCancel: TAtlasQuestionIdProc);
begin
  inherited Create;
  FDialog := TAtlasQuestionDialog.CreateQuestion(nil);
  FDialog.OnAnswer := AOnAnswer;
  FDialog.OnLater := AOnLater;
  FDialog.OnCancel := AOnCancel;
end;

destructor TAtlasQuestionWindow.Destroy;
begin
  FreeAndNil(FDialog);
  inherited Destroy;
end;

procedure TAtlasQuestionWindow.ShowQuestion(const AQuestion: TAtlasQuestion; const ACaption: string;
  AWaiting: Integer);
begin
  FDialog.ShowQuestion(AQuestion, ACaption, AWaiting);
  if not FDialog.Visible then
  begin
    // Nicht modal: Die IDE arbeitet weiter, während die Frage offen ist.
    FDialog.Show;
  end;
end;

procedure TAtlasQuestionWindow.SetWaiting(AWaiting: Integer);
begin
  FDialog.SetWaiting(AWaiting);
end;

procedure TAtlasQuestionWindow.Hide;
begin
  FDialog.Hide;
end;

function TAtlasQuestionWindow.Visible: Boolean;
begin
  Result := FDialog.Visible;
end;

function TAtlasQuestionWindow.ShownId: string;
begin
  Result := FDialog.Question.Id;
end;

class function TAtlasQuestionWindow.Factory: TAtlasQuestionViewFactory;
begin
  Result :=
    function(const AOnAnswer: TAtlasQuestionAnswerProc; const AOnLater, AOnCancel: TAtlasQuestionIdProc):
      IAtlasQuestionView
    begin
      Result := TAtlasQuestionWindow.Create(AOnAnswer, AOnLater, AOnCancel);
    end;
end;

{ TAtlasQuestionDialog }

procedure TAtlasQuestionDialog.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  // Das Fenster gehört dem Eingang: nur verbergen. Das Kreuz entscheidet nichts und stellt die Frage zurück.
  Action := caHide;
  if Assigned(FOnLater) and (FQuestion.Id <> '') then
  begin
    FOnLater(FQuestion.Id);
  end;
end;

end.
