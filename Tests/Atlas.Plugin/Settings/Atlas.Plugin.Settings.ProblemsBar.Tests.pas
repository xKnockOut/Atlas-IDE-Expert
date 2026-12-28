unit Atlas.Plugin.Settings.ProblemsBar.Tests;

// Ausgeblendete Elemente der Leiste im Fenster „Atlas-Prüfung“ (#3541): problems.window.hiddenControls lesen,
// bereinigen und im Menü „Leiste anpassen“ umschalten; immer in der Reihenfolge der Leiste.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasProblemsBarTests = class
  public
    [Test]
    procedure AllFollowsTheBar;
    [Test]
    procedure ParseSortsByBarAndDropsUnknown;
    [Test]
    procedure ToggleHidesAndShows;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.ProblemsBar;

{ TAtlasProblemsBarTests }

procedure TAtlasProblemsBarTests.AllFollowsTheBar;
begin
  Assert.AreEqual('scope,newCode,error,warning,info,category,groupBy,openFirst,filter,source,live,status',
    TAtlasProblemsBar.Format(TAtlasProblemsBar.All));
end;

procedure TAtlasProblemsBarTests.ParseSortsByBarAndDropsUnknown;
begin
  Assert.AreEqual('scope,info,status', TAtlasProblemsBar.Normalize(' Status, INFO,gear,scope,info'));
  Assert.AreEqual('', TAtlasProblemsBar.Normalize(''));
  Assert.IsTrue(TAtlasProblemsBar.IsHidden(TAtlasProblemsBar.Parse('live'), 'LIVE'));
  Assert.IsFalse(TAtlasProblemsBar.IsHidden(nil, TAtlasProblemsBar.cLive));
end;

procedure TAtlasProblemsBarTests.ToggleHidesAndShows;
var
  mHidden: TArray<string>;
begin
  mHidden := TAtlasProblemsBar.Toggle(nil, TAtlasProblemsBar.cStatus);
  mHidden := TAtlasProblemsBar.Toggle(mHidden, TAtlasProblemsBar.cScope);
  mHidden := TAtlasProblemsBar.Toggle(mHidden, 'Filter');
  Assert.AreEqual('scope,filter,status', TAtlasProblemsBar.Format(mHidden));
  mHidden := TAtlasProblemsBar.Toggle(mHidden, TAtlasProblemsBar.cFilter);
  Assert.AreEqual('scope,status', TAtlasProblemsBar.Format(mHidden));
  mHidden := TAtlasProblemsBar.Toggle(mHidden, 'unbekannt');
  Assert.AreEqual('scope,status', TAtlasProblemsBar.Format(mHidden));
end;

end.
