/// <summary>Regeln der Code-Aktionen über ihren Vertrag.</summary>
unit Atlas.IDE.Editor.CodeActions.Providers.Rules.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Der Provider reicht jede Regel weiter.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasCodeActionRulesTests = class
  public
    /// <summary>Reihenfolge, Suche, uses-Kennung und Client-Befehl.</summary>
    [Test]
    procedure PassesEveryRule;
  end;

implementation

uses
  Atlas.Plugin.Lsp.Contract.CodeActions,
  Atlas.IDE.Editor.CodeActions.Contract,
  Atlas.IDE.Editor.CodeActions.Providers.Rules;

{ TAtlasCodeActionRulesTests }

procedure TAtlasCodeActionRulesTests.PassesEveryRule;
var
  mRules: IAtlasCodeActionRules;
  mActions: TArray<TLspCodeAction>;
  mFound: TLspCodeAction;
begin
  mRules := TAtlasCodeActionRules.New;
  SetLength(mActions, 2);
  mActions[0].Title := 'zweite';
  mActions[1].Title := 'erste';
  mActions[1].Preferred := True;
  mActions[1].Tag := 'uses.remove';
  Assert.AreEqual('erste', mRules.Ordered(mActions)[0].Title);
  Assert.IsTrue(mRules.FindTagged(mActions, 'uses.remove', mFound));
  Assert.IsTrue(mRules.IsUsesTag(mFound.Tag));
  Assert.IsTrue(mRules.ClientCommand('atlas.splitUnit', '[]').Kind = TAtlasClientCommandKind.SplitUnit);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCodeActionRulesTests);

end.
