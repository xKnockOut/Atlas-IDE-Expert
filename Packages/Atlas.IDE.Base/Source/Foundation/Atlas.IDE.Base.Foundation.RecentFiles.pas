/// <summary>Vertrag zwischen Base und den Modulen: Verlauf zuletzt geöffneter Dateien.</summary>
/// <remarks>
/// Vertrag zwischen Base und den Modulen (Modulregel 6, #2288): der Verlauf zuletzt geöffneter Dateien, den Base für
/// „Schnell öffnen“ führt (%LOCALAPPDATA%\Atlas\quickopen.json, gezählt über alle Wege des Öffnens). „Units suchen“
/// liest ihn für die Gruppe „Zuletzt“ und entfernt Einträge daraus, damit beide Fenster dieselbe Vorstellung von
/// „zuletzt“ haben. Nur Typen, kein Code.</remarks>
unit Atlas.IDE.Base.Foundation.RecentFiles;

interface

type
  /// <summary>Eintrag des Verlaufs.</summary>
  TAtlasRecentFile = record
    /// <summary>Datei in Kleinschrift (Schlüssel des Verlaufs).</summary>
    FileName: string;
    /// <summary>Zuletzt geöffnet (Ortszeit); 0, wenn der Verlauf den Zeitpunkt nicht kennt (ältere Einträge).
    /// </summary>
    Opened: TDateTime;
  end;

  /// <summary>Stellt Base bereit: zuletzt geöffnete Dateien. Nur im Hauptthread.</summary>
  IAtlasRecentFiles = interface
    ['{E111522B-B0E8-49F9-9D5D-61BC3E031742}']
    /// <summary>Höchstens AMax Einträge, zuletzt geöffnete zuerst; AMax &lt;= 0 liefert keine.</summary>
    function Entries(AMax: Integer): TArray<TAtlasRecentFile>;
    /// <summary>AFileName aus dem Verlauf nehmen (Groß-/Kleinschreibung egal); auch in „Schnell öffnen“.</summary>
    procedure Remove(const AFileName: string);
  end;

implementation

end.
