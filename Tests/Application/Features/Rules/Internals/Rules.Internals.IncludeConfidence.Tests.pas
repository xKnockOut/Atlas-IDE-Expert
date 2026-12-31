unit Rules.Internals.IncludeConfidence.Tests;

// Tests der Konfidenz bei Include-Dateien.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TIncludeConfidenceTests = class
  public
    [Test]
    procedure IncludeLowersConfidence;
  end;

implementation

uses
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Severity.Contract,
  Rules.Internals.IncludeConfidence;

{ TIncludeConfidenceTests }

procedure TIncludeConfidenceTests.IncludeLowersConfidence;
begin
  Assert.AreEqual<TRuleConfidence>(TRuleConfidence.High, IncludeConfidence(TPascalLexer.Tokenize('unit U; {$R *.res}')));
  Assert.AreEqual<TRuleConfidence>(TRuleConfidence.Medium, IncludeConfidence(TPascalLexer.Tokenize('{$I Defs.inc}')));
  Assert.AreEqual<TRuleConfidence>(TRuleConfidence.Medium, IncludeConfidence(TPascalLexer.Tokenize('{$include a.inc}')));
end;

initialization
  TDUnitX.RegisterTestFixture(TIncludeConfidenceTests);

end.
