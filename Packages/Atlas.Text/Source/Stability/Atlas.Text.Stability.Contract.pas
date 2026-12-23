/// <summary>Werttypen des Stabilitätsbuchs (#4016): Ereignisse (Absturz, Hänger, Abschaltung, Bremsung,
/// Server-Absturz, interner Compilerfehler), gelesenes Buch, Filter und Kennzahlen je Tag und je Version.</summary>
/// <remarks>
/// Das Stabilitätsbuch hält über Wochen fest, wie stabil Atlas je Tag und Version läuft. Die Logik steht in
/// Atlas.Text.Stability.Book (Zeilen, Datei), .Summary (je Tag, je Version, Filter) und .Render (Text für die
/// Auswertung des Diagnosepakets). In Atlas.Text, weil Plugin (Buch schreiben, Reiter „Stabilität“) und Server
/// (MCP analyze_report) dieselben Daten lesen.</remarks>
unit Atlas.Text.Stability.Contract;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Art eines Ereignisses: Crash = frühere Sitzung endete ohne Abbau (Sitzungsmarke); Hang = Hänger über
  /// der Schwelle; Trip = Abschaltung einer Funktion durch die Sicherung; ServerCrash = Absturz bzw. Neustart des
  /// Servers; CompilerInternal = interner Compilerfehler (F2084, URW …); Brake = Bremsung einer Funktion durch die
  /// Hänger-Sicherung (#4009), sie läuft weiter.</summary>
  TStabilityKind = (Crash, Hang, Trip, ServerCrash, CompilerInternal, Brake);
{$SCOPEDENUMS OFF}

  /// <summary>Mehrere Arten; leer bedeutet im Filter „alle“.</summary>
  TStabilityKinds = set of TStabilityKind;

  /// <summary>Zahl der Ereignisse je Art.</summary>
  TStabilityCounts = array[TStabilityKind] of Integer;

  /// <summary>Ein Ereignis des Buchs. Projekt-, Unit- und Dateinamen stehen nie darin (#3373).</summary>
  TStabilityEvent = record
    /// <summary>Zeitpunkt in UTC; beim Absturz der IDE das letzte Lebenszeichen der Sitzung.</summary>
    TimeUtc: TDateTime;
    Kind: TStabilityKind;
    /// <summary>Version von Atlas, z. B. 2.5.0-rc.3.</summary>
    AtlasVersion: string;
    /// <summary>Version der IDE, z. B. Delphi 12.</summary>
    DelphiVersion: string;
    /// <summary>Betroffene Funktion von Atlas (Absturz: zuletzt fehlerhafte Funktion der Sitzung; Hänger:
    /// CurrentFeatureName); '' = ohne Atlas bzw. unbekannt.</summary>
    Feature: string;
    /// <summary>Ursache in Kürze (Abschaltung: Grund; Compilerfehler: nur die Codes, z. B. F2084 URW1147).</summary>
    Detail: string;
    /// <summary>Dauer eines Hängers in ms; 0 sonst.</summary>
    DurationMs: Int64;
    /// <summary>Schwelle des Hängers in ms zum Zeitpunkt des Ereignisses (Zahlen verschiedener Schwellen sind nicht
    /// vergleichbar); 0 sonst.</summary>
    ThresholdMs: Integer;
    /// <summary>Server-Absturz: Zahl der Neustarts, die das Ereignis zusammenfasst (0 zählt als 1).</summary>
    Count: Integer;
    /// <summary>Compilerfehler: belegter Adressraum der IDE in MB; 0 unbekannt.</summary>
    AddressSpaceMb: Integer;
  end;

  /// <summary>Gelesenes Buch: gültige Ereignisse in der Reihenfolge der Datei und Zahl der übersprungenen,
  /// beschädigten Zeilen (leere Zeilen zählen nicht).</summary>
  TStabilityRead = record
    Events: TArray<TStabilityEvent>;
    Skipped: Integer;
  end;

  /// <summary>Auswahl im Reiter: Days = letzte so viele Tage (0 = alle), Version = nur diese Atlas-Version ('' =
  /// alle), Kinds = nur diese Arten (leer = alle).</summary>
  TStabilityFilter = record
    Days: Integer;
    Version: string;
    Kinds: TStabilityKinds;
  end;

  /// <summary>Ein Tag des Verlaufs (Ortszeit).</summary>
  TStabilityDay = record
    /// <summary>Tag ohne Uhrzeit.</summary>
    Day: TDateTime;
    Counts: TStabilityCounts;
    /// <summary>Atlas-Version am Ende des Tages; ein Tag ohne Ereignis übernimmt die des Vortags.</summary>
    Version: string;
    /// <summary>An diesem Tag beginnt eine andere Version als die zuvor gesehene (Versionsgrenze).</summary>
    VersionStart: Boolean;
    /// <summary>Zahl aller Ereignisse des Tages.</summary>
    function Total: Integer;
  end;

  /// <summary>Kennzahlen einer Atlas-Version mit einer Delphi-Version (eine Zeile der Tabelle „Je Version“).
  /// </summary>
  TStabilityVersion = record
    Version: string;
    Delphi: string;
    /// <summary>Tage mit mindestens einem Ereignis.</summary>
    Days: Integer;
    Crashes: Integer;
    /// <summary>Hänger länger als eine Sekunde.</summary>
    LongHangs: Integer;
    Trips: Integer;
    /// <summary>Neustarts des Servers (Summe von Count, mindestens 1 je Ereignis).</summary>
    ServerRestarts: Integer;
    CompilerErrors: Integer;
  end;

implementation

function TStabilityDay.Total: Integer;
var
  mKind: TStabilityKind;
begin
  Result := 0;
  for mKind := Low(TStabilityKind) to High(TStabilityKind) do
  begin
    Inc(Result, Counts[mKind]);
  end;
end;

end.
