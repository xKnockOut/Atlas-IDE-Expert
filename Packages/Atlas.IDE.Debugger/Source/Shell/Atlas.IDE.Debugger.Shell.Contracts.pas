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
/// Die Klassen hinter den Verträgen liegen in den Adapters des Features und bekommen hier ihre IDE-Seite (Hosting)
/// und ihre Logik (Providers).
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
  Atlas.IDE.Debugger.Debug.Contract.AssistantControl,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Contract.Note,
  Atlas.IDE.Debugger.Debug.Contract.ReportAccess,
  Atlas.IDE.Debugger.Debug.Contract.StopAccess,
  Atlas.IDE.Debugger.Debug.Contract.ValueAccess,
  Atlas.IDE.Debugger.Debug.Providers.AssistantControl,
  Atlas.IDE.Debugger.Debug.Providers.CallStack,
  Atlas.IDE.Debugger.Debug.Providers.Note,
  Atlas.IDE.Debugger.Debug.Adapters.AssistantControl,
  Atlas.IDE.Debugger.Debug.Adapters.ReportSource,
  Atlas.IDE.Debugger.Debug.Adapters.StopSource,
  Atlas.IDE.Debugger.Debug.Adapters.ValueSource,
  Atlas.IDE.Debugger.Debug.Adapters.ValueDetails,
  Atlas.IDE.Debugger.Debug.Adapters.KnownErrorsView,
  Atlas.IDE.Debugger.Debug.Hosting.AssistantSession,
  Atlas.IDE.Debugger.Debug.Hosting.ReportAccess,
  Atlas.IDE.Debugger.Debug.Hosting.StopAccess,
  Atlas.IDE.Debugger.Debug.Hosting.ValueAccess,
  Atlas.IDE.Debugger.Debug.Hosting.KnownErrors,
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

/// <summary>Die Exception-Leiste fragt für den gezeigten Halt erneut nach bekannten Fehlern.</summary>
procedure KnownErrorsChanged;
begin
  TAtlasIdeDebugKnownErrors.Changed;
end;

/// <summary>Halt der Sitzung und Steuerung für KI-Assistenten; beide lesen denselben Halt.</summary>
procedure ProvideStopContracts(const AScope: IAtlasModuleScope);
var
  mAccess: IAtlasDebugStopAccess;
begin
  mAccess := TAtlasIdeDebugStopAccess.Create;
  AScope.Provide(IAtlasDebugStopSource, TAtlasDebugStopSourceAdapter.Create(mAccess,
    TAtlasDebugCallStackLogic.Create as IAtlasDebugCallStackLogic) as IAtlasDebugStopSource);
  AScope.Provide(IAtlasDebugControl, TAtlasDebugAssistantControlAdapter.Create(
    TAtlasIdeDebugAssistantSession.Create as IAtlasDebugAssistantSession, mAccess,
    TAtlasDebugAssistantControlLogic.Create as IAtlasDebugAssistantControlLogic) as IAtlasDebugControl);
end;

/// <summary>Werte im Hover und ihre Ergänzungen.</summary>
procedure ProvideValueContracts(const AScope: IAtlasModuleScope);
begin
  AScope.Provide(IAtlasDebugValueSource, TAtlasDebugValueSourceAdapter.Create(
    TAtlasIdeDebugValueAccess.Create as IAtlasDebugValueAccess) as IAtlasDebugValueSource);
  AScope.Provide(IAtlasDebugValueDetails, TAtlasDebugValueDetailsAdapter.Create(
    TAtlasIdeDebugHoverAccess.Create as IAtlasDebugHoverAccess,
    TAtlasIdeDebugHoverAccess.Parts) as IAtlasDebugValueDetails);
end;

procedure ProvideDebugContracts(const AScope: IAtlasModuleScope);
begin
  AScope.Provide(IAtlasDebugReportSource, TAtlasDebugReportSourceAdapter.Create(
    TAtlasIdeDebugReportAccess.Create as IAtlasDebugReportAccess,
    TAtlasDebugNoteLogic.Create as IAtlasDebugNoteLogic) as IAtlasDebugReportSource);
  ProvideStopContracts(AScope);
  ProvideValueContracts(AScope);
  AScope.Provide(IAtlasKnownErrorsView,
    TAtlasDebugKnownErrorsViewAdapter.Create(KnownErrorsChanged) as IAtlasKnownErrorsView);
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
