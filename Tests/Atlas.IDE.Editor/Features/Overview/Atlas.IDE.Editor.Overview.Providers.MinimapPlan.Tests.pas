unit Atlas.IDE.Editor.Overview.Providers.MinimapPlan.Tests;

// Provider der Minimap-Rechnung: reicht jede Frage an die Rechnung weiter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasMinimapPlanProviderTests = class
  public
    [Test]
    procedure AnswersEveryQuestion;
  end;

implementation

uses
  Atlas.Plugin.Outline.Contract,
  Atlas.Plugin.Outline.TestSupport,
  Atlas.IDE.Editor.Overview.Contract.MinimapPlan,
  Atlas.IDE.Editor.Overview.Providers.MinimapPlan;

procedure TAtlasMinimapPlanProviderTests.AnswersEveryQuestion;
var
  mPlan: IAtlasMinimapPlan;
  mNodes: TAtlasOutlineNodes;
  mFirst, mLast: Integer;
begin
  mPlan := TAtlasMinimapPlanProvider.Create;
  mNodes := TOutlineTest.NodesOf('unit U;'#10'interface'#10'implementation'#10'procedure Eins;'#10'begin'#10'end;'#10 +
    'end.');
  Assert.AreEqual(4, mPlan.Runs([#9'abcdef'], 8, 4)[0][0].Start, 'Tabulator');
  Assert.AreEqual(8, mPlan.Runs([#9'abcdef'], 8, 4)[0][0].Stop, 'höchste Spalte');
  Assert.AreEqual('Eins', mPlan.Headings(mNodes)[0].Text);
  Assert.IsTrue(mPlan.MethodAt(mNodes, 4, mFirst, mLast));
  Assert.AreEqual(3, mFirst);
  Assert.AreEqual(5, mLast);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMinimapPlanProviderTests);

end.
