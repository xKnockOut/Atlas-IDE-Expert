unit Atlas.IDE.Tests.Testing.Contract.Durations;

// Zeilen und Texte der Testdauern (#1772), die Ablauf und Fenster teilen.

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
  end;

implementation

end.
