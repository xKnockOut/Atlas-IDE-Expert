/// <summary>Vertrag des Profilers: Befehle des Servers und Ende eines Laufs.</summary>
unit Lsp.Contract.Profiler;

interface

uses
  Atlas.Common.JsonRpc.Contract.Commands;

type
  /// <summary>Gemessener Prozess; 0, sobald kein Lauf mehr geht.</summary>
  TLspProfiledProcessProc = reference to procedure(AProcessId: Cardinal);

  /// <summary>Befehle atlas.server.profilerStart, profilerStatus und profilerStop.</summary>
  ILspProfiler = interface(IServerCommandFeature)
    ['{3C5B1B0A-52C7-4C0E-9B63-7D1E6A0F4B28}']
    /// <summary>Ende des Servers: hält einen laufenden Lauf an und schreibt ihn; ohne Lauf nichts. Threadsicher.
    /// Der Prober ist auch dann angehalten, wenn das Schreiben scheitert (die Ausnahme geht an den Aufrufer).
    /// </summary>
    procedure StopRun;
  end;

implementation

end.
