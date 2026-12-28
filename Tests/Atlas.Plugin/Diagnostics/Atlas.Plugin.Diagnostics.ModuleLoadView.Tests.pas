unit Atlas.Plugin.Diagnostics.ModuleLoadView.Tests;

// Reihenfolge und Sammelzeile der Tabelle „Hauptthread je Modul“ (#3925):
// sortieren nach jeder Spalte in beide Richtungen, Gleichstand nach dem Namen,
// die Module ab dem Platz ATop als eine Zeile, die immer unten bleibt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasModuleLoadViewTests = class
  public
    [Test]
    procedure SortsByModule;
    [Test]
    procedure SortsByWindowTime;
    [Test]
    procedure SortsByPeaks;
    [Test]
    procedure SortsByFrequentEntry;
    [Test]
    procedure TieIsBrokenByModuleName;
    [Test]
    procedure RestStaysAtTheBottom;
    [Test]
    procedure TopSumsTheRest;
    [Test]
    procedure TopKeepsShortTables;
    [Test]
    procedure WindowTimeOfAllRows;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.ModuleLoad,
  Atlas.Plugin.Diagnostics.ModuleLoadView;

/// <summary>Zeile mit Zeit im Fenster, Spitzen und häufigstem Eintrag.</summary>
function NewRow(const AModule: string; AUs: Int64; ASlow: Integer; const AFrequent: string): TAtlasModuleLoadRow;
begin
  Result := Default(TAtlasModuleLoadRow);
  Result.Module := AModule;
  Result.Window.TotalUs := AUs;
  Result.Window.Calls := 1;
  Result.Window.Slow := ASlow;
  Result.Total.TotalUs := 2 * AUs;
  Result.Frequent.Name := AFrequent;
end;

/// <summary>Drei Module, nach Zeit absteigend wie im Snapshot.</summary>
function Three: TArray<TAtlasModuleLoadRow>;
begin
  Result := TArray<TAtlasModuleLoadRow>.Create(NewRow('Search', 90, 1, 'Paint'), NewRow('Editor', 50, 3, 'Tick'),
    NewRow('Analysis', 10, 0, 'Refresh'));
end;

/// <summary>Namen der Module in ihrer Reihenfolge, die Sammelzeile als „+Anzahl“.</summary>
function Names(const ARows: TArray<TAtlasModuleLoadRow>): string;
var
  mRow: TAtlasModuleLoadRow;
begin
  Result := '';
  for mRow in ARows do
  begin
    Result := Result + mRow.Module + ' ';
    if mRow.Others > 0 then
    begin
      Result := Result + '+' + IntToStr(mRow.Others);
    end;
  end;
  Result := Trim(Result);
end;

{ TAtlasModuleLoadViewTests }

procedure TAtlasModuleLoadViewTests.SortsByModule;
begin
  Assert.AreEqual('Analysis Editor Search',
    Names(TAtlasModuleLoadView.Sorted(Three, TAtlasModuleLoadColumn.Module, False)));
  Assert.AreEqual('Search Editor Analysis',
    Names(TAtlasModuleLoadView.Sorted(Three, TAtlasModuleLoadColumn.Module, True)));
end;

procedure TAtlasModuleLoadViewTests.SortsByWindowTime;
begin
  Assert.AreEqual('Search Editor Analysis',
    Names(TAtlasModuleLoadView.Sorted(Three, TAtlasModuleLoadColumn.Window, True)));
  Assert.AreEqual('Analysis Editor Search',
    Names(TAtlasModuleLoadView.Sorted(Three, TAtlasModuleLoadColumn.Window, False)));
end;

procedure TAtlasModuleLoadViewTests.SortsByPeaks;
begin
  Assert.AreEqual('Editor Search Analysis',
    Names(TAtlasModuleLoadView.Sorted(Three, TAtlasModuleLoadColumn.Slow, True)));
end;

procedure TAtlasModuleLoadViewTests.SortsByFrequentEntry;
begin
  Assert.AreEqual('Search Analysis Editor',
    Names(TAtlasModuleLoadView.Sorted(Three, TAtlasModuleLoadColumn.Frequent, False)));
end;

procedure TAtlasModuleLoadViewTests.TieIsBrokenByModuleName;
var
  mRows: TArray<TAtlasModuleLoadRow>;
begin
  mRows := TArray<TAtlasModuleLoadRow>.Create(NewRow('C', 5, 0, ''), NewRow('A', 5, 0, ''), NewRow('B', 5, 0, ''));
  Assert.AreEqual('A B C', Names(TAtlasModuleLoadView.Sorted(mRows, TAtlasModuleLoadColumn.Window, True)));
  Assert.AreEqual('A B C', Names(TAtlasModuleLoadView.Sorted(mRows, TAtlasModuleLoadColumn.Window, False)));
  Assert.AreEqual('C A B', Names(mRows), 'die Vorlage bleibt, wie sie war');
end;

procedure TAtlasModuleLoadViewTests.RestStaysAtTheBottom;
var
  mRows: TArray<TAtlasModuleLoadRow>;
begin
  mRows := TAtlasModuleLoadView.Top(Three, 1);
  Assert.AreEqual('Search  +2', Names(TAtlasModuleLoadView.Sorted(mRows, TAtlasModuleLoadColumn.Window, False)));
  Assert.AreEqual('Search  +2', Names(TAtlasModuleLoadView.Sorted(mRows, TAtlasModuleLoadColumn.Slow, True)));
end;

procedure TAtlasModuleLoadViewTests.TopSumsTheRest;
var
  mRows: TArray<TAtlasModuleLoadRow>;
begin
  mRows := TAtlasModuleLoadView.Top(Three, 1);
  Assert.AreEqual(2, Integer(Length(mRows)));
  Assert.AreEqual(2, mRows[1].Others);
  Assert.AreEqual('', mRows[1].Module);
  Assert.AreEqual(Int64(60), mRows[1].Window.TotalUs);
  Assert.AreEqual(2, mRows[1].Window.Calls);
  Assert.AreEqual(3, mRows[1].Window.Slow);
  Assert.AreEqual(Int64(120), mRows[1].Total.TotalUs);
end;

procedure TAtlasModuleLoadViewTests.TopKeepsShortTables;
begin
  Assert.AreEqual('Search Editor Analysis', Names(TAtlasModuleLoadView.Top(Three, 3)));
  Assert.AreEqual('', Names(TAtlasModuleLoadView.Top(nil, 3)));
end;

procedure TAtlasModuleLoadViewTests.WindowTimeOfAllRows;
begin
  Assert.AreEqual(Int64(150), TAtlasModuleLoadView.WindowUs(Three));
  Assert.AreEqual(Int64(0), TAtlasModuleLoadView.WindowUs(nil));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasModuleLoadViewTests);

end.
