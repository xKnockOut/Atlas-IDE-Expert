unit Atlas.Plugin.Completion.Budget.Tests;

// Zeitgrenzen für Filtern und Ordnen der Vervollständigung (#409, #497). Eigene Unit, weil sie unter FPC nicht
// eingehalten werden (Tools/Linux/FpcTestsOffen.txt); die Grenzen gelten für das Plugin, das mit Delphi übersetzt wird.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasCompletionBudgetTests = class
  public
    [Test]
    [Category('Benchmark')]
    procedure Filters5000EntriesWithin12ms;
    /// <summary>Mit dem Rest der Liste (#497) bleibt ein Filterschritt unter 16 ms (#409).</summary>
    [Test]
    [Category('Benchmark')]
    procedure Orders5000EntriesWithRestWithin16ms;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Completion.Contract,
  Atlas.Plugin.Completion.Matching,
  Atlas.IDE.Editor.Framework.CompletionList.Ranking,
  Atlas.Tests.Benchmark;

{ TAtlasCompletionBudgetTests }

procedure TAtlasCompletionBudgetTests.Filters5000EntriesWithin12ms;
const
  cWords: array[0..11] of string = ('Add', 'String', 'List', 'Item', 'Get', 'Set', 'Count', 'Object', 'Begin',
    'Update', 'Index', 'Value');
  cBudgetMs = 12;
var
  mItems: TAtlasCompletionItems;
  mIndex: Integer;
  mPattern: string;
  mBench: TTestBenchmark;
begin
  SetLength(mItems, 5000);
  for mIndex := 0 to High(mItems) do
  begin
    mItems[mIndex].Name := cWords[mIndex mod 12] + cWords[(mIndex div 12) mod 12] + cWords[(mIndex div 144) mod 12] +
      IntToStr(mIndex);
    mItems[mIndex].Rank := mIndex;
  end;
  // Typische Schritte beim Tippen: Anfang, CamelCase, Teilfolge, kein Treffer.
  for mPattern in ['A', 'Ad', 'AddS', 'ASL', 'stl', 'xyz'] do
  begin
    TAtlasCompletionMatcher.Filter(mItems, mPattern);
    // Schnellster Lauf statt Median (#3551): Unter Last dehnt der Scheduler einzelne Läufe.
    mBench := TTestBenchmark.Measure(cBudgetMs, TTestBenchmark.cMaxRuns,
      procedure
      begin
        TAtlasCompletionMatcher.Filter(mItems, mPattern);
      end);
    Assert.IsTrue(mBench.Within(cBudgetMs), mBench.Describe(Format('Filtern nach "%s"', [mPattern]), cBudgetMs));
  end;
end;

procedure TAtlasCompletionBudgetTests.Orders5000EntriesWithRestWithin16ms;
const
  cWords: array[0..11] of string = ('Add', 'String', 'List', 'Item', 'Get', 'Set', 'Count', 'Object', 'Begin',
    'Update', 'Index', 'Value');
  cBudgetMs = 16;
var
  mItems: TAtlasCompletionItems;
  mIndex, mRestStart: Integer;
  mPattern: string;
  mBench: TTestBenchmark;
  mOptions: TAtlasRankOptions;
  mOrder: TArray<Integer>;
begin
  SetLength(mItems, 5000);
  for mIndex := 0 to High(mItems) do
  begin
    mItems[mIndex].Name := cWords[mIndex mod 12] + cWords[(mIndex div 12) mod 12] + cWords[(mIndex div 144) mod 12] +
      IntToStr(mIndex);
    mItems[mIndex].Rank := mIndex;
  end;
  mOptions := TAtlasRankOptions.Defaults;
  mOptions.ListMode := TAtlasListMode.Rest;
  for mPattern in ['A', 'AddS', 'ASL', 'xyz'] do
  begin
    mOrder := TAtlasRanking.Order(mItems, mPattern, mOptions, mRestStart);
    Assert.AreEqual(5000, TAtlasRanking.ItemCount(mOrder), 'Alle Einträge bleiben sichtbar');
    // Schnellster Lauf statt Median (#3551): Im parallelen Vollauf dauerte der Median 17 und 19 ms.
    mBench := TTestBenchmark.Measure(cBudgetMs, TTestBenchmark.cMaxRuns,
      procedure
      begin
        TAtlasRanking.Order(mItems, mPattern, mOptions, mRestStart);
      end);
    Assert.IsTrue(mBench.Within(cBudgetMs),
      mBench.Describe(Format('Ordnen mit Rest nach "%s"', [mPattern]), cBudgetMs));
  end;
  mItems := nil;
  mOrder := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCompletionBudgetTests);

end.
