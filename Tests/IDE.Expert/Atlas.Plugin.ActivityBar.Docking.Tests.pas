unit Atlas.Plugin.ActivityBar.Docking.Tests;

// Aktivitätsleisten (#3055), Andocken auf der Seite der Leiste: Lage eines Fensters aus den Namen seiner Gastgeber
// und ob es für eine Seite angedockt werden muss.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasActivityDockingTests = class
  public
    [Test]
    procedure PlaceFromHostNames;
    [Test]
    procedure NeedsDockOnlyOffSide;
    [Test]
    procedure PanelNamePerSide;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.Plugin.ActivityBar.Docking;

{ TAtlasActivityDockingTests }

procedure TAtlasActivityDockingTests.PlaceFromHostNames;
begin
  Assert.IsTrue(TAtlasActivityDocking.PlaceOf(nil) = TAtlasActivityDockPlace.Floating, 'ohne Gastgeber');
  Assert.IsTrue(TAtlasActivityDocking.PlaceOf(TArray<string>.Create('TabSheet1', 'TabDockHost', 'dockleftpanel',
    'EditWindow_0', 'PanelFrame')) = TAtlasActivityDockPlace.Left, 'Reiter im linken Bereich');
  Assert.IsTrue(TAtlasActivityDocking.PlaceOf(TArray<string>.Create('RightTabDock', 'EditWindow_0')) =
    TAtlasActivityDockPlace.Right, 'rechts eingeklappt');
  Assert.IsTrue(TAtlasActivityDocking.PlaceOf(TArray<string>.Create('DockBottomPanel', 'EditWindow_0',
    'AppBuilder')) = TAtlasActivityDockPlace.Elsewhere, 'unten');
  Assert.IsTrue(TAtlasActivityDocking.PlaceOf(TArray<string>.Create('TabSheet1', 'TabDockHost')) =
    TAtlasActivityDockPlace.Floating, 'schwebend');
end;

procedure TAtlasActivityDockingTests.NeedsDockOnlyOffSide;
const
  cLeft = TAtlasActivitySide.Left;
  cRight = TAtlasActivitySide.Right;
begin
  Assert.IsFalse(TAtlasActivityDocking.NeedsDock(TAtlasActivityDockPlace.None, cLeft), 'ohne Fenster');
  Assert.IsFalse(TAtlasActivityDocking.NeedsDock(TAtlasActivityDockPlace.Left, cLeft), 'schon links');
  Assert.IsTrue(TAtlasActivityDocking.NeedsDock(TAtlasActivityDockPlace.Left, cRight));
  Assert.IsFalse(TAtlasActivityDocking.NeedsDock(TAtlasActivityDockPlace.Right, cRight), 'schon rechts');
  Assert.IsTrue(TAtlasActivityDocking.NeedsDock(TAtlasActivityDockPlace.Right, cLeft));
  Assert.IsTrue(TAtlasActivityDocking.NeedsDock(TAtlasActivityDockPlace.Floating, cLeft), 'schwebend');
  Assert.IsTrue(TAtlasActivityDocking.NeedsDock(TAtlasActivityDockPlace.Elsewhere, cRight), 'unten');
end;

procedure TAtlasActivityDockingTests.PanelNamePerSide;
begin
  Assert.AreEqual('DockLeftPanel', TAtlasActivityDocking.PanelName(TAtlasActivitySide.Left));
  Assert.AreEqual('DockRightPanel', TAtlasActivityDocking.PanelName(TAtlasActivitySide.Right));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasActivityDockingTests);

end.
