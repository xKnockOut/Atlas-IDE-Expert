/// <summary>Vertrag der Steuerung des Debuggers durch einen Assistenten (MCP): Grund des Halts und Logik.</summary>
/// <remarks>
/// Vertrag der Steuerung des Debuggers durch einen Assistenten (MCP) für das Hosting (#3093): Grund des Halts und
/// die Logik TAtlasDebugAssistantControlLogic (umgesetzt in Atlas.IDE.Debugger.Debug.Internals.AssistantControl).</remarks>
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

  /// <summary>Startparameter: ALaunch.Arguments, sonst AExisting (die des Projekts); mit ALaunch.Test dazu
  /// --run:&lt;Test&gt; und --exitbehavior:Continue (sonst wartet das Testprogramm am Ende auf Enter).</summary>
  TAtlasDebugAssistantControlParameters = reference to function(const AExisting: string;
    const ALaunch: TAtlasDebugControlLaunch): string;

  /// <summary>Braucht der Start vorübergehende Parameter (eigene Argumente oder ein Test)?</summary>
  TAtlasDebugAssistantControlNeedsParameters = reference to function(
    const ALaunch: TAtlasDebugControlLaunch): Boolean;

  /// <summary>Höchstens AMax Rahmen aus AFrames für den Vertrag.</summary>
  TAtlasDebugAssistantControlFrames = reference to function(const AFrames: TAtlasDebugFrames;
    AMax: Integer): TArray<TAtlasDebugControlFrame>;

  /// <summary>Erster Rahmen mit Quelltext; False ohne.</summary>
  TAtlasDebugAssistantControlLocation = reference to function(const AFrames: TAtlasDebugFrames; out AFileName: string;
    out ALine: Integer): Boolean;

  /// <summary>Grund des Halts aus den Beobachtungen der IDE-Schicht.</summary>
  TAtlasDebugAssistantControlStopOf = reference to function(AException, ABreakpoint,
    AStepped: Boolean): TAtlasDebugAssistantStop;

  /// <summary>Name des Grunds für den Vertrag (pause, step, breakpoint, exception).</summary>
  TAtlasDebugAssistantStopName = reference to function(AStop: TAtlasDebugAssistantStop): string;


  /// <summary>Fund der Haltepunkt-Prüfung (Zeilen ab 0) als Eintrag des Vertrags (Zeilen ab 1, NextLine 0 ohne);
  /// AText ist der Grund in der Sprache der Oberfläche.</summary>
  TAtlasDebugAssistantControlWarning = reference to function(const AProblem: TAtlasBreakpointProblem;
    const AText: string): TAtlasDebugControlWarning;

  /// <summary>Logik der Steuerung des Debuggers durch einen Assistenten für das Hosting.</summary>
  TAtlasDebugAssistantControlLogic = record
    /// <summary>Startparameter: ALaunch.Arguments, sonst AExisting (die des Projekts); mit ALaunch.Test dazu
    /// --run:&lt;Test&gt; und --exitbehavior:Continue (sonst wartet das Testprogramm am Ende auf Enter).</summary>
    AssistantParameters: TAtlasDebugAssistantControlParameters;
    /// <summary>Braucht der Start vorübergehende Parameter (eigene Argumente oder ein Test)?</summary>
    AssistantNeedsParameters: TAtlasDebugAssistantControlNeedsParameters;
    /// <summary>Höchstens AMax Rahmen aus AFrames für den Vertrag.</summary>
    AssistantFrames: TAtlasDebugAssistantControlFrames;
    /// <summary>Erster Rahmen mit Quelltext; False ohne.</summary>
    AssistantLocation: TAtlasDebugAssistantControlLocation;
    /// <summary>Grund des Halts aus den Beobachtungen der IDE-Schicht.</summary>
    AssistantStopOf: TAtlasDebugAssistantControlStopOf;
    /// <summary>Name des Grunds für den Vertrag (pause, step, breakpoint, exception).</summary>
    AssistantStopName: TAtlasDebugAssistantStopName;
    /// <summary>Fund der Haltepunkt-Prüfung (Zeilen ab 0) als Eintrag des Vertrags (Zeilen ab 1, NextLine 0 ohne);
    /// AText ist der Grund in der Sprache der Oberfläche.</summary>
    AssistantWarning: TAtlasDebugAssistantControlWarning;
  end;

implementation

end.
