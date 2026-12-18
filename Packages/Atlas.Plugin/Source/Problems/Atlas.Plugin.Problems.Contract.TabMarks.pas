/// <summary>Werte der Marken an den Editor-Reitern, ohne VCL und Open Tools API.</summary>
/// <remarks>
/// Werte der Marken an den Editor-Reitern (#563), ohne VCL und Open Tools API: was die Marken zählen, die Zählung je
/// Reiter und die Marke, die daraus wird. Die Zählung selbst steht in Atlas.Plugin.Problems.TabMarks, das Zeichnen in
/// Atlas.IDE.Build.TabMarkers.Hosting.*.
/// </remarks>
unit Atlas.Plugin.Problems.Contract.TabMarks;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Was die Marken zählen: Compiler und Atlas, nur der Compiler, nichts.</summary>
  TAtlasTabMarkMode = (All, Compiler, Off);

  TAtlasTabMark = (None, Warning, Error);

  TAtlasTabCounts = record
    Errors: Integer;
    Warnings: Integer;
  end;

implementation

end.
