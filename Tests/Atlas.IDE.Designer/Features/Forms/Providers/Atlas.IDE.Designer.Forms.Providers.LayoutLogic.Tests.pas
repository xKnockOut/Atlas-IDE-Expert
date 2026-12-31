unit Atlas.IDE.Designer.Forms.Providers.LayoutLogic.Tests;

// Tests für die Logik der Gruppe Layout hinter den Contract-Schnittstellen (TAtlasDesignerLayoutLogics, #3093): Jeder
// Bereich ist belegt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasDesignerLayoutLogicsTests = class
  public
    [Test]
    procedure NewFillsEveryArea;
  end;

implementation

uses
  Atlas.IDE.Designer.Forms.Contract.LayoutLogic,
  Atlas.IDE.Designer.Forms.Providers.LayoutLogic;

procedure TAtlasDesignerLayoutLogicsTests.NewFillsEveryArea;
var
  mLogic: TAtlasDesignerLayoutLogic;
begin
  mLogic := (TAtlasDesignerLayoutLogics.Create as IAtlasDesignerLayoutLogics).New;
  Assert.IsTrue(mLogic.AnchorSuggest <> nil, 'AnchorSuggest');
  Assert.IsTrue(mLogic.ButtonBar <> nil, 'ButtonBar');
  Assert.IsTrue(mLogic.DefaultSizes <> nil, 'DefaultSizes');
  Assert.IsTrue(mLogic.DesignerAlign <> nil, 'DesignerAlign');
  Assert.IsTrue(mLogic.DesignerRowGroups <> nil, 'DesignerRowGroups');
  Assert.IsTrue(mLogic.FitContainer <> nil, 'FitContainer');
  Assert.IsTrue(mLogic.FitText <> nil, 'FitText');
  Assert.IsTrue(mLogic.FormGrid <> nil, 'FormGrid');
  Assert.IsTrue(mLogic.FormLayout <> nil, 'FormLayout');
  Assert.IsTrue(mLogic.FormScale <> nil, 'FormScale');
  Assert.IsTrue(mLogic.Gaps <> nil, 'Gaps');
  Assert.IsTrue(mLogic.GridSnap <> nil, 'GridSnap');
  Assert.IsTrue(mLogic.InsertSpace <> nil, 'InsertSpace');
  Assert.IsTrue(mLogic.MultiResize <> nil, 'MultiResize');
  Assert.IsTrue(mLogic.Neighbours <> nil, 'Neighbours');
end;

end.
