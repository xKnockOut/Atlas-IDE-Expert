unit Atlas.IDE.Designer.Forms.Composition.Tests;

// Komposition der Designer-Logik: Jede Gruppe ist gefüllt, und jeder Aufruf liefert eigene Objekte.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasDesignerCompositionTests = class
  public
    [Test]
    procedure FillsEveryGroup;
    [Test]
    procedure EachCallIsNew;
  end;

implementation

uses
  Atlas.IDE.Designer.Forms.Composition,
  Atlas.IDE.Designer.Forms.Hosting.Logic;

{ TAtlasDesignerCompositionTests }

procedure TAtlasDesignerCompositionTests.FillsEveryGroup;
var
  mGroups: TAtlasDesignerLogicGroups;
begin
  mGroups := NewDesignerLogic;
  Assert.IsTrue(mGroups.Layout.DefaultSizes <> nil, 'Anordnung');
  Assert.IsTrue(mGroups.Tool.Magnifier <> nil, 'Werkzeuge');
  Assert.IsTrue(mGroups.Model.DesignerNames <> nil, 'Modell');
  Assert.IsTrue(mGroups.State.StoredButtons <> nil, 'Zustände');
end;

procedure TAtlasDesignerCompositionTests.EachCallIsNew;
var
  mFirst, mSecond: TAtlasDesignerLogicGroups;
begin
  mFirst := NewDesignerLogic;
  mSecond := NewDesignerLogic;
  Assert.IsFalse(mFirst.Model.DesignerNames = mSecond.Model.DesignerNames);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDesignerCompositionTests);

end.
