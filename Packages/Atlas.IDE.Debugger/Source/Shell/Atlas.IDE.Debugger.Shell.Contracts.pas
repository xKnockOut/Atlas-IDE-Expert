/// <summary>Verträge des Moduls Debugger für andere Module.</summary>
/// <remarks>
/// Verträge des Moduls Debugger für andere Module (Modulregel 6), eigene Unit
/// neben Atlas.IDE.Debugger.Shell.Composition: der Bericht über die Debug-Sitzung
/// (IAtlasDebugReportSource, #1276), Ergänzungen zum Wert im Hover
/// (IAtlasDebugValueDetails, #2929), der Halt für „Test daraus anlegen …“
/// (IAtlasDebugStopSource, #1873), die Steuerung für KI-Assistenten
/// (IAtlasDebugControl, #1874) und der Empfänger für bekannte Fehler aus dem Tracker
/// (IAtlasKnownErrorsView, #2460). Alle gehen über den Scope des Moduls und
/// werden beim Abmelden mit ihm gelöst (Regel 4).
/// Dazu die Adapter, die Teile des Moduls über eine Fabrik bekommen (Rollenmatrix:
/// nur die Komposition erzeugt Adapters): Ziel der Debug-Sitzung, Auswertung im
/// Thread und der Speicher des Programms für die Objektzählung.</remarks>
unit Atlas.IDE.Debugger.Shell.Contracts;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Verträge des Debuggers über AScope bereitstellen.</summary>
procedure ProvideDebugContracts(const AScope: IAtlasModuleScope);
/// <summary>Adapter für die Teile des Moduls setzen (Ziel der Debug-Sitzung, Auswertung im Thread, Speicher für
/// die Objektzählung); vor dem ersten Teil.</summary>
procedure UseDebugAdapters;
/// <summary>Beim Abmelden: Auswertung und Speicherzugang lösen.</summary>
procedure ReleaseDebugAdapters;

implementation

uses
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.AssistantControlAdapter,
  Atlas.IDE.Debugger.Debug.Hosting.ReportAdapter,
  Atlas.IDE.Debugger.Debug.Hosting.StopSourceAdapter,
  Atlas.IDE.Debugger.Debug.Hosting.ValueSourceAdapter,
  Atlas.IDE.Debugger.Debug.Hosting.ValueDetailsAdapter,
  Atlas.IDE.Debugger.Debug.Hosting.KnownErrorsViewAdapter,
  Atlas.IDE.Debugger.Debug.Hosting.SessionTargetAdapter,
  Atlas.IDE.Debugger.Debug.Hosting.ThreadEvaluatorAdapter,
  Atlas.IDE.Debugger.Debug.Hosting.ProcessMemoryAdapter,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.ObjectCount,
  Atlas.IDE.Base.Foundation.DebugControl,
  Atlas.IDE.Base.Foundation.KnownErrors,
  Atlas.IDE.Base.Foundation.DebugReport,
  Atlas.IDE.Base.Foundation.DebugStop,
  Atlas.IDE.Base.Foundation.DebugValues;

procedure ProvideDebugContracts(const AScope: IAtlasModuleScope);
begin
  AScope.Provide(IAtlasDebugReportSource, TAtlasIdeDebugReportSource.Create as IAtlasDebugReportSource);
  AScope.Provide(IAtlasDebugStopSource, TAtlasIdeDebugStopSource.Create as IAtlasDebugStopSource);
  AScope.Provide(IAtlasDebugValueSource, TAtlasIdeDebugValueSource.Create as IAtlasDebugValueSource);
  AScope.Provide(IAtlasDebugValueDetails, TAtlasIdeDebugValueDetails.Create as IAtlasDebugValueDetails);
  AScope.Provide(IAtlasDebugControl, TAtlasIdeDebugAssistantControl.Create as IAtlasDebugControl);
  AScope.Provide(IAtlasKnownErrorsView, TAtlasIdeDebugKnownErrorsView.Create as IAtlasKnownErrorsView);
end;

/// <summary>Neue Auswertung im angehaltenen Thread.</summary>
function NewEvaluator: IAtlasDebugEvaluator;
begin
  Result := TAtlasIdeDebugThreadEvaluator.Create;
end;

/// <summary>Speicher des Programms APid zum Lesen öffnen.</summary>
function OpenMemory(APid: Cardinal; out AMemory: IAtlasProcessMemory; out AError: string): Boolean;
begin
  Result := TAtlasIdeProcessMemory.Open(APid, AMemory, AError);
end;

procedure UseDebugAdapters;
begin
  TAtlasIdeDebugSession.UseAdapters(TAtlasIdeDebugTarget.Create, NewEvaluator);
  TAtlasIdeDebugObjectCount.OpenMemory := OpenMemory;
end;

procedure ReleaseDebugAdapters;
begin
  TAtlasIdeDebugObjectCount.OpenMemory := nil;
  TAtlasIdeDebugSession.UseAdapters(nil, nil);
end;

end.
