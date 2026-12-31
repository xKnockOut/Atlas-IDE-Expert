unit Atlas.IDE.Tests.Testing.Hosting.ResultLists.Tests;

// Ergebnisfenster des Moduls Tests ohne Steuerelemente (#3990): gezeigte Zeilen der langsamsten Tests, Verlaufsreihe
// mit Marke, Sprung und Entfernen in den Spuren und eingerückte Vergleichszeilen im Benchmark.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestsResultListsTests = class
  public
    [Test]
    procedure AllRowsWithoutFilter;
    [Test]
    procedure OnlySlowerRowsWithFilter;
    [Test]
    procedure SeriesTextAddsMarkOnlyWhenSlower;
    [Test]
    procedure JumpNeedsRowWithFile;
    [Test]
    procedure RemoveNeedsARemovableRow;
    [Test]
    procedure NotesWarnOnlyWithRows;
    [Test]
    procedure EarlierBenchmarkRowIsIndented;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Tests.Testing.Contract.Benchmark,
  Atlas.IDE.Tests.Testing.Contract.Durations,
  Atlas.IDE.Tests.Testing.Contract.Traces,
  Atlas.IDE.Tests.Testing.Hosting.ResultLists;

function SlowRow(const ATest: string; ASlower: Boolean): TAtlasTestSlowRow;
begin
  Result := Default(TAtlasTestSlowRow);
  Result.Test := ATest;
  Result.Series := '120 · 130 · 400';
  Result.Slower := ASlower;
  if ASlower then
  begin
    Result.SlowerText := '3,1x';
  end;
end;

function TraceRow(const AFileName: string; ARemovable: Boolean): TAtlasTraceRow;
begin
  Result := Default(TAtlasTraceRow);
  Result.Fixture := 'TFix';
  Result.FileName := AFileName;
  Result.Removable := ARemovable;
end;

function TraceView(const ARows: TArray<TAtlasTraceRow>): TAtlasTraceView;
begin
  Result := Default(TAtlasTraceView);
  Result.Rows := ARows;
  Result.Notes := ['Erste', 'Zweite'];
end;

function SlowRows: TArray<TAtlasTestSlowRow>;
begin
  Result := [SlowRow('A', False), SlowRow('B', True), SlowRow('C', False), SlowRow('D', True)];
end;

{ TAtlasTestsResultListsTests }

procedure TAtlasTestsResultListsTests.AllRowsWithoutFilter;
var
  mShown: TArray<Integer>;
begin
  mShown := TAtlasTestsSlowestRows.Shown(SlowRows, False);
  Assert.AreEqual(4, Integer(Length(mShown)));
  Assert.AreEqual(0, mShown[0]);
  Assert.AreEqual(3, mShown[3]);
  Assert.AreEqual(0, Integer(Length(TAtlasTestsSlowestRows.Shown(nil, False))), 'ohne Zeilen');
end;

procedure TAtlasTestsResultListsTests.OnlySlowerRowsWithFilter;
var
  mShown: TArray<Integer>;
begin
  // Die Liste merkt sich die Indizes, damit eine Wahl auf die richtige Zeile von AList zeigt.
  mShown := TAtlasTestsSlowestRows.Shown(SlowRows, True);
  Assert.AreEqual(2, Integer(Length(mShown)));
  Assert.AreEqual(1, mShown[0]);
  Assert.AreEqual(3, mShown[1]);
  Assert.AreEqual(0, Integer(Length(TAtlasTestsSlowestRows.Shown([SlowRow('A', False)], True))), 'keiner langsamer');
end;

procedure TAtlasTestsResultListsTests.SeriesTextAddsMarkOnlyWhenSlower;
begin
  Assert.AreEqual('120 · 130 · 400 3,1x', TAtlasTestsSlowestRows.SeriesText(SlowRow('B', True)));
  Assert.AreEqual('120 · 130 · 400', TAtlasTestsSlowestRows.SeriesText(SlowRow('A', False)));
end;

procedure TAtlasTestsResultListsTests.JumpNeedsRowWithFile;
var
  mView: TAtlasTraceView;
begin
  mView := TraceView([TraceRow('C:\P\Fix.pas', False), TraceRow('', True)]);
  Assert.IsTrue(TAtlasTestsTraceRows.CanJump(mView, 0));
  Assert.IsFalse(TAtlasTestsTraceRows.CanJump(mView, 1), 'Zeile ohne Datei');
  Assert.IsFalse(TAtlasTestsTraceRows.CanJump(mView, -1), 'keine Zeile gewählt');
  Assert.IsFalse(TAtlasTestsTraceRows.CanJump(mView, 2), 'hinter der Liste (nach dem Entfernen)');
end;

procedure TAtlasTestsResultListsTests.RemoveNeedsARemovableRow;
begin
  Assert.IsFalse(TAtlasTestsTraceRows.AnyRemovable(TraceView(nil)), 'leer');
  Assert.IsFalse(TAtlasTestsTraceRows.AnyRemovable(TraceView([TraceRow('a', False), TraceRow('b', False)])));
  Assert.IsTrue(TAtlasTestsTraceRows.AnyRemovable(TraceView([TraceRow('a', True), TraceRow('b', False)])),
    'erste Zeile');
  Assert.IsTrue(TAtlasTestsTraceRows.AnyRemovable(TraceView([TraceRow('a', False), TraceRow('b', True)])),
    'letzte Zeile');
end;

procedure TAtlasTestsResultListsTests.NotesWarnOnlyWithRows;
begin
  // Ohne Spuren ist der Hinweis eine Auskunft („keine Spuren“), mit Spuren eine Warnung.
  Assert.AreEqual<TAtlasSignalKind>(TAtlasSignalKind.Info, TAtlasTestsTraceRows.NotesKind(TraceView(nil)));
  Assert.AreEqual<TAtlasSignalKind>(TAtlasSignalKind.Warn,
    TAtlasTestsTraceRows.NotesKind(TraceView([TraceRow('a', False)])));
  Assert.AreEqual('Erste' + sLineBreak + 'Zweite', TAtlasTestsTraceRows.NotesText(TraceView(nil)));
end;

procedure TAtlasTestsResultListsTests.EarlierBenchmarkRowIsIndented;
var
  mRow: TAtlasBenchmarkRow;
begin
  mRow := Default(TAtlasBenchmarkRow);
  mRow.Caption := 'TFix.Sort';
  Assert.AreEqual('TFix.Sort', TAtlasTestsBenchmarkRows.Caption(mRow));
  mRow.Before := True;
  Assert.AreEqual('    TFix.Sort', TAtlasTestsBenchmarkRows.Caption(mRow), 'früherer Stand eingerückt');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestsResultListsTests);

end.
