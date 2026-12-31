/// <summary>Typen des Abschnitts „Build-Ereignisse“: was die Shell liest und was je Ereignis zu zeigen ist.</summary>
/// <remarks>
/// Abschnitt „Build-Ereignisse“ der Build-Pipeline (#3950), ohne VCL und Open Tools API. Die Shell liest die Ereignisse
/// der aktiven Konfiguration und Plattform zweimal: als Projektoptionen (Rohwerte, wie der Release-Wächter sie prüft)
/// und, wenn vorhanden, aus der Sicht der IDE (IOTABuildEventProvider). Daraus entsteht in der Root
/// (Atlas.IDE.BuildPipeline.Pipeline.BuildEventsPage) eine Zeile je Ereignis mit Befunden.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Contract.BuildEvents;

interface

uses
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard;

type
  /// <summary>Build-Ereignisse eines Projekts in einer Konfiguration und Plattform.</summary>
  TAtlasBuildEventsInput = record
    /// <summary>Projektdatei (.dproj) mit Ordner.</summary>
    Project: string;
    Configuration: string;
    Platform: string;
    /// <summary>Konfiguration, mit der verglichen wird (OtherCommand); '' = kein Vergleich.</summary>
    OtherConfiguration: string;
    /// <summary>Ereignisse aus den Projektoptionen mit geerbten Werten, in der Reihenfolge des Builds.</summary>
    Events: TArray<TAtlasReleaseBuildEvent>;
    /// <summary>Dieselben Ereignisse in der Sicht der IDE, gleiche Reihenfolge; nil = die IDE liefert keine.</summary>
    IdeEvents: TArray<TAtlasReleaseBuildEvent>;
  end;

  /// <summary>Ein Ereignis der Anzeige: Befehl und Fehlerverhalten in der Sicht der IDE, dazu die Befunde der
  /// Prüfung buildEvents.</summary>
  TAtlasBuildEventRow = record
    Event: TAtlasReleaseBuildEvent;
    Findings: TAtlasReleaseFindings;
  end;

implementation

end.
