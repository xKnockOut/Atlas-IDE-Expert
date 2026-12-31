unit Rules.Internals.DocumentCheck.Tests;

// Tests der Prüfung eines Dokuments: ohne Umfeld gelten alle Regeln als an, Einstellungen zählen erst mit Umfeld.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDocumentCheckTests = class
  public
    [Test]
    procedure SettingsCountOnlyWithContext;
    [Test]
    procedure WithoutRulesNoFindingsAndNoCatalog;
  end;

implementation

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Providers.DocumentStore,
  Rules.Contract.Api,
  Rules.Contract.CheckContext,
  Rules.Internals.DocumentCheck;

/// <summary>Umfeld für A.pas ohne Regeln; unused-uses ist ausgeschaltet.</summary>
function UsesOffContext: TRuleCheckContext;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  Result := Default(TRuleCheckContext);
  Result.Settings := TConfigurationParser.Parse('{ "rules": { "unused-uses": "off" } }', mIssues);
  Result.RelativePath := 'A.pas';
  Result.FileName := 'C:\P\A.pas';
end;

{ TDocumentCheckTests }

procedure TDocumentCheckTests.SettingsCountOnlyWithContext;
var
  mCheck: IRuleDocumentCheck;
begin
  mCheck := TRuleDocumentCheck.Create(UsesOffContext, True, nil);
  Assert.IsFalse(mCheck.UnusedUsesShown);
  Assert.IsTrue(mCheck.OnlyImplementationShown);
  mCheck := TRuleDocumentCheck.Create(UsesOffContext, False, nil);
  Assert.IsTrue(mCheck.UnusedUsesShown);
end;

procedure TDocumentCheckTests.WithoutRulesNoFindingsAndNoCatalog;
var
  mStore: IDocumentStore;
  mCheck: IRuleDocumentCheck;
begin
  mStore := TDocumentStore.Create;
  mCheck := TRuleDocumentCheck.Create(UsesOffContext, True, nil);
  Assert.AreEqual(0, Integer(Length(mCheck.RuleFindings(mStore.Open('file:///C:/P/A.pas', 'objectpascal', 1,
    'unit A;'#10'interface'#10'implementation'#10'end.'), nil, nil))));
  Assert.IsNull(mCheck.Catalog);
end;

initialization
  TDUnitX.RegisterTestFixture(TDocumentCheckTests);

end.
