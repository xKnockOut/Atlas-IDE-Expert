unit Atlas.IDE.Search.OutputSource.Providers.Answer.Tests;

// Tests der Herkunft einer Ausgabe im Modul Suche (#2613) ohne Server: Antwort lesen, Argumente, Liste für das
// Ergebnisfenster (je Zeile eine Gruppe, Zeilen ohne Muster fehlen) und Text eines Musters.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasOutputAnswerTests = class
  public
    [Test]
    procedure ReadsLinesAndMatches;
    [Test]
    procedure WithoutAnswer;
    [Test]
    procedure ArgumentsCarryText;
    [Test]
    procedure ListGroupsByLine;
    [Test]
    procedure CaptionShowsPlaceValuesAndPartner;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Results.Contract,
  Atlas.IDE.Search.OutputSource.Contract,
  Atlas.IDE.Search.OutputSource.Providers.Answer;

const
  cAnswer =
    '{"units":3,"patterns":12,"lines":[' +
    '{"text":"Time limit of 600 s reached, run aborted.","matches":[{"pattern":' +
    '"Time limit of %d s reached, run aborted.","file":"/p/uLauf.pas","line":4,"character":10,' +
    '"values":"%d = 600","partner":"Zeitgrenze von %d s erreicht, Lauf abgebrochen."}]},' +
    '{"text":"nichts davon","matches":[]}]}';

function Answers: IAtlasOutputAnswers;
begin
  Result := TAtlasOutputAnswers.Create;
end;

{ TAtlasOutputAnswerTests }

procedure TAtlasOutputAnswerTests.ReadsLinesAndMatches;
var
  mAnswer: TAtlasOutputAnswer;
begin
  mAnswer := Answers.Parse(cAnswer);
  Assert.IsTrue(mAnswer.Answered);
  Assert.AreEqual(3, mAnswer.Units);
  Assert.AreEqual(2, Integer(Length(mAnswer.Lines)));
  Assert.AreEqual(1, mAnswer.TracedLines);
  Assert.AreEqual('Time limit of 600 s reached, run aborted.', mAnswer.Lines[0].Text);
  Assert.AreEqual(1, Integer(Length(mAnswer.Lines[0].Matches)));
  Assert.AreEqual('/p/uLauf.pas', mAnswer.Lines[0].Matches[0].FileName);
  Assert.AreEqual(4, mAnswer.Lines[0].Matches[0].Line);
  Assert.AreEqual('%d = 600', mAnswer.Lines[0].Matches[0].Values);
  Assert.AreEqual('Zeitgrenze von %d s erreicht, Lauf abgebrochen.', mAnswer.Lines[0].Matches[0].Partner);
  Assert.AreEqual(0, Integer(Length(mAnswer.Lines[1].Matches)));
end;

procedure TAtlasOutputAnswerTests.WithoutAnswer;
var
  mAnswer: TAtlasOutputAnswer;
begin
  mAnswer := Answers.Parse('');
  Assert.IsFalse(mAnswer.Answered);
  mAnswer := Answers.Parse('[1]');
  Assert.IsFalse(mAnswer.Answered);
  mAnswer := Answers.Parse('{"units":2}');
  Assert.IsTrue(mAnswer.Answered);
  Assert.AreEqual(0, mAnswer.TracedLines);
end;

procedure TAtlasOutputAnswerTests.ArgumentsCarryText;
begin
  Assert.AreEqual('[{"text":"eins\nzwei \"x\"","limit":5}]',
    Answers.ArgumentsJson('eins'#10'zwei "x"'));
end;

procedure TAtlasOutputAnswerTests.ListGroupsByLine;
var
  mList: TAtlasResultsItemList;
begin
  mList := Answers.ItemsOf(Answers.Parse(cAnswer), 'Titel');
  Assert.AreEqual(cAtlasOutputOwner, mList.Owner);
  Assert.AreEqual('Titel', mList.Title);
  Assert.AreEqual(1, Integer(Length(mList.Groups)), 'Zeile ohne Muster fehlt');
  Assert.AreEqual('Time limit of 600 s reached, run aborted.', mList.Groups[0].Caption);
  Assert.AreEqual(1, Integer(Length(mList.Groups[0].Items)));
  Assert.AreEqual('0:0', mList.Groups[0].Items[0].Id);
  Assert.AreEqual('/p/uLauf.pas', mList.Groups[0].Items[0].FileName);
  Assert.AreEqual(4, mList.Groups[0].Items[0].Line);
end;

procedure TAtlasOutputAnswerTests.CaptionShowsPlaceValuesAndPartner;
var
  mMatch: TAtlasOutputMatch;
begin
  mMatch := Default(TAtlasOutputMatch);
  mMatch.Pattern := 'Lauf %s beendet';
  mMatch.FileName := '/p/uLauf.pas';
  mMatch.Line := 0;
  Assert.AreEqual('uLauf.pas:1   ''Lauf %s beendet''', TAtlasOutputAnswers.CaptionOf(mMatch));
  mMatch.Values := '%s = A';
  mMatch.Partner := 'Run %s finished';
  Assert.AreEqual('uLauf.pas:1   ''Lauf %s beendet''   %s = A   · ''Run %s finished''',
    TAtlasOutputAnswers.CaptionOf(mMatch));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOutputAnswerTests);

end.
