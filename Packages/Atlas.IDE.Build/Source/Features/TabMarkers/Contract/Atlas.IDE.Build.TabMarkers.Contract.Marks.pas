/// <summary>Werte der Marken an den Editor-Reitern (#563), ohne VCL und Open Tools API.</summary>
/// <remarks>Was die Marken zählen, die Zählung je Reiter und die Marke, die daraus wird. Die Zählung selbst steht in
/// Atlas.IDE.Build.TabMarkers.Hosting.Marks, das Zeichnen in Atlas.IDE.Build.TabMarkers.Hosting.*.</remarks>
unit Atlas.IDE.Build.TabMarkers.Contract.Marks;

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
