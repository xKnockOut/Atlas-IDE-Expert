unit Atlas.Common.Severity.Names.Tests;

// Tests der Kennungen von Schweregrad und Konfidenz.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSeverityNamesTests = class
  public
    /// <summary>Off und Default erscheinen wie Hint.</summary>
    [Test]
    procedure SeverityKeys;
    /// <summary>Jede Stufe hat ihre eigene Kennung.</summary>
    [Test]
    procedure ConfidenceKeys;
  end;

implementation

uses
  Atlas.Common.Severity.Contract,
  Atlas.Common.Severity.Names;

{ TSeverityNamesTests }

procedure TSeverityNamesTests.SeverityKeys;
begin
  Assert.AreEqual('error', SeverityName(TRuleSeverity.Error));
  Assert.AreEqual('warning', SeverityName(TRuleSeverity.Warning));
  Assert.AreEqual('info', SeverityName(TRuleSeverity.Information));
  Assert.AreEqual('hint', SeverityName(TRuleSeverity.Hint));
  Assert.AreEqual('hint', SeverityName(TRuleSeverity.Off));
end;

procedure TSeverityNamesTests.ConfidenceKeys;
begin
  Assert.AreEqual('high', ConfidenceName(TRuleConfidence.High));
  Assert.AreEqual('medium', ConfidenceName(TRuleConfidence.Medium));
  Assert.AreEqual('low', ConfidenceName(TRuleConfidence.Low));
end;

initialization
  TDUnitX.RegisterTestFixture(TSeverityNamesTests);

end.
