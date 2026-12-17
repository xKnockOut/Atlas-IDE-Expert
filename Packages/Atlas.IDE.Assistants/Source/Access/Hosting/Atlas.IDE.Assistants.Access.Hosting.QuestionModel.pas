/// <summary>Auswahl im Fenster „KI-Assistent fragt“ ohne Steuerelemente.</summary>
/// <remarks>
/// Auswahl im Fenster „KI-Assistent fragt“ (#2620) ohne Steuerelemente (#3990): welche Antwort gewählt ist, wann das
/// Eingabefeld bedienbar ist, dass Tippen die eigene Antwort wählt, und die Zeile der wartenden Fragen. Das Fenster
/// (Atlas.IDE.Assistants.Access.Hosting.QuestionDialog) füllt den Stand aus seinen Optionsfeldern und liest
/// ab.</remarks>
unit Atlas.IDE.Assistants.Access.Hosting.QuestionModel;

interface

uses
  Atlas.IDE.Assistants.Access.Contract.Questions;

type
  /// <summary>Stand der Auswahl zu einer Frage. Optionsfeld „Eigene Antwort:“ gibt es nur mit Optionen und erlaubter
  /// freier Antwort; ohne Optionen ist das Eingabefeld allein die Antwort.</summary>
  TAtlasQuestionChoice = record
  public const
    /// <summary>Selected: nichts gewählt.</summary>
    cNoAnswer = -2;
  public
    Question: TAtlasQuestion;
    /// <summary>Markierte Option ab 0; -1 keine.</summary>
    Checked: Integer;
    /// <summary>Optionsfeld „Eigene Antwort:“ markiert.</summary>
    OwnChecked: Boolean;
    /// <summary>Text im Eingabefeld.</summary>
    Text: string;
    /// <summary>Ohne Auswahl und Text.</summary>
    class function Make(const AQuestion: TAtlasQuestion): TAtlasQuestionChoice; static;
    /// <summary>Gibt es das Optionsfeld „Eigene Antwort:“?</summary>
    function HasOwnOption: Boolean;
    /// <summary>Gibt es das Eingabefeld?</summary>
    function HasEdit: Boolean;
    /// <summary>Gewählte Option (ab 0), TAtlasQuestion.cOwnAnswer die eigene Antwort, cNoAnswer nichts.</summary>
    function Selected: Integer;
    /// <summary>Gewählte Antwort wie TAtlasQuestion.Chosen; False, wenn nichts gewählt oder die eigene leer ist.
    /// </summary>
    function TryAnswer(out AAnswer: string): Boolean;
    /// <summary>Eingabefeld bedienbar: ohne Optionsfeld immer, sonst nur, wenn es markiert ist.</summary>
    function EditEnabled: Boolean;
    /// <summary>Wer tippt, meint die eigene Antwort: True, wenn das Optionsfeld dafür umgeschaltet werden muss.
    /// </summary>
    function TypingPicksOwn: Boolean;
    /// <summary>„Danach warten noch n Fragen.“; '' ohne wartende.</summary>
    class function WaitingText(AWaiting: Integer): string; static;
  end;

implementation

uses
  Atlas.IDE.Assistants.Access.Hosting.Texts;

{ TAtlasQuestionChoice }

class function TAtlasQuestionChoice.Make(const AQuestion: TAtlasQuestion): TAtlasQuestionChoice;
begin
  Result := Default(TAtlasQuestionChoice);
  Result.Question := AQuestion;
  Result.Checked := -1;
end;

function TAtlasQuestionChoice.HasOwnOption: Boolean;
begin
  Result := Question.AllowText and (Question.Options <> nil);
end;

function TAtlasQuestionChoice.HasEdit: Boolean;
begin
  Result := Question.AllowText;
end;

function TAtlasQuestionChoice.Selected: Integer;
begin
  if (Checked >= 0) and (Checked <= High(Question.Options)) then
  begin
    Exit(Checked);
  end;
  // Ohne Optionen ist das Eingabefeld die Antwort.
  if HasEdit and (OwnChecked or not HasOwnOption) then
  begin
    Exit(TAtlasQuestion.cOwnAnswer);
  end;
  Result := cNoAnswer;
end;

function TAtlasQuestionChoice.TryAnswer(out AAnswer: string): Boolean;
begin
  Result := Question.Chosen(Selected, Text, AAnswer);
end;

function TAtlasQuestionChoice.EditEnabled: Boolean;
begin
  Result := not HasOwnOption or OwnChecked;
end;

function TAtlasQuestionChoice.TypingPicksOwn: Boolean;
begin
  Result := HasOwnOption and not OwnChecked and (Text <> '');
end;

class function TAtlasQuestionChoice.WaitingText(AWaiting: Integer): string;
begin
  Result := '';
  if AWaiting > 0 then
  begin
    Result := TAtlasAssistantsViewStrings.Fmt(TAtlasAssistantsViewTextId.QuestionMore, [AWaiting]);
  end;
end;

end.
