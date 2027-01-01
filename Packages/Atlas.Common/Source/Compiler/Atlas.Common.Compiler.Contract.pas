/// <summary>Contract der Compiler-Anbindung (#40): Compilermeldungen und ihre Ausnahme.</summary>
unit Atlas.Common.Compiler.Contract;

interface

uses
  Atlas.Common.Process.Contract;

type
  {$SCOPEDENUMS ON}
  TCompilerSeverity = (Hint, Warning, Error, Fatal);
  {$SCOPEDENUMS OFF}

  /// <summary>Eine Zeile der Compilerausgabe mit Fundstelle.</summary>
  TCompilerMessage = record
    /// <summary>Absoluter Pfad; '' bei Meldungen ohne Datei.</summary>
    FileName: string;
    /// <summary>Zeile ab 0; -1 ohne Zeile.</summary>
    Line: Integer;
    /// <summary>Spalte ab 0; -1 ohne Spalte (dann gilt die ganze Zeile).</summary>
    Column: Integer;
    Severity: TCompilerSeverity;
    /// <summary>Meldungsnummer wie E2003; '' wenn keine erkannt wurde.</summary>
    Code: string;
    Text: string;
    /// <summary>Quelle in den Diagnosen; '' = dcc. Meldungen aus Laufzeitberichten (#74) nennen das Werkzeug.
    /// </summary>
    Source: string;
  end;

  /// <summary>Meldungen des letzten Compilerlaufs zu einer Datei.</summary>
  TCompilerMessagesFunc = reference to function(const AFileName: string): TArray<TCompilerMessage>;

  /// <summary>Der Compiler lässt sich für ein Projekt nicht aufrufen (Plattform, Hauptdatei). Wer Läufe abfängt, fängt
  /// EProcessError und damit auch diese.</summary>
  ECompilerError = class(EProcessError);

implementation

end.
