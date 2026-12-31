/// <summary>Contract der Compiler-Anbindung (#40): Compilermeldungen und der Prozess, der den Compiler
/// startet.</summary>
/// <remarks>
/// Verträge der Compiler-Anbindung (#40): Meldungen von dcc32/dcc64 und der
/// Prozess, der den Compiler startet. Den Prozess stellen Atlas.Windows und Atlas.Linux bereit.</remarks>
unit Atlas.Common.Compiler.Contract;

interface

uses
  System.SysUtils;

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

  /// <summary>Aufruf des Compilers.</summary>
  TCompilerRequest = record
    Executable: string;
    Arguments: TArray<string>;
    WorkingDir: string;
    /// <summary>Ausgabe in UTF-8 lesen (eigener Server) statt im ANSI-Zeichensatz des Systems (Compiler); unter Linux
    /// gilt immer UTF-8.</summary>
    Utf8Output: Boolean;
    /// <summary>Der Lauf endet mit dem Prozess, und mit ihm endet alles, was er selbst gestartet hat, auch bei Cancel
    /// (Windows: Job, Linux: eigene Prozessgruppe). Hält ein Kind die Ausgabe offen, wartet Run nicht darauf; was der
    /// Prozess selbst geschrieben hat, kommt vollständig an. Sonst beendet Cancel nur den Prozess selbst, und Run liest
    /// bis zum Ende der Ausgabe.</summary>
    WholeTree: Boolean;
    /// <summary>Der Prozess und alles, was er startet, rechnet nur, wenn sonst nichts zu tun ist (Windows: Priorität
    /// „niedriger als normal“, Linux: nice): Ein Bau im Hintergrund bremst die Arbeit in der IDE nicht.</summary>
    LowPriority: Boolean;
  end;

  TCompilerLineEvent = reference to procedure(const ALine: string);

  /// <summary>Startet einen Prozess und liefert seine Ausgabe zeilenweise.</summary>
  ICompilerProcess = interface
    ['{0E3D3F59-6A51-4E0B-9C2A-8B7F1D4E6A20}']
    /// <summary>Wartet auf das Ende und liefert den Exit-Code. AOnLine erhält stdout und stderr.</summary>
    function Run(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer;
    /// <summary>Beendet alle laufenden Prozesse dieses Läufers (beim Beenden des Servers);
    /// deren Run und alle späteren Run-Aufrufe lösen ECompilerCancelled aus. Threadsicher.</summary>
    procedure Cancel;
  end;

  ECompilerError = class(Exception);
  /// <summary>Run wurde über ICompilerProcess.Cancel beendet.</summary>
  ECompilerCancelled = class(ECompilerError);

implementation

end.
