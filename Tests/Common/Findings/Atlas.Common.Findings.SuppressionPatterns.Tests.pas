unit Atlas.Common.Findings.SuppressionPatterns.Tests;

// Tests für die Muster in Unterdrückungen und Baseline (#2614): Merkmale einer Stelle (Handler, Zugriff, Aufruf, Zahl,
// Begründung, Ordner), Gruppieren (gleich, ähnlich, verschieden), Mindestgröße, Vorschläge und die Ausgabe als Text
// und JSON.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Localization.Texts;

type
  [TestFixture]
  TSuppressionFeatureTests = class
  public
    [Test]
    procedure HandlerWithDefaultValueWhenReadingAFile;
    [Test]
    procedure EmptyHandlerHasNoBody;
    [Test]
    procedure ExitInHandlerIsFound;
    [Test]
    procedure WordInCommentDoesNotChangeTheShape;
    [Test]
    procedure ExecuteOfAThreadIsTheContext;
    [Test]
    procedure NumberInCallKeepsTheArgumentPosition;
    [Test]
    procedure LineOutsideAnyHandlerHasNoShape;
    [Test]
    procedure LineWithoutCodeHasNoFeatures;
    [Test]
    procedure ReasonIsNormalized;
    [Test]
    procedure ReasonIsTakenFromTheComment;
    [Test]
    procedure AreaIsTheFirstTwoFolders;
    /// <summary>#4620: Der erste Aufruf der Zeile zählt, eine Zahl hinter seinen Klammern gehört nicht zu
    /// ihm.</summary>
    [Test]
    procedure FirstCallOwnsOnlyItsArguments;
  end;

  [TestFixture]
  TSuppressionPatternsTests = class
  strict private
    FLanguage: TTextLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SameCasesFormOneGroup;
    [Test]
    procedure SimilarCasesJoinInASecondPass;
    [Test]
    procedure DifferentCasesStayApart;
    [Test]
    procedure BelowTheMinimumNothingIsReported;
    [Test]
    procedure MinimumCanBeChanged;
    [Test]
    procedure CatchAllReadingAFileIsOneGroup;
    [Test]
    procedure NewOptionIsOnlyApplicableWhenTheRuleHasIt;
    [Test]
    procedure NumbersGoIntoTheOptionAllowed;
    [Test]
    procedure NumbersWithoutTheOptionAreReported;
    [Test]
    procedure FolderGroupSuggestsAnExclude;
    [Test]
    procedure BaselineEntriesCountWithTheirFinding;
    [Test]
    procedure FileWideSuppressionsGroupByReason;
    [Test]
    procedure RulesAreSortedByTheirNumberOfCases;
    [Test]
    procedure RestIsCounted;
    [Test]
    procedure TextReportNamesGroupSuggestionAndExamples;
    [Test]
    procedure JsonReportHasTheSameGroups;
    [Test]
    procedure GermanTextsDifferFromEnglish;
    /// <summary>#4620: Eine Zahl neben dem Aufruf bildet die Gruppe „Zahl“, nicht „Zahl im Aufruf“.</summary>
    [Test]
    procedure NumberOutsideTheCallGroupsByNumber;
    /// <summary>#4620: Alter und neuer Name einer Regel zählen zusammen.</summary>
    [Test]
    procedure RenamedRuleIsOneRule;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Findings.Contract.Baseline,
  Atlas.Common.Findings.Output,
  Atlas.Common.Findings.SuppressionPatterns,
  Atlas.Common.Findings.Internals.SuppressionPatterns.Features,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Tests.SourceText;

const
  cCatchAll = 'catch-all-without-raise';

/// <summary>Eine Routine, die eine Datei liest und im Handler einen Vorgabewert setzt; Zeile 9 ("on E: Exception do")
/// ist die Zeile unter dem Unterdrückungskommentar, wie sie im Quelltext der IDE steht.</summary>
function ReadFallback(const AReason: string): string;
var
  mComment: string;
begin
  mComment := '    // lsp-ignore: ' + cCatchAll;
  if AReason <> '' then
  begin
    mComment := mComment + ' -- ' + AReason;
  end;
  Result := TTestSource.Lines(['unit U;', 'interface', 'implementation',
    'function Load(const AName: string): string;', 'begin', '  try', '    Result := TFile.ReadAllText(AName);',
    '  except', mComment, '    on E: Exception do', '      Result := '''';', '  end;', 'end;', 'end.']);
end;

function EmptyHandler: string;
begin
  Result := TTestSource.Lines(['unit U;', 'interface', 'implementation', 'procedure Run;', 'begin', '  try',
    '    Work;', '  except', '    // lsp-ignore: ' + cCatchAll, '    on E: Exception do', '    begin', '    end;',
    '  end;', 'end;', 'end.']);
end;

function SetBoundsCall: string;
begin
  Result := TTestSource.Lines(['unit U;', 'interface', 'implementation', 'procedure Run;', 'begin',
    '  SetBounds(Left, Top, 640, 480); // lsp-ignore: magic-number', 'end;', 'end.']);
end;

function FeaturesOf(const AText: string; ALine: Integer; const AReason: string = ''): TSuppressionFeatures;
var
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    Result := TSuppressionFeatureReader.Extract(AText, mTree, ALine, AReason);
  finally
    mTree.Free;
  end;
end;

{ TSuppressionFeatureTests }

procedure TSuppressionFeatureTests.HandlerWithDefaultValueWhenReadingAFile;
var
  mFeatures: TSuppressionFeatures;
begin
  mFeatures := FeaturesOf(ReadFallback(''), 9);
  Assert.AreEqual('result', mFeatures.Shape);
  Assert.AreEqual('file-read', mFeatures.Access);
  Assert.AreEqual('routine', mFeatures.Context);
end;

procedure TSuppressionFeatureTests.EmptyHandlerHasNoBody;
var
  mFeatures: TSuppressionFeatures;
begin
  mFeatures := FeaturesOf(EmptyHandler, 9);
  Assert.AreEqual('empty', mFeatures.Shape);
  Assert.AreEqual('other', mFeatures.Access);
end;

procedure TSuppressionFeatureTests.ExitInHandlerIsFound;
var
  mText: string;
begin
  mText := TTestSource.Lines(['unit U;', 'interface', 'implementation', 'procedure Run;', 'begin', '  try', '    Work;',
    '  except', '    // lsp-ignore: catch-all-without-raise', '    on E: Exception do', '      Exit;', '  end;', 'end;',
    'end.']);
  Assert.AreEqual('exit', FeaturesOf(mText, 9).Shape);
end;

procedure TSuppressionFeatureTests.WordInCommentDoesNotChangeTheShape;
var
  mText: string;
begin
  mText := TTestSource.Lines(['unit U;', 'interface', 'implementation', 'function Run: Integer;', 'begin', '  try',
    '    Result := Work;', '  except', '    Result := 0; // Exit hier wäre falsch -- lsp-ignore: x', '  end;',
    'end;', 'end.']);
  Assert.AreEqual('result', FeaturesOf(mText, 8).Shape);
end;

procedure TSuppressionFeatureTests.ExecuteOfAThreadIsTheContext;
var
  mText: string;
begin
  mText := TTestSource.Lines(['unit U;', 'interface', 'implementation', 'procedure TWorker.Execute;', 'begin', '  try',
    '    Work;', '  except', '    Log := 1; // lsp-ignore: x', '  end;', 'end;', 'end.']);
  Assert.AreEqual('thread-execute', FeaturesOf(mText, 8).Context);
end;

procedure TSuppressionFeatureTests.NumberInCallKeepsTheArgumentPosition;
var
  mFeatures: TSuppressionFeatures;
begin
  mFeatures := FeaturesOf(SetBoundsCall, 5);
  Assert.AreEqual('640', mFeatures.Value);
  Assert.AreEqual('SetBounds#2', mFeatures.Call);
  Assert.AreEqual('', mFeatures.Shape);
  Assert.AreEqual('CallStatement', mFeatures.Kind);
end;

procedure TSuppressionFeatureTests.LineOutsideAnyHandlerHasNoShape;
var
  mFeatures: TSuppressionFeatures;
begin
  mFeatures := FeaturesOf(SetBoundsCall, 5);
  Assert.AreEqual('', mFeatures.Shape);
  Assert.AreEqual('', mFeatures.Access);
end;

procedure TSuppressionFeatureTests.LineWithoutCodeHasNoFeatures;
var
  mFeatures: TSuppressionFeatures;
begin
  mFeatures := FeaturesOf(SetBoundsCall, 40, 'Grund');
  Assert.AreEqual('', mFeatures.Shape);
  Assert.AreEqual('', mFeatures.Value);
  Assert.AreEqual('grund', mFeatures.Reason);
end;

procedure TSuppressionFeatureTests.ReasonIsNormalized;
begin
  Assert.AreEqual('liest datei kräften',
    TSuppressionFeatureReader.NormalizeReason('Liest die Datei nach Kräften'));
  Assert.AreEqual('liest datei', TSuppressionFeatureReader.NormalizeReason('Liest die Datei; Einzelfall XY'));
  Assert.AreEqual('x y z w', TSuppressionFeatureReader.NormalizeReason('x y z w v u'));
  Assert.AreEqual('', TSuppressionFeatureReader.NormalizeReason(''));
end;

procedure TSuppressionFeatureTests.ReasonIsTakenFromTheComment;
begin
  Assert.AreEqual('liest nach Kräften',
    TSuppressionFeatureReader.ReasonOf('// lsp-ignore: catch-all-without-raise -- liest nach Kräften'));
  Assert.AreEqual('Grund', TSuppressionFeatureReader.ReasonOf('{ lsp-ignore: x -- Grund }'));
  Assert.AreEqual('', TSuppressionFeatureReader.ReasonOf('// lsp-ignore: x'));
end;

procedure TSuppressionFeatureTests.AreaIsTheFirstTwoFolders;
begin
  Assert.AreEqual('Packages/Atlas.Common', TSuppressionFeatureReader.AreaOf('Packages\Atlas.Common\Source\A.pas'));
  Assert.AreEqual('Tests', TSuppressionFeatureReader.AreaOf('Tests/A.pas'));
  Assert.AreEqual('', TSuppressionFeatureReader.AreaOf('A.pas'));
end;

{ TSuppressionPatternsTests }

procedure TSuppressionPatternsTests.Setup;
begin
  FLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.English);
end;

procedure TSuppressionPatternsTests.TearDown;
begin
  TAtlasLocale.Use(FLanguage);
end;

function AnyOption(const ARule, AOption: string): TPatternOption;
begin
  Result := Default(TPatternOption);
  Result.Exists := True;
  Result.DefaultJson := '[0, 1]';
end;

function NoOption(const ARule, AOption: string): TPatternOption;
begin
  Result := Default(TPatternOption);
  Result.Exists := AOption = 'exclude';
end;

function NewOptionOnly(const ARule, AOption: string): TPatternOption;
begin
  Result := Default(TPatternOption);
  Result.Exists := AOption = 'allowFileReadFallback';
end;

procedure AddReadFallbacks(APatterns: TSuppressionPatterns; ACount: Integer; const AReason: string;
  AFirst: Integer = 0);
var
  I: Integer;
begin
  for I := AFirst to AFirst + ACount - 1 do
  begin
    APatterns.AddSuppressions(Format('Packages/Atlas.Common/Source/File%d.pas', [I]), ReadFallback(AReason));
  end;
end;

procedure TSuppressionPatternsTests.SameCasesFormOneGroup;
var
  mPatterns: TSuppressionPatterns;
  mReport: TArray<TRulePatterns>;
begin
  mPatterns := TSuppressionPatterns.Create(10);
  try
    AddReadFallbacks(mPatterns, 12, 'liest nach Kräften');
    mReport := mPatterns.Report(NoOption);
    Assert.AreEqual(1, Integer(Length(mReport)));
    Assert.AreEqual(cCatchAll, mReport[0].Rule);
    Assert.AreEqual(12, mReport[0].Total);
    Assert.AreEqual(12, mReport[0].Suppressions);
    Assert.AreEqual(1, Integer(Length(mReport[0].Groups)));
    Assert.AreEqual(12, mReport[0].Groups[0].Count);
    Assert.AreEqual(0, mReport[0].Rest);
  finally
    mPatterns.Free;
  end;
end;

procedure TSuppressionPatternsTests.SimilarCasesJoinInASecondPass;
var
  mPatterns: TSuppressionPatterns;
  mReport: TArray<TRulePatterns>;
begin
  mPatterns := TSuppressionPatterns.Create(10);
  try
    // Zwei Begründungen mit je 6 Fällen sind zu klein, derselbe Handler zusammen nicht.
    AddReadFallbacks(mPatterns, 6, 'liest nach Kräften');
    AddReadFallbacks(mPatterns, 6, 'Datei nach Kräften geladen', 6);
    mReport := mPatterns.Report(NoOption);
    Assert.AreEqual(1, Integer(Length(mReport[0].Groups)));
    Assert.AreEqual(12, mReport[0].Groups[0].Count);
    Assert.AreEqual('shape=result|access=file-read', mReport[0].Groups[0].Key);
    Assert.IsTrue(Pos('(reason "kräften")', mReport[0].Groups[0].Title) > 0, mReport[0].Groups[0].Title);
  finally
    mPatterns.Free;
  end;
end;

procedure TSuppressionPatternsTests.DifferentCasesStayApart;
var
  mPatterns: TSuppressionPatterns;
  mReport: TArray<TRulePatterns>;
  I: Integer;
begin
  mPatterns := TSuppressionPatterns.Create(10);
  try
    AddReadFallbacks(mPatterns, 10, '');
    for I := 0 to 9 do
    begin
      mPatterns.AddSuppressions(Format('Packages/Atlas.Common/Source/Empty%d.pas', [I]), EmptyHandler);
    end;
    mReport := mPatterns.Report(NoOption);
    Assert.AreEqual(20, mReport[0].Total);
    Assert.AreEqual(2, Integer(Length(mReport[0].Groups)));
    Assert.AreEqual(10, mReport[0].Groups[0].Count);
    Assert.AreEqual(10, mReport[0].Groups[1].Count);
    Assert.AreNotEqual(mReport[0].Groups[0].Key, mReport[0].Groups[1].Key);
  finally
    mPatterns.Free;
  end;
end;

procedure TSuppressionPatternsTests.BelowTheMinimumNothingIsReported;
var
  mPatterns: TSuppressionPatterns;
begin
  mPatterns := TSuppressionPatterns.Create(10);
  try
    AddReadFallbacks(mPatterns, 9, '');
    Assert.AreEqual(0, Integer(Length(mPatterns.Report(NoOption))));
  finally
    mPatterns.Free;
  end;
end;

procedure TSuppressionPatternsTests.MinimumCanBeChanged;
var
  mPatterns: TSuppressionPatterns;
  mReport: TArray<TRulePatterns>;
begin
  mPatterns := TSuppressionPatterns.Create(3);
  try
    AddReadFallbacks(mPatterns, 3, '');
    mReport := mPatterns.Report(NoOption);
    Assert.AreEqual(1, Integer(Length(mReport)));
    Assert.AreEqual(3, mReport[0].Groups[0].Count);
    Assert.AreEqual(3, mPatterns.MinSize);
  finally
    mPatterns.Free;
  end;
  mPatterns := TSuppressionPatterns.Create(0);
  try
    Assert.AreEqual(cDefaultMinPatternSize, mPatterns.MinSize);
  finally
    mPatterns.Free;
  end;
end;

procedure TSuppressionPatternsTests.CatchAllReadingAFileIsOneGroup;
var
  mPatterns: TSuppressionPatterns;
  mGroup: TPatternGroup;
begin
  mPatterns := TSuppressionPatterns.Create(10);
  try
    AddReadFallbacks(mPatterns, 12, 'liest nach Kräften');
    mGroup := mPatterns.Report(NoOption)[0].Groups[0];
    Assert.AreEqual('handler with a default value (Result := …) when reading a file (reason "liest kräften")',
      mGroup.Title);
    Assert.AreEqual(Integer(cPatternExamples), Integer(Length(mGroup.Examples)));
    Assert.AreEqual('Packages/Atlas.Common/Source/File0.pas', mGroup.Examples[0].Path);
    Assert.AreEqual(9, mGroup.Examples[0].Line);
    Assert.AreEqual(Ord(TPatternSuggestionKind.NewOption), Ord(mGroup.Suggestion.Kind));
    Assert.AreEqual('allowFileReadFallback', mGroup.Suggestion.Option);
  finally
    mPatterns.Free;
  end;
end;

procedure TSuppressionPatternsTests.NewOptionIsOnlyApplicableWhenTheRuleHasIt;
var
  mPatterns: TSuppressionPatterns;
begin
  mPatterns := TSuppressionPatterns.Create(10);
  try
    AddReadFallbacks(mPatterns, 10, '');
    Assert.IsFalse(mPatterns.Report(NoOption)[0].Groups[0].Suggestion.Applicable);
    Assert.IsTrue(mPatterns.Report(NewOptionOnly)[0].Groups[0].Suggestion.Applicable);
  finally
    mPatterns.Free;
  end;
end;

procedure AddSetBounds(APatterns: TSuppressionPatterns; ACount: Integer);
var
  I: Integer;
begin
  for I := 0 to ACount - 1 do
  begin
    APatterns.AddSuppressions(Format('Application/Source/Forms/Form%d.pas', [I]), SetBoundsCall);
  end;
end;

procedure TSuppressionPatternsTests.NumbersGoIntoTheOptionAllowed;
var
  mPatterns: TSuppressionPatterns;
  mGroup: TPatternGroup;
begin
  mPatterns := TSuppressionPatterns.Create(10);
  try
    AddSetBounds(mPatterns, 11);
    mGroup := mPatterns.Report(AnyOption)[0].Groups[0];
    Assert.AreEqual('number 640 in the call SetBounds#2', mGroup.Title);
    Assert.AreEqual(Ord(TPatternSuggestionKind.Option), Ord(mGroup.Suggestion.Kind));
    Assert.AreEqual('allowed', mGroup.Suggestion.Option);
    Assert.AreEqual('640', string.Join(',', mGroup.Suggestion.Values));
    Assert.AreEqual('[0, 1]', mGroup.Suggestion.DefaultJson);
    Assert.IsTrue(mGroup.Suggestion.Applicable);
  finally
    mPatterns.Free;
  end;
end;

procedure TSuppressionPatternsTests.NumbersWithoutTheOptionAreReported;
var
  mPatterns: TSuppressionPatterns;
  mGroup: TPatternGroup;
begin
  mPatterns := TSuppressionPatterns.Create(10);
  try
    AddSetBounds(mPatterns, 11);
    mGroup := mPatterns.Report(NewOptionOnly)[0].Groups[0];
    Assert.AreEqual(Ord(TPatternSuggestionKind.ReportFalseAlarm), Ord(mGroup.Suggestion.Kind));
    Assert.IsFalse(mGroup.Suggestion.Applicable);
  finally
    mPatterns.Free;
  end;
end;

procedure TSuppressionPatternsTests.FolderGroupSuggestsAnExclude;
var
  mPatterns: TSuppressionPatterns;
  mGroup: TPatternGroup;
  mText: string;
  I: Integer;
begin
  mPatterns := TSuppressionPatterns.Create(10);
  try
    mText := TTestSource.Lines(['unit U;', 'interface', 'implementation', 'procedure Run;', 'begin',
      '  Work; // lsp-ignore: some-rule', 'end;', 'end.']);
    for I := 0 to 11 do
    begin
      mPatterns.AddSuppressions(Format('Tests/Unit/T%d.pas', [I]), mText);
    end;
    mGroup := mPatterns.Report(NoOption)[0].Groups[0];
    Assert.AreEqual('folder Tests/Unit', mGroup.Title);
    Assert.AreEqual(Ord(TPatternSuggestionKind.Exclude), Ord(mGroup.Suggestion.Kind));
    Assert.AreEqual('Tests/Unit/**', mGroup.Suggestion.Values[0]);
    Assert.IsTrue(mGroup.Suggestion.Applicable);
  finally
    mPatterns.Free;
  end;
end;

procedure TSuppressionPatternsTests.BaselineEntriesCountWithTheirFinding;
var
  mPatterns: TSuppressionPatterns;
  mMarks: TArray<TBaselineMark>;
  mGroup: TPatternGroup;
  I: Integer;
begin
  mPatterns := TSuppressionPatterns.Create(10);
  try
    SetLength(mMarks, 2);
    mMarks[0] := Default(TBaselineMark);
    mMarks[0].Finding.RuleId := cCatchAll;
    mMarks[0].Finding.Range := TTextRange.Create(9, 6, 9, 8);
    mMarks[0].State := TBaselineState.Unchanged;
    // Ein neuer Treffer zählt nicht: Er steht nicht in der Baseline.
    mMarks[1] := mMarks[0];
    mMarks[1].State := TBaselineState.New;
    AddReadFallbacks(mPatterns, 6, '');
    for I := 0 to 5 do
    begin
      mPatterns.AddBaselined(Format('Packages/Atlas.Common/Source/Old%d.pas', [I]), ReadFallback(''), mMarks);
    end;
    mGroup := mPatterns.Report(NoOption)[0].Groups[0];
    Assert.AreEqual(12, Integer(mGroup.Count));
    Assert.AreEqual(6, mGroup.Suppressions);
    Assert.AreEqual(6, mGroup.Baselined);
  finally
    mPatterns.Free;
  end;
end;

procedure TSuppressionPatternsTests.FileWideSuppressionsGroupByReason;
var
  mPatterns: TSuppressionPatterns;
  mGroup: TPatternGroup;
  I: Integer;
begin
  mPatterns := TSuppressionPatterns.Create(10);
  try
    for I := 0 to 11 do
    begin
      mPatterns.AddSuppressions(Format('Gen%d/Out.pas', [I]),
        TTestSource.Lines(['// lsp-ignore-file: magic-number -- generierter Code', 'unit U;', 'interface',
        'implementation', 'end.']));
    end;
    mGroup := mPatterns.Report(NoOption)[0].Groups[0];
    Assert.AreEqual('reason "generierter code"', mGroup.Title);
    Assert.AreEqual(-1, mGroup.Examples[0].Line);
  finally
    mPatterns.Free;
  end;
end;

procedure TSuppressionPatternsTests.RulesAreSortedByTheirNumberOfCases;
var
  mPatterns: TSuppressionPatterns;
  mReport: TArray<TRulePatterns>;
begin
  mPatterns := TSuppressionPatterns.Create(10);
  try
    AddReadFallbacks(mPatterns, 10, '');
    AddSetBounds(mPatterns, 14);
    mReport := mPatterns.Report(NoOption);
    Assert.AreEqual(2, Integer(Length(mReport)));
    Assert.AreEqual('magic-number', mReport[0].Rule);
    Assert.AreEqual(cCatchAll, mReport[1].Rule);
  finally
    mPatterns.Free;
  end;
end;

procedure TSuppressionPatternsTests.RestIsCounted;
var
  mPatterns: TSuppressionPatterns;
  mReport: TArray<TRulePatterns>;
  I: Integer;
begin
  mPatterns := TSuppressionPatterns.Create(10);
  try
    AddReadFallbacks(mPatterns, 10, '');
    for I := 0 to 2 do
    begin
      mPatterns.AddSuppressions(Format('Packages/Other%d/Source/E.pas', [I]), EmptyHandler);
    end;
    mReport := mPatterns.Report(NoOption);
    Assert.AreEqual(13, mReport[0].Total);
    Assert.AreEqual(3, mReport[0].Rest);
  finally
    mPatterns.Free;
  end;
end;

procedure TSuppressionPatternsTests.TextReportNamesGroupSuggestionAndExamples;
var
  mPatterns: TSuppressionPatterns;
  mText: string;
begin
  mPatterns := TSuppressionPatterns.Create(10);
  try
    AddReadFallbacks(mPatterns, 12, '');
    mText := mPatterns.Render(TFindingsFormat.Text, NoOption);
    Assert.IsTrue(Pos('Patterns in suppressions · catch-all-without-raise (12 suppressions, 0 in the baseline)',
      mText) > 0, mText);
    Assert.IsTrue(Pos('   12  handler with a default value (Result := …) when reading a file', mText) > 0, mText);
    Assert.IsTrue(Pos('Suggestion: new option "allowFileReadFallback"', mText) > 0, mText);
    Assert.IsTrue(Pos('e.g. Packages/Atlas.Common/Source/File0.pas:10', mText) > 0, mText);
    Assert.IsTrue(Pos('12 files evaluated, 1 rules with patterns', mText) > 0, mText);
  finally
    mPatterns.Free;
  end;
end;

procedure TSuppressionPatternsTests.JsonReportHasTheSameGroups;
var
  mPatterns: TSuppressionPatterns;
  mText: string;
begin
  mPatterns := TSuppressionPatterns.Create(10);
  try
    AddReadFallbacks(mPatterns, 12, '');
    mText := mPatterns.Render(TFindingsFormat.Json, NoOption);
    Assert.AreEqual(1, Pos('{"patterns":[{"rule":"catch-all-without-raise","total":12', mText), mText);
    Assert.IsTrue(Pos('"key":"shape=result|access=file-read"', mText) > 0, mText);
    Assert.IsTrue(Pos('"count":12', mText) > 0, mText);
    Assert.IsTrue(Pos('"kind":"newOption","option":"allowFileReadFallback"', mText) > 0, mText);
    Assert.IsTrue(Pos('"applicable":false', mText) > 0, mText);
    Assert.IsTrue(Pos('"default":""', mText) > 0, mText);
    Assert.IsTrue(Pos('"files":12,"minSize":10}', mText) > 0, mText);
  finally
    mPatterns.Free;
  end;
end;

procedure TSuppressionPatternsTests.GermanTextsDifferFromEnglish;
var
  mPatterns: TSuppressionPatterns;
  mEnglish, mGerman: string;
begin
  mPatterns := TSuppressionPatterns.Create(10);
  try
    AddReadFallbacks(mPatterns, 10, '');
    mEnglish := mPatterns.Render(TFindingsFormat.Text, NoOption);
    TAtlasLocale.Use(TTextLanguage.German);
    mGerman := mPatterns.Render(TFindingsFormat.Text, NoOption);
    Assert.AreNotEqual(mEnglish, mGerman);
    Assert.IsTrue(Pos('Muster in Unterdrückungen', mGerman) > 0, mGerman);
    Assert.IsTrue(Pos('Handler mit Vorgabewert (Result := …) beim Lesen einer Datei', mGerman) > 0, mGerman);
  finally
    mPatterns.Free;
  end;
end;

procedure TSuppressionFeatureTests.FirstCallOwnsOnlyItsArguments;

  function CallIn(const AStatement: string): string;
  var
    mFeatures: TSuppressionFeatures;
  begin
    mFeatures := FeaturesOf(TTestSource.Lines(['unit U;', 'interface', 'implementation', 'procedure Run;', 'begin',
      '  ' + AStatement, 'end;', 'end.']), 5);
    Result := mFeatures.Call + ' ' + mFeatures.Value;
  end;

begin
  Assert.AreEqual('Foo 5', CallIn('X := Foo(A) + 5;'));
  Assert.AreEqual('Foo ', CallIn('X := Foo(A) + Bar(B);'));
  Assert.AreEqual('Foo 7', CallIn('X := Foo(A) + Bar(B, 7);'));
  Assert.AreEqual('Foo#1 7', CallIn('X := Foo(A, Bar(7)) + Baz(8);'));
end;

procedure TSuppressionPatternsTests.NumberOutsideTheCallGroupsByNumber;
var
  mPatterns: TSuppressionPatterns;
  mText: string;
  I: Integer;
begin
  mText := TTestSource.Lines(['unit U;', 'interface', 'implementation', 'procedure Run;', 'begin',
    '  X := Foo(A) + 640; // lsp-ignore: magic-number', 'end;', 'end.']);
  mPatterns := TSuppressionPatterns.Create(10);
  try
    for I := 0 to 10 do
    begin
      mPatterns.AddSuppressions(Format('Source/Forms/Form%d.pas', [I]), mText);
    end;
    Assert.AreEqual('number 640', mPatterns.Report(AnyOption)[0].Groups[0].Title);
  finally
    mPatterns.Free;
  end;
end;

procedure TSuppressionPatternsTests.RenamedRuleIsOneRule;
var
  mPatterns: TSuppressionPatterns;
  mReport: TArray<TRulePatterns>;
  mNames: array[Boolean] of string;
  I: Integer;
begin
  mNames[False] := 'setter-recursion';
  mNames[True] := 'recursive-property-accessor';
  mPatterns := TSuppressionPatterns.Create(10);
  try
    for I := 0 to 11 do
    begin
      mPatterns.AddSuppressions(Format('Source/Forms/Form%d.pas', [I]), TTestSource.Lines(['unit U;', 'interface',
        'implementation', 'procedure Run;', 'begin', '  Work; // lsp-ignore: ' + mNames[Odd(I)], 'end;', 'end.']));
    end;
    mReport := mPatterns.Report(NoOption);
    Assert.AreEqual(1, Integer(Length(mReport)));
    Assert.AreEqual('setter-recursion', mReport[0].Rule);
    Assert.AreEqual(12, mReport[0].Total);
  finally
    mPatterns.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TSuppressionFeatureTests);
  TDUnitX.RegisterTestFixture(TSuppressionPatternsTests);

end.
