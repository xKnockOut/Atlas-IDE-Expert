/// <summary>Vertrag der Laufzeit zwischen zwei Halten: Messungen, Verlauf, Text am Zeilenende und Logik.</summary>
/// <remarks>
/// Vertrag der Laufzeit zwischen zwei Halten (#579) für das Hosting (#3093): Messungen, Verlauf und Text am
/// Zeilenende als IAtlasElapsed (umgesetzt in TAtlasElapsed, Atlas.IDE.Debugger.Debug.Internals.Elapsed); das Hosting
/// erhält sie über IAtlasDebugElapsedLogic.</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.Elapsed;

interface

type
  /// <summary>Eine Messung: Laufzeit in Mikrosekunden vom Halt in FromFile/FromLine bis zum Halt in
  /// ToFile/ToLine (Zeilen ab 0); ein Halt ohne Quelltext hat keine Datei ('').</summary>
  TAtlasElapsedEntry = record
    Micros: Int64;
    /// <summary>Gemessen ab einem Halt; False = seit dem Start des Programms (FromFile '').</summary>
    FromStop: Boolean;
    FromFile: string;
    FromLine: Integer;
    ToFile: string;
    ToLine: Integer;
    AtBreakpoint: Boolean;
  end;

  /// <summary>Messungen der Laufzeit zwischen zwei Halten und Text am Ende der Zeile des Halts.</summary>
  IAtlasElapsed = interface
    ['{4E2B7C91-6A3D-4F08-B5C2-8D19E7A0F364}']
    /// <summary>Neue Sitzung: Verlauf und Anzeige verwerfen.</summary>
    procedure Clear;
    /// <summary>Halt in AFile/ALine (ab 0) nach AMicros Laufzeit; AAtBreakpoint: Dort steht ein Haltepunkt.
    /// Ergebnis: Steht die Zeit jetzt am Zeilenende?</summary>
    function Add(AMicros: Int64; const AFile: string; ALine: Integer; AAtBreakpoint: Boolean): Boolean;
    /// <summary>Weitergelaufen bzw. Sitzung beendet: nichts mehr am Zeilenende, der Verlauf bleibt.</summary>
    procedure Hide;
    /// <summary>Text am Ende der Zeile ALine (ab 0) von AFile; '' ohne.</summary>
    function LineText(const AFile: string; ALine: Integer): string;
    /// <summary>Messungen, die jüngste zuerst.</summary>
    function Entries: TArray<TAtlasElapsedEntry>;
    /// <summary>Anzahl der Messungen im Verlauf.</summary>
    function Count: Integer;
  end;

  /// <summary>Logik der Laufzeit zwischen zwei Halten für das Hosting.</summary>
  IAtlasDebugElapsedLogic = interface
    ['{336480B7-6324-4C38-B081-91F8518F9B2F}']
    /// <summary>Neue Messungen (TAtlasElapsed).</summary>
    function NewElapsed: IAtlasElapsed;
    /// <summary>Zeile im Verlauf: „+124 ms  Unit1.pas 117 → 123“, über Dateien „Unit1.pas 117 → Unit2.pas 40“,
    /// ohne Start „→ Unit1.pas 12“ (Zeilen ab 1); ANoSource steht für einen Halt ohne Quelltext.</summary>
    function ElapsedHistoryLine(const AEntry: TAtlasElapsedEntry; const ANoSource: string): string;
  end;

implementation

end.
