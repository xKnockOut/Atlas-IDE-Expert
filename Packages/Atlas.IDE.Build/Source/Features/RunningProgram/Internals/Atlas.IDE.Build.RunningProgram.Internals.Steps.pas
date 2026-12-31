/// <summary>Schritt „Laufendes Programm“ der Schrittübersicht aus dem Ausgang des Teilnehmers, ohne Open Tools
/// API.</summary>
/// <remarks>
/// Schritt „Laufendes Programm“ der Schrittübersicht (#2302), ohne Open Tools API: Aus dem Ausgang des Teilnehmers
/// (Atlas.IDE.Build.RunningProgram.Adapters.Participant) wird der Schritt mit Name, Ergebnis und Kurztext. Ohne
/// laufendes Programm meldet der Teilnehmer keinen Schritt.</remarks>
unit Atlas.IDE.Build.RunningProgram.Internals.Steps;

interface

uses
  Atlas.Plugin.Build.Contract.Steps;

type
  TAtlasRunningProgramSteps = class
  public const
    cId = 'runningProgram';
  public
    /// <summary>Das Programm wurde beendet.</summary>
    class function Stopped(const AProgramName: string): TAtlasBuildStep; static;
    /// <summary>Die Rückfrage wurde verneint: Das Programm läuft weiter, der Build läuft wie bisher.</summary>
    class function Kept(const AProgramName: string): TAtlasBuildStep; static;
    /// <summary>Beenden gescheitert; der Compile wurde abgebrochen (AReason steht im Meldungsfenster).</summary>
    class function NotStopped(const AReason: string): TAtlasBuildStep; static;
    /// <summary>Die BPL ist in anderen Prozessen geladen; beendet wird nie. Kein Befund: Der Hinweis steht schon im
    /// Meldungsfenster.</summary>
    class function Package(const AProgramName, AProcessNames: string): TAtlasBuildStep; static;
    /// <summary>Schritt eines Teilnehmers, der nicht lief: nur der Name.</summary>
    class function NotRun: TAtlasBuildStep; static;
  end;

implementation

uses
  Atlas.IDE.Build.RunningProgram.Internals.Texts;

function Make(AResult: TAtlasBuildStepResult; const AText: string): TAtlasBuildStep;
begin
  Result := TAtlasBuildStep.Make(TAtlasRunningProgramSteps.cId,
    TAtlasRunningProgramTexts.Text(TAtlasRunningProgramTextId.StepName), AResult, AText);
end;

class function TAtlasRunningProgramSteps.NotRun: TAtlasBuildStep;
begin
  Result := Make(TAtlasBuildStepResult.Skipped, '');
end;

class function TAtlasRunningProgramSteps.Stopped(const AProgramName: string): TAtlasBuildStep;
begin
  Result := Make(TAtlasBuildStepResult.Passed,
    TAtlasRunningProgramTexts.Fmt(TAtlasRunningProgramTextId.StepStopped, [AProgramName]));
end;

class function TAtlasRunningProgramSteps.Kept(const AProgramName: string): TAtlasBuildStep;
begin
  Result := Make(TAtlasBuildStepResult.Finding,
    TAtlasRunningProgramTexts.Fmt(TAtlasRunningProgramTextId.StepKept, [AProgramName]));
end;

class function TAtlasRunningProgramSteps.NotStopped(const AReason: string): TAtlasBuildStep;
begin
  Result := Make(TAtlasBuildStepResult.Cancelled, AReason);
end;

class function TAtlasRunningProgramSteps.Package(const AProgramName, AProcessNames: string): TAtlasBuildStep;
begin
  Result := Make(TAtlasBuildStepResult.Passed,
    TAtlasRunningProgramTexts.Fmt(TAtlasRunningProgramTextId.StepPackage, [AProgramName, AProcessNames]));
end;

end.
