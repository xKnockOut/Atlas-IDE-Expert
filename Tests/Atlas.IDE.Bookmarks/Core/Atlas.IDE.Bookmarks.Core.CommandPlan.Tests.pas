unit Atlas.IDE.Bookmarks.Core.CommandPlan.Tests;

// Tests für die Entscheidungen der Anmeldung des Moduls (#622, #1104): Tasten je nach Einstellung, Kennungen der
// Zifferntasten und Startstufe der Spalte.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasBookmarksCommandPlanTests = class
  public
    /// <summary>Tasten nur mit eingeschalteter Art; die Akkordtaste braucht eine Wartezeit.</summary>
    [Test]
    procedure KeysFollowSettings;
    /// <summary>Kennungen der Zifferntasten und Startstufen der Spalte.</summary>
    [Test]
    procedure NumberIdsAndColumnLevels;
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Bookmarks.Core.CommandPlan;

{ TAtlasBookmarksCommandPlanTests }

procedure TAtlasBookmarksCommandPlanTests.KeysFollowSettings;
begin
  Assert.AreEqual($604B, TAtlasBookmarksCommandPlan.KeyWhen(True, $604B));
  Assert.AreEqual(0, TAtlasBookmarksCommandPlan.KeyWhen(False, $604B));
  Assert.AreEqual($604B, TAtlasBookmarksCommandPlan.ChordKey(True, 800, $604B));
  Assert.AreEqual(0, TAtlasBookmarksCommandPlan.ChordKey(True, 0, $604B), 'ohne Wartezeit kein Akkord');
  Assert.AreEqual(0, TAtlasBookmarksCommandPlan.ChordKey(False, 800, $604B));
end;

procedure TAtlasBookmarksCommandPlanTests.NumberIdsAndColumnLevels;
begin
  Assert.AreEqual('Atlas.QuickBookmarkJump4', TAtlasBookmarksCommandPlan.NumberCommandId(4, True));
  Assert.AreEqual('Atlas.QuickBookmarkSet9', TAtlasBookmarksCommandPlan.NumberCommandId(9, False));
  Assert.IsTrue(TAtlasBookmarksCommandPlan.QuickColumnRuns(TAtlasSafeLevel.Normal, False), 'normal immer');
  Assert.IsTrue(TAtlasBookmarksCommandPlan.QuickColumnRuns(TAtlasSafeLevel.Safe, True));
  Assert.IsFalse(TAtlasBookmarksCommandPlan.QuickColumnRuns(TAtlasSafeLevel.Safe, False));
  Assert.IsFalse(TAtlasBookmarksCommandPlan.QuickColumnRuns(TAtlasSafeLevel.Minimal, True), 'minimal nie');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBookmarksCommandPlanTests);

end.
