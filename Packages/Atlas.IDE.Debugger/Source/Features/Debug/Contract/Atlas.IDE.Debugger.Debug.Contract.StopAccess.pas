/// <summary>Vertrag: Blick auf den Halt der Debug-Sitzung für die Adapters des Features.</summary>
/// <remarks>
/// Atlas.IDE.Debugger.Debug.Adapters.StopSource (#1873) und .AssistantControl (#1874) bieten anderen Modulen den Halt
/// an und kennen die Open Tools API nicht; das Hosting (Atlas.IDE.Debugger.Debug.Hosting.StopAccess) liest ihn. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.StopAccess;

interface

uses
  Atlas.Plugin.Settings.Contract.VisualizerKinds,
  Atlas.IDE.Debugger.Debug.Contract.CallStack;

type
  /// <summary>Halt der laufenden Debug-Sitzung.</summary>
  IAtlasDebugStopAccess = interface
    ['{0C6B8E1D-5F27-4A93-9E40-B71D2C8F36A5}']
    /// <summary>Ist ein Programm angehalten?</summary>
    function Stopped: Boolean;
    /// <summary>Nummer des Halts in der Sitzung.</summary>
    function StopCount: Integer;
    /// <summary>Höchstens AMax Rahmen des angehaltenen Threads mit eigenem Code (#578) in AFrames; False ohne Halt
    /// oder ohne lesbaren Aufrufstapel.</summary>
    function ReadFrames(AMax: Integer; out AFrames: TAtlasDebugFrames): Boolean;
    /// <summary>Voller Pfad der Quelldatei AFileName; '' wenn sie nicht zu finden ist.</summary>
    function Resolve(const AFileName: string): string;
    /// <summary>Klasse und Meldung der Exception, an der das Programm gerade steht (Exception-Verlauf, #517); False
    /// ohne.</summary>
    function StopException(out AExceptionClass, AMessage: string): Boolean;
    /// <summary>Wertet AExpression im aktuellen Rahmen aus, höchstens so lange wie die Visualisierer. AText ist der
    /// Wert, bei False der Grund.</summary>
    function Evaluate(const AExpression: string; AEvaluation: TAtlasVisualizerEvaluation;
      out AText: string): Boolean;
  end;

implementation

end.
