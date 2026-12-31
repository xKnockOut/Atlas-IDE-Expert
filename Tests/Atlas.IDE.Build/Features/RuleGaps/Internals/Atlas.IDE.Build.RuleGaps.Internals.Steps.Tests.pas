unit Atlas.IDE.Build.RuleGaps.Internals.Steps.Tests;

// Abgleich nach einem Delphi-Bau (#3933): Meldungen auswählen, Argumente eines Abschnitts und seine Antwort.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasRuleGapStepsTests = class
  public
    /// <summary>Ohne Nummer oder Datei lässt sich eine Meldung nicht vergleichen.</summary>
    [Test]
    procedure ComparableNeedsCodeAndFile;
    [Test]
    procedure CollectSendsMessagesVersionAndPosition;
    [Test]
    procedure FirstSectionSendsNoDate;
    [Test]
    procedure ReadsStep;
    [Test]
    procedure EmptyOrBrokenStepsAreRejected;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.RuleGaps.Contract,
  Atlas.IDE.Build.RuleGaps.Internals.Steps;

function Message(const ACode, AFileName: string): TAtlasCompilerMessage;
begin
  Result := Default(TAtlasCompilerMessage);
  Result.Code := ACode;
  Result.FileName := AFileName;
  Result.Text := 'Text';
  Result.Line := 12;
  Result.Column := 3;
end;

{ TAtlasRuleGapStepsTests }

procedure TAtlasRuleGapStepsTests.ComparableNeedsCodeAndFile;
var
  mResult: TArray<TAtlasCompilerMessage>;
begin
  mResult := TAtlasRuleGapSteps.Comparable([Message('W1036', 'A.pas'), Message('', 'A.pas'), Message('H2077', ''),
    Message('H2077', 'B.pas')]);
  Assert.AreEqual(2, Integer(Length(mResult)));
  Assert.AreEqual('W1036', mResult[0].Code);
  Assert.AreEqual('B.pas', mResult[1].FileName);
  Assert.AreEqual(0, Integer(Length(TAtlasRuleGapSteps.Comparable(nil))));
end;

procedure TAtlasRuleGapStepsTests.CollectSendsMessagesVersionAndPosition;
begin
  Assert.AreEqual('[{"action":"collect","messages":[{"code":"W1036","message":"Text","file":"A.pas","line":12,' +
    '"column":3}],"delphiVersion":"37.0","from":4,"date":"2026-12-20T10:15:00"}]',
    TAtlasRuleGapSteps.CollectArguments([Message('W1036', 'A.pas')], '37.0', 4, '2026-12-20T10:15:00'));
end;

procedure TAtlasRuleGapStepsTests.FirstSectionSendsNoDate;
var
  mText: string;
begin
  mText := TAtlasRuleGapSteps.CollectArguments([Message('W1036', 'A.pas')], '', 0, '');
  Assert.IsFalse(mText.Contains('"date"'), 'ohne Zeitpunkt nimmt der Server die Uhrzeit');
  Assert.IsFalse(mText.Contains('"delphiVersion"'), 'unbekannte Version fehlt');
end;

procedure TAtlasRuleGapStepsTests.ReadsStep;
var
  mStep: TAtlasRuleGapStep;
begin
  Assert.IsTrue(TAtlasRuleGapSteps.ReadStep('{"new":2,"compared":1,"unchecked":3,"next":4,"files":9,"date":"D"}',
    mStep));
  Assert.AreEqual(2, mStep.Found);
  Assert.AreEqual(1, mStep.Compared);
  Assert.AreEqual(3, mStep.Unchecked);
  Assert.AreEqual(4, mStep.NextFile);
  Assert.AreEqual(9, mStep.Files);
  Assert.AreEqual('D', mStep.Date);
end;

procedure TAtlasRuleGapStepsTests.EmptyOrBrokenStepsAreRejected;
var
  mStep: TAtlasRuleGapStep;
  mText: string;
begin
  for mText in TArray<string>.Create('', 'null', '{"a":', '[]') do
  begin
    Assert.IsFalse(TAtlasRuleGapSteps.ReadStep(mText, mStep), 'Abschnitt: ' + mText);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRuleGapStepsTests);

end.
