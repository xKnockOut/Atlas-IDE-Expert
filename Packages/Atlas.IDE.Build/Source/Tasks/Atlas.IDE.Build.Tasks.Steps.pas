/// <summary>Schritt „Aufgaben vor dem Build“ der Schrittübersicht, ohne Open Tools API.</summary>
/// <remarks>
/// Schritt „Aufgaben vor dem Build“ der Schrittübersicht (#2302), ohne Open Tools API: Aus der Entscheidung vor dem
/// Compile (Atlas.IDE.Build.Tasks.PreBuild) wird der Schritt mit Name, Ergebnis, Kurztext und Stufe. Die Aufgaben
/// selbst laufen im Hintergrund; der Schritt meldet, was der Build daraufhin tat, nicht ihr Ergebnis (das steht im
/// Register „Atlas-Aufgaben“). Ohne Aufgaben meldet der Teilnehmer nichts.</remarks>
unit Atlas.IDE.Build.Tasks.Steps;

interface

uses
  Atlas.Plugin.Build.Steps,
  Atlas.IDE.Build.Tasks.PreBuild;

type
  TAtlasTaskSteps = class
  public const
    cId = 'tasks';
  public
    /// <summary>Schritt zur Entscheidung AAction (ANames: Namen der Aufgaben, durch Komma getrennt); False ohne
    /// Entscheidung (None).</summary>
    class function Decision(AAction: TAtlasTaskPreBuildAction; const ANames: string;
      out AStep: TAtlasBuildStep): Boolean; static;
    /// <summary>Schritt eines Teilnehmers, der nicht lief: nur der Name.</summary>
    class function NotRun: TAtlasBuildStep; static;
  end;

implementation

uses
  Atlas.IDE.Build.Tasks.Texts;

const
  cWarn = 'warn';
  cBlock = 'block';

class function TAtlasTaskSteps.NotRun: TAtlasBuildStep;
begin
  Result := TAtlasBuildStep.Make(cId, TAtlasTasksTexts.Text(TAtlasTasksTextId.StepName),
    TAtlasBuildStepResult.Skipped, '');
end;

class function TAtlasTaskSteps.Decision(AAction: TAtlasTaskPreBuildAction; const ANames: string;
  out AStep: TAtlasBuildStep): Boolean;
begin
  AStep := NotRun;
  Result := AAction <> TAtlasTaskPreBuildAction.None;
  AStep.Result := TAtlasBuildStepResult.Passed;
  AStep.Detail := cBlock;
  case AAction of
    TAtlasTaskPreBuildAction.StartWarn:
      begin
        AStep.Text := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.StepStarted, [ANames]);
        AStep.Detail := cWarn;
      end;
    TAtlasTaskPreBuildAction.StartAndCancel:
      begin
        AStep.Text := TAtlasTasksTexts.Fmt(TAtlasTasksTextId.StepBlocked, [ANames]);
        AStep.Result := TAtlasBuildStepResult.Cancelled;
      end;
    TAtlasTaskPreBuildAction.Busy:
      begin
        AStep.Text := TAtlasTasksTexts.Text(TAtlasTasksTextId.StepBusy);
        AStep.Result := TAtlasBuildStepResult.Cancelled;
      end;
    TAtlasTaskPreBuildAction.Passed:
      AStep.Text := TAtlasTasksTexts.Text(TAtlasTasksTextId.StepPassed);
    TAtlasTaskPreBuildAction.None: ;
  end;
end;

end.
