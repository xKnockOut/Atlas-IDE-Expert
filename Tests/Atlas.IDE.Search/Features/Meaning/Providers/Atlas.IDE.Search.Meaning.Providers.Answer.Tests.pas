unit Atlas.IDE.Search.Meaning.Providers.Answer.Tests;

// Tests der Suche nach Bedeutung im Modul Suche (#2294) ohne Server: Antwort lesen, Argumente, Liste für das
// Ergebnisfenster (Gruppen je Datei, Grund im Eintrag), Palette mit „?“.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Commands.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasMeaningAnswerTests = class
  private
    FAsked: string;
    FGroup: TAtlasPaletteGroup;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ReadsHits;
    [Test]
    procedure WithoutAnswer;
    [Test]
    procedure ArgumentsCarryQuestion;
    [Test]
    procedure ListGroupsByFile;
    [Test]
    procedure PaletteNeedsPrefix;
    [Test]
    procedure PaletteAsksOnEnter;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Results.Contract,
  Atlas.IDE.Search.Meaning.Contract,
  Atlas.IDE.Search.Meaning.Providers.Answer,
  Atlas.IDE.Search.Meaning.Adapters.Palette;

const
  cAnswer = '{"query":"rabatt","documents":3,"units":2,"words":1,"hits":[' +
    '{"name":"TAuftrag.NachlassAnwenden","kind":"routine","unit":"uAuftrag","file":"C:/p/uAuftrag.pas","line":9,' +
    '"reason":"Name: nachlass ≈ rabatt"},' +
    '{"name":"SummenBlock","kind":"routine","unit":"uDruck","file":"C:/p/uDruck.pas","line":4,"reason":""},' +
    '{"name":"TAuftrag","kind":"type","unit":"uAuftrag","file":"C:/p/uAuftrag.pas","line":3,' +
    '"reason":"Zusammenhang: nachlass"}]}';

function Answers: IAtlasMeaningAnswers;
begin
  Result := TAtlasMeaningAnswers.Create;
end;

function Texts: TAtlasMeaningPaletteTexts;
begin
  Result := Default(TAtlasMeaningPaletteTexts);
  Result.Title := 'Meaning';
  Result.Status := 'Enter';
  Result.Empty := 'Example';
  Result.Path := 'Search';
end;

{ TAtlasMeaningAnswerTests }

procedure TAtlasMeaningAnswerTests.Setup;
begin
  FAsked := '';
  FGroup := TAtlasPaletteGroup.None;
end;

procedure TAtlasMeaningAnswerTests.TearDown;
begin
  FAsked := '';
  FGroup := TAtlasPaletteGroup.None;
end;

procedure TAtlasMeaningAnswerTests.ReadsHits;
var
  mAnswer: TAtlasMeaningAnswer;
begin
  mAnswer := Answers.Parse(cAnswer);
  Assert.IsTrue(mAnswer.Answered);
  Assert.AreEqual(1, mAnswer.Words);
  Assert.AreEqual(2, mAnswer.Units);
  Assert.AreEqual(3, Integer(Length(mAnswer.Hits)));
  Assert.AreEqual('TAuftrag.NachlassAnwenden', mAnswer.Hits[0].Name);
  Assert.AreEqual('C:/p/uAuftrag.pas', mAnswer.Hits[0].FileName);
  Assert.AreEqual(9, mAnswer.Hits[0].Line);
  Assert.AreEqual('Name: nachlass ≈ rabatt', mAnswer.Hits[0].Reason);
  Assert.AreEqual('type', mAnswer.Hits[2].Kind);
end;

procedure TAtlasMeaningAnswerTests.WithoutAnswer;
begin
  Assert.IsFalse(Answers.Parse('').Answered);
  Assert.IsFalse(Answers.Parse('[]').Answered);
  Assert.AreEqual(0, Integer(Length(Answers.Parse('{"words":0}').Hits)));
end;

procedure TAtlasMeaningAnswerTests.ArgumentsCarryQuestion;
begin
  Assert.AreEqual('[{"query":"wo \"rabatt\"","limit":20,"uri":"file:///c:/p/a.pas"}]',
    Answers.ArgumentsJson('wo "rabatt"', 'file:///c:/p/a.pas'));
end;

procedure TAtlasMeaningAnswerTests.ListGroupsByFile;
var
  mList: TAtlasResultsItemList;
begin
  mList := Answers.ItemsOf(Answers.Parse(cAnswer), 'Title');
  Assert.AreEqual(cAtlasMeaningOwner, mList.Owner);
  Assert.AreEqual('Title', mList.Title);
  Assert.AreEqual(2, Integer(Length(mList.Groups)));
  Assert.AreEqual('uAuftrag.pas', mList.Groups[0].Caption);
  Assert.AreEqual(2, Integer(Length(mList.Groups[0].Items)), 'beide Treffer der Datei in einer Gruppe');
  Assert.AreEqual('TAuftrag.NachlassAnwenden   Name: nachlass ≈ rabatt', mList.Groups[0].Items[0].Caption);
  Assert.AreEqual(9, mList.Groups[0].Items[0].Line);
  Assert.AreEqual('SummenBlock', mList.Groups[1].Items[0].Caption, 'ohne Grund nur der Name');
  Assert.AreEqual('2', mList.Groups[0].Items[1].Id);
end;

procedure TAtlasMeaningAnswerTests.PaletteNeedsPrefix;
var
  mSource: IAtlasPaletteSource;
  mQuestion: string;
  mSelf: TAtlasMeaningAnswerTests;
begin
  Assert.IsFalse(TAtlasMeaningPaletteSource.QuestionOf('rabatt', mQuestion));
  Assert.IsTrue(TAtlasMeaningPaletteSource.QuestionOf('?  wo wird gerechnet ', mQuestion));
  Assert.AreEqual('wo wird gerechnet', mQuestion);
  mSelf := Self;
  mSource := TAtlasMeaningPaletteSource.Create(Texts, nil);
  Assert.AreEqual('?', (mSource as IAtlasPalettePrefix).Prefix);
  mSource.Opened(
    procedure(AGroup: TAtlasPaletteGroup)
    begin
      mSelf.FGroup := AGroup;
    end);
  mSource.Changed('?');
  Assert.AreEqual('Meaning', FGroup.Title);
  Assert.AreEqual('Example', FGroup.Status, 'ohne Frage ein Beispiel');
  Assert.AreEqual(0, Integer(Length(FGroup.Items)));
  mSource.Closed;
end;

procedure TAtlasMeaningAnswerTests.PaletteAsksOnEnter;
var
  mSource: IAtlasPaletteSource;
  mSelf: TAtlasMeaningAnswerTests;
begin
  mSelf := Self;
  mSource := TAtlasMeaningPaletteSource.Create(Texts,
    procedure(AQuestion: string)
    begin
      mSelf.FAsked := AQuestion;
    end);
  mSource.Opened(
    procedure(AGroup: TAtlasPaletteGroup)
    begin
      mSelf.FGroup := AGroup;
    end);
  mSource.Changed('?rabatt berechnen');
  Assert.AreEqual(1, Integer(Length(FGroup.Items)));
  Assert.AreEqual('rabatt berechnen', FGroup.Items[0].Caption);
  Assert.AreEqual('Enter', FGroup.Status);
  Assert.AreEqual('', FAsked, 'Tippen fragt nicht');
  mSource.Execute(FGroup.Items[0], TAtlasPaletteAction.Copy);
  Assert.AreEqual('', FAsked, 'Kopieren fragt nicht');
  mSource.Execute(FGroup.Items[0], TAtlasPaletteAction.Open);
  Assert.AreEqual('rabatt berechnen', FAsked);
  mSource.Closed;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMeaningAnswerTests);

end.
