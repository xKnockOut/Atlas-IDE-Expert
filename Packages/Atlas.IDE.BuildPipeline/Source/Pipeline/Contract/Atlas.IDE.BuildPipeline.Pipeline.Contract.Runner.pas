/// <summary>Gründe, aus denen der Läufer der Builds auf Auftrag nicht baut.</summary>
/// <remarks>
/// Gründe, aus denen der Läufer der Builds auf Auftrag (#261) nicht baut: Root (Atlas.IDE.BuildPipeline.Pipeline.Plan)
/// entscheidet, Hosting (Atlas.IDE.BuildPipeline.Pipeline.Hosting.Runner) nennt den Grund.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Contract.Runner;

{$SCOPEDENUMS ON}

interface

type
  /// <summary>Grund, aus dem ein Auftrag nicht gebaut wird.</summary>
  TAtlasBuildRefusal = (
    /// <summary>Kein Grund: bauen.</summary>
    None,
    /// <summary>Ein eigener Auftrag läuft.</summary>
    Busy,
    /// <summary>Die IDE baut gerade selbst (auch im Hintergrund).</summary>
    ForeignBuild,
    /// <summary>Ein Programm läuft im Debugger.</summary>
    Debugging,
    /// <summary>Art des Builds nicht erlaubt (nur Make, Build, Check).</summary>
    Kind);

implementation

end.
