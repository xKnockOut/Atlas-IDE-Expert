/// <summary>Vergleich eines Builds mit dem letzten erfolgreichen: was die Zusammenfassung zeigt.</summary>
/// <remarks>
/// Vergleich eines Builds mit dem letzten erfolgreichen derselben Konfiguration und Plattform (#2637): was die
/// Zusammenfassung zeigt. Root (Atlas.IDE.BuildPipeline.Pipeline.Compare) entscheidet und baut die Ansicht, Hosting
/// (Atlas.IDE.BuildPipeline.Pipeline.Hosting.Compare und .Summary) formuliert und schreibt sie.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Contract.Compare;

interface

uses
  Atlas.Plugin.Build.Contract;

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

implementation

end.
