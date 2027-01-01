/// <summary>Zusammenbau der Verträge, die der Debugger anderen Modulen bietet.</summary>
/// <remarks>
/// Gibt den Adapters des Features ihre IDE-Seite (Hosting) und ihre Logik (Providers): Bericht (#1276), Halt (#1873),
/// Werte und Ergänzungen im Hover (#2929), Steuerung für KI-Assistenten (#1874) und Empfänger für bekannte Fehler
/// (#2460). Halt und Steuerung lesen denselben Halt. Atlas.IDE.Debugger.Shell.Contracts stellt sie über den Scope
/// des Moduls bereit.</remarks>
unit Atlas.IDE.Debugger.Debug.Composition.Contracts;

interface

uses
  Atlas.IDE.Base.Foundation.DebugControl,
  Atlas.IDE.Base.Foundation.KnownErrors,
  Atlas.IDE.Base.Foundation.DebugReport,
  Atlas.IDE.Base.Foundation.DebugStop,
  Atlas.IDE.Base.Foundation.DebugValues,
  Atlas.IDE.Debugger.Debug.Composition.Objects;

type
  /// <summary>Verträge des Debuggers für andere Module.</summary>
  TAtlasDebugContracts = record
    Report: IAtlasDebugReportSource;
    Stop: IAtlasDebugStopSource;
    Control: IAtlasDebugControl;
    Values: IAtlasDebugValueSource;
    Details: IAtlasDebugValueDetails;
    KnownErrors: IAtlasKnownErrorsView;
    /// <summary>Alle Verträge, neu angelegt, zu den Objekten AObjects; sie müssen die Verträge überleben.</summary>
    class function New(AObjects: TAtlasDebugObjects): TAtlasDebugContracts; static;
  end;

implementation

uses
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
  Atlas.IDE.Debugger.Debug.Hosting.ValueAccess;

{ TAtlasDebugContracts }

class function TAtlasDebugContracts.New(AObjects: TAtlasDebugObjects): TAtlasDebugContracts;
var
  mAccess: IAtlasDebugStopAccess;
begin
  Result.Report := TAtlasDebugReportSourceAdapter.Create(TAtlasIdeDebugReportAccess.Create(AObjects.Context,
    AObjects.Stops.Exceptions, AObjects.Run.Report) as IAtlasDebugReportAccess,
    TAtlasDebugNoteLogic.Create as IAtlasDebugNoteLogic);
  mAccess := TAtlasIdeDebugStopAccess.Create(AObjects.Context, AObjects.Stops.Exceptions);
  Result.Stop := TAtlasDebugStopSourceAdapter.Create(mAccess,
    TAtlasDebugCallStackLogic.Create as IAtlasDebugCallStackLogic);
  Result.Control := TAtlasDebugAssistantControlAdapter.Create(
    TAtlasIdeDebugAssistantSession.Create(AObjects.Context, AObjects.Breakpoints.BreakpointCheck,
      AObjects.Values.Variables, AObjects.Breakpoints.RunTo) as IAtlasDebugAssistantSession, mAccess,
    TAtlasDebugAssistantControlLogic.Create as IAtlasDebugAssistantControlLogic);
  Result.Values := TAtlasDebugValueSourceAdapter.Create(TAtlasIdeDebugValueAccess.Create as IAtlasDebugValueAccess);
  Result.Details := TAtlasDebugValueDetailsAdapter.Create(TAtlasIdeDebugHoverAccess.Create(AObjects.Values.HoverTree,
    AObjects.Values.Unavailable, AObjects.Values.Evaluate.Decoration) as IAtlasDebugHoverAccess,
    TAtlasIdeDebugHoverAccess.Parts(AObjects.Values.EditValue, AObjects.Values.HoverTree, AObjects.Values.ObjectMarks,
      AObjects.Values.Pins));
  Result.KnownErrors := TAtlasDebugKnownErrorsViewAdapter.Create(
    procedure
    begin
      // Die Exception-Leiste fragt für den gezeigten Halt erneut nach bekannten Fehlern.
      AObjects.Stops.KnownErrors.Changed;
    end);
end;

end.
