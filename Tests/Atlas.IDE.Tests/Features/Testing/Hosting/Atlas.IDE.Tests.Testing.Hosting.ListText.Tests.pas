unit Atlas.IDE.Tests.Testing.Hosting.ListText.Tests;

// Tests der Beschreibung einer Testliste (#2167): Regeln mit „und“, Stand als
// Text, feste Liste mit Zahl der Einträge; Einwände des Dialogs. Dazu die Regeln des Dialogs ohne Steuerelemente
// (#3990): Regel hinzufügen bzw. entfernen, Auswahl der Werte, Meldung zum Einwand, Kopfzeile der Listenleiste.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestListTextTests = class
  public
    [Test]
    procedure RulesJoinedWithAnd;
    [Test]
    procedure FixedListShowsCount;
    [Test]
    procedure ProblemsOfDialog;
    [Test]
    procedure AddsCategoryAndPatternRules;
    [Test]
    procedure RuleNeedsAValue;
    [Test]
    procedure StateRuleNeedsAKnownState;
    [Test]
    procedure RemovesOnlyAnExistingRule;
    [Test]
    procedure ValuesFollowTheKind;
    [Test]
    procedure ProblemTextNamesTheList;
    [Test]
    procedure HeaderJoinsDescriptionCountAndStore;
    [Test]
    procedure TextsComeFromTheTable;
  end;

implementation

uses
  Atlas.IDE.Tests.Testing.Hosting.Texts,
  Atlas.IDE.Tests.Testing.Hosting.ListText,
  Atlas.IDE.Tests.Testing.Contract.Lists;

function Texts: TAtlasTestListTexts;
begin
  Result := Default(TAtlasTestListTexts);
  Result.Rules[TAtlasTestListRuleKind.Category, False] := 'Kategorie ist %s';
  Result.Rules[TAtlasTestListRuleKind.Category, True] := 'Kategorie ist nicht %s';
  Result.Rules[TAtlasTestListRuleKind.Pattern, False] := 'passt auf %s';
  Result.Rules[TAtlasTestListRuleKind.Pattern, True] := 'passt nicht auf %s';
  Result.Rules[TAtlasTestListRuleKind.State, False] := 'Stand ist %s';
  Result.Rules[TAtlasTestListRuleKind.State, True] := 'Stand ist nicht %s';
  Result.States[TAtlasTestListState.Failed] := 'fehlgeschlagen';
  Result.States[TAtlasTestListState.NotRun] := 'nicht gelaufen';
  Result.States[TAtlasTestListState.Stale] := 'veraltet';
  Result.AndText := ' und ';
  Result.Fixed := 'fest mit %d';
end;

{ TAtlasTestListTextTests }

procedure TAtlasTestListTextTests.RulesJoinedWithAnd;
var
  mList: TAtlasTestList;
begin
  mList := Default(TAtlasTestList);
  mList.Rules := [TAtlasTestListRule.Category('Benchmark', True), TAtlasTestListRule.Pattern('*.Slow.*', False),
    TAtlasTestListRule.OfState(TAtlasTestListState.Stale, False)];
  Assert.AreEqual('Kategorie ist nicht Benchmark und passt auf *.Slow.* und Stand ist veraltet',
    TAtlasTestListText.Describe(mList, Texts));
  Assert.AreEqual('Stand ist nicht fehlgeschlagen', TAtlasTestListText.RuleText(
    TAtlasTestListRule.OfState(TAtlasTestListState.Failed, True), Texts));
end;

procedure TAtlasTestListTextTests.FixedListShowsCount;
var
  mList: TAtlasTestList;
begin
  mList := Default(TAtlasTestList);
  mList.Tests := ['A', 'B.TFix'];
  Assert.AreEqual('fest mit 2', TAtlasTestListText.Describe(mList, Texts));
end;

procedure TAtlasTestListTextTests.ProblemsOfDialog;
var
  mList: TAtlasTestList;
begin
  mList := Default(TAtlasTestList);
  mList.Name := '  ';
  Assert.AreEqual<TAtlasTestListProblem>(TAtlasTestListProblem.NameMissing,
    TAtlasTestListText.Problem(mList, False, nil));
  mList.Name := 'Schnell ';
  Assert.AreEqual<TAtlasTestListProblem>(TAtlasTestListProblem.NameTaken,
    TAtlasTestListText.Problem(mList, False, ['Langsam', 'SCHNELL']));
  Assert.AreEqual<TAtlasTestListProblem>(TAtlasTestListProblem.NoRule,
    TAtlasTestListText.Problem(mList, True, ['Langsam']));
  Assert.AreEqual<TAtlasTestListProblem>(TAtlasTestListProblem.None,
    TAtlasTestListText.Problem(mList, False, ['Langsam']));
  mList.Rules := [TAtlasTestListRule.Category('Schnell', False)];
  Assert.AreEqual<TAtlasTestListProblem>(TAtlasTestListProblem.None, TAtlasTestListText.Problem(mList, True, nil));
end;

procedure TAtlasTestListTextTests.AddsCategoryAndPatternRules;
var
  mList: TAtlasTestList;
begin
  mList := Default(TAtlasTestList);
  Assert.IsTrue(TAtlasTestListText.AddRule(mList, TAtlasTestListRuleKind.Category, ' Benchmark ', True, Texts));
  Assert.IsTrue(TAtlasTestListText.AddRule(mList, TAtlasTestListRuleKind.Pattern, '*.Slow.*', False, Texts));
  Assert.AreEqual(2, Integer(Length(mList.Rules)));
  Assert.AreEqual('Kategorie ist nicht Benchmark und passt auf *.Slow.*', TAtlasTestListText.Describe(mList, Texts),
    'Wert ohne Leerzeichen, Reihenfolge bleibt');
end;

procedure TAtlasTestListTextTests.RuleNeedsAValue;
var
  mList: TAtlasTestList;
begin
  mList := Default(TAtlasTestList);
  Assert.IsFalse(TAtlasTestListText.AddRule(mList, TAtlasTestListRuleKind.Category, '  ', False, Texts));
  Assert.IsFalse(TAtlasTestListText.AddRule(mList, TAtlasTestListRuleKind.Pattern, '', True, Texts));
  Assert.AreEqual(0, Integer(Length(mList.Rules)), 'keine leere Regel');
end;

procedure TAtlasTestListTextTests.StateRuleNeedsAKnownState;
var
  mList: TAtlasTestList;
begin
  mList := Default(TAtlasTestList);
  Assert.IsFalse(TAtlasTestListText.AddRule(mList, TAtlasTestListRuleKind.State, 'kaputt', False, Texts));
  Assert.IsFalse(TAtlasTestListText.AddRule(mList, TAtlasTestListRuleKind.State, '', False, Texts));
  Assert.AreEqual(0, Integer(Length(mList.Rules)));
  // Wie die Auswahlliste: ohne Groß-/Kleinschreibung.
  Assert.IsTrue(TAtlasTestListText.AddRule(mList, TAtlasTestListRuleKind.State, ' VERALTET', True, Texts));
  Assert.AreEqual(1, Integer(Length(mList.Rules)));
  Assert.AreEqual<TAtlasTestListRuleKind>(TAtlasTestListRuleKind.State, mList.Rules[0].Kind);
  Assert.AreEqual<TAtlasTestListState>(TAtlasTestListState.Stale, mList.Rules[0].State);
  Assert.IsTrue(mList.Rules[0].Exclude);
  Assert.IsTrue(TAtlasTestListText.AddRule(mList, TAtlasTestListRuleKind.State, 'fehlgeschlagen', False, Texts));
  Assert.AreEqual<TAtlasTestListState>(TAtlasTestListState.Failed, mList.Rules[1].State, 'erster Stand');
end;

procedure TAtlasTestListTextTests.RemovesOnlyAnExistingRule;
var
  mList: TAtlasTestList;
begin
  mList := Default(TAtlasTestList);
  mList.Rules := [TAtlasTestListRule.Category('A', False), TAtlasTestListRule.Category('B', False)];
  Assert.IsFalse(TAtlasTestListText.RemoveRule(mList, -1), 'keine Zeile gewählt');
  Assert.IsFalse(TAtlasTestListText.RemoveRule(mList, 2), 'hinter der Liste');
  Assert.AreEqual(2, Integer(Length(mList.Rules)));
  Assert.IsTrue(TAtlasTestListText.RemoveRule(mList, 1), 'letzte Regel');
  Assert.AreEqual(1, Integer(Length(mList.Rules)));
  Assert.AreEqual('A', mList.Rules[0].Value);
  Assert.IsTrue(TAtlasTestListText.RemoveRule(mList, 0));
  Assert.AreEqual(0, Integer(Length(mList.Rules)));
end;

procedure TAtlasTestListTextTests.ValuesFollowTheKind;
var
  mValues: TArray<string>;
begin
  mValues := TAtlasTestListText.Values(TAtlasTestListRuleKind.State, Texts, ['Slow']);
  Assert.AreEqual(3, Integer(Length(mValues)));
  Assert.AreEqual('fehlgeschlagen', mValues[0]);
  Assert.AreEqual('veraltet', mValues[2]);
  mValues := TAtlasTestListText.Values(TAtlasTestListRuleKind.Category, Texts, ['Slow', 'Benchmark']);
  Assert.AreEqual(2, Integer(Length(mValues)));
  Assert.AreEqual('Benchmark', mValues[1]);
  Assert.AreEqual(0, Integer(Length(TAtlasTestListText.Values(TAtlasTestListRuleKind.Pattern, Texts, ['Slow']))),
    'Muster frei eingeben');
end;

procedure TAtlasTestListTextTests.ProblemTextNamesTheList;
begin
  Assert.AreEqual('', TAtlasTestListText.ProblemText(TAtlasTestListProblem.None, 'Schnell'));
  Assert.AreEqual(TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.ListDialogNameTaken, ['Schnell']),
    TAtlasTestListText.ProblemText(TAtlasTestListProblem.NameTaken, 'Schnell'));
  Assert.AreEqual(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListDialogNameMissing),
    TAtlasTestListText.ProblemText(TAtlasTestListProblem.NameMissing, ''));
  Assert.AreEqual(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListDialogNoRule),
    TAtlasTestListText.ProblemText(TAtlasTestListProblem.NoRule, 'Schnell'));
end;

procedure TAtlasTestListTextTests.HeaderJoinsDescriptionCountAndStore;
var
  mList: TAtlasTestList;
begin
  mList := Default(TAtlasTestList);
  mList.Tests := ['A', 'B'];
  Assert.AreEqual(TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.ListsFixed, [2]) + ' · ' +
    TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.ListsCount, [3, 10]) + ' · ' +
    TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListsStoreProject),
    TAtlasTestListText.Header(mList, 3, 10));
  mList.Store := TAtlasTestListStore.Personal;
  Assert.EndsWith(' · ' + TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListsStorePersonal),
    TAtlasTestListText.Header(mList, 3, 10));
end;

procedure TAtlasTestListTextTests.TextsComeFromTheTable;
var
  mTexts: TAtlasTestListTexts;
begin
  mTexts := TAtlasTestListText.Texts;
  Assert.AreEqual(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListsCategoryIsNot),
    mTexts.Rules[TAtlasTestListRuleKind.Category, True]);
  Assert.AreEqual(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListsUnitMatches),
    mTexts.Rules[TAtlasTestListRuleKind.Pattern, False]);
  Assert.AreEqual(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListsStateIsNot),
    mTexts.Rules[TAtlasTestListRuleKind.State, True]);
  Assert.AreEqual(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListsStateNotRun),
    mTexts.States[TAtlasTestListState.NotRun]);
  Assert.AreEqual(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ListsAnd), mTexts.AndText);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestListTextTests);

end.
