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
    procedure NeverDocksUndockableWindow;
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
  Assert.IsFalse(TAtlasActivityDocking.NeedsDock(TAtlasActivityDockPlace.None, cLeft, True), 'ohne Fenster');
  Assert.IsFalse(TAtlasActivityDocking.NeedsDock(TAtlasActivityDockPlace.Left, cLeft, True), 'schon links');
  Assert.IsTrue(TAtlasActivityDocking.NeedsDock(TAtlasActivityDockPlace.Left, cRight, True));
  Assert.IsFalse(TAtlasActivityDocking.NeedsDock(TAtlasActivityDockPlace.Right, cRight, True), 'schon rechts');
  Assert.IsTrue(TAtlasActivityDocking.NeedsDock(TAtlasActivityDockPlace.Right, cLeft, True));
  Assert.IsTrue(TAtlasActivityDocking.NeedsDock(TAtlasActivityDockPlace.Floating, cLeft, True), 'schwebend');
  Assert.IsTrue(TAtlasActivityDocking.NeedsDock(TAtlasActivityDockPlace.Elsewhere, cRight, True), 'unten');
end;

procedure TAtlasActivityDockingTests.NeverDocksUndockableWindow;
var
  mPlace: TAtlasActivityDockPlace;
  mSide: TAtlasActivitySide;
begin
  // „Andockbar“ im Fenstermenü abgewählt: Das Fenster wird nur gezeigt, nie angedockt (v2.4.2).
  for mPlace := Low(TAtlasActivityDockPlace) to High(TAtlasActivityDockPlace) do
  begin
    for mSide := Low(TAtlasActivitySide) to High(TAtlasActivitySide) do
    begin
      Assert.IsFalse(TAtlasActivityDocking.NeedsDock(mPlace, mSide, False));
    end;
  end;
end;

procedure TAtlasActivityDockingTests.PanelNamePerSide;
begin
  Assert.AreEqual('DockLeftPanel', TAtlasActivityDocking.PanelName(TAtlasActivitySide.Left));
  Assert.AreEqual('DockRightPanel', TAtlasActivityDocking.PanelName(TAtlasActivitySide.Right));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasActivityDockingTests);

end.
