unit Atlas.Common.Configuration.RuleAliases.Tests;

// Tests der umbenannten Regelkennungen (#910).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TConfigurationRuleAliasesTests = class
  public
    /// <summary>Jede frühere Kennung führt zur heutigen, ohne Groß-/Kleinschreibung.</summary>
    [Test]
    procedure EveryFormerIdHasCurrent;
    /// <summary>Nicht umbenannte und heutige Kennungen bleiben.</summary>
    [Test]
    procedure OtherIdsStay;
  end;

implementation

uses
  Atlas.Common.Configuration.RuleAliases;

{ TConfigurationRuleAliasesTests }

procedure TConfigurationRuleAliasesTests.EveryFormerIdHasCurrent;
var
  mIndex: Integer;
begin
  for mIndex := Low(TRuleIdAliases.cFormerIds) to High(TRuleIdAliases.cFormerIds) do
  begin
    Assert.AreEqual(TRuleIdAliases.cCurrentIds[mIndex], TRuleIdAliases.Current(TRuleIdAliases.cFormerIds[mIndex]));
  end;
  Assert.AreEqual('field-not-freed', TRuleIdAliases.Current('OWNED-field-not-freed'));
end;

procedure TConfigurationRuleAliasesTests.OtherIdsStay;
begin
  Assert.AreEqual('setter-recursion', TRuleIdAliases.Current('setter-recursion'));
  Assert.AreEqual('unused-uses', TRuleIdAliases.Current('unused-uses'));
end;

initialization
  TDUnitX.RegisterTestFixture(TConfigurationRuleAliasesTests);

end.
