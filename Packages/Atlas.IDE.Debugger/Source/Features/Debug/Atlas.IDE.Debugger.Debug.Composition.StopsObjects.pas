/// <summary>Objekte des Debuggers für Halt, Exceptions, Threads und Quelltexte.</summary>
/// <remarks>
/// Erzeugt die Dienste des Hostings in der Reihenfolge ihrer Abhängigkeiten und reicht jedem die Objekte, die er
/// braucht, im Konstruktor. Eigentümer ist TAtlasDebugOwner; der Record gibt sie nur weiter.</remarks>
unit Atlas.IDE.Debugger.Debug.Composition.StopsObjects;

interface

uses
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Composition.Owner,
  Atlas.IDE.Debugger.Debug.Composition.ValuesObjects,
  Atlas.IDE.Debugger.Debug.Composition.BreakpointsObjects,
  Atlas.IDE.Debugger.Debug.Hosting.CallStackWindow,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionsWindow,
  Atlas.IDE.Debugger.Debug.Hosting.ParallelStacksWindow,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionRules,
  Atlas.IDE.Debugger.Debug.Hosting.Exceptions,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionBar,
  Atlas.IDE.Debugger.Debug.Hosting.KnownErrors,
  Atlas.IDE.Debugger.Debug.Hosting.AccessViolation,
  Atlas.IDE.Debugger.Debug.Hosting.OwnCode,
  Atlas.IDE.Debugger.Debug.Hosting.CallStack,
  Atlas.IDE.Debugger.Debug.Hosting.AsyncOrigin,
  Atlas.IDE.Debugger.Debug.Hosting.Deadlocks,
  Atlas.IDE.Debugger.Debug.Hosting.ThreadsInSource,
  Atlas.IDE.Debugger.Debug.Hosting.ParallelStacks,
  Atlas.IDE.Debugger.Debug.Hosting.ParallelWatch,
  Atlas.IDE.Debugger.Debug.Hosting.NoSourceFacts,
  Atlas.IDE.Debugger.Debug.Hosting.NoSource,
  Atlas.IDE.Debugger.Debug.Hosting.OpenedFiles;

type
  /// <summary>Halt, Exceptions, Threads und Quelltexte.</summary>
  TAtlasDebugStopsObjects = record
    /// <summary>Andockbares Fenster „Atlas-Aufrufstapel“.</summary>
    CallStackWindow: TAtlasIdeDebugCallStackWindow;
    /// <summary>Andockbares Fenster „Exception-Verlauf“.</summary>
    ExceptionsWindow: TAtlasIdeDebugExceptionsWindow;
    /// <summary>Andockbares Fenster „Parallele Aufrufstapel“.</summary>
    ParallelStacksWindow: TAtlasIdeDebugParallelStacksWindow;
    /// <summary>Exception-Regeln (#838).</summary>
    ExceptionRules: TAtlasIdeExceptionRules;
    /// <summary>Exception-Verlauf (#517).</summary>
    Exceptions: TAtlasIdeDebugExceptions;
    /// <summary>Exception-Leiste im Editor (#783).</summary>
    ExceptionBar: TAtlasIdeDebugExceptionBar;
    /// <summary>Bekannte Fehler aus dem Tracker (#2460).</summary>
    KnownErrors: TAtlasIdeDebugKnownErrors;
    /// <summary>Erklärung von Zugriffsverletzungen (#865).</summary>
    AccessViolation: TAtlasIdeDebugAccessViolation;
    /// <summary>Nur eigener Code (#578).</summary>
    OwnCode: TAtlasIdeDebugOwnCode;
    /// <summary>Aufrufstapel des aktuellen Threads (#843).</summary>
    CallStack: TAtlasIdeDebugCallStack;
    /// <summary>Herkunft eingereihter Methoden (#859).</summary>
    AsyncOrigin: TAtlasIdeDebugAsyncOrigin;
    /// <summary>Befehl „Was wartet worauf?“ (#587).</summary>
    Deadlocks: TAtlasIdeDebugDeadlocks;
    /// <summary>Threads im Quelltext (#852).</summary>
    ThreadsInSource: TAtlasIdeDebugThreadsInSource;
    /// <summary>Parallele Aufrufstapel (#837).</summary>
    ParallelStacks: TAtlasIdeDebugParallelStacks;
    /// <summary>Ausdrücke in allen Threads (#866).</summary>
    ParallelWatch: TAtlasIdeDebugParallelWatch;
    /// <summary>Tatsachen für das Fenster „Kein Quelltext“.</summary>
    NoSourceFacts: TAtlasIdeNoSourceFacts;
    /// <summary>Fenster „Kein Quelltext“ (#869).</summary>
    NoSource: TAtlasIdeDebugNoSource;
    /// <summary>Vom Debugger geöffnete Dateien (#842).</summary>
    OpenedFiles: TAtlasIdeOpenedFiles;
    /// <summary>Neue Objekte zum Kontext ADebug; AOwner gibt sie frei.</summary>
    class function New(ADebug: TAtlasDebugContext; AOwner: TAtlasDebugOwner; const AValues: TAtlasDebugValuesObjects;
      const ABreakpoints: TAtlasDebugBreakpointsObjects): TAtlasDebugStopsObjects; static;
  end;

implementation

{ TAtlasDebugStopsObjects }

class function TAtlasDebugStopsObjects.New(ADebug: TAtlasDebugContext; AOwner: TAtlasDebugOwner;
  const AValues: TAtlasDebugValuesObjects; const ABreakpoints: TAtlasDebugBreakpointsObjects): TAtlasDebugStopsObjects;
begin
  Result.CallStackWindow := TAtlasIdeDebugCallStackWindow.Create(ADebug);
  Result.ExceptionsWindow := TAtlasIdeDebugExceptionsWindow.Create(ADebug);
  Result.ParallelStacksWindow := TAtlasIdeDebugParallelStacksWindow.Create(ADebug);
  Result.ExceptionRules := TAtlasIdeExceptionRules.Create(ADebug);
  Result.Exceptions := TAtlasIdeDebugExceptions.Create(ADebug, Result.ExceptionsWindow, Result.ExceptionRules);
  Result.ExceptionBar := TAtlasIdeDebugExceptionBar.Create(ADebug, Result.Exceptions, Result.ExceptionRules);
  Result.KnownErrors := TAtlasIdeDebugKnownErrors.Create(ADebug, Result.ExceptionBar, Result.Exceptions);
  Result.AccessViolation := TAtlasIdeDebugAccessViolation.Create(ADebug, Result.ExceptionBar, Result.Exceptions);
  Result.OwnCode := TAtlasIdeDebugOwnCode.Create(ADebug);
  Result.CallStack := TAtlasIdeDebugCallStack.Create(ADebug, Result.CallStackWindow, AValues.Visualizers);
  Result.AsyncOrigin := TAtlasIdeDebugAsyncOrigin.Create(ADebug, Result.CallStack, Result.CallStackWindow,
    ABreakpoints.RunTo);
  Result.Deadlocks := TAtlasIdeDebugDeadlocks.Create(ADebug);
  Result.ThreadsInSource := TAtlasIdeDebugThreadsInSource.Create(ADebug);
  Result.ParallelStacks := TAtlasIdeDebugParallelStacks.Create(ADebug, Result.ParallelStacksWindow,
    Result.ThreadsInSource);
  Result.ParallelWatch := TAtlasIdeDebugParallelWatch.Create(ADebug, Result.ThreadsInSource);
  Result.NoSourceFacts := TAtlasIdeNoSourceFacts.Create(ADebug);
  Result.NoSource := TAtlasIdeDebugNoSource.Create(ADebug, Result.NoSourceFacts);
  Result.OpenedFiles := TAtlasIdeOpenedFiles.Create(ADebug);
  AOwner.Own([Result.CallStackWindow, Result.ExceptionsWindow, Result.ParallelStacksWindow, Result.ExceptionRules,
    Result.Exceptions, Result.ExceptionBar, Result.KnownErrors, Result.AccessViolation, Result.OwnCode,
    Result.CallStack, Result.AsyncOrigin, Result.Deadlocks, Result.ThreadsInSource, Result.ParallelStacks,
    Result.ParallelWatch, Result.NoSourceFacts, Result.NoSource, Result.OpenedFiles]);
end;

end.
