/// <summary>Objekte des Debuggers für Lauf: Protokoll, Berichte, Start und Schritte.</summary>
/// <remarks>
/// Erzeugt die Dienste des Hostings in der Reihenfolge ihrer Abhängigkeiten und reicht jedem die Objekte, die er
/// braucht, im Konstruktor. Eigentümer ist TAtlasDebugOwner; der Record gibt sie nur weiter.</remarks>
unit Atlas.IDE.Debugger.Debug.Composition.RunObjects;

interface

uses
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Composition.Owner,
  Atlas.IDE.Debugger.Debug.Composition.BreakpointsObjects,
  Atlas.IDE.Debugger.Debug.Composition.StopsObjects,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogWindow,
  Atlas.IDE.Debugger.Debug.Hosting.LeaksWindow,
  Atlas.IDE.Debugger.Debug.Hosting.LogpointValuesWindow,
  Atlas.IDE.Debugger.Debug.Hosting.ProfileWindow,
  Atlas.IDE.Debugger.Debug.Hosting.StepFilterWindow,
  Atlas.IDE.Debugger.Debug.Hosting.LogFiles,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogFilters,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogSites,
  Atlas.IDE.Debugger.Debug.Hosting.EventLog,
  Atlas.IDE.Debugger.Debug.Hosting.LogpointValues,
  Atlas.IDE.Debugger.Debug.Hosting.Report,
  Atlas.IDE.Debugger.Debug.Hosting.Note,
  Atlas.IDE.Debugger.Debug.Hosting.LaunchActive,
  Atlas.IDE.Debugger.Debug.Hosting.LaunchGroups,
  Atlas.IDE.Debugger.Debug.Hosting.Restart,
  Atlas.IDE.Debugger.Debug.Hosting.Reattach,
  Atlas.IDE.Debugger.Debug.Hosting.ConsoleCapture,
  Atlas.IDE.Debugger.Debug.Hosting.Profiler,
  Atlas.IDE.Debugger.Debug.Hosting.RuntimeReportView,
  Atlas.IDE.Debugger.Debug.Hosting.RuntimeReport,
  Atlas.IDE.Debugger.Debug.Hosting.Leaks,
  Atlas.IDE.Debugger.Debug.Hosting.StepFilter,
  Atlas.IDE.Debugger.Debug.Hosting.StepInto;

type
  /// <summary>Lauf: Protokoll, Berichte, Start und Schritte.</summary>
  TAtlasDebugRunObjects = record
    /// <summary>Andockbares Fenster „Ereignisprotokoll“.</summary>
    EventLogWindow: TAtlasIdeDebugEventLogWindow;
    /// <summary>Andockbares Fenster „Atlas-Lecks“.</summary>
    LeaksWindow: TAtlasIdeDebugLeaksWindow;
    /// <summary>Andockbares Fenster „Atlas: Logpunkt-Verlauf“.</summary>
    LogpointValuesWindow: TAtlasIdeLogpointValuesWindow;
    /// <summary>Andockbares Fenster „Atlas: Profil“.</summary>
    ProfileWindow: TAtlasIdeDebugProfileWindow;
    /// <summary>Andockbares Fenster „Schrittfilter“.</summary>
    StepFilterWindow: TAtlasIdeDebugStepFilterWindow;
    /// <summary>Logdateien des Startprofils im Ereignisprotokoll.</summary>
    LogFiles: TAtlasIdeDebugLogFiles;
    /// <summary>Gemerkte Filter des Ereignisprotokolls.</summary>
    EventLogFilters: TAtlasIdeEventLogFilters;
    /// <summary>Spalte „Stelle“ im Ereignisprotokoll (#4002).</summary>
    EventLogSites: TAtlasIdeEventLogSites;
    /// <summary>Ereignisprotokoll (#580).</summary>
    EventLog: TAtlasIdeDebugEventLog;
    /// <summary>Werteverlauf aus Logpunkten (#2552).</summary>
    LogpointValues: TAtlasIdeLogpointValues;
    /// <summary>Debug-Notiz ohne Werte für andere Module (#1276).</summary>
    Report: TAtlasIdeDebugReport;
    /// <summary>„Debug-Zustand festhalten“ (#582).</summary>
    Note: TAtlasIdeDebugNote;
    /// <summary>Aktiver Startverbund je Projektgruppe.</summary>
    LaunchActive: TAtlasIdeLaunchActive;
    /// <summary>Startverbünde (#867).</summary>
    LaunchGroups: TAtlasIdeLaunchGroups;
    /// <summary>Neu starten (#872).</summary>
    Restart: TAtlasIdeDebugRestart;
    /// <summary>Erneut anhängen (#2171).</summary>
    Reattach: TAtlasIdeDebugReattach;
    /// <summary>Angedockte Konsolenausgabe (#581).</summary>
    ConsoleCapture: TAtlasIdeConsoleCapture;
    /// <summary>Stichproben-Profiler (#2057).</summary>
    Profiler: TAtlasIdeDebugProfiler;
    /// <summary>Register „Atlas-Laufzeitbericht“ der Meldungsansicht.</summary>
    RuntimeReportView: TAtlasIdeRuntimeReportView;
    /// <summary>Befehle für Absturz- und Leckberichte (#74).</summary>
    RuntimeReport: TAtlasIdeRuntimeReport;
    /// <summary>Leckbericht am Ende der Sitzung (#1875).</summary>
    Leaks: TAtlasIdeDebugLeaks;
    /// <summary>Schrittfilter (#850).</summary>
    StepFilter: TAtlasIdeDebugStepFilter;
    /// <summary>Gezielt hineinspringen (#836).</summary>
    StepInto: TAtlasIdeStepInto;
    /// <summary>Neue Objekte zum Kontext ADebug; AOwner gibt sie frei.</summary>
    class function New(ADebug: TAtlasDebugContext; AOwner: TAtlasDebugOwner;
      const ABreakpoints: TAtlasDebugBreakpointsObjects; const AStops: TAtlasDebugStopsObjects): TAtlasDebugRunObjects;
      static;
  end;

implementation

{ TAtlasDebugRunObjects }

class function TAtlasDebugRunObjects.New(ADebug: TAtlasDebugContext; AOwner: TAtlasDebugOwner;
  const ABreakpoints: TAtlasDebugBreakpointsObjects; const AStops: TAtlasDebugStopsObjects): TAtlasDebugRunObjects;
begin
  Result.EventLogWindow := TAtlasIdeDebugEventLogWindow.Create(ADebug);
  Result.LeaksWindow := TAtlasIdeDebugLeaksWindow.Create(ADebug);
  Result.LogpointValuesWindow := TAtlasIdeLogpointValuesWindow.Create(ADebug);
  Result.ProfileWindow := TAtlasIdeDebugProfileWindow.Create;
  Result.StepFilterWindow := TAtlasIdeDebugStepFilterWindow.Create(ADebug);
  Result.LogFiles := TAtlasIdeDebugLogFiles.Create(ADebug);
  Result.EventLogFilters := TAtlasIdeEventLogFilters.Create(ADebug);
  Result.EventLogSites := TAtlasIdeEventLogSites.Create(ADebug, Result.EventLogWindow);
  Result.EventLog := TAtlasIdeDebugEventLog.Create(ADebug, Result.EventLogWindow, Result.LogFiles,
    Result.EventLogFilters, Result.EventLogSites);
  Result.LogpointValues := TAtlasIdeLogpointValues.Create(ADebug, Result.EventLog, Result.LogpointValuesWindow,
    ABreakpoints.Logpoints);
  Result.Report := TAtlasIdeDebugReport.Create(ADebug, Result.EventLog, AStops.Exceptions);
  Result.Note := TAtlasIdeDebugNote.Create(ADebug, Result.Report);
  Result.LaunchActive := TAtlasIdeLaunchActive.Create(ADebug);
  Result.LaunchGroups := TAtlasIdeLaunchGroups.Create(ADebug, Result.EventLog, Result.LaunchActive);
  Result.Restart := TAtlasIdeDebugRestart.Create(ADebug);
  Result.Reattach := TAtlasIdeDebugReattach.Create(ADebug);
  Result.ConsoleCapture := TAtlasIdeConsoleCapture.Create(ADebug);
  Result.Profiler := TAtlasIdeDebugProfiler.Create(ADebug, Result.ProfileWindow);
  Result.RuntimeReportView := TAtlasIdeRuntimeReportView.Create(ADebug);
  Result.RuntimeReport := TAtlasIdeRuntimeReport.Create(ADebug, Result.RuntimeReportView);
  Result.Leaks := TAtlasIdeDebugLeaks.Create(ADebug, Result.LeaksWindow, Result.RuntimeReport);
  Result.StepFilter := TAtlasIdeDebugStepFilter.Create(ADebug, Result.StepFilterWindow);
  Result.StepInto := TAtlasIdeStepInto.Create(ADebug);
  AOwner.Own([Result.EventLogWindow, Result.LeaksWindow, Result.LogpointValuesWindow, Result.ProfileWindow,
    Result.StepFilterWindow, Result.LogFiles, Result.EventLogFilters, Result.EventLogSites, Result.EventLog,
    Result.LogpointValues, Result.Report, Result.Note, Result.LaunchActive, Result.LaunchGroups, Result.Restart,
    Result.Reattach, Result.ConsoleCapture, Result.Profiler, Result.RuntimeReportView, Result.RuntimeReport,
    Result.Leaks, Result.StepFilter, Result.StepInto]);
end;

end.
