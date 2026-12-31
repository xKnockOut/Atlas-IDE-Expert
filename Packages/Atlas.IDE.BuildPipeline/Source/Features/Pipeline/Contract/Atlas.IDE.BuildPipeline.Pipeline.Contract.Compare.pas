/// <summary>Vergleich eines Builds mit dem letzten erfolgreichen: was die Zusammenfassung zeigt.</summary>
/// <remarks>
/// Vergleich eines Builds mit dem letzten erfolgreichen derselben Konfiguration und Plattform (#2637): was die
/// Zusammenfassung zeigt. Logik (Atlas.IDE.BuildPipeline.Pipeline.Providers.Compare) entscheidet und baut die Ansicht,
/// Hosting (Atlas.IDE.BuildPipeline.Pipeline.Hosting.Compare und .Summary) formuliert und schreibt sie.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Contract.Compare;

interface

uses
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Projects.Contract.Summary;

type
  TAtlasCompareView = record
  public const
    /// <summary>So viele neue Meldungen stehen als eigene Zeile; die übrigen zählt die Zeile „… und n weitere“.
    /// </summary>
    cMaxNewLines = 10;
  public
    /// <summary>Es gibt einen Vergleichsstand, mit dem etwas zu vergleichen war; sonst steht die Zusammenfassung wie
    /// bisher.</summary>
    Shown: Boolean;
    /// <summary>Die Meldungen wurden verglichen (nur zwischen zwei Builds, nicht bei make, und nur mit einem
    /// vollständig gemerkten Stand).</summary>
    MessagesCompared: Boolean;
    /// <summary>Neue Warnungen und Hinweise (je Schlüssel eine), höchstens cMaxNewLines; NewTotal zählt alle.
    /// </summary>
    NewMessages: TArray<TAtlasCompilerMessage>;
    NewTotal: Integer;
    /// <summary>Weggefallene Warnungen und Hinweise.</summary>
    GoneWarnings: Integer;
    GoneHints: Integer;
    /// <summary>Dauer des Compiles gegenüber dem Stand gleicher Art (make oder build); Hot = Zunahme ab der
    /// Schwelle.</summary>
    DurationKnown: Boolean;
    DurationHot: Boolean;
    DurationMs: Int64;
    BeforeMs: Int64;
    /// <summary>Größe der Ausgabe gegenüber dem neuesten Stand mit gleichem Dateinamen.</summary>
    SizeKnown: Boolean;
    SizeHot: Boolean;
    OutputName: string;
    SizeBytes: Int64;
    BeforeBytes: Int64;
  end;

  /// <summary>Schwellen in Prozent, ab denen eine Zunahme auffällt (Einstellungen build.summary.*).</summary>
  TAtlasCompareLimits = record
    SizePercent: Integer;
    DurationPercent: Integer;
  end;

  /// <summary>Der Build, der gerade fertig ist.</summary>
  TAtlasCompareCurrent = record
    Configuration: string;
    Platform: string;
    /// <summary>make oder build (TAtlasBuildCompare.KindOf); '' = nicht vergleichbar.</summary>
    Kind: string;
    /// <summary>Dauer des Compiles in ms; 0 = unbekannt.</summary>
    DurationMs: Int64;
    /// <summary>Dateiname der Ausgabe ohne Pfad und ihre Größe; '' und 0 = unbekannt.</summary>
    OutputName: string;
    OutputBytes: Int64;
    Messages: TArray<TAtlasCompilerMessage>;
  end;

  /// <summary>Vergleich eines Builds mit dem letzten erfolgreichen derselben Konfiguration und Plattform.</summary>
  IAtlasBuildCompare = interface
    ['{E436C115-54EC-439B-9388-F46425CC6F40}']
    /// <summary>make oder build; '' für alles andere (Prüfen, Aufräumen, Linken, einzelne Unit).</summary>
    function KindOf(AKind: TAtlasCompileKind): string;
    /// <summary>Was die Zusammenfassung gegenüber dem gemerkten Stand zeigt.</summary>
    function View(const ABuild: TAtlasProjectBuild; const ACurrent: TAtlasCompareCurrent;
      const ALimits: TAtlasCompareLimits): TAtlasCompareView;
    /// <summary>Der Stand zum Merken nach einem erfolgreichen Build; Meldungsschlüssel nur bei build.</summary>
    function Reference(const ACurrent: TAtlasCompareCurrent; AAt: TDateTime): TAtlasProjectBuildReference;
  end;

implementation

end.
