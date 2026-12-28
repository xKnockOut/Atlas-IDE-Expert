unit Atlas.IDE.Assistants.Access.Hosting.QuestionModel.Tests;

// Auswahl im Fenster „KI-Assistent fragt“ ohne Steuerelemente (#2620, #3990): welche Antwort gewählt ist, wann das
// Eingabefeld bedienbar ist, dass Tippen die eigene Antwort wählt, und die Zeile der wartenden Fragen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAtlasQuestionChoiceTests = class
  public
    [Test]
    procedure NothingChosenGivesNoAnswer;
    [Test]
    procedure CheckedOptionIsTheAnswer;
    [Test]
    procedure OwnAnswerNeedsItsRadioAndText;
    [Test]
    procedure WithoutOptionsTheFieldIsTheAnswer;
    [Test]
    procedure WithoutTextOnlyOptionsCount;
    [Test]
    procedure FieldFollowsTheOwnRadio;
    [Test]
    procedure TypingPicksTheOwnAnswer;
    [Test]
    procedure WaitingLineCountsTheRest;
  end;

implementation

uses
  Atlas.IDE.Assistants.Access.Contract.Questions,
  Atlas.IDE.Assistants.Access.Hosting.Texts,
  Atlas.IDE.Assistants.Access.Hosting.QuestionModel;

function Sample(const AOptions: TArray<string>; AAllowText: Boolean): TAtlasQuestionChoice;
var
  mQuestion: TAtlasQuestion;
begin
  mQuestion := Default(TAtlasQuestion);
  mQuestion.Id := 'q1';
  mQuestion.Question := 'Welche Unit soll die Methode bekommen?';
  mQuestion.Options := AOptions;
  mQuestion.AllowText := AAllowText;
  Result := TAtlasQuestionChoice.Make(mQuestion);
end;

{ TAtlasQuestionChoiceTests }

procedure TAtlasQuestionChoiceTests.NothingChosenGivesNoAnswer;
var
  mChoice: TAtlasQuestionChoice;
  mAnswer: string;
begin
  mChoice := Sample(['A', 'B'], True);
  Assert.AreEqual(-1, mChoice.Checked, 'zu Beginn ist keine Option gewählt');
  Assert.AreEqual(TAtlasQuestionChoice.cNoAnswer, mChoice.Selected);
  Assert.IsFalse(mChoice.TryAnswer(mAnswer));
  Assert.AreEqual('', mAnswer);
  // Text im Feld zählt nicht, solange „Eigene Antwort“ nicht gewählt ist.
  mChoice.Text := 'C';
  Assert.AreEqual(TAtlasQuestionChoice.cNoAnswer, mChoice.Selected);
end;

procedure TAtlasQuestionChoiceTests.CheckedOptionIsTheAnswer;
var
  mChoice: TAtlasQuestionChoice;
  mAnswer: string;
begin
  mChoice := Sample(['A', 'B'], True);
  mChoice.Checked := 1;
  mChoice.Text := 'eigener Text';
  Assert.AreEqual(1, mChoice.Selected);
  Assert.IsTrue(mChoice.TryAnswer(mAnswer));
  Assert.AreEqual('B', mAnswer);
  // Eine Nummer außerhalb der Optionen ist keine Wahl.
  mChoice.Checked := 2;
  Assert.AreEqual(TAtlasQuestionChoice.cNoAnswer, mChoice.Selected);
end;

procedure TAtlasQuestionChoiceTests.OwnAnswerNeedsItsRadioAndText;
var
  mChoice: TAtlasQuestionChoice;
  mAnswer: string;
begin
  mChoice := Sample(['A', 'B'], True);
  Assert.IsTrue(mChoice.HasOwnOption);
  Assert.IsTrue(mChoice.HasEdit);
  mChoice.OwnChecked := True;
  Assert.AreEqual(TAtlasQuestion.cOwnAnswer, mChoice.Selected);
  Assert.IsFalse(mChoice.TryAnswer(mAnswer), 'leere eigene Antwort');
  mChoice.Text := '  Atlas.UI.Tests.Run ';
  Assert.IsTrue(mChoice.TryAnswer(mAnswer));
  Assert.AreEqual('Atlas.UI.Tests.Run', mAnswer);
end;

procedure TAtlasQuestionChoiceTests.WithoutOptionsTheFieldIsTheAnswer;
var
  mChoice: TAtlasQuestionChoice;
  mAnswer: string;
begin
  mChoice := Sample(nil, True);
  Assert.IsFalse(mChoice.HasOwnOption, 'ohne Optionen kein Feld „Eigene Antwort“');
  Assert.IsTrue(mChoice.HasEdit);
  Assert.AreEqual(TAtlasQuestion.cOwnAnswer, mChoice.Selected);
  Assert.IsFalse(mChoice.TryAnswer(mAnswer));
  mChoice.Text := 'TRunner';
  Assert.IsTrue(mChoice.TryAnswer(mAnswer));
  Assert.AreEqual('TRunner', mAnswer);
end;

procedure TAtlasQuestionChoiceTests.WithoutTextOnlyOptionsCount;
var
  mChoice: TAtlasQuestionChoice;
  mAnswer: string;
begin
  mChoice := Sample(['A', 'B'], False);
  Assert.IsFalse(mChoice.HasOwnOption);
  Assert.IsFalse(mChoice.HasEdit);
  // Auch ein gesetztes Kennzeichen macht ohne Feld keine eigene Antwort.
  mChoice.OwnChecked := True;
  mChoice.Text := 'C';
  Assert.AreEqual(TAtlasQuestionChoice.cNoAnswer, mChoice.Selected);
  Assert.IsFalse(mChoice.TryAnswer(mAnswer));
  mChoice.Checked := 0;
  Assert.IsTrue(mChoice.TryAnswer(mAnswer));
  Assert.AreEqual('A', mAnswer);
end;

procedure TAtlasQuestionChoiceTests.FieldFollowsTheOwnRadio;
var
  mChoice: TAtlasQuestionChoice;
begin
  mChoice := Sample(['A'], True);
  Assert.IsFalse(mChoice.EditEnabled, 'Feld erst mit „Eigene Antwort“');
  mChoice.OwnChecked := True;
  Assert.IsTrue(mChoice.EditEnabled);
  Assert.IsTrue(Sample(nil, True).EditEnabled, 'ohne Optionen ist das Feld immer bedienbar');
end;

procedure TAtlasQuestionChoiceTests.TypingPicksTheOwnAnswer;
var
  mChoice: TAtlasQuestionChoice;
begin
  mChoice := Sample(['A'], True);
  Assert.IsFalse(mChoice.TypingPicksOwn, 'leeres Feld');
  mChoice.Text := 'x';
  Assert.IsTrue(mChoice.TypingPicksOwn);
  mChoice.OwnChecked := True;
  Assert.IsFalse(mChoice.TypingPicksOwn, 'schon gewählt');
  mChoice := Sample(nil, True);
  mChoice.Text := 'x';
  Assert.IsFalse(mChoice.TypingPicksOwn, 'ohne Optionsfeld nichts umzuschalten');
end;

procedure TAtlasQuestionChoiceTests.WaitingLineCountsTheRest;
begin
  Assert.AreEqual('', TAtlasQuestionChoice.WaitingText(0));
  Assert.AreEqual('', TAtlasQuestionChoice.WaitingText(-1));
  Assert.AreEqual(TAtlasAssistantsViewStrings.Fmt(TAtlasAssistantsViewTextId.QuestionMore, [2]),
    TAtlasQuestionChoice.WaitingText(2));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasQuestionChoiceTests);

end.
