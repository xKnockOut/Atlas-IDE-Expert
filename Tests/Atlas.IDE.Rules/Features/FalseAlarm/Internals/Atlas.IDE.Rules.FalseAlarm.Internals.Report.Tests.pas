unit Atlas.IDE.Rules.FalseAlarm.Internals.Report.Tests;

// Tests zu „Fehlalarm melden …“ (#2604) ohne VCL: Anfrage und Antwort des Servers, der Text des Issues (Fall im
// Codeblock, Routine nur ohne ersetzte Namen, längerer Zaun bei Rückstrichen), die Adresse der Issue-Seite mit
// Rückfall auf die Kurzfassung und die Texte in beiden Sprachen.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Rules.FalseAlarm.Contract,
  Atlas.IDE.Rules.FalseAlarm.Internals.Report,
  Atlas.IDE.Rules.FalseAlarm.Providers.Text;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasFalseAlarmReportTests = class
  private
    FLanguage: TAtlasLanguage;
    class function Draft: TAtlasFalseAlarmDraft; static;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ArgumentsAreAnArrayWithOneRequest;
    [Test]
    procedure AnswerIsRead;
    [Test]
    procedure AnswerWithoutTextIsRejected;
    [Test]
    procedure InvalidAnswerIsRejected;
    [Test]
    procedure BodyHasRuleMessageCaseAndReason;
    [Test]
    procedure RoutineOnlyWithoutReplacedNames;
    [Test]
    procedure LongerFenceAroundBackticks;
    [Test]
    procedure NoCaseSaysSo;
    [Test]
    procedure PatternBodyHasNoCaseAndKeepsTheReason;
    [Test]
    procedure EmptyReasonGetsPlaceholder;
    [Test]
    procedure UrlCarriesTitleAndBody;
    [Test]
    procedure UrlWithQueryUsesAmpersand;
    [Test]
    procedure LongUrlFallsBackToShortBody;
    [Test]
    procedure FileNameIsSafe;
    [Test]
    procedure SummaryTellsSize;
    [Test]
    procedure TextsExistInBothLanguages;
    [Test]
    procedure DialogTextsExistInBothLanguages;
    [Test]
    procedure TextServiceDelegatesToTheReport;
    /// <summary>#4621: Eine sehr lange Begründung steht gekürzt in der Adresse, mit Hinweis auf die
    /// Zwischenablage.</summary>
    [Test]
    procedure LongReasonIsShortenedInTheUrl;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Text.Uris,
  Atlas.IDE.Rules.FalseAlarm.Hosting.Texts,
  Atlas.IDE.Rules.FalseAlarm.Internals.Texts;

const
  cBase = 'https://example.org/owner/repo/issues/new';

class function TAtlasFalseAlarmReportTests.Draft: TAtlasFalseAlarmDraft;
begin
  Result := Default(TAtlasFalseAlarmDraft);
  Result.Rule := 'empty-block';
  Result.Found.Text := 'procedure A;' + sLineBreak + 'begin' + sLineBreak + 'end;' + sLineBreak;
  Result.Found.FiresStill := True;
  Result.Found.Reduced := True;
  Result.Found.Checks := 41;
  Result.Found.OriginalLines := 230;
  Result.Found.Lines := 3;
  Result.Found.FindingMessage := 'Leerer Block';
  Result.Found.Routine := 'TKunde.Speichern';
  Result.NamesReplaced := True;
  Result.Reason := 'Der Block ist Absicht.';
  Result.Version := '2.5.0';
end;

{ TAtlasFalseAlarmReportTests }

procedure TAtlasFalseAlarmReportTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasFalseAlarmReportTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasFalseAlarmReportTests.ArgumentsAreAnArrayWithOneRequest;
var
  mValue: TJSONValue;
  mRequest: TJSONObject;
begin
  mValue := TJSONObject.ParseJSONValue(TAtlasFalseAlarmReport.ArgumentsJson('C:\P\Unit1.pas', 'empty-block', 12, 4,
    True));
  try
    Assert.IsTrue(mValue is TJSONArray);
    Assert.AreEqual(1, Integer(TJSONArray(mValue).Count));
    mRequest := TJSONArray(mValue).Items[0] as TJSONObject;
    Assert.AreEqual('C:\P\Unit1.pas', mRequest.GetValue<string>('file'));
    Assert.AreEqual('empty-block', mRequest.GetValue<string>('rule'));
    Assert.AreEqual(12, mRequest.GetValue<Integer>('line'));
    Assert.AreEqual(4, mRequest.GetValue<Integer>('character'));
    Assert.IsTrue(mRequest.GetValue<Boolean>('neutralize'));
  finally
    mValue.Free;
  end;
end;

procedure TAtlasFalseAlarmReportTests.AnswerIsRead;
var
  mCase: TAtlasFalseAlarmCase;
begin
  Assert.IsTrue(TAtlasFalseAlarmReport.ParseAnswer(
    '{"text":"procedure A;\nbegin\nend;","firesStill":true,"reduced":true,"checks":41,"originalLines":230,' +
    '"lines":3,"findingLine":1,"findingMessage":"Leerer Block","routine":"TKunde.Speichern","applied":[],"kept":[]}',
    mCase));
  Assert.AreEqual('procedure A;' + #10 + 'begin' + #10 + 'end;', mCase.Text);
  Assert.IsTrue(mCase.FiresStill);
  Assert.IsTrue(mCase.Reduced);
  Assert.AreEqual(41, mCase.Checks);
  Assert.AreEqual(230, mCase.OriginalLines);
  Assert.AreEqual(3, mCase.Lines);
  Assert.AreEqual(1, mCase.FindingLine);
  Assert.AreEqual('Leerer Block', mCase.FindingMessage);
  Assert.AreEqual('TKunde.Speichern', mCase.Routine);
  Assert.IsTrue(TAtlasFalseAlarmReport.HasCase(mCase));
  mCase.FiresStill := False;
  Assert.IsFalse(TAtlasFalseAlarmReport.HasCase(mCase), 'ohne Treffer ist es kein Minimalfall');
end;

procedure TAtlasFalseAlarmReportTests.AnswerWithoutTextIsRejected;
var
  mCase: TAtlasFalseAlarmCase;
begin
  Assert.IsFalse(TAtlasFalseAlarmReport.ParseAnswer('{"firesStill":true}', mCase));
  Assert.AreEqual('', mCase.Text);
end;

procedure TAtlasFalseAlarmReportTests.InvalidAnswerIsRejected;
var
  mCase: TAtlasFalseAlarmCase;
begin
  Assert.IsFalse(TAtlasFalseAlarmReport.ParseAnswer('', mCase));
  Assert.IsFalse(TAtlasFalseAlarmReport.ParseAnswer('kein JSON', mCase));
  Assert.IsFalse(TAtlasFalseAlarmReport.ParseAnswer('[1,2]', mCase));
end;

procedure TAtlasFalseAlarmReportTests.BodyHasRuleMessageCaseAndReason;
var
  mBody: string;
begin
  mBody := TAtlasFalseAlarmReport.Body(Draft);
  Assert.IsTrue(Pos('`empty-block`', mBody) > 0, mBody);
  Assert.IsTrue(Pos('Leerer Block', mBody) > 0, mBody);
  Assert.IsTrue(Pos('```pascal' + #10 + 'procedure A;' + #10 + 'begin' + #10 + 'end;' + #10 + '```', mBody) > 0, mBody);
  Assert.IsTrue(Pos('Der Block ist Absicht.', mBody) > 0, mBody);
  Assert.IsTrue(Pos('2.5.0', mBody) > 0, mBody);
  Assert.AreEqual(0, Pos(#13, mBody), 'Zeilenenden nur als #10');
  Assert.IsTrue(Pos(TAtlasRulesFalseAlarmStrings.Fmt(TAtlasRulesFalseAlarmTextId.IssueReduced, [3, 230, 41]),
    mBody) > 0, mBody);
end;

procedure TAtlasFalseAlarmReportTests.RoutineOnlyWithoutReplacedNames;
var
  mDraft: TAtlasFalseAlarmDraft;
begin
  mDraft := Draft;
  // Die Routine stammt aus der ungekürzten Unit: mit ersetzten Namen darf sie nicht ins Issue.
  Assert.AreEqual(0, Pos('TKunde.Speichern', TAtlasFalseAlarmReport.Body(mDraft)));
  mDraft.NamesReplaced := False;
  Assert.IsTrue(Pos('`TKunde.Speichern`', TAtlasFalseAlarmReport.Body(mDraft)) > 0);
end;

procedure TAtlasFalseAlarmReportTests.LongerFenceAroundBackticks;
var
  mDraft: TAtlasFalseAlarmDraft;
  mBody: string;
begin
  mDraft := Draft;
  mDraft.Found.Text := 'S := ''```'';';
  mBody := TAtlasFalseAlarmReport.Body(mDraft);
  Assert.IsTrue(Pos('````pascal' + #10 + 'S := ''```'';' + #10 + '````', mBody) > 0, mBody);
end;

procedure TAtlasFalseAlarmReportTests.NoCaseSaysSo;
var
  mDraft: TAtlasFalseAlarmDraft;
  mBody: string;
begin
  mDraft := Draft;
  mDraft.Found.FiresStill := False;
  mBody := TAtlasFalseAlarmReport.Body(mDraft);
  Assert.AreEqual(0, Pos('```', mBody), 'kein Codeblock ohne Fall');
  Assert.IsTrue(Pos(TAtlasRulesFalseAlarmStrings.Text(TAtlasRulesFalseAlarmTextId.IssueNoCase), mBody) > 0, mBody);
  Assert.AreEqual(0, Pos('procedure A;', mBody), 'der Text der Unit bleibt draußen');
end;

procedure TAtlasFalseAlarmReportTests.PatternBodyHasNoCaseAndKeepsTheReason;
var
  mDraft: TAtlasFalseAlarmDraft;
  mText: string;
begin
  // Ein Muster aus Unterdrückungen (#2614) hat keinen Fall: weder Codeblock noch „kein Minimalfall“.
  mDraft := Default(TAtlasFalseAlarmDraft);
  mDraft.Rule := 'catch-all-without-raise';
  mDraft.Pattern := True;
  mDraft.Reason := 'Muster in 33 Unterdrückungen.';
  mDraft.Version := '2.5.0';
  mText := TAtlasFalseAlarmReport.Body(mDraft);
  Assert.IsTrue(mText.Contains('Gemeldet wird ein Muster in Unterdrückungen und Baseline'), mText);
  Assert.IsTrue(mText.Contains('Muster in 33 Unterdrückungen.'), mText);
  Assert.IsFalse(mText.Contains('Kein Minimalfall möglich'), mText);
  Assert.IsFalse(mText.Contains('```'), mText);
  Assert.AreEqual(mText, TAtlasFalseAlarmReport.ShortBody(mDraft), 'Kurz- und Langfassung sind gleich');
end;

procedure TAtlasFalseAlarmReportTests.EmptyReasonGetsPlaceholder;
var
  mDraft: TAtlasFalseAlarmDraft;
begin
  mDraft := Draft;
  mDraft.Reason := '  ' + sLineBreak;
  Assert.IsTrue(Pos(TAtlasRulesFalseAlarmStrings.Text(TAtlasRulesFalseAlarmTextId.IssueNoReason),
    TAtlasFalseAlarmReport.Body(mDraft)) > 0);
end;

procedure TAtlasFalseAlarmReportTests.UrlCarriesTitleAndBody;
var
  mDraft: TAtlasFalseAlarmDraft;
  mUrl: string;
begin
  mDraft := Draft;
  mDraft.Reason := 'Prüfung ändern';
  mUrl := TAtlasFalseAlarmReport.IssueUrl(cBase, mDraft);
  Assert.AreEqual(cBase + '?title=', Copy(mUrl, 1, Integer(Length(cBase)) + 7));
  Assert.IsTrue(Pos('&body=', mUrl) > 0);
  Assert.IsTrue(Pos(TTextUris.PercentEncode(TAtlasFalseAlarmReport.Title('empty-block')), mUrl) > 0);
  Assert.IsTrue(Pos('%0A', mUrl) > 0, 'Zeilenumbruch kodiert');
  Assert.IsTrue(Pos('%C3%BC', mUrl) > 0, 'ü als UTF-8 kodiert');
  Assert.AreEqual(0, Pos(' ', mUrl));
  Assert.AreEqual(0, Pos(#10, mUrl));
  Assert.IsTrue(Pos(TTextUris.PercentEncode('procedure A;'), mUrl) > 0, 'der Fall steht in der Adresse');
end;

procedure TAtlasFalseAlarmReportTests.UrlWithQueryUsesAmpersand;
var
  mUrl: string;
begin
  mUrl := TAtlasFalseAlarmReport.IssueUrl(cBase + '?labels=false-alarm', Draft);
  Assert.AreEqual(cBase + '?labels=false-alarm&title=', Copy(mUrl, 1, Integer(Length(cBase)) + 26));
end;

procedure TAtlasFalseAlarmReportTests.LongUrlFallsBackToShortBody;
var
  mDraft: TAtlasFalseAlarmDraft;
  mUrl: string;
begin
  mDraft := Draft;
  mDraft.Found.Text := StringOfChar('x', TAtlasFalseAlarmReport.cMaxUrlLength + 100);
  mUrl := TAtlasFalseAlarmReport.IssueUrl(cBase, mDraft);
  Assert.IsTrue(Length(mUrl) <= TAtlasFalseAlarmReport.cMaxUrlLength, 'Adresse bleibt kurz');
  Assert.IsTrue(Pos(TTextUris.PercentEncode(TAtlasRulesFalseAlarmStrings.Text(
    TAtlasRulesFalseAlarmTextId.IssueUrlShort)), mUrl) > 0, 'Hinweis auf die Zwischenablage');
  Assert.AreEqual(0, Pos('xxxxxxxxxx', mUrl), 'der Fall steht nicht in der Adresse');
  Assert.IsTrue(Pos('xxxxxxxxxx', TAtlasFalseAlarmReport.Body(mDraft)) > 0, 'der volle Text hat ihn');
end;

procedure TAtlasFalseAlarmReportTests.FileNameIsSafe;
begin
  Assert.AreEqual('false-alarm-no-with.md', TAtlasFalseAlarmReport.FileName('no-with'));
  Assert.AreEqual('false-alarm-a-b-c.md', TAtlasFalseAlarmReport.FileName('a/b c'));
end;

procedure TAtlasFalseAlarmReportTests.SummaryTellsSize;
var
  mCase: TAtlasFalseAlarmCase;
  mText: string;
begin
  mCase := Draft.Found;
  mText := TAtlasFalseAlarmReport.Summary('empty-block', mCase);
  Assert.IsTrue(Pos('empty-block', mText) > 0, mText);
  Assert.IsTrue(Pos('230', mText) > 0, mText);
  Assert.IsTrue(Pos('41', mText) > 0, mText);
  mCase.Reduced := False;
  mText := TAtlasFalseAlarmReport.Summary('empty-block', mCase);
  Assert.IsTrue(Pos('230', mText) > 0, mText);
  Assert.AreEqual(0, Pos('41', mText), 'ohne Verkleinern keine Prüfungen');
end;

procedure TAtlasFalseAlarmReportTests.TextsExistInBothLanguages;
var
  mId: TAtlasRulesFalseAlarmTextId;
  mGerman, mEnglish: string;
  mCount: Integer;
begin
  mCount := 0;
  for mId := Low(TAtlasRulesFalseAlarmTextId) to High(TAtlasRulesFalseAlarmTextId) do
  begin
    TAtlasStrings.Language := TAtlasLanguage.German;
    mGerman := TAtlasRulesFalseAlarmStrings.Text(mId);
    TAtlasStrings.Language := TAtlasLanguage.English;
    mEnglish := TAtlasRulesFalseAlarmStrings.Text(mId);
    Assert.AreNotEqual('', mGerman, 'deutsch ' + IntToStr(Ord(mId)));
    Assert.AreNotEqual('', mEnglish, 'englisch ' + IntToStr(Ord(mId)));
    // „Routine“ heißt in beiden Sprachen gleich.
    if mId <> TAtlasRulesFalseAlarmTextId.IssueRoutine then
    begin
      Assert.AreNotEqual(mGerman, mEnglish, 'übersetzt ' + IntToStr(Ord(mId)));
    end;
    Assert.AreEqual(Integer(Length(mGerman) - Length(StringReplace(mGerman, '%', '', [rfReplaceAll]))),
      Integer(Length(mEnglish) - Length(StringReplace(mEnglish, '%', '', [rfReplaceAll]))),
      'gleiche Platzhalter ' + IntToStr(Ord(mId)));
    Inc(mCount);
  end;
  Assert.AreEqual(Ord(High(TAtlasRulesFalseAlarmTextId)) + 1, mCount, 'jede Id geprüft');
end;

procedure TAtlasFalseAlarmReportTests.DialogTextsExistInBothLanguages;
var
  mId: TAtlasRulesFalseAlarmDialogTextId;
  mGerman, mEnglish: string;
  mCount: Integer;
begin
  mCount := 0;
  for mId := Low(TAtlasRulesFalseAlarmDialogTextId) to High(TAtlasRulesFalseAlarmDialogTextId) do
  begin
    TAtlasStrings.Language := TAtlasLanguage.German;
    mGerman := TAtlasRulesFalseAlarmDialogStrings.Text(mId);
    TAtlasStrings.Language := TAtlasLanguage.English;
    mEnglish := TAtlasRulesFalseAlarmDialogStrings.Text(mId);
    Assert.AreNotEqual('', mGerman, 'deutsch ' + IntToStr(Ord(mId)));
    Assert.AreNotEqual('', mEnglish, 'englisch ' + IntToStr(Ord(mId)));
    Assert.AreNotEqual(mGerman, mEnglish, 'übersetzt ' + IntToStr(Ord(mId)));
    Assert.AreEqual(Integer(Length(mGerman) - Length(StringReplace(mGerman, '%', '', [rfReplaceAll]))),
      Integer(Length(mEnglish) - Length(StringReplace(mEnglish, '%', '', [rfReplaceAll]))),
      'gleiche Platzhalter ' + IntToStr(Ord(mId)));
    Inc(mCount);
  end;
  Assert.AreEqual(Ord(High(TAtlasRulesFalseAlarmDialogTextId)) + 1, mCount, 'jede Id geprüft');
end;

procedure TAtlasFalseAlarmReportTests.TextServiceDelegatesToTheReport;
var
  mText: IAtlasFalseAlarmText;
  mDraft: TAtlasFalseAlarmDraft;
begin
  mText := TAtlasFalseAlarmReportText.Create;
  mDraft := Draft;
  Assert.IsTrue(mText.HasCase(mDraft.Found));
  Assert.AreEqual(TAtlasFalseAlarmReport.Body(mDraft), mText.Body(mDraft));
  Assert.AreEqual(TAtlasFalseAlarmReport.FileName('empty-block'), mText.FileName('empty-block'));
  Assert.AreEqual(TAtlasFalseAlarmReport.Summary('empty-block', mDraft.Found),
    mText.Summary('empty-block', mDraft.Found));
  Assert.AreEqual(TAtlasFalseAlarmReport.IssueUrl(cBase, mDraft), mText.IssueUrl(cBase, mDraft));
end;

procedure TAtlasFalseAlarmReportTests.LongReasonIsShortenedInTheUrl;
var
  mDraft: TAtlasFalseAlarmDraft;
  mUrl, mHint: string;
  mPattern: Boolean;
begin
  mHint := TTextUris.PercentEncode(TAtlasRulesFalseAlarmStrings.Text(TAtlasRulesFalseAlarmTextId.IssueUrlShort));
  for mPattern := False to True do
  begin
    mDraft := Draft;
    mDraft.Pattern := mPattern;
    mDraft.Reason := 'Anfang ' + StringOfChar(Char('ä'), TAtlasFalseAlarmReport.cMaxUrlLength);
    mUrl := TAtlasFalseAlarmReport.IssueUrl(cBase, mDraft);
    Assert.IsTrue(Length(mUrl) <= TAtlasFalseAlarmReport.cMaxUrlLength, 'Adresse bleibt kurz');
    Assert.IsTrue(Length(mUrl) > TAtlasFalseAlarmReport.cMaxUrlLength - 20, 'so viel Begründung wie möglich');
    Assert.IsTrue(Pos('Anfang%20%C3%A4', mUrl) > 0, 'Anfang der Begründung');
    Assert.IsTrue(Pos(mHint, mUrl) > 0, 'Hinweis auf die Zwischenablage');
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFalseAlarmReportTests);

end.
