/// <summary>Vertrag der Steuerung des Debuggers durch einen Assistenten (MCP): Grund des Halts und Logik.</summary>
/// <remarks>
/// Vertrag der Steuerung des Debuggers durch einen Assistenten (MCP) für das Hosting (#3093): Grund des Halts und
/// die Logik IAtlasDebugAssistantControlLogic (umgesetzt in
/// Atlas.IDE.Debugger.Debug.Internals.AssistantControl).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.AssistantControl;

interface

uses
  Atlas.Plugin.DebugControl.Contract,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointCheck,
  Atlas.IDE.Debugger.Debug.Contract.CallStack;

{$SCOPEDENUMS ON}

type
  /// <summary>Was zum Halt geführt hat; Exception vor Haltepunkt vor Schritt.</summary>
  TAtlasDebugAssistantStop = (Pause, Step, Breakpoint, Exception);

  /// <summary>Logik der Steuerung des Debuggers durch einen Assistenten für das Hosting.</summary>
  IAtlasDebugAssistantControlLogic = interface
    ['{F2ADDAFC-08C7-4E34-AC76-582BEDBE891C}']
    /// <summary>Startparameter: ALaunch.Arguments, sonst AExisting (die des Projekts); mit ALaunch.Test dazu
    /// --run:&lt;Test&gt; und --exitbehavior:Continue (sonst wartet das Testprogramm am Ende auf Enter).</summary>
    function AssistantParameters(const AExisting: string; const ALaunch: TAtlasDebugControlLaunch): string;
    /// <summary>Braucht der Start vorübergehende Parameter (eigene Argumente oder ein Test)?</summary>
    function AssistantNeedsParameters(const ALaunch: TAtlasDebugControlLaunch): Boolean;
    /// <summary>Höchstens AMax Rahmen aus AFrames für den Vertrag.</summary>
    function AssistantFrames(const AFrames: TAtlasDebugFrames; AMax: Integer): TArray<TAtlasDebugControlFrame>;
    /// <summary>Erster Rahmen mit Quelltext; False ohne.</summary>
    function AssistantLocation(const AFrames: TAtlasDebugFrames; out AFileName: string; out ALine: Integer): Boolean;
    /// <summary>Grund des Halts aus den Beobachtungen der IDE-Schicht.</summary>
    function AssistantStopOf(AException, ABreakpoint, AStepped: Boolean): TAtlasDebugAssistantStop;
    /// <summary>Name des Grunds für den Vertrag (pause, step, breakpoint, exception).</summary>
    function AssistantStopName(AStop: TAtlasDebugAssistantStop): string;
    /// <summary>Fund der Haltepunkt-Prüfung (Zeilen ab 0) als Eintrag des Vertrags (Zeilen ab 1, NextLine 0 ohne);
    /// AText ist der Grund in der Sprache der Oberfläche.</summary>
    function AssistantWarning(const AProblem: TAtlasBreakpointProblem; const AText: string): TAtlasDebugControlWarning;
  end;

implementation

end.
