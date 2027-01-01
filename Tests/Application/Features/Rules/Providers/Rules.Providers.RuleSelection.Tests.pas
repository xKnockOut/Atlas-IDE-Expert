unit Rules.Providers.RuleSelection.Tests;

// Tests für die Auswahl der eingebauten Regeln und ihre Eigenschaften.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRuleSelectionTests = class
  public
    /// <summary>Jeder Aufruf liefert neue Instanzen: Regeln dürfen Zustand halten.</summary>
    [Test]
    procedure BuiltinGivesNewInstances;
    /// <summary>Nur die Gruppe „Compiler vorab“ bleibt, auch bei leerer Auswahl.</summary>
    [Test]
    procedure CompilerRulesKeepOnlyTheirGroup;
    /// <summary>Reichweite aus der Einstufung der Regel.</summary>
    [Test]
    procedure ReachPerRule;
    /// <summary>Regeln, die ohne Index schweigen, sind dabei.</summary>
    [Test]
    procedure IndexDependentRulesAreListed;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Index.Contract,
  Rules.Contract,
  Rules.Contract.Checks,
  Rules.Providers.RuleSelection;

/// <summary>Regel mit der Kennung AId aus ARules; nil ohne.</summary>
function RuleWithId(const ARules: TArray<IRule>; const AId: string): IRule;
var
  mRule: IRule;
begin
  Result := nil;
  for mRule in ARules do
  begin
    if SameText(mRule.Descriptor.Id, AId) then
    begin
      Result := mRule;
    end;
  end;
end;

{ TRuleSelectionTests }

procedure TRuleSelectionTests.BuiltinGivesNewInstances;
var
  mSelection: IRuleSelection;
  mFirst, mSecond: IRule;
begin
  mSelection := TRuleSelection.Create;
  mFirst := RuleWithId(mSelection.Builtin, 'magic-number');
  mSecond := RuleWithId(mSelection.Builtin, 'magic-number');
  Assert.IsTrue(mFirst <> nil);
  Assert.IsTrue(mFirst <> mSecond, 'neue Instanz je Aufruf');
end;

procedure TRuleSelectionTests.CompilerRulesKeepOnlyTheirGroup;
var
  mSelection: IRuleSelection;
  mCompiler: TArray<IRule>;
begin
  mSelection := TRuleSelection.Create;
  mCompiler := mSelection.CompilerRules(mSelection.Builtin);
  Assert.IsTrue(RuleWithId(mCompiler, 'argument-count-mismatch') <> nil);
  Assert.IsTrue(RuleWithId(mCompiler, 'magic-number') = nil);
  Assert.AreEqual(0, Integer(Length(mSelection.CompilerRules(nil))));
end;

procedure TRuleSelectionTests.ReachPerRule;
var
  mSelection: IRuleSelection;
begin
  mSelection := TRuleSelection.Create;
  Assert.IsTrue(mSelection.ReachOf('unused-public-member') = TRuleReach.Bodies);
  Assert.IsTrue(mSelection.ReachOf('deprecated-symbol') = TRuleReach.Declarations);
  Assert.IsTrue(mSelection.ReachOf('empty-except') = TRuleReach.Hull);
end;

procedure TRuleSelectionTests.IndexDependentRulesAreListed;
var
  mSelection: IRuleSelection;
  mItem: TIndexDependentRule;
  mFound: Boolean;
begin
  mSelection := TRuleSelection.Create;
  mFound := False;
  for mItem in mSelection.IndexDependent do
  begin
    mFound := mFound or SameText(mItem.Id, 'unresolved-identifier');
    Assert.AreNotEqual('empty-except', mItem.Id);
  end;
  Assert.IsTrue(mFound, 'unresolved-identifier');
end;

initialization
  TDUnitX.RegisterTestFixture(TRuleSelectionTests);

end.
