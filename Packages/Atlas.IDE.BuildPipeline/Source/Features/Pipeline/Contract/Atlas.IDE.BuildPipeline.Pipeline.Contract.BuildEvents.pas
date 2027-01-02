/// <summary>Typen des Abschnitts „Build-Ereignisse“: was die Shell liest und was je Ereignis zu zeigen ist.</summary>
/// <remarks>
/// Abschnitt „Build-Ereignisse“ der Build-Pipeline (#3950), ohne VCL und Open Tools API. Die Shell liest die Ereignisse
/// der aktiven Konfiguration und Plattform zweimal: als Projektoptionen (Rohwerte, wie der Release-Wächter sie prüft)
/// und, wenn vorhanden, aus der Sicht der IDE (IOTABuildEventProvider). Daraus entsteht in der Logik
/// (Atlas.IDE.BuildPipeline.Pipeline.Providers.BuildEventsPage) eine Zeile je Ereignis mit Befunden.</remarks>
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
    /// <summary>Optionen der Prüfregel release-build-events (#4320), wie im Release-Wächter.</summary>
    Rule: TAtlasBuildEventRule;
  end;

  /// <summary>Ein Ereignis der Anzeige: Befehl und Fehlerverhalten in der Sicht der IDE, dazu die Befunde der
  /// Prüfung buildEvents.</summary>
  TAtlasBuildEventRow = record
    Event: TAtlasReleaseBuildEvent;
    Findings: TAtlasReleaseFindings;
  end;

  /// <summary>Zeilen und Vergleichskonfiguration des Abschnitts „Build-Ereignisse“.</summary>
  IAtlasBuildEventsPage = interface
    ['{91AFBDD2-0FD2-4C3A-B859-6D7F322DAE60}']
    /// <summary>Konfiguration, mit der AActive verglichen wird: Debug, wenn das Projekt sie hat (AAll); in Debug
    /// selbst ARelease (die Konfiguration, die der Release-Wächter prüft, '' = keine). '' = kein Vergleich.
    /// </summary>
    function OtherConfiguration(const AActive, ARelease: string; const AAll: TArray<string>): string;
    /// <summary>Eine Zeile je Ereignis von AInput in derselben Reihenfolge, auch ohne Befehl.</summary>
    function Rows(const AInput: TAtlasBuildEventsInput): TArray<TAtlasBuildEventRow>;
    /// <summary>Zahl der Befunde aller Zeilen.</summary>
    function FindingCount(const ARows: TArray<TAtlasBuildEventRow>): Integer;
  end;

implementation

end.
