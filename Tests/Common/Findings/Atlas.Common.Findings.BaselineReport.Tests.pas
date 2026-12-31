unit Atlas.Common.Findings.BaselineReport.Tests;

// Tests für den Baseline-Bericht (#2606): Gruppieren je Regel, Datei und Routine, neue Treffer zählen nicht,
// Einträge ohne Treffer als eigene Gruppen, „automatisch behebbar“ wie --fix (Konfidenz, Regeln mit sicherer
// Korrektur, eine eindeutige Korrektur), Zeile des ersten Treffers, Sortierung und die Ausgabe als Text und JSON.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Localization.Texts;

type
  [TestFixture]
  TBaselineReportTests = class
  strict private
    FLanguage: TTextLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure EntriesOfTheSameRuleFileAndRoutineFormOneGroup;
    [Test]
    procedure DifferentRoutinesStayApart;
    [Test]
    procedure NewFindingsAreNotInTheReport;
    [Test]
    procedure FindingsWithoutBaselineAreNotInTheReport;
    [Test]
    procedure AbsentEntriesAreGroupedSeparately;
    [Test]
    procedure AbsentEntriesCountWithTheirRule;
    [Test]
    procedure FixableLikeTheFixCommand;
    [Test]
    procedure LowConfidenceIsNotFixable;
    [Test]
    procedure RuleWithoutSafeFixIsNotFixable;
    [Test]
    procedure TwoSafeFixesAreAChoice;
    [Test]
    procedure WithFixCountsEveryTextFixAlsoTheUnsafeOnes;
    [Test]
    procedure FixWithoutEditsIsNotFixable;
    [Test]
    procedure LineIsTheFirstFindingOfTheGroup;
    [Test]
    procedure PathsAreNormalized;
    [Test]
    procedure RuleNamesDifferingInCaseAreOneRule;
    [Test]
    procedure RulesAreSortedByEntriesThenName;
    [Test]
    procedure GroupsAreSortedByFileRoutineAndLine;
    [Test]
    procedure FilesAreCountedOncePerRule;
    [Test]
    procedure EntriesCountAllGroups;
    [Test]
    procedure EmptyReportHasNoRules;
    [Test]
    procedure TextReportNamesRulesAndAbsentEntries;
    [Test]
    procedure TextReportMentionsCompilerMessages;
    [Test]
    procedure JsonReportHasTheSameNumbers;
    [Test]
    procedure JsonReportEscapesPaths;
    [Test]
    procedure GermanTextsDifferFromEnglish;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Findings.Contract.Baseline,
  Atlas.Common.Findings.BaselineReport,
  Atlas.Common.Findings.BulkFix,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Output,
  Atlas.Common.Severity.Contract;

const
  cSafeRule = 'empty-except';
  cOtherRule = 'magic-number';
  cPathA = 'Src/A.pas';
  cPathB = 'Src/B.pas';

function Options(AMinConfidence: TRuleConfidence = TRuleConfidence.High): TBulkFixOptions;
begin
  Result := TBulkFixOptions.Create([TBulkFixOptions.cAll], AMinConfidence, [cSafeRule]);
end;

/// <summary>Eine sichere Korrektur, die Text ändert.</summary>
function SafeFix: TRuleFix;
begin
  Result := TRuleFix.Create('Fix', TArray<TTextEdit>.Create(TTextEdit.Create(TTextRange.Create(1, 0, 1, 1), 'x')));
  Result.Safe := True;
end;

function Mark(const ARule, ARoutine: string; ALine: Integer; AState: TBaselineState;
  const AFixes: TArray<TRuleFix> = nil; AConfidence: TRuleConfidence = TRuleConfidence.High): TBaselineMark;
begin
  Result := Default(TBaselineMark);
  Result.Finding.RuleId := ARule;
  Result.Finding.Range := TTextRange.Create(ALine - 1, 0, ALine - 1, 4);
  Result.Finding.Confidence := AConfidence;
  Result.Finding.Fixes := AFixes;
  Result.Routine := ARoutine;
  Result.State := AState;
end;

function Fixable(const ARule, ARoutine: string; ALine: Integer): TBaselineMark;
begin
  Result := Mark(ARule, ARoutine, ALine, TBaselineState.Unchanged, TArray<TRuleFix>.Create(SafeFix));
end;

function Plain(const ARule, ARoutine: string; ALine: Integer): TBaselineMark;
begin
  Result := Mark(ARule, ARoutine, ALine, TBaselineState.Unchanged);
end;

function Gone(const ARule, ARoutine: string): TBaselineMark;
begin
  Result := Mark(ARule, ARoutine, 1, TBaselineState.Absent);
end;

function Marks(const AMarks: array of TBaselineMark): TArray<TBaselineMark>;
var
  I: Integer;
begin
  SetLength(Result, Length(AMarks));
  for I := 0 to High(AMarks) do
  begin
    Result[I] := AMarks[I];
  end;
end;

function RuleOf(AReport: TBaselineReport; const ARule: string): TBaselineReportRule;
var
  mRule: TBaselineReportRule;
begin
  Result := Default(TBaselineReportRule);
  for mRule in AReport.Rules do
  begin
    if SameText(mRule.Rule, ARule) then
    begin
      Exit(mRule);
    end;
  end;
  Assert.Fail('Regel nicht im Bericht: ' + ARule);
end;

{ TBaselineReportTests }

procedure TBaselineReportTests.Setup;
begin
  FLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.English);
end;

procedure TBaselineReportTests.TearDown;
begin
  TAtlasLocale.Use(FLanguage);
end;

procedure TBaselineReportTests.EntriesOfTheSameRuleFileAndRoutineFormOneGroup;
var
  mReport: TBaselineReport;
  mRule: TBaselineReportRule;
begin
  mReport := TBaselineReport.Create(Options);
  try
    mReport.Add(cPathA, Marks([Plain(cOtherRule, 'TFoo.Run', 10), Plain(cOtherRule, 'TFoo.Run', 20),
      Plain(cOtherRule, 'TFoo.Run', 30)]));
    mRule := RuleOf(mReport, cOtherRule);
    Assert.AreEqual(3, mRule.Entries);
    Assert.AreEqual(1, Integer(Length(mRule.Groups)));
    Assert.AreEqual(3, mRule.Groups[0].Count);
    Assert.AreEqual('TFoo.Run', mRule.Groups[0].Routine);
    Assert.AreEqual(cPathA, mRule.Groups[0].Path);
  finally
    mReport.Free;
  end;
end;

procedure TBaselineReportTests.DifferentRoutinesStayApart;
var
  mReport: TBaselineReport;
  mRule: TBaselineReportRule;
begin
  mReport := TBaselineReport.Create(Options);
  try
    mReport.Add(cPathA, Marks([Plain(cOtherRule, 'TFoo.Run', 10), Plain(cOtherRule, 'TFoo.Stop', 20)]));
    mRule := RuleOf(mReport, cOtherRule);
    Assert.AreEqual(2, Integer(Length(mRule.Groups)));
    Assert.AreEqual(2, mRule.Entries);
    Assert.AreEqual(1, mRule.Files);
  finally
    mReport.Free;
  end;
end;

procedure TBaselineReportTests.NewFindingsAreNotInTheReport;
var
  mReport: TBaselineReport;
begin
  mReport := TBaselineReport.Create(Options);
  try
    mReport.Add(cPathA, Marks([Plain(cOtherRule, 'TFoo.Run', 10),
      Mark(cOtherRule, 'TFoo.Run', 40, TBaselineState.New)]));
    Assert.AreEqual(1, mReport.Entries);
  finally
    mReport.Free;
  end;
end;

procedure TBaselineReportTests.FindingsWithoutBaselineAreNotInTheReport;
var
  mReport: TBaselineReport;
begin
  mReport := TBaselineReport.Create(Options);
  try
    mReport.Add(cPathA, Marks([Mark(cOtherRule, 'TFoo.Run', 10, TBaselineState.None)]));
    Assert.AreEqual(0, mReport.Entries);
    Assert.AreEqual(0, Integer(Length(mReport.Rules)));
  finally
    mReport.Free;
  end;
end;

procedure TBaselineReportTests.AbsentEntriesAreGroupedSeparately;
var
  mReport: TBaselineReport;
  mRule: TBaselineReportRule;
begin
  mReport := TBaselineReport.Create(Options);
  try
    mReport.Add(cPathA, Marks([Plain(cOtherRule, 'TFoo.Run', 10), Gone(cOtherRule, 'TFoo.Run'),
      Gone(cOtherRule, 'TFoo.Run')]));
    mRule := RuleOf(mReport, cOtherRule);
    Assert.AreEqual(2, Integer(Length(mRule.Groups)));
    Assert.AreEqual(3, mRule.Entries);
    Assert.AreEqual(2, mRule.Absent);
    Assert.IsFalse(mRule.Groups[0].Absent);
    Assert.IsTrue(mRule.Groups[1].Absent);
    Assert.AreEqual(2, mRule.Groups[1].Count);
    Assert.AreEqual(0, mRule.Groups[1].Line);
    Assert.AreEqual(0, mRule.Groups[1].Fixable);
  finally
    mReport.Free;
  end;
end;

procedure TBaselineReportTests.AbsentEntriesCountWithTheirRule;
var
  mReport: TBaselineReport;
begin
  mReport := TBaselineReport.Create(Options);
  try
    mReport.Add(cPathB, Marks([Gone(cSafeRule, 'TBar.Go')]));
    Assert.AreEqual(1, RuleOf(mReport, cSafeRule).Absent);
    Assert.AreEqual(1, mReport.Entries);
  finally
    mReport.Free;
  end;
end;

procedure TBaselineReportTests.FixableLikeTheFixCommand;
var
  mReport: TBaselineReport;
  mRule: TBaselineReportRule;
begin
  mReport := TBaselineReport.Create(Options);
  try
    mReport.Add(cPathA, Marks([Fixable(cSafeRule, 'TFoo.Run', 10), Fixable(cSafeRule, 'TFoo.Run', 20),
      Plain(cSafeRule, 'TFoo.Run', 30)]));
    mRule := RuleOf(mReport, cSafeRule);
    Assert.AreEqual(3, mRule.Entries);
    Assert.AreEqual(2, mRule.Fixable);
    Assert.AreEqual(2, mRule.Groups[0].Fixable);
  finally
    mReport.Free;
  end;
end;

procedure TBaselineReportTests.LowConfidenceIsNotFixable;
var
  mReport: TBaselineReport;
  mLow: TBaselineMark;
begin
  mLow := Mark(cSafeRule, 'TFoo.Run', 10, TBaselineState.Unchanged, TArray<TRuleFix>.Create(SafeFix),
    TRuleConfidence.Medium);
  mReport := TBaselineReport.Create(Options(TRuleConfidence.High));
  try
    mReport.Add(cPathA, Marks([mLow]));
    Assert.AreEqual(0, RuleOf(mReport, cSafeRule).Fixable);
  finally
    mReport.Free;
  end;
  mReport := TBaselineReport.Create(Options(TRuleConfidence.Medium));
  try
    mReport.Add(cPathA, Marks([mLow]));
    Assert.AreEqual(1, RuleOf(mReport, cSafeRule).Fixable);
  finally
    mReport.Free;
  end;
end;

procedure TBaselineReportTests.RuleWithoutSafeFixIsNotFixable;
var
  mReport: TBaselineReport;
begin
  mReport := TBaselineReport.Create(Options);
  try
    mReport.Add(cPathA, Marks([Fixable(cOtherRule, 'TFoo.Run', 10)]));
    Assert.AreEqual(1, RuleOf(mReport, cOtherRule).Entries);
    Assert.AreEqual(0, RuleOf(mReport, cOtherRule).Fixable);
  finally
    mReport.Free;
  end;
end;

procedure TBaselineReportTests.TwoSafeFixesAreAChoice;
var
  mReport: TBaselineReport;
  mMark: TBaselineMark;
begin
  mMark := Mark(cSafeRule, 'TFoo.Run', 10, TBaselineState.Unchanged,
    TArray<TRuleFix>.Create(SafeFix, SafeFix));
  mReport := TBaselineReport.Create(Options);
  try
    mReport.Add(cPathA, Marks([mMark]));
    Assert.AreEqual(0, RuleOf(mReport, cSafeRule).Fixable);
  finally
    mReport.Free;
  end;
end;

procedure TBaselineReportTests.WithFixCountsEveryTextFixAlsoTheUnsafeOnes;
var
  mReport: TBaselineReport;
  mUnsafe: TRuleFix;
  mRule: TBaselineReportRule;
begin
  mUnsafe := SafeFix;
  mUnsafe.Safe := False;
  mReport := TBaselineReport.Create(Options);
  try
    mReport.Add(cPathA, Marks([Fixable(cOtherRule, 'TFoo.Run', 10), Plain(cOtherRule, 'TFoo.Run', 20),
      Mark(cOtherRule, 'TFoo.Run', 30, TBaselineState.Unchanged, TArray<TRuleFix>.Create(mUnsafe))]));
    mRule := RuleOf(mReport, cOtherRule);
    // Nur eine Regel mit sicherer Korrektur zählt als behebbar, ein Text ändern beide.
    Assert.AreEqual(0, mRule.Fixable);
    Assert.AreEqual(2, mRule.WithFix);
    Assert.AreEqual(2, mRule.Groups[0].WithFix);
    Assert.AreEqual(3, mRule.Entries);
  finally
    mReport.Free;
  end;
end;

procedure TBaselineReportTests.FixWithoutEditsIsNotFixable;
var
  mReport: TBaselineReport;
  mFix: TRuleFix;
begin
  mFix := TRuleFix.Jump('Jump', TTextPosition.Create(2, 0));
  mReport := TBaselineReport.Create(Options);
  try
    mReport.Add(cPathA, Marks([Mark(cSafeRule, 'TFoo.Run', 10, TBaselineState.Unchanged,
      TArray<TRuleFix>.Create(mFix))]));
    Assert.AreEqual(0, RuleOf(mReport, cSafeRule).Fixable);
  finally
    mReport.Free;
  end;
end;

procedure TBaselineReportTests.LineIsTheFirstFindingOfTheGroup;
var
  mReport: TBaselineReport;
begin
  mReport := TBaselineReport.Create(Options);
  try
    mReport.Add(cPathA, Marks([Plain(cOtherRule, 'TFoo.Run', 30), Plain(cOtherRule, 'TFoo.Run', 12),
      Plain(cOtherRule, 'TFoo.Run', 20)]));
    Assert.AreEqual(12, RuleOf(mReport, cOtherRule).Groups[0].Line);
  finally
    mReport.Free;
  end;
end;

procedure TBaselineReportTests.PathsAreNormalized;
var
  mReport: TBaselineReport;
  mRule: TBaselineReportRule;
begin
  mReport := TBaselineReport.Create(Options);
  try
    mReport.Add('Src\A.pas', Marks([Plain(cOtherRule, 'TFoo.Run', 10)]));
    mReport.Add('Src/A.pas', Marks([Plain(cOtherRule, 'TFoo.Run', 20)]));
    mRule := RuleOf(mReport, cOtherRule);
    Assert.AreEqual(1, Integer(Length(mRule.Groups)));
    Assert.AreEqual(cPathA, mRule.Groups[0].Path);
    Assert.AreEqual(2, mRule.Groups[0].Count);
  finally
    mReport.Free;
  end;
end;

procedure TBaselineReportTests.RuleNamesDifferingInCaseAreOneRule;
var
  mReport: TBaselineReport;
begin
  mReport := TBaselineReport.Create(Options);
  try
    mReport.Add(cPathA, Marks([Plain('Magic-Number', 'TFoo.Run', 10), Plain('magic-number', 'TFoo.Run', 20)]));
    Assert.AreEqual(1, Integer(Length(mReport.Rules)));
    Assert.AreEqual(2, mReport.Rules[0].Entries);
  finally
    mReport.Free;
  end;
end;

procedure TBaselineReportTests.RulesAreSortedByEntriesThenName;
var
  mReport: TBaselineReport;
  mRules: TArray<TBaselineReportRule>;
begin
  mReport := TBaselineReport.Create(Options);
  try
    mReport.Add(cPathA, Marks([Plain('b-rule', 'R', 1), Plain('a-rule', 'R', 2), Plain('c-rule', 'R', 3),
      Plain('c-rule', 'R', 4)]));
    mRules := mReport.Rules;
    Assert.AreEqual('c-rule', mRules[0].Rule);
    Assert.AreEqual('a-rule', mRules[1].Rule);
    Assert.AreEqual('b-rule', mRules[2].Rule);
  finally
    mReport.Free;
  end;
end;

procedure TBaselineReportTests.GroupsAreSortedByFileRoutineAndLine;
var
  mReport: TBaselineReport;
  mGroups: TArray<TBaselineReportGroup>;
begin
  mReport := TBaselineReport.Create(Options);
  try
    mReport.Add(cPathB, Marks([Plain(cOtherRule, 'TA.Run', 5)]));
    mReport.Add(cPathA, Marks([Plain(cOtherRule, 'TZ.Run', 5), Plain(cOtherRule, 'TA.Run', 50),
      Gone(cOtherRule, 'TA.Run')]));
    mGroups := RuleOf(mReport, cOtherRule).Groups;
    Assert.AreEqual(4, Integer(Length(mGroups)));
    Assert.AreEqual(cPathA, mGroups[0].Path);
    Assert.AreEqual('TA.Run', mGroups[0].Routine);
    Assert.IsFalse(mGroups[0].Absent);
    Assert.IsTrue(mGroups[1].Absent);
    Assert.AreEqual('TZ.Run', mGroups[2].Routine);
    Assert.AreEqual(cPathB, mGroups[3].Path);
  finally
    mReport.Free;
  end;
end;

procedure TBaselineReportTests.FilesAreCountedOncePerRule;
var
  mReport: TBaselineReport;
begin
  mReport := TBaselineReport.Create(Options);
  try
    mReport.Add(cPathA, Marks([Plain(cOtherRule, 'TA.One', 5), Plain(cOtherRule, 'TA.Two', 9),
      Gone(cOtherRule, 'TA.Old')]));
    mReport.Add(cPathB, Marks([Plain(cOtherRule, 'TB.One', 5)]));
    Assert.AreEqual(2, RuleOf(mReport, cOtherRule).Files);
  finally
    mReport.Free;
  end;
end;

procedure TBaselineReportTests.EntriesCountAllGroups;
var
  mReport: TBaselineReport;
begin
  mReport := TBaselineReport.Create(Options);
  try
    mReport.Add(cPathA, Marks([Plain(cOtherRule, 'TA.One', 5), Fixable(cSafeRule, 'TA.Two', 9)]));
    mReport.Add(cPathB, Marks([Gone(cOtherRule, 'TB.One')]));
    Assert.AreEqual(3, mReport.Entries);
  finally
    mReport.Free;
  end;
end;

procedure TBaselineReportTests.EmptyReportHasNoRules;
var
  mReport: TBaselineReport;
begin
  mReport := TBaselineReport.Create(Options);
  try
    Assert.AreEqual(0, mReport.Entries);
    Assert.AreEqual(0, Integer(Length(mReport.Rules)));
    Assert.Contains(mReport.Render(TFindingsFormat.Text), '0 entries');
    Assert.AreEqual('{"entries":0,"fixable":0,"absent":0,"compiler":0,"files":0,"rules":[]}',
      mReport.Render(TFindingsFormat.Json));
  finally
    mReport.Free;
  end;
end;

procedure TBaselineReportTests.TextReportNamesRulesAndAbsentEntries;
var
  mReport: TBaselineReport;
  mText: string;
begin
  mReport := TBaselineReport.Create(Options);
  try
    mReport.Add(cPathA, Marks([Fixable(cSafeRule, 'TFoo.Run', 10), Plain(cSafeRule, 'TFoo.Run', 20),
      Gone(cOtherRule, 'TFoo.Old')]));
    mText := mReport.Render(TFindingsFormat.Text);
    Assert.Contains(mText, 'Baseline: 3 entries in 1 files, 1 fixable automatically, 1 without a finding');
    Assert.Contains(mText, '2  empty-except (1 files, 1 fixable automatically)');
    Assert.Contains(mText, 'Entries without a finding');
    Assert.Contains(mText, 'magic-number  Src/A.pas  TFoo.Old');
  finally
    mReport.Free;
  end;
end;

procedure TBaselineReportTests.TextReportMentionsCompilerMessages;
var
  mReport: TBaselineReport;
begin
  mReport := TBaselineReport.Create(Options);
  try
    mReport.Add(cPathA, Marks([Plain(cOtherRule, 'TFoo.Run', 10)]));
    Assert.DoesNotContain(mReport.Render(TFindingsFormat.Text), 'compiler messages');
    mReport.SetCompiler(7);
    Assert.Contains(mReport.Render(TFindingsFormat.Text), '7  compiler messages');
    Assert.Contains(mReport.Render(TFindingsFormat.Json), '"compiler":7');
    Assert.AreEqual(1, mReport.Entries);
  finally
    mReport.Free;
  end;
end;

procedure TBaselineReportTests.JsonReportHasTheSameNumbers;
var
  mReport: TBaselineReport;
  mJson: string;
begin
  mReport := TBaselineReport.Create(Options);
  try
    mReport.Add(cPathA, Marks([Fixable(cSafeRule, 'TFoo.Run', 10), Gone(cSafeRule, 'TFoo.Old')]));
    mReport.Add(cPathB, Marks([Plain(cOtherRule, 'TBar.Go', 3)]));
    mJson := mReport.Render(TFindingsFormat.Json);
    Assert.Contains(mJson, '"entries":3,"fixable":1,"absent":1,"compiler":0,"files":2');
    Assert.Contains(mJson, '{"rule":"empty-except","entries":2,"fixable":1,"withFix":1,"absent":1,"files":1,"groups":[');
    Assert.Contains(mJson, '{"path":"Src/A.pas","routine":"TFoo.Run","line":10,"count":1,"fixable":1,"withFix":1,' +
      '"absent":false}');
    Assert.Contains(mJson, '{"path":"Src/A.pas","routine":"TFoo.Old","line":0,"count":1,"fixable":0,"withFix":0,' +
      '"absent":true}');
    Assert.Contains(mJson, '{"rule":"magic-number","entries":1,"fixable":0,"withFix":0,"absent":0,"files":1,"groups":[');
  finally
    mReport.Free;
  end;
end;

procedure TBaselineReportTests.JsonReportEscapesPaths;
var
  mReport: TBaselineReport;
begin
  mReport := TBaselineReport.Create(Options);
  try
    mReport.Add('Src/"Quote".pas', Marks([Plain(cOtherRule, 'TFoo.Run', 10)]));
    Assert.Contains(mReport.Render(TFindingsFormat.Json), '"path":"Src/\"Quote\".pas"');
  finally
    mReport.Free;
  end;
end;

procedure TBaselineReportTests.GermanTextsDifferFromEnglish;
var
  mReport: TBaselineReport;
  mGerman, mEnglish: string;
begin
  mReport := TBaselineReport.Create(Options);
  try
    mReport.Add(cPathA, Marks([Plain(cOtherRule, 'TFoo.Run', 10)]));
    mEnglish := mReport.Render(TFindingsFormat.Text);
    TAtlasLocale.Use(TTextLanguage.German);
    mGerman := mReport.Render(TFindingsFormat.Text);
    Assert.AreNotEqual(mEnglish, mGerman);
    Assert.Contains(mGerman, 'Einträge');
  finally
    mReport.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TBaselineReportTests);

end.
