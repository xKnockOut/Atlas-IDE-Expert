/// <summary>Verträge des Bau-Zwillings: Weg und Fortschritt eines Laufs.</summary>
/// <remarks>
/// Verträge des Bau-Zwillings (#2303): auf welchem Weg der Server baut und was er währenddessen meldet
/// (Atlas.Plugin.Build.Twin liest es).</remarks>
unit Atlas.Plugin.Build.Contract.Twin;

interface

uses
  Atlas.Plugin.Build.Contract.Matrix;

{$SCOPEDENUMS ON}

type
  /// <summary>Weg eines Laufs: noch nicht gemeldet, MSBuild mit dem Kommandozeilen-Compiler, zweite IDE.</summary>
  TAtlasTwinWay = (Unknown, Compiler, SecondIde);

{$SCOPEDENUMS OFF}

  /// <summary>Fortschritt eines Ziels, soweit der Server ihn gemeldet hat.</summary>
  TAtlasTwinProgress = record
    /// <summary>Weg; Unknown, solange er nicht gemeldet ist.</summary>
    Way: TAtlasTwinWay;
    /// <summary>Zeile je Projekt: fertige mit Ergebnis, die laufende als Building, der Rest als Pending; leer, solange
    /// die Liste der Projekte fehlt.</summary>
    Rows: TArray<TAtlasMatrixRow>;
    /// <summary>Grund, aus dem der Bau abbrach; '' sonst.</summary>
    Error: string;
    /// <summary>Letzte Zeile, die kein Fortschritt ist: erklärt ein Ende ohne Ergebnis und ohne Grund.</summary>
    Text: string;
  end;

implementation

end.
