unit Rules.Internals.DocumentActions.Tests;

// Tests der Code-Aktionen eines Dokuments ohne Regeln: keine Treffer, keine Sammelkorrektur, Syntaxfehler bleiben.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDocumentActionsTests = class
  public
    [Test]
    procedure WithoutRulesOnlySyntaxFindings;
    [Test]
    procedure WithoutFindingsNoFixAll;
  end;

implementation

uses
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Providers.DocumentStore,
  Rules.Contract.Api,
  Rules.Contract.CheckContext,
  Rules.Internals.DocumentActions;

/// <summary>Aktionen für A.pas ohne Regeln, mit Vorgaben.</summary>
function PlainActions: IRuleDocumentActions;
var
  mContext: TRuleCheckContext;
begin
  mContext := Default(TRuleCheckContext);
  mContext.Settings := TServerSettings.Default;
  mContext.RelativePath := 'A.pas';
  mContext.FileName := 'C:\P\A.pas';
  Result := TRuleDocumentActions.Create(mContext, nil);
end;

{ TDocumentActionsTests }

procedure TDocumentActionsTests.WithoutRulesOnlySyntaxFindings;
var
  mStore: IDocumentStore;
  mDocument: ITextDocument;
  mActions: IRuleDocumentActions;
begin
  mStore := TDocumentStore.Create;
  mDocument := mStore.Open('file:///C:/P/A.pas', 'objectpascal', 1, 'unit A;'#10'interface'#10'implementation'#10 +
    'procedure X;'#10'begin'#10'  if True'#10'  X;'#10'end;'#10'end.');
  mActions := PlainActions;
  Assert.AreEqual(1, Integer(Length(mActions.SyntaxFindings(mDocument))));
  Assert.AreEqual(0, Integer(Length(mActions.SharedRuleFindings(mDocument))));
  Assert.IsNull(mActions.Index);
end;

procedure TDocumentActionsTests.WithoutFindingsNoFixAll;
var
  mAction: TCodeAction;
begin
  Assert.IsFalse(PlainActions.FixAll(nil, mAction));
end;

initialization
  TDUnitX.RegisterTestFixture(TDocumentActionsTests);

end.
