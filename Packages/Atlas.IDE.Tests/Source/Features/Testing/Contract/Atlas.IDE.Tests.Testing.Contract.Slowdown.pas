/// <summary>Langsamer gewordene Tests: Datentypen für Berechnung, Verlauf, Fenster, Testlinse und „Langsamste
/// Tests“.</summary>
/// <remarks>
/// Langsamer gewordene Tests (#2398): Datentypen, die Berechnung (Slowdown), Verlauf (Flaky), Fenster, Testlinse und
/// die
/// Liste „Langsamste Tests“ teilen.</remarks>
unit Atlas.IDE.Tests.Testing.Contract.Slowdown;

interface

type
  /// <summary>Schwellen aus tests.slowdown.factor und tests.slowdown.minMs.</summary>
  TAtlasSlowdownOptions = record
    /// <summary>Ein Test ist langsamer geworden, wenn seine Dauer mindestens so viel mal den Median seiner Läufe davor
    /// beträgt.</summary>
    Factor: Integer;
    /// <summary>... und mindestens so viele Millisekunden länger ist.</summary>
    MinMs: Integer;
  end;

  /// <summary>Dauer eines Tests im letzten Lauf gegen den Median seiner Läufe davor.</summary>
  TAtlasTestTrend = record
    /// <summary>Schlüssel des Tests (TAtlasTestStamps.KeyOf).</summary>
    Key: string;
    /// <summary>Dauer im letzten Lauf in Millisekunden.</summary>
    DurationMs: Int64;
    /// <summary>Median der Läufe davor.</summary>
    MedianMs: Int64;
    /// <summary>Läufe davor, die in den Median eingehen.</summary>
    Before: Integer;
    /// <summary>DurationMs je MedianMs in Zehnteln (31 = 3,1×); ein Median unter 1 ms rechnet als 1 ms.</summary>
    Factor10: Integer;
    /// <summary>Faktor und Mindestabstand sind erreicht.</summary>
    Slower: Boolean;
    /// <summary>Dauern der Läufe, die in den Vergleich eingehen, älteste zuerst, der letzte zuletzt.</summary>
    Durations: TArray<Int64>;
  end;

implementation

end.
