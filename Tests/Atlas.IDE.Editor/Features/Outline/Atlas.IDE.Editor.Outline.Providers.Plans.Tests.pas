unit Atlas.IDE.Editor.Outline.Providers.Plans.Tests;

// Rechnungen der Gliederung aus dem Provider: vollständig und einsatzbereit.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasOutlinePlanProviderTests = class
  public
    /// <summary>Das Fenster prüft nicht auf fehlende Rechnungen: Jede ist gesetzt.</summary>
    [Test]
    procedure WindowHasEveryPlan;
    [Test]
    procedure StructureBuildsATree;
    /// <summary>Dienst und Fenster teilen sich dieselbe Rechnung.</summary>
    [Test]
    procedure PlansStayTheSame;
  end;

implementation

uses
  Atlas.IDE.Editor.Outline.Contract.Plans,
  Atlas.IDE.Editor.Outline.Contract.Structure,
  Atlas.IDE.Editor.Outline.Providers.Plans,
  Atlas.Plugin.Outline.TestSupport;

{ TAtlasOutlinePlanProviderTests }

procedure TAtlasOutlinePlanProviderTests.WindowHasEveryPlan;
var
  mPlans: IAtlasOutlinePlans;
begin
  mPlans := TAtlasOutlinePlanProvider.Create;
  Assert.IsTrue(mPlans.Bodies.ForMember(nil, -1).IsEmpty);
  Assert.AreEqual(0, Integer(Length(mPlans.Calls.FromJson(''))));
  Assert.AreEqual(0, Integer(Length(mPlans.Changes.Build(nil, nil).Marks)));
  Assert.AreEqual(0, Integer(Length(mPlans.Inheritance.TypesOf(nil))));
  Assert.AreEqual(-1, mPlans.Members.OwnerOf(nil, 0));
end;

procedure TAtlasOutlinePlanProviderTests.StructureBuildsATree;
var
  mPlans: IAtlasOutlinePlans;
  mInput: TAtlasStructureInput;
begin
  mPlans := TAtlasOutlinePlanProvider.Create;
  mInput := Default(TAtlasStructureInput);
  mInput.Nodes := TOutlineTest.NodesOf('unit U;'#10'interface'#10'procedure Eins;'#10'implementation'#10'end.');
  Assert.AreEqual(1, Integer(Length(mPlans.Structure.Build(mInput).Roots)));
end;

procedure TAtlasOutlinePlanProviderTests.PlansStayTheSame;
var
  mPlans: IAtlasOutlinePlans;
begin
  mPlans := TAtlasOutlinePlanProvider.Create;
  Assert.IsTrue(mPlans.Members = mPlans.Members);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOutlinePlanProviderTests);

end.
