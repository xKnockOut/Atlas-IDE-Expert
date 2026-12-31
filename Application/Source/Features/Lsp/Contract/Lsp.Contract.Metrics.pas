/// <summary>Vertrag der Befehle über Dateien eines Projekts (Metriken, TODOs, Baseline und weitere): die Quelle, die
/// der Host liefert.</summary>
unit Lsp.Contract.Metrics;

interface

uses
  Atlas.Common.Configuration.Contract;

type
  /// <summary>Wo gemessen wird: Einstellungen, Wurzel für relative Pfade, Titel und Dateien.</summary>
  TLspMetricsSource = record
    Settings: TServerSettings;
    Root: string;
    /// <summary>Überschrift des Berichts, z. B. der Projektname.</summary>
    Title: string;
    /// <summary>Dateien des Projekts; nur für Bericht und Zusammenfassung.</summary>
    Files: TArray<string>;
  end;

  /// <summary>Quelle zu AFileName (Datei, Projekt, Ordner; '' = alles). AProject: Dateien werden gebraucht.
  /// False, wenn nichts passt.</summary>
  TLspMetricsSourceFunc = reference to function(const AFileName: string; AProject: Boolean;
    out ASource: TLspMetricsSource): Boolean;

implementation

end.
