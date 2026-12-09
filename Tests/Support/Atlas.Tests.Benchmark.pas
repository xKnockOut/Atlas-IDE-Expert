unit Atlas.Tests.Benchmark;

// Zeitmessung in Benchmarks (Kategorie Benchmark, #3551): Eine Grenze wie „unter 16 ms“ sagt, dass der Schritt in
// dieser Zeit zu schaffen ist. Läuft das Testprogramm in mehreren Prozessen gleichzeitig oder die Maschine sonst unter
// Last, dehnt der Scheduler einzelne Läufe, ohne dass der Prüfling langsamer geworden wäre. Darum zählt der schnellste
// Lauf statt des Medians, und die Messung endet, sobald ein Lauf die Grenze einhält. Eine echte Verschlechterung macht
// dagegen jeden Lauf langsam und scheitert weiter. Die Grenze selbst bleibt, wie sie ist.

interface

uses
  System.SysUtils;

type
  /// <summary>Ergebnis einer Benchmark-Messung: schnellster Lauf und Zahl der Läufe, die dafür nötig waren.</summary>
  TTestBenchmark = record
  public const
    /// <summary>Üblich: Läufe, bevor die Grenze als verfehlt gilt.</summary>
    cMaxRuns = 40;
  strict private
    FBestMs: Double;
    FRuns: Integer;
  public
    /// <summary>
    ///   Führt ARun höchstens AMaxRuns-mal aus (mindestens einmal) und stoppt jeden Lauf; die Messung endet, sobald ein
    ///   Lauf höchstens ABudgetMs braucht. Ein erster Lauf zum Aufwärmen ist Sache des Tests.
    /// </summary>
    class function Measure(ABudgetMs: Double; AMaxRuns: Integer; const ARun: TProc): TTestBenchmark; static;
    /// <summary>
    ///   Nimmt die Dauer eines weiteren Laufs auf; liefert True, sobald der schnellste Lauf höchstens ABudgetMs
    ///   braucht.
    /// </summary>
    function Take(AMs, ABudgetMs: Double): Boolean;
    /// <summary>True, wenn mindestens ein Lauf stattfand und der schnellste höchstens ABudgetMs brauchte.</summary>
    function Within(ABudgetMs: Double): Boolean;
    /// <summary>Meldung für den Test: was gemessen wurde, schnellster Lauf, Läufe, Grenze.</summary>
    function Describe(const AWhat: string; ABudgetMs: Double): string;
    /// <summary>Dauer des schnellsten Laufs in Millisekunden.</summary>
    property BestMs: Double read FBestMs;
    /// <summary>Zahl der Läufe.</summary>
    property Runs: Integer read FRuns;
  end;

implementation

uses
  System.Diagnostics;

const
  cMsPerSecond = 1000;

class function TTestBenchmark.Measure(ABudgetMs: Double; AMaxRuns: Integer; const ARun: TProc): TTestBenchmark;
var
  mWatch: TStopwatch;
  mDone: Boolean;
begin
  if AMaxRuns < 1 then
  begin
    raise EArgumentOutOfRangeException.CreateFmt('AMaxRuns muss mindestens 1 sein, ist %d', [AMaxRuns]);
  end;
  Result := Default(TTestBenchmark);
  repeat
    mWatch := TStopwatch.StartNew;
    ARun();
    mWatch.Stop;
    mDone := Result.Take(mWatch.ElapsedTicks * cMsPerSecond / TStopwatch.Frequency, ABudgetMs);
  until mDone or (Result.Runs >= AMaxRuns);
end;

function TTestBenchmark.Take(AMs, ABudgetMs: Double): Boolean;
begin
  if (FRuns = 0) or (AMs < FBestMs) then
  begin
    FBestMs := AMs;
  end;
  Inc(FRuns);
  Result := FBestMs <= ABudgetMs;
end;

function TTestBenchmark.Within(ABudgetMs: Double): Boolean;
begin
  Result := (FRuns > 0) and (FBestMs <= ABudgetMs);
end;

function TTestBenchmark.Describe(const AWhat: string; ABudgetMs: Double): string;
begin
  Result := Format('%s: schnellster von %d Läufen %.1f ms, Grenze %.1f ms', [AWhat, FRuns, FBestMs, ABudgetMs]);
end;

end.
