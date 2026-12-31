unit Atlas.IDE.SelfTest.Scenarios.Internals.Conditions.Tests;

// Tests für den Abgleich von Bedingungen mit Prüfpunkten (#3638): enthält, gleich, Eintrag, Anzahl, mindestens,
// leer, nicht leer; ein nicht bereiter Wert erfüllt nichts; Texte für Vorgabe und Wert; Namen der Vergleiche.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasScenarioConditionsTests = class
  public
    /// <summary>Ein Text zählt 0 oder 1, eine Liste ihre Einträge.</summary>
    [Test]
    procedure CountsTextAndList;
    /// <summary>Ein nicht bereiter Wert erfüllt keine Bedingung, auch „leer“ nicht.</summary>
    [Test]
    procedure NotReadyHoldsNothing;
    /// <summary>„enthält“ prüft Teiltexte, in Listen je Eintrag, mit Groß- und Kleinschreibung.</summary>
    [Test]
    procedure ContainsMatchesPartsCaseSensitive;
    /// <summary>„gleich“ vergleicht Text mit Text und Liste mit Liste in der Reihenfolge.</summary>
    [Test]
    procedure SameComparesWholeValue;
    /// <summary>„Eintrag“ braucht einen ganzen Eintrag, bei einem Text den ganzen Text.</summary>
    [Test]
    procedure HasItemNeedsWholeEntry;
    /// <summary>Anzahl, mindestens, leer und nicht leer.</summary>
    [Test]
    procedure CountComparisons;
    /// <summary>„unter“ liest den Text als ganze Zahl, bei einer Liste zählt die Anzahl.</summary>
    [Test]
    procedure BelowReadsTheNumber;
    /// <summary>„atLeast“ liest den Text als Zahl, bei einer Liste die Anzahl; die Grenze selbst gilt.</summary>
    [Test]
    procedure AtLeastReadsTheNumber;
    /// <summary>Vorgabe als Text: Text, Liste, Zahl oder leer.</summary>
    [Test]
    procedure ExpectedTextPerCompare;
    /// <summary>Der Wert im Bericht: lange Texte und Listen werden gekürzt.</summary>
    [Test]
    procedure ValueTextIsShortened;
    /// <summary>Namen der Vergleiche: Reihenfolge, Umkehrung, Unbekanntes.</summary>
    [Test]
    procedure CompareNamesRoundTrip;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Internals.Conditions,
  Atlas.IDE.SelfTest.Scenarios.TestHost;

function Condition(ACompare: TAtlasScenarioCompare; const AText: string; ANumber: Integer): TAtlasScenarioCondition;
begin
  Result := Default(TAtlasScenarioCondition);
  Result.Probe := 'completion.items';
  Result.Compare := ACompare;
  Result.Text := AText;
  Result.Number := ANumber;
end;

{ TAtlasScenarioConditionsTests }

procedure TAtlasScenarioConditionsTests.CountsTextAndList;
begin
  Assert.AreEqual(0, TAtlasScenarioConditions.CountOf(TestText('')));
  Assert.AreEqual(1, TAtlasScenarioConditions.CountOf(TestText('a')));
  Assert.AreEqual(0, TAtlasScenarioConditions.CountOf(TestList([])));
  Assert.AreEqual(3, TAtlasScenarioConditions.CountOf(TestList(['a', 'b', 'c'])));
end;

procedure TAtlasScenarioConditionsTests.NotReadyHoldsNothing;
var
  mValue: TAtlasSelfTestValue;
  mCompare: TAtlasScenarioCompare;
begin
  mValue := Default(TAtlasSelfTestValue);
  for mCompare := Low(TAtlasScenarioCompare) to High(TAtlasScenarioCompare) do
  begin
    Assert.IsFalse(TAtlasScenarioConditions.Holds(Condition(mCompare, '', 0), mValue), 'nicht bereit: ' +
      TAtlasScenarioConditions.CompareName(mCompare));
  end;
end;

procedure TAtlasScenarioConditionsTests.ContainsMatchesPartsCaseSensitive;
var
  mCondition: TAtlasScenarioCondition;
begin
  mCondition := Condition(TAtlasScenarioCompare.Contains, 'Create', 0);
  Assert.IsTrue(TAtlasScenarioConditions.Holds(mCondition, TestText('function TFoo.Create: TFoo')));
  Assert.IsFalse(TAtlasScenarioConditions.Holds(mCondition, TestText('function TFoo.create: TFoo')),
    'Groß- und Kleinschreibung zählt');
  Assert.IsTrue(TAtlasScenarioConditions.Holds(mCondition, TestList(['Free', 'CreateFmt'])));
  Assert.IsFalse(TAtlasScenarioConditions.Holds(mCondition, TestList(['Free', 'Destroy'])));
  Assert.IsFalse(TAtlasScenarioConditions.Holds(mCondition, TestList([])));
end;

procedure TAtlasScenarioConditionsTests.SameComparesWholeValue;
var
  mText, mList: TAtlasScenarioCondition;
begin
  mText := Condition(TAtlasScenarioCompare.Same, 'abc', 0);
  Assert.IsTrue(TAtlasScenarioConditions.Holds(mText, TestText('abc')));
  Assert.IsFalse(TAtlasScenarioConditions.Holds(mText, TestText('abcd')));
  Assert.IsFalse(TAtlasScenarioConditions.Holds(mText, TestList(['abc'])), 'ein Text ist nie eine Liste');
  mList := Condition(TAtlasScenarioCompare.Same, '', 0);
  mList.SameList := True;
  mList.Texts := TArray<string>.Create('a', 'b');
  Assert.IsTrue(TAtlasScenarioConditions.Holds(mList, TestList(['a', 'b'])));
  Assert.IsFalse(TAtlasScenarioConditions.Holds(mList, TestList(['b', 'a'])), 'Reihenfolge zählt');
  Assert.IsFalse(TAtlasScenarioConditions.Holds(mList, TestList(['a'])));
  Assert.IsFalse(TAtlasScenarioConditions.Holds(mList, TestText('a')));
end;

procedure TAtlasScenarioConditionsTests.HasItemNeedsWholeEntry;
var
  mCondition: TAtlasScenarioCondition;
begin
  mCondition := Condition(TAtlasScenarioCompare.HasItem, 'Free', 0);
  Assert.IsTrue(TAtlasScenarioConditions.Holds(mCondition, TestList(['Create', 'Free'])));
  Assert.IsFalse(TAtlasScenarioConditions.Holds(mCondition, TestList(['FreeAndNil'])));
  Assert.IsTrue(TAtlasScenarioConditions.Holds(mCondition, TestText('Free')));
  Assert.IsFalse(TAtlasScenarioConditions.Holds(mCondition, TestText('Free it')));
end;

procedure TAtlasScenarioConditionsTests.CountComparisons;
begin
  Assert.IsTrue(TAtlasScenarioConditions.Holds(Condition(TAtlasScenarioCompare.CountIs, '', 2),
    TestList(['a', 'b'])));
  Assert.IsFalse(TAtlasScenarioConditions.Holds(Condition(TAtlasScenarioCompare.CountIs, '', 2),
    TestList(['a'])));
  Assert.IsTrue(TAtlasScenarioConditions.Holds(Condition(TAtlasScenarioCompare.CountAtLeast, '', 2),
    TestList(['a', 'b', 'c'])));
  Assert.IsFalse(TAtlasScenarioConditions.Holds(Condition(TAtlasScenarioCompare.CountAtLeast, '', 4),
    TestList(['a', 'b', 'c'])));
  Assert.IsTrue(TAtlasScenarioConditions.Holds(Condition(TAtlasScenarioCompare.IsEmpty, '', 0), TestList([])));
  Assert.IsTrue(TAtlasScenarioConditions.Holds(Condition(TAtlasScenarioCompare.IsEmpty, '', 0), TestText('')));
  Assert.IsFalse(TAtlasScenarioConditions.Holds(Condition(TAtlasScenarioCompare.IsEmpty, '', 0), TestText('x')));
  Assert.IsTrue(TAtlasScenarioConditions.Holds(Condition(TAtlasScenarioCompare.NotEmpty, '', 0),
    TestList(['a'])));
  Assert.IsFalse(TAtlasScenarioConditions.Holds(Condition(TAtlasScenarioCompare.NotEmpty, '', 0), TestText('')));
end;

procedure TAtlasScenarioConditionsTests.BelowReadsTheNumber;
var
  mCondition: TAtlasScenarioCondition;
begin
  mCondition := Condition(TAtlasScenarioCompare.Below, '', 500);
  Assert.IsTrue(TAtlasScenarioConditions.Holds(mCondition, TestText('499')));
  Assert.IsFalse(TAtlasScenarioConditions.Holds(mCondition, TestText('500')), 'die Grenze selbst gilt nicht');
  Assert.IsFalse(TAtlasScenarioConditions.Holds(mCondition, TestText('')), 'ohne Zahl');
  Assert.IsFalse(TAtlasScenarioConditions.Holds(mCondition, TestText('fast')), 'keine Zahl');
  mCondition.Number := 2;
  Assert.IsTrue(TAtlasScenarioConditions.Holds(mCondition, TestList(['a'])));
  Assert.IsFalse(TAtlasScenarioConditions.Holds(mCondition, TestList(['a', 'b'])));
  Assert.AreEqual('2', TAtlasScenarioConditions.ExpectedText(mCondition));
end;

procedure TAtlasScenarioConditionsTests.AtLeastReadsTheNumber;
var
  mCondition: TAtlasScenarioCondition;
begin
  mCondition := Condition(TAtlasScenarioCompare.AtLeast, '', 500);
  Assert.IsTrue(TAtlasScenarioConditions.Holds(mCondition, TestText('500')), 'die Grenze selbst gilt');
  Assert.IsFalse(TAtlasScenarioConditions.Holds(mCondition, TestText('499')));
  Assert.IsFalse(TAtlasScenarioConditions.Holds(mCondition, TestText('viele')), 'keine Zahl');
  mCondition.Number := 2;
  Assert.IsTrue(TAtlasScenarioConditions.Holds(mCondition, TestList(['a', 'b'])));
  Assert.IsFalse(TAtlasScenarioConditions.Holds(mCondition, TestList(['a'])));
  Assert.AreEqual('2', TAtlasScenarioConditions.ExpectedText(mCondition));
end;

procedure TAtlasScenarioConditionsTests.ExpectedTextPerCompare;
var
  mList: TAtlasScenarioCondition;
begin
  Assert.AreEqual('Create', TAtlasScenarioConditions.ExpectedText(Condition(TAtlasScenarioCompare.Contains,
    'Create', 0)));
  Assert.AreEqual('Free', TAtlasScenarioConditions.ExpectedText(Condition(TAtlasScenarioCompare.HasItem, 'Free', 0)));
  Assert.AreEqual('abc', TAtlasScenarioConditions.ExpectedText(Condition(TAtlasScenarioCompare.Same, 'abc', 0)));
  Assert.AreEqual('3', TAtlasScenarioConditions.ExpectedText(Condition(TAtlasScenarioCompare.CountIs, '', 3)));
  Assert.AreEqual('3', TAtlasScenarioConditions.ExpectedText(Condition(TAtlasScenarioCompare.CountAtLeast, '', 3)));
  Assert.AreEqual('', TAtlasScenarioConditions.ExpectedText(Condition(TAtlasScenarioCompare.IsEmpty, '', 0)));
  Assert.AreEqual('', TAtlasScenarioConditions.ExpectedText(Condition(TAtlasScenarioCompare.NotEmpty, '', 0)));
  mList := Condition(TAtlasScenarioCompare.Same, '', 0);
  mList.SameList := True;
  mList.Texts := TArray<string>.Create('a', 'b');
  Assert.AreEqual('[a, b]', TAtlasScenarioConditions.ExpectedText(mList));
end;

procedure TAtlasScenarioConditionsTests.ValueTextIsShortened;
var
  mItems: TArray<string>;
  mIndex: Integer;
  mText: string;
begin
  Assert.AreEqual('abc', TAtlasScenarioConditions.ValueText(TestText('abc')));
  Assert.AreEqual('[a, b]', TAtlasScenarioConditions.ValueText(TestList(['a', 'b'])));
  Assert.AreEqual('[]', TAtlasScenarioConditions.ValueText(TestList([])));
  mText := TAtlasScenarioConditions.ValueText(TestText(StringOfChar(Char('x'),
    TAtlasScenarioConditions.cMaxTextShown + 50)));
  Assert.AreEqual(TAtlasScenarioConditions.cMaxTextShown + 1, Integer(Length(mText)), 'gekürzt, mit Auslassung');
  Assert.IsTrue(mText.EndsWith('…'));
  SetLength(mItems, TAtlasScenarioConditions.cMaxItemsShown + 3);
  for mIndex := 0 to High(mItems) do
  begin
    mItems[mIndex] := 'e' + IntToStr(mIndex);
  end;
  mText := TAtlasScenarioConditions.ValueText(TestList(mItems));
  Assert.IsTrue(mText.EndsWith('… (3 more)]'), mText);
  Assert.IsFalse(mText.Contains('e12'), 'der Rest steht nur als Zahl');
  Assert.IsTrue(mText.Contains('e11'));
end;

procedure TAtlasScenarioConditionsTests.CompareNamesRoundTrip;
var
  mNames: TArray<string>;
  mCompare, mBack: TAtlasScenarioCompare;
begin
  mNames := TAtlasScenarioConditions.CompareNames;
  Assert.AreEqual(Integer(Ord(High(TAtlasScenarioCompare)) + 1), Integer(Length(mNames)));
  for mCompare := Low(TAtlasScenarioCompare) to High(TAtlasScenarioCompare) do
  begin
    Assert.AreEqual(mNames[Ord(mCompare)], TAtlasScenarioConditions.CompareName(mCompare));
    Assert.IsTrue(TAtlasScenarioConditions.TryCompareOf(mNames[Ord(mCompare)], mBack));
    Assert.IsTrue(mCompare = mBack);
  end;
  Assert.IsFalse(TAtlasScenarioConditions.TryCompareOf('contain', mBack), 'Tippfehler ist unbekannt');
  Assert.IsFalse(TAtlasScenarioConditions.TryCompareOf('', mBack));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasScenarioConditionsTests);

end.
