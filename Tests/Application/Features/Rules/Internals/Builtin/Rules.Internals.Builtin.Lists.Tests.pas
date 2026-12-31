unit Rules.Internals.Builtin.Lists.Tests;

// Tests der Anmeldung der Listenregeln (#3385 bis #3389): RegisterListRules meldet genau die Regeln für Listen und
// Indizes an, jede einmal.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TListRulesRegistrationTests = class
  public
    [Test]
    procedure RegistersTheListRulesOnce;
  end;

implementation

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Registry,
  Rules.Internals.Builtin.Lists;

{ TListRulesRegistrationTests }

procedure TListRulesRegistrationTests.RegistersTheListRulesOnce;
var
  mRegistry: TRuleRegistry;
  mRule: IRule;
  mIds: TArray<string>;
begin
  mIds := nil;
  mRegistry := TRuleRegistry.Create;
  try
    RegisterListRules(mRegistry);
    for mRule in mRegistry.Rules do
    begin
      mIds := mIds + [mRule.Descriptor.Id];
    end;
  finally
    mRegistry.Free;
  end;
  Assert.AreEqual('index-beyond-known-count,index-equals-count,access-after-negative-check,indexof-result-unchecked,sorted-list-modify', string.Join(',', mIds));
  mIds := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TListRulesRegistrationTests);

end.
