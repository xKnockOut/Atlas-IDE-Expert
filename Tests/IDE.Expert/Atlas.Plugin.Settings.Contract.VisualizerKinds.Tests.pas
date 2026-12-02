unit Atlas.Plugin.Settings.Contract.VisualizerKinds.Tests;

// Tests für die Werttypen der Visualisierer (#835, #3093): Die alten Namen in Atlas.Plugin.Settings.VisualizerKinds
// sind dieselben Typen wie im Contract.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasVisualizerKindsContractTests = class
  public
    [Test]
    procedure AliasesAreTheSameTypes;
  end;

implementation

uses
  Atlas.Plugin.Settings.Contract.VisualizerKinds,
  Atlas.Plugin.Settings.VisualizerKinds;

procedure TAtlasVisualizerKindsContractTests.AliasesAreTheSameTypes;
var
  mKinds: Atlas.Plugin.Settings.VisualizerKinds.TAtlasVisualizerKinds;
  mEvaluation: Atlas.Plugin.Settings.Contract.VisualizerKinds.TAtlasVisualizerEvaluation;
begin
  mKinds := [Atlas.Plugin.Settings.Contract.VisualizerKinds.TAtlasVisualizerKind.Json];
  Assert.IsTrue(TAtlasVisualizerKind.Json in mKinds);
  mEvaluation := Atlas.Plugin.Settings.VisualizerKinds.TAtlasVisualizerEvaluation.Calls;
  Assert.AreEqual('calls', TAtlasVisualizerSettings.cEvaluationNames[mEvaluation]);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVisualizerKindsContractTests);

end.
