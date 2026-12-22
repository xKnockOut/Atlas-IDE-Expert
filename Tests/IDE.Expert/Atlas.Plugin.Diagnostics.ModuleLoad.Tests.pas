unit Atlas.Plugin.Diagnostics.ModuleLoad.Tests;

// Hauptthread-Zeit je Modul (#3925): Summe, Anzahl und Spitzen über die
// letzten 60 s und seit Start, häufigster und teuerster Eintrag, Reihenfolge
// mit eindeutigem Gleichstand und keine Zuordnung mehr zu einem abgemeldeten
// Modul. Die Uhr ist gefälscht: Jeder Aufruf nennt seine Zeit in µs.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Diagnostics.ModuleLoad;

type
  [TestFixture]
  TAtlasModuleLoadTests = class
  private
    FLoad: TAtlasModuleLoad;
    function Row(const AModule: string; ANowUs: Int64): TAtlasModuleLoadRow;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure EmptyHasNoRows;
    [Test]
    procedure SumsCallsAndPeaksPerModule;
    [Test]
    procedure PeakNeedsTheThreshold;
    [Test]
    procedure WindowForgetsOlderThanSixtySeconds;
    [Test]
    procedure WindowSlotIsReusedAfterAMinute;
    [Test]
    procedure FrequentAndCostlyEntry;
    [Test]
    procedure EntryTieBrokenByName;
    [Test]
    procedure EntriesSortedByTotal;
    [Test]
    procedure RowsSortedByWindowThenTotalThenName;
    [Test]
    procedure ClosedModuleIsDroppedAndIgnored;
    [Test]
    procedure ReopenedModuleStartsEmpty;
    [Test]
    procedure ClearDropsValuesButKeepsClosedModules;
    [Test]
    procedure DisabledIgnoresEntries;
    [Test]
    procedure EmptyModuleIgnoredEmptyEntryUnnamed;
  end;

implementation

uses
  System.SysUtils;

const
  cSecond = 1000000;
  cMs = 1000;

{ TAtlasModuleLoadTests }

procedure TAtlasModuleLoadTests.Setup;
begin
  FLoad := TAtlasModuleLoad.Create(TAtlasModuleLoad.cDefaultSlowUs);
end;

procedure TAtlasModuleLoadTests.TearDown;
begin
  FreeAndNil(FLoad);
end;

function TAtlasModuleLoadTests.Row(const AModule: string; ANowUs: Int64): TAtlasModuleLoadRow;
var
  mRow: TAtlasModuleLoadRow;
begin
  for mRow in FLoad.Snapshot(ANowUs).Rows do
  begin
    if mRow.Module = AModule then
    begin
      Exit(mRow);
    end;
  end;
  Assert.Fail('no row for ' + AModule);
  Result := Default(TAtlasModuleLoadRow);
end;

procedure TAtlasModuleLoadTests.EmptyHasNoRows;
var
  mSnapshot: TAtlasModuleLoadSnapshot;
begin
  mSnapshot := FLoad.Snapshot(5 * cSecond);
  Assert.AreEqual(0, Integer(Length(mSnapshot.Rows)));
  Assert.AreEqual(Int64(50 * cMs), mSnapshot.SlowUs);
  Assert.AreEqual(TAtlasModuleLoad.cWindowSeconds, mSnapshot.WindowSeconds);
end;

procedure TAtlasModuleLoadTests.SumsCallsAndPeaksPerModule;
var
  mRow: TAtlasModuleLoadRow;
begin
  FLoad.Add('Atlas.IDE.Analysis', 'Refresh', 10 * cSecond, 60 * cMs);
  FLoad.Add('Atlas.IDE.Analysis', 'Refresh', 11 * cSecond, 10 * cMs);
  FLoad.Add('Atlas.IDE.Editor', 'Paint', 11 * cSecond, 3 * cMs);
  mRow := Row('Atlas.IDE.Analysis', 12 * cSecond);
  Assert.AreEqual(Int64(70 * cMs), mRow.Window.TotalUs);
  Assert.AreEqual(2, mRow.Window.Calls);
  Assert.AreEqual(1, mRow.Window.Slow);
  Assert.AreEqual(Int64(70 * cMs), mRow.Total.TotalUs);
  Assert.AreEqual(2, mRow.Total.Calls);
  Assert.AreEqual(1, mRow.Total.Slow);
  Assert.AreEqual(Int64(60 * cMs), mRow.MaxUs);
  Assert.AreEqual(Int64(3 * cMs), Row('Atlas.IDE.Editor', 12 * cSecond).Window.TotalUs);
end;

procedure TAtlasModuleLoadTests.PeakNeedsTheThreshold;
var
  mRow: TAtlasModuleLoadRow;
begin
  // Genau an der Schwelle zählt als Spitze, 1 µs darunter nicht.
  FLoad.Add('M', 'A', cSecond, 50 * cMs);
  FLoad.Add('M', 'A', cSecond, 50 * cMs - 1);
  mRow := Row('M', cSecond);
  Assert.AreEqual(1, mRow.Window.Slow);
  Assert.AreEqual(1, mRow.Total.Slow);
end;

procedure TAtlasModuleLoadTests.WindowForgetsOlderThanSixtySeconds;
var
  mRow: TAtlasModuleLoadRow;
begin
  FLoad.Add('M', 'A', 10 * cSecond, 80 * cMs);
  FLoad.Add('M', 'A', 30 * cSecond, 5 * cMs);
  // Sekunde 69 umfasst die Sekunden 10 bis 69; in Sekunde 70 fällt Sekunde 10 heraus.
  Assert.AreEqual(Int64(85 * cMs), Row('M', 69 * cSecond + 999999).Window.TotalUs);
  mRow := Row('M', 70 * cSecond);
  Assert.AreEqual(Int64(5 * cMs), mRow.Window.TotalUs);
  Assert.AreEqual(1, mRow.Window.Calls);
  Assert.AreEqual(0, mRow.Window.Slow);
  Assert.AreEqual(Int64(85 * cMs), mRow.Total.TotalUs, 'seit Start bleibt alles');
  Assert.AreEqual(1, mRow.Total.Slow);
end;

procedure TAtlasModuleLoadTests.WindowSlotIsReusedAfterAMinute;
var
  mRow: TAtlasModuleLoadRow;
begin
  // Sekunde 75 liegt im selben Fach wie Sekunde 15: Das alte Fach wird geleert, nicht aufaddiert.
  FLoad.Add('M', 'A', 15 * cSecond, 7 * cMs);
  FLoad.Add('M', 'A', 75 * cSecond, 2 * cMs);
  mRow := Row('M', 75 * cSecond);
  Assert.AreEqual(Int64(2 * cMs), mRow.Window.TotalUs);
  Assert.AreEqual(1, mRow.Window.Calls);
  Assert.AreEqual(2, mRow.Total.Calls);
end;

procedure TAtlasModuleLoadTests.FrequentAndCostlyEntry;
var
  mRow: TAtlasModuleLoadRow;
begin
  FLoad.Add('M', 'Timer', cSecond, cMs);
  FLoad.Add('M', 'Timer', cSecond, cMs);
  FLoad.Add('M', 'Timer', cSecond, cMs);
  FLoad.Add('M', 'Notifier', cSecond, 40 * cMs);
  mRow := Row('M', cSecond);
  Assert.AreEqual('Timer', mRow.Frequent.Name);
  Assert.AreEqual(3, mRow.Frequent.Calls);
  Assert.AreEqual('Notifier', mRow.Costly.Name);
  Assert.AreEqual(Int64(40 * cMs), mRow.Costly.TotalUs);
  Assert.AreEqual(Int64(40 * cMs), mRow.Costly.MaxUs);
end;

procedure TAtlasModuleLoadTests.EntryTieBrokenByName;
var
  mRow: TAtlasModuleLoadRow;
begin
  FLoad.Add('M', 'b', cSecond, 4 * cMs);
  FLoad.Add('M', 'a', cSecond, 4 * cMs);
  mRow := Row('M', cSecond);
  Assert.AreEqual('a', mRow.Frequent.Name);
  Assert.AreEqual('a', mRow.Costly.Name);
end;

procedure TAtlasModuleLoadTests.EntriesSortedByTotal;
var
  mRow: TAtlasModuleLoadRow;
begin
  FLoad.Add('M', 'small', cSecond, cMs);
  FLoad.Add('M', 'big', cSecond, 9 * cMs);
  FLoad.Add('M', 'mid', cSecond, 5 * cMs);
  mRow := Row('M', cSecond);
  Assert.AreEqual(3, Integer(Length(mRow.Entries)));
  Assert.AreEqual('big', mRow.Entries[0].Name);
  Assert.AreEqual('mid', mRow.Entries[1].Name);
  Assert.AreEqual('small', mRow.Entries[2].Name);
end;

procedure TAtlasModuleLoadTests.RowsSortedByWindowThenTotalThenName;
var
  mRows: TArray<TAtlasModuleLoadRow>;
begin
  // Old ist aus dem Fenster gefallen, hat aber seit Start am meisten; B und A stehen gleich.
  FLoad.Add('Old', 'x', cSecond, 90 * cMs);
  FLoad.Add('B', 'x', 100 * cSecond, 3 * cMs);
  FLoad.Add('A', 'x', 100 * cSecond, 3 * cMs);
  FLoad.Add('Top', 'x', 100 * cSecond, 8 * cMs);
  FLoad.Add('Idle', 'x', 2 * cSecond, cMs);
  mRows := FLoad.Snapshot(100 * cSecond).Rows;
  Assert.AreEqual(5, Integer(Length(mRows)));
  Assert.AreEqual('Top', mRows[0].Module);
  Assert.AreEqual('A', mRows[1].Module);
  Assert.AreEqual('B', mRows[2].Module);
  Assert.AreEqual('Old', mRows[3].Module);
  Assert.AreEqual('Idle', mRows[4].Module);
end;

procedure TAtlasModuleLoadTests.ClosedModuleIsDroppedAndIgnored;
var
  mRows: TArray<TAtlasModuleLoadRow>;
begin
  FLoad.Add('Gone', 'x', cSecond, 5 * cMs);
  FLoad.Add('Stays', 'x', cSecond, 5 * cMs);
  FLoad.CloseModule('Gone');
  // Ein Eintrag, der nach dem Abmelden noch endet, wird dem Modul nicht mehr zugeordnet (Modulregel 3).
  FLoad.Add('Gone', 'x', 2 * cSecond, 5 * cMs);
  mRows := FLoad.Snapshot(2 * cSecond).Rows;
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.AreEqual('Stays', mRows[0].Module);
end;

procedure TAtlasModuleLoadTests.ReopenedModuleStartsEmpty;
var
  mRow: TAtlasModuleLoadRow;
begin
  FLoad.Add('M', 'x', cSecond, 5 * cMs);
  FLoad.CloseModule('M');
  FLoad.OpenModule('M');
  FLoad.Add('M', 'y', 2 * cSecond, 2 * cMs);
  mRow := Row('M', 2 * cSecond);
  Assert.AreEqual(1, mRow.Total.Calls);
  Assert.AreEqual(Int64(2 * cMs), mRow.Total.TotalUs);
  Assert.AreEqual('y', mRow.Costly.Name);
end;

procedure TAtlasModuleLoadTests.ClearDropsValuesButKeepsClosedModules;
begin
  FLoad.Add('M', 'x', cSecond, 5 * cMs);
  FLoad.CloseModule('Gone');
  FLoad.Clear;
  Assert.AreEqual(0, Integer(Length(FLoad.Snapshot(cSecond).Rows)));
  FLoad.Add('Gone', 'x', cSecond, 5 * cMs);
  Assert.AreEqual(0, Integer(Length(FLoad.Snapshot(cSecond).Rows)));
end;

procedure TAtlasModuleLoadTests.DisabledIgnoresEntries;
begin
  FLoad.Enabled := False;
  FLoad.Add('M', 'x', cSecond, 5 * cMs);
  Assert.AreEqual(0, Integer(Length(FLoad.Snapshot(cSecond).Rows)));
  FLoad.Enabled := True;
  FLoad.Add('M', 'x', cSecond, 5 * cMs);
  Assert.AreEqual(1, Integer(Length(FLoad.Snapshot(cSecond).Rows)));
end;

procedure TAtlasModuleLoadTests.EmptyModuleIgnoredEmptyEntryUnnamed;
var
  mRow: TAtlasModuleLoadRow;
begin
  // Ohne Modul keine Zuordnung; ohne Namen des Eintrags zählt die Zeit, aber unter "?".
  FLoad.Add('', 'x', cSecond, 5 * cMs);
  FLoad.Add('M', '', cSecond, 5 * cMs);
  Assert.AreEqual(1, Integer(Length(FLoad.Snapshot(cSecond).Rows)));
  mRow := Row('M', cSecond);
  Assert.AreEqual(TAtlasModuleLoad.cUnnamedEntry, mRow.Costly.Name);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasModuleLoadTests);

end.
