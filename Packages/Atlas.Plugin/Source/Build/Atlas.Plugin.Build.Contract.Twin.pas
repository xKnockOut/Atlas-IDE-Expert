/// <summary>Verträge des Bau-Zwillings: Weg und Fortschritt eines Laufs.</summary>
/// <remarks>
/// Verträge des Bau-Zwillings (#2303): auf welchem Weg der Server baut und was er währenddessen meldet
/// (Atlas.Plugin.Build.Twin liest es), dazu die Sperre der Kopie des Arbeitsstands
/// (Atlas.Plugin.Build.TwinCopyLock) und die ungespeicherten Dateien, die mit hinein sollen
/// (Atlas.Plugin.Build.TwinSnapshot).</remarks>
unit Atlas.Plugin.Build.Contract.Twin;

interface

uses
  System.SysUtils,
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

  /// <summary>Ungespeicherter Text einer Datei, fertig in der Kodierung der Datei.</summary>
  TAtlasTwinBuffer = record
    /// <summary>Datei des Originals.</summary>
    FileName: string;
    /// <summary>Inhalt in der Kodierung der Datei.</summary>
    Content: TBytes;
  end;

  /// <summary>Sperre der Kopie des Arbeitsstands: Solange sie besteht, gehört die Kopie einem Lauf. Mit der letzten
  /// Referenz endet sie auch ohne Release.</summary>
  IAtlasTwinCopyLock = interface
    ['{B6D0C9A3-5F1E-4C27-8E64-3A9D71F0C258}']
    /// <summary>Gibt die Kopie frei; danach wirkungslos.</summary>
    procedure Release;
  end;

implementation

end.
