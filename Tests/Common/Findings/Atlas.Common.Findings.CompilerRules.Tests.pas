unit Atlas.Common.Findings.CompilerRules.Tests;

// Prüfregeln zu einer Compilermeldung aus dem Regelkatalog (compilerCodes).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFindingCompilerRulesTests = class
  public
    /// <summary>RulesOf nennt die Regeln, deren Katalogeintrag die Meldung führt, ohne auf Groß-/Kleinschreibung zu
    /// achten; ohne Katalog nil.</summary>
    [Test]
    procedure RulesOfFindsRulesByCompilerCode;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Compiler.Explain,
  Atlas.Common.Findings.CompilerRules,
  Atlas.Common.Findings.Contract;

/// <summary>Zwei Regeln, eine davon zu E2003.</summary>
function TwoRules(const ALanguage: string): TArray<TFindingRuleInfo>;
begin
  Result := nil;
  SetLength(Result, 2);
  Result[0].Id := 'unresolved-identifier';
  Result[0].CompilerCodes := TArray<string>.Create('E2003');
  Result[1].Id := 'unused-unit';
end;

{ TFindingCompilerRulesTests }

procedure TFindingCompilerRulesTests.RulesOfFindsRulesByCompilerCode;
var
  mRules: TCompilerExplainRules;
begin
  mRules := TFindingCompilerRules.RulesOf(TwoRules);
  Assert.AreEqual('unresolved-identifier', string.Join(',', mRules('e2003')));
  Assert.AreEqual(0, Integer(Length(mRules('E9999'))));
  Assert.IsFalse(Assigned(TFindingCompilerRules.RulesOf(nil)), 'ohne Katalog');
end;

initialization
  TDUnitX.RegisterTestFixture(TFindingCompilerRulesTests);

end.
