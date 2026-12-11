unit Atlas.IDE.Editor.Hover.Providers.Rules.Tests;

// Die Entscheidungen des Hover-Tooltips über den Vertrag (IAtlasHoverRules): Der Provider reicht an Plan, Tasten,
// Verlauf und Help Insight weiter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasHoverRulesTests = class
  public
    [Test]
    procedure FindsWordAndKeyUnderMouse;
    [Test]
    procedure ExampleIdFallsBackToRule;
    [Test]
    procedure NewHistoryStartsEmptyAndRemembers;
    [Test]
    procedure KnowsHelpInsightWindow;
  end;

implementation

uses
  Atlas.IDE.Editor.Hover.Contract,
  Atlas.IDE.Editor.Hover.Contract.Rules,
  Atlas.IDE.Editor.Hover.Providers.Rules;

function Rules: IAtlasHoverRules;
begin
  Result := TAtlasHoverRules.Create;
end;

{ TAtlasHoverRulesTests }

procedure TAtlasHoverRulesTests.FindsWordAndKeyUnderMouse;
var
  mRules: IAtlasHoverRules;
  mStart: Integer;
  mStop: Integer;
begin
  mRules := Rules;
  Assert.IsTrue(mRules.WordAt('  Form1.Caption := X;', 10, mStart, mStop));
  Assert.AreEqual(8, mStart);
  Assert.AreEqual(15, mStop);
  Assert.AreEqual('a.pas|3|7', mRules.WordKey('a.pas', 3, 7));
  Assert.AreEqual('a.pas|3|p7', mRules.ProblemKey('a.pas', 3, 7));
end;

procedure TAtlasHoverRulesTests.ExampleIdFallsBackToRule;
var
  mRules: IAtlasHoverRules;
begin
  mRules := Rules;
  Assert.AreEqual('empty-except', mRules.ExampleId('empty-except', ''), 'ohne Katalogeintrag die Regel');
  Assert.AreEqual('W1035', mRules.ExampleId('empty-except', 'W1035'));
end;

procedure TAtlasHoverRulesTests.NewHistoryStartsEmptyAndRemembers;
var
  mHistory: IAtlasHoverHistory;
  mData: TAtlasHoverData;
begin
  mHistory := Rules.NewHistory;
  Assert.AreEqual(0, Integer(mHistory.Count));
  Assert.IsFalse(mHistory.CanGoBack);
  mData := Default(TAtlasHoverData);
  mData.Declaration := 'procedure Foo;';
  mHistory.Start(mData);
  Assert.AreEqual(1, Integer(mHistory.Count));
  mHistory.Pinned := True;
  Assert.IsTrue(mHistory.Pinned);
  mHistory.Clear;
  Assert.AreEqual(0, Integer(mHistory.Count));
end;

procedure TAtlasHoverRulesTests.KnowsHelpInsightWindow;
var
  mRules: IAtlasHoverRules;
begin
  mRules := Rules;
  Assert.AreEqual('THelpInsightWindowImpl', mRules.HelpInsightClass);
  Assert.IsTrue(mRules.IsHelpInsightWindow(mRules.HelpInsightClass));
  Assert.IsTrue(mRules.HidesHelpInsight(mRules.HelpInsightClass, True, True));
  Assert.IsFalse(mRules.HidesHelpInsight(mRules.HelpInsightClass, False, True));
  Assert.AreEqual('B.pas', mRules.HelpInsightFile('B.pas', 'A.pas'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasHoverRulesTests);

end.
