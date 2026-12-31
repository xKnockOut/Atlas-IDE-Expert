unit Atlas.IDE.Designer.Forms.Providers.ModelLogic.Tests;

// Tests für die Logik der Gruppe Model hinter den Contract-Schnittstellen (TAtlasDesignerModelLogics, #3093): Jeder
// Bereich ist belegt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasDesignerModelLogicsTests = class
  public
    [Test]
    procedure NewFillsEveryArea;
  end;

implementation

uses
  Atlas.IDE.Designer.Forms.Contract.ModelLogic,
  Atlas.IDE.Designer.Forms.Providers.ModelLogic;

procedure TAtlasDesignerModelLogicsTests.NewFillsEveryArea;
var
  mLogic: TAtlasDesignerModelLogic;
begin
  mLogic := (TAtlasDesignerModelLogics.Create as IAtlasDesignerModelLogics).New;
  Assert.IsTrue(mLogic.DataBindings <> nil, 'DataBindings');
  Assert.IsTrue(mLogic.DesignerLink <> nil, 'DesignerLink');
  Assert.IsTrue(mLogic.DesignerNames <> nil, 'DesignerNames');
  Assert.IsTrue(mLogic.NameSuggest <> nil, 'NameSuggest');
  Assert.IsTrue(mLogic.DesignerSearch <> nil, 'DesignerSearch');
  Assert.IsTrue(mLogic.DesignerUsages <> nil, 'DesignerUsages');
  Assert.IsTrue(mLogic.EventMap <> nil, 'EventMap');
  Assert.IsTrue(mLogic.ExtractFrame <> nil, 'ExtractFrame');
  Assert.IsTrue(mLogic.FontsColors <> nil, 'FontsColors');
  Assert.IsTrue(mLogic.FormModel <> nil, 'FormModel');
  Assert.IsTrue(mLogic.FormTexts <> nil, 'FormTexts');
  Assert.IsTrue(mLogic.PropertySearch <> nil, 'PropertySearch');
  Assert.IsTrue(mLogic.Similar <> nil, 'Similar');
  Assert.IsTrue(mLogic.Structure <> nil, 'Structure');
  Assert.IsTrue(mLogic.StructureHide <> nil, 'StructureHide');
  Assert.IsTrue(mLogic.StructureModel <> nil, 'StructureModel');
end;

end.
