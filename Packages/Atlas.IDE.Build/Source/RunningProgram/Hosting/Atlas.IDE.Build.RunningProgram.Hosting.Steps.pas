unit Atlas.IDE.Build.RunningProgram.Hosting.Steps;

// Schritt „Laufendes Programm“ der Schrittübersicht (#2302), ohne Open Tools API: Aus dem Ausgang des Teilnehmers
// (Atlas.IDE.Build.RunningProgram.Composition) wird der Schritt mit Name, Ergebnis und Kurztext. Ohne laufendes
// Programm meldet der Teilnehmer keinen Schritt.

interface

uses
  Atlas.Plugin.Build.Steps,
  Atlas.IDE.Build.RunningProgram.Plan;

type
  TAtlasRunningProgramSteps = class
  public const
    cId = 'runningProgram';
  public
    /// <summary>Das Programm wurde beendet.</summary>
    class function Stopped(const APlan: TAtlasRunningProgramPlan): TAtlasBuildStep; static;
    /// <summary>Die Rückfrage wurde verneint: Das Programm läuft weiter, der Build läuft wie bisher.</summary>
    class function Kept(const APlan: TAtlasRunningProgramPlan): TAtlasBuildStep; static;
    /// <summary>Beenden gescheitert; der Compile wurde abgebrochen (AReason steht im Meldungsfenster).</summary>
    class function NotStopped(const AReason: string): TAtlasBuildStep; static;
    /// <summary>Die BPL ist in anderen Prozessen geladen; beendet wird nie. Kein Befund: Der Hinweis steht schon im
    /// Meldungsfenster.</summary>
    class function Package(const APlan: TAtlasRunningProgramPlan): TAtlasBuildStep; static;
    /// <summary>Schritt eines Teilnehmers, der nicht lief: nur der Name.</summary>
    class function NotRun: TAtlasBuildStep; static;
  end;

implementation

uses
  Atlas.IDE.Build.RunningProgram.Hosting.Texts;

function Make(AResult: TAtlasBuildStepResult; const AText: string): TAtlasBuildStep;
begin
  Result := TAtlasBuildStep.Make(TAtlasRunningProgramSteps.cId,
    TAtlasRunningProgramTexts.Text(TAtlasRunningProgramTextId.StepName), AResult, AText);
end;

class function TAtlasRunningProgramSteps.NotRun: TAtlasBuildStep;
begin
  Result := Make(TAtlasBuildStepResult.Skipped, '');
end;

class function TAtlasRunningProgramSteps.Stopped(const APlan: TAtlasRunningProgramPlan): TAtlasBuildStep;
begin
  Result := Make(TAtlasBuildStepResult.Passed,
    TAtlasRunningProgramTexts.Fmt(TAtlasRunningProgramTextId.StepStopped, [APlan.ProgramName]));
end;

class function TAtlasRunningProgramSteps.Kept(const APlan: TAtlasRunningProgramPlan): TAtlasBuildStep;
begin
  Result := Make(TAtlasBuildStepResult.Finding,
    TAtlasRunningProgramTexts.Fmt(TAtlasRunningProgramTextId.StepKept, [APlan.ProgramName]));
end;

class function TAtlasRunningProgramSteps.NotStopped(const AReason: string): TAtlasBuildStep;
begin
  Result := Make(TAtlasBuildStepResult.Cancelled, AReason);
end;

class function TAtlasRunningProgramSteps.Package(const APlan: TAtlasRunningProgramPlan): TAtlasBuildStep;
begin
  Result := Make(TAtlasBuildStepResult.Passed,
    TAtlasRunningProgramTexts.Fmt(TAtlasRunningProgramTextId.StepPackage, [APlan.ProgramName, APlan.ProcessNames]));
end;

end.
