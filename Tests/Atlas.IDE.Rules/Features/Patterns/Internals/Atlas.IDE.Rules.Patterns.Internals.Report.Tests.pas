unit Atlas.IDE.Rules.Patterns.Internals.Report.Tests;

// Tests zu „Muster in Unterdrückungen“ (#2614) ohne VCL: die Antwort des Servers lesen, die Zeilen der Liste und die
// Einzelheiten, der Text des Issues (ohne Pfade der Beispielstellen), die Werte für „Übernehmen“ und die Texte in
// beiden Sprachen.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Rules.Patterns.Contract,
  Atlas.IDE.Rules.Patterns.Internals.Report;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasPatternReportTests = class
  private
    FLanguage: TAtlasLanguage;
    class function Answer: string; static;
    class function FirstGroup: TAtlasPatternGroup; static;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure AnswerIsRead;
    [Test]
    procedure AnswerWithoutPatternsIsRejected;
    [Test]
    procedure InvalidAnswerIsRejected;
    [Test]
    procedure SuggestionKindsAreMapped;
    [Test]
    procedure SummaryCountsRulesAndFiles;
    [Test]
    procedure SummaryWithoutGroupsNamesTheMinimum;
    [Test]
    procedure GroupLineNamesRuleCountAndTitle;
    [Test]
    procedure DetailListsExamplesAndSuggestion;
    [Test]
    procedure DetailMarksWholeFileSuppressions;
    [Test]
    procedure IssueTextHasFeaturesAndSuggestionButNoPaths;
    [Test]
    procedure ReasonTextNamesCountAndFeatures;
    [Test]
    procedure NumbersJsonAddsToTheCurrentValue;
    [Test]
    procedure NumbersJsonStartsFromTheDefault;
    [Test]
    procedure NumbersJsonKeepsEachNumberOnce;
    [Test]
    procedure OptionJsonReadsTheValueOfTheRule;
    [Test]
    procedure OptionJsonIsEmptyWithoutValue;
    [Test]
    procedure ExcludeOfReadsThePatterns;
    [Test]
    procedure MergedListKeepsOrderWithoutDuplicates;
    [Test]
    procedure TextsExistInBothLanguages;
    [Test]
    procedure DialogTextsExistInBothLanguages;
    [Test]
    procedure TextServiceDelegatesToTheReport;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Rules.Patterns.Hosting.Texts,
  Atlas.IDE.Rules.Patterns.Internals.Texts;

const
  cRulesJson = '{"catch-all-without-raise":{"severity":"warning","allowed":[1,2],"exclude":["Tests/**"]},' +
    '"no-with":"warning"}';

class function TAtlasPatternReportTests.Answer: string;
begin
  Result := '{"patterns":[{"rule":"catch-all-without-raise","total":42,"suppressions":30,"baselined":12,"rest":9,' +
    '"groups":[{"key":"shape=result|access=file-read","title":"Handler mit Vorgabewert beim Lesen nach Kräften",' +
    '"count":33,"suppressions":24,"baselined":9,"examples":[{"path":"Source/A.pas","line":12},' +
    '{"path":"Source/B.pas","line":0}],"suggestion":{"kind":"newOption","option":"allowFileReadFallback",' +
    '"default":"false","values":[],"applicable":false,"text":"Neue Option allowFileReadFallback"}},' +
    '{"key":"call=Pos|arg=2|value=0","title":"Aufruf Pos, Argument 2, Wert 0","count":11,"suppressions":11,' +
    '"baselined":0,"examples":[],"suggestion":{"kind":"option","option":"allowed","default":"[1]",' +
    '"values":["0","3"],"applicable":true,"text":"Zahlen in allowed aufnehmen"}}]}],"files":7,"minSize":10}';
end;

class function TAtlasPatternReportTests.FirstGroup: TAtlasPatternGroup;
var
  mResult: TAtlasPatternResult;
begin
  Assert.IsTrue(TAtlasPatternReport.ParseAnswer(Answer, mResult));
  Result := mResult.Rules[0].Groups[0];
end;

{ TAtlasPatternReportTests }

procedure TAtlasPatternReportTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasPatternReportTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasPatternReportTests.AnswerIsRead;
var
  mResult: TAtlasPatternResult;
  mGroup: TAtlasPatternGroup;
begin
  Assert.IsTrue(TAtlasPatternReport.ParseAnswer(Answer, mResult));
  Assert.AreEqual(7, mResult.Files);
  Assert.AreEqual(10, mResult.MinSize);
  Assert.AreEqual(1, Integer(Length(mResult.Rules)));
  Assert.AreEqual('catch-all-without-raise', mResult.Rules[0].Rule);
  Assert.AreEqual(42, mResult.Rules[0].Total);
  Assert.AreEqual(30, mResult.Rules[0].Suppressions);
  Assert.AreEqual(12, mResult.Rules[0].Baselined);
  Assert.AreEqual(9, mResult.Rules[0].Rest);
  Assert.AreEqual(2, Integer(Length(mResult.Rules[0].Groups)));
  mGroup := mResult.Rules[0].Groups[0];
  Assert.AreEqual('catch-all-without-raise', mGroup.Rule);
  Assert.AreEqual('shape=result|access=file-read', mGroup.Key);
  Assert.AreEqual('Handler mit Vorgabewert beim Lesen nach Kräften', mGroup.Title);
  Assert.AreEqual(33, Integer(mGroup.Count));
  Assert.AreEqual(24, mGroup.Suppressions);
  Assert.AreEqual(9, mGroup.Baselined);
  Assert.AreEqual(2, Integer(Length(mGroup.Examples)));
  Assert.AreEqual('Source/A.pas', mGroup.Examples[0].Path);
  Assert.AreEqual(12, mGroup.Examples[0].Line);
  Assert.AreEqual('allowFileReadFallback', mGroup.Option);
  Assert.AreEqual('false', mGroup.DefaultJson);
  Assert.IsFalse(mGroup.Applicable);
  Assert.AreEqual('Neue Option allowFileReadFallback', mGroup.SuggestionText);
  Assert.AreEqual(2, Integer(Length(mResult.Rules[0].Groups[1].Values)));
  Assert.AreEqual('3', mResult.Rules[0].Groups[1].Values[1]);
  Assert.IsTrue(mResult.Rules[0].Groups[1].Applicable);
end;

procedure TAtlasPatternReportTests.AnswerWithoutPatternsIsRejected;
var
  mResult: TAtlasPatternResult;
begin
  Assert.IsFalse(TAtlasPatternReport.ParseAnswer('{"files":3}', mResult));
  Assert.AreEqual(0, Integer(Length(mResult.Rules)));
end;

procedure TAtlasPatternReportTests.InvalidAnswerIsRejected;
var
  mResult: TAtlasPatternResult;
begin
  Assert.IsFalse(TAtlasPatternReport.ParseAnswer('', mResult));
  Assert.IsFalse(TAtlasPatternReport.ParseAnswer('kein JSON', mResult));
  Assert.IsFalse(TAtlasPatternReport.ParseAnswer('[1,2]', mResult));
end;

procedure TAtlasPatternReportTests.SuggestionKindsAreMapped;
var
  mResult: TAtlasPatternResult;
  mText: string;
begin
  mText := StringReplace(Answer, '"kind":"newOption"', '"kind":"exclude"', []);
  mText := StringReplace(mText, '"kind":"option"', '"kind":"reportFalseAlarm"', []);
  Assert.IsTrue(TAtlasPatternReport.ParseAnswer(mText, mResult));
  Assert.AreEqual(Ord(TAtlasPatternSuggestion.Exclude), Ord(mResult.Rules[0].Groups[0].Suggestion));
  Assert.AreEqual(Ord(TAtlasPatternSuggestion.ReportFalseAlarm), Ord(mResult.Rules[0].Groups[1].Suggestion));
  mText := StringReplace(Answer, '"kind":"newOption"', '"kind":"unbekannt"', []);
  Assert.IsTrue(TAtlasPatternReport.ParseAnswer(mText, mResult));
  Assert.AreEqual(Ord(TAtlasPatternSuggestion.None), Ord(mResult.Rules[0].Groups[0].Suggestion));
  Assert.AreEqual(Ord(TAtlasPatternSuggestion.NewOption),
    Ord(FirstGroup.Suggestion), 'newOption wird gelesen');
end;

procedure TAtlasPatternReportTests.SummaryCountsRulesAndFiles;
var
  mResult: TAtlasPatternResult;
begin
  Assert.IsTrue(TAtlasPatternReport.ParseAnswer(Answer, mResult));
  Assert.AreEqual('1 Regeln mit Mustern in 7 Dateien (Gruppen ab 10 Fällen).', TAtlasPatternReport.Summary(mResult));
end;

procedure TAtlasPatternReportTests.SummaryWithoutGroupsNamesTheMinimum;
var
  mResult: TAtlasPatternResult;
begin
  mResult := Default(TAtlasPatternResult);
  mResult.Files := 4;
  mResult.MinSize := 10;
  Assert.AreEqual('Keine Gruppe ab 10 Fällen in 4 Dateien.', TAtlasPatternReport.Summary(mResult));
end;

procedure TAtlasPatternReportTests.GroupLineNamesRuleCountAndTitle;
begin
  Assert.AreEqual('catch-all-without-raise · 33 · Handler mit Vorgabewert beim Lesen nach Kräften',
    TAtlasPatternReport.GroupLine(FirstGroup));
end;

procedure TAtlasPatternReportTests.DetailListsExamplesAndSuggestion;
var
  mText: string;
begin
  mText := TAtlasPatternReport.Detail(FirstGroup);
  Assert.IsTrue(mText.Contains('Regel: catch-all-without-raise'), mText);
  Assert.IsTrue(mText.Contains('Fälle: 33 (24 Unterdrückungen, 9 in der Baseline)'), mText);
  Assert.IsTrue(mText.Contains('Merkmale: shape=result|access=file-read'), mText);
  Assert.IsTrue(mText.Contains('Vorschlag: Neue Option allowFileReadFallback'), mText);
  Assert.IsTrue(mText.Contains('Beispiele:'), mText);
  Assert.IsTrue(mText.Contains('  Source/A.pas:12'), mText);
end;

procedure TAtlasPatternReportTests.DetailMarksWholeFileSuppressions;
begin
  Assert.IsTrue(TAtlasPatternReport.Detail(FirstGroup).Contains('  Source/B.pas (ganze Datei)'));
end;

procedure TAtlasPatternReportTests.IssueTextHasFeaturesAndSuggestionButNoPaths;
var
  mText: string;
begin
  mText := TAtlasPatternReport.IssueText(FirstGroup);
  Assert.IsTrue(mText.StartsWith('### Muster in Unterdrückungen: `catch-all-without-raise`'), mText);
  Assert.IsTrue(mText.Contains('33 Stellen (24 `lsp-ignore`, 9 in der Baseline)'), mText);
  Assert.IsTrue(mText.Contains('Merkmale: `shape=result|access=file-read`'), mText);
  Assert.IsTrue(mText.Contains('Vorschlag von Atlas: Neue Option allowFileReadFallback'), mText);
  Assert.IsTrue(mText.Contains('Was sollte die Regel an diesen Stellen anders machen?'), mText);
  // Die Pfade der Beispielstellen nennen das Projekt: nie im Text.
  Assert.IsFalse(mText.Contains('Source/A.pas'), mText);
  Assert.IsFalse(mText.Contains('Source/B.pas'), mText);
end;

procedure TAtlasPatternReportTests.ReasonTextNamesCountAndFeatures;
var
  mText: string;
begin
  mText := TAtlasPatternReport.ReasonText(FirstGroup);
  Assert.IsTrue(mText.StartsWith('Muster in 33 Unterdrückungen und Baseline-Einträgen der Regel ' +
    'catch-all-without-raise: Handler mit Vorgabewert beim Lesen nach Kräften.'), mText);
  Assert.IsTrue(mText.Contains('Merkmale: shape=result|access=file-read'), mText);
  Assert.IsFalse(mText.Contains('Source/A.pas'), mText);
end;

procedure TAtlasPatternReportTests.NumbersJsonAddsToTheCurrentValue;
begin
  Assert.AreEqual('[1,2,0,3]', TAtlasPatternReport.NumbersJson('[1,2]', '[9]', TArray<string>.Create('0', '3')));
end;

procedure TAtlasPatternReportTests.NumbersJsonStartsFromTheDefault;
begin
  Assert.AreEqual('[1,0,3]', TAtlasPatternReport.NumbersJson('', '[1]', TArray<string>.Create('0', '3')));
  Assert.AreEqual('[0,3]', TAtlasPatternReport.NumbersJson('', '', TArray<string>.Create('0', '3')));
end;

procedure TAtlasPatternReportTests.NumbersJsonKeepsEachNumberOnce;
begin
  Assert.AreEqual('[1,2,3]', TAtlasPatternReport.NumbersJson('[1,2]', '', TArray<string>.Create('2', '3', '3')));
end;

procedure TAtlasPatternReportTests.OptionJsonReadsTheValueOfTheRule;
begin
  Assert.AreEqual('[1,2]', TAtlasPatternReport.OptionJson(cRulesJson, 'catch-all-without-raise', 'allowed'));
  Assert.AreEqual('"warning"', TAtlasPatternReport.OptionJson(cRulesJson, 'catch-all-without-raise', 'severity'));
end;

procedure TAtlasPatternReportTests.OptionJsonIsEmptyWithoutValue;
begin
  Assert.AreEqual('', TAtlasPatternReport.OptionJson(cRulesJson, 'catch-all-without-raise', 'unbekannt'));
  Assert.AreEqual('', TAtlasPatternReport.OptionJson(cRulesJson, 'no-with', 'allowed'), 'Regel ohne Objekt');
  Assert.AreEqual('', TAtlasPatternReport.OptionJson(cRulesJson, 'fehlt', 'allowed'));
  Assert.AreEqual('', TAtlasPatternReport.OptionJson('', 'no-with', 'allowed'));
end;

procedure TAtlasPatternReportTests.ExcludeOfReadsThePatterns;
var
  mItems: TArray<string>;
begin
  mItems := TAtlasPatternReport.ExcludeOf(cRulesJson, 'catch-all-without-raise');
  Assert.AreEqual(1, Integer(Length(mItems)));
  Assert.AreEqual('Tests/**', mItems[0]);
  Assert.AreEqual(0, Integer(Length(TAtlasPatternReport.ExcludeOf(cRulesJson, 'no-with'))));
  Assert.AreEqual(0, Integer(Length(TAtlasPatternReport.ExcludeOf('', 'no-with'))));
end;

procedure TAtlasPatternReportTests.MergedListKeepsOrderWithoutDuplicates;
var
  mItems: TArray<string>;
begin
  mItems := TAtlasPatternReport.MergedList(TArray<string>.Create('a', 'b'), TArray<string>.Create('b', 'c', 'c'));
  Assert.AreEqual(3, Integer(Length(mItems)));
  Assert.AreEqual('a', mItems[0]);
  Assert.AreEqual('b', mItems[1]);
  Assert.AreEqual('c', mItems[2]);
end;

procedure TAtlasPatternReportTests.TextsExistInBothLanguages;
var
  mId: TAtlasRulesPatternsTextId;
begin
  for mId := Low(TAtlasRulesPatternsTextId) to High(TAtlasRulesPatternsTextId) do
  begin
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreNotEqual('', TAtlasRulesPatternsStrings.Text(mId), 'Deutsch ' + IntToStr(Ord(mId)));
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreNotEqual('', TAtlasRulesPatternsStrings.Text(mId), 'Englisch ' + IntToStr(Ord(mId)));
  end;
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('No group from 10 cases in 4 files.', TAtlasRulesPatternsStrings.Fmt(
    TAtlasRulesPatternsTextId.SummaryNone, [10, 4]));
end;

procedure TAtlasPatternReportTests.DialogTextsExistInBothLanguages;
var
  mId: TAtlasRulesPatternsDialogTextId;
begin
  for mId := Low(TAtlasRulesPatternsDialogTextId) to High(TAtlasRulesPatternsDialogTextId) do
  begin
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreNotEqual('', TAtlasRulesPatternsDialogStrings.Text(mId), 'Deutsch ' + IntToStr(Ord(mId)));
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreNotEqual('', TAtlasRulesPatternsDialogStrings.Text(mId), 'Englisch ' + IntToStr(Ord(mId)));
  end;
  TAtlasStrings.Language := TAtlasLanguage.German;
  Assert.AreEqual('Übernehmen', TAtlasRulesPatternsDialogStrings.Text(TAtlasRulesPatternsDialogTextId.Apply));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Apply', TAtlasRulesPatternsDialogStrings.Text(TAtlasRulesPatternsDialogTextId.Apply));
end;

procedure TAtlasPatternReportTests.TextServiceDelegatesToTheReport;
var
  mText: IAtlasPatternText;
  mGroup: TAtlasPatternGroup;
  mResult: TAtlasPatternResult;
begin
  mText := TAtlasPatternReportText.Create;
  mGroup := FirstGroup;
  Assert.IsTrue(TAtlasPatternReport.ParseAnswer(Answer, mResult));
  Assert.AreEqual(TAtlasPatternReport.Summary(mResult), mText.Summary(mResult));
  Assert.AreEqual(TAtlasPatternReport.GroupLine(mGroup), mText.GroupLine(mGroup));
  Assert.AreEqual(TAtlasPatternReport.Detail(mGroup), mText.Detail(mGroup));
  Assert.AreEqual(TAtlasPatternReport.IssueText(mGroup), mText.IssueText(mGroup));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPatternReportTests);

end.
