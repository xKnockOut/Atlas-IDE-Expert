/// <summary>Zeilen und Texte der Testdauern und der Vergleich mit den Läufen davor, die Ablauf und Fenster
/// teilen.</summary>
/// <remarks>
/// Zeilen und Texte der Testdauern (#1772) und der Vergleich mit den Läufen davor (#2398), die Ablauf und Fenster
/// teilen.</remarks>
unit Atlas.IDE.Tests.Testing.Contract.Durations;

interface

type
  /// <summary>Texte der Marke: Duration (%s Beschriftung, %s Dauer), Slow (%s Beschriftung) und das
  /// Dezimaltrennzeichen.</summary>
  TAtlasTestDurationTexts = record
    Duration: string;
    Slow: string;
    DecimalSeparator: Char;
  end;

  /// <summary>Zeile der Liste „Langsamste Tests“.</summary>
  TAtlasTestSlowRow = record
    /// <summary>Voller Name aus dem Bericht (Unit.Fixture.Methode[.Fall]).</summary>
    Test: string;
    UnitName: string;
    DurationMs: Int64;
    /// <summary>„12 ms“, „1,2 s“.</summary>
    DurationText: string;
    /// <summary>Über der Grenze tests.slowMs.</summary>
    Slow: Boolean;
    /// <summary>Angezeigte Dauer: DurationText, bei langsamen Tests mit Marke („1,2 s · langsam“).</summary>
    Caption: string;
    /// <summary>Median der Läufe davor („131 ms“, #2398); '' ohne Vergleich.</summary>
    BeforeText: string;
    /// <summary>Verlaufsreihe aus Balken („▃▃▃█“); '' ohne Vergleich.</summary>
    Series: string;
    /// <summary>Langsamer geworden (tests.slowdown) und die Marke dazu („3,1× langsamer“).</summary>
    Slower: Boolean;
    SlowerText: string;
    /// <summary>Zeit von Setup, Test und TearDown dieses Tests („300 ms“, #2619); '' ohne Aufteilung (Seitendatei
    /// des Loggers vor Format 3 oder ohne).</summary>
    SetupText: string;
    TestText: string;
    TearDownText: string;
  end;

  /// <summary>Liste „Langsamste Tests“ mit den Grenzen im Hinweis: langsam ab SlowMs, langsamer geworden ab Factor und
  /// MinMs (#2398).</summary>
  TAtlasTestSlowList = record
    Rows: TArray<TAtlasTestSlowRow>;
    /// <summary>Zeilen mit Marke „langsamer geworden“.</summary>
    SlowerCount: Integer;
    SlowMs: Integer;
    Factor: Integer;
    MinMs: Integer;
    /// <summary>Die Zeilen tragen Setup, Test und TearDown getrennt (#2619): Die Liste zeigt dafür Spalten.</summary>
    HasPhases: Boolean;
  end;


implementation

end.
