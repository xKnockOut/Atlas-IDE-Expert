/// <summary>Contract des Prozesslaufs: ein Programm starten, seine Ausgabe zeilenweise lesen, den Lauf
/// abbrechen.</summary>
/// <remarks>
/// Für Compiler, MSBuild, git, svn, Testprogramme und den eigenen Server. Den Läufer stellen Atlas.Windows und
/// Atlas.Linux bereit.</remarks>
unit Atlas.Common.Process.Contract;

interface

uses
  System.SysUtils;

type
  /// <summary>Aufruf eines Programms.</summary>
  TProcessRequest = record
    Executable: string;
    Arguments: TArray<string>;
    WorkingDir: string;
    /// <summary>Ausgabe in UTF-8 lesen (eigener Server) statt im ANSI-Zeichensatz des Systems (Compiler); unter Linux
    /// gilt immer UTF-8.</summary>
    Utf8Output: Boolean;
    /// <summary>Ausgabe eines Programms, das wie eine Konsole schreibt (cmd, MSBuild, PowerShell): je Zeile UTF-8, wenn
    /// sie gültig ist, sonst die OEM-Codepage des Systems. Geht Utf8Output vor; unter Linux gilt immer UTF-8.</summary>
    ConsoleOutput: Boolean;
    /// <summary>Der Lauf endet mit dem Prozess, und mit ihm endet alles, was er selbst gestartet hat, auch bei Cancel
    /// (Windows: Job, Linux: eigene Prozessgruppe). Hält ein Kind die Ausgabe offen, wartet Run nicht darauf; was der
    /// Prozess selbst geschrieben hat, kommt vollständig an. Sonst beendet Cancel nur den Prozess selbst, und Run liest
    /// bis zum Ende der Ausgabe.</summary>
    WholeTree: Boolean;
    /// <summary>Der Prozess und alles, was er startet, rechnet nur, wenn sonst nichts zu tun ist (Windows: Priorität
    /// „niedriger als normal“, Linux: nice): Ein Bau im Hintergrund bremst die Arbeit in der IDE nicht.</summary>
    LowPriority: Boolean;
  end;

  /// <summary>Erhält je Zeile der Ausgabe einen Aufruf.</summary>
  TProcessLineEvent = reference to procedure(const ALine: string);

  /// <summary>Startet einen Prozess und liefert seine Ausgabe zeilenweise.</summary>
  IProcessRunner = interface
    ['{0E3D3F59-6A51-4E0B-9C2A-8B7F1D4E6A20}']
    /// <summary>Wartet auf das Ende und liefert den Exit-Code. AOnLine erhält stdout und stderr.</summary>
    function Run(const ARequest: TProcessRequest; const AOnLine: TProcessLineEvent): Integer;
    /// <summary>Beendet alle laufenden Prozesse dieses Läufers (beim Beenden des Servers);
    /// deren Run und alle späteren Run-Aufrufe lösen EProcessCancelled aus. Threadsicher.</summary>
    procedure Cancel;
  end;

  /// <summary>Ein Prozess ließ sich nicht starten oder wurde beendet.</summary>
  EProcessError = class(Exception);
  /// <summary>Run wurde über IProcessRunner.Cancel beendet.</summary>
  EProcessCancelled = class(EProcessError);

implementation

end.
