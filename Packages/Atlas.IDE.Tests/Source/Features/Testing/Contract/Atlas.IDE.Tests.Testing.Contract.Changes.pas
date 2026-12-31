/// <summary>Vergleich zum letzten Lauf: Datentypen der Einteilung für Berechnung, Verlauf, Fenster und
/// Testlinse.</summary>
/// <remarks>
/// Vergleich zum letzten Lauf (#2404): Datentypen der Einteilung, die Berechnung (RunChanges), Verlauf (Flaky), Fenster
/// und Testlinse teilen.</remarks>
unit Atlas.IDE.Tests.Testing.Contract.Changes;

interface

uses
  System.SysUtils;

{$SCOPEDENUMS ON}

type
  /// <summary>Wie das Ergebnis eines Tests zum Lauf davor steht.</summary>
  TAtlasTestChange = (Added, NewRed, Fixed, StillRed, StillGreen, Changed, Flaky);

{$SCOPEDENUMS OFF}

  /// <summary>Einteilung eines Tests nach einem Lauf.</summary>
  TAtlasTestChangeEntry = record
    /// <summary>Schlüssel des Tests (TAtlasTestStamps.KeyOf).</summary>
    Key: string;
    Change: TAtlasTestChange;
    /// <summary>Ergebnis im Lauf: grün.</summary>
    Passed: Boolean;
    /// <summary>Zeitpunkt (UTC) und Ergebnis des Laufs davor; 0 bei Added.</summary>
    BeforeUtc: TDateTime;
    BeforePassed: Boolean;
  end;

  /// <summary>Anzahl Tests je Einteilung.</summary>
  TAtlasTestChangeCounts = array[TAtlasTestChange] of Integer;

  /// <summary>Text je Einteilung (Marke einer Zeile, Zeile der Einzelheiten); '' = keiner.</summary>
  TAtlasTestChangeTexts = array[TAtlasTestChange] of string;

implementation

end.
