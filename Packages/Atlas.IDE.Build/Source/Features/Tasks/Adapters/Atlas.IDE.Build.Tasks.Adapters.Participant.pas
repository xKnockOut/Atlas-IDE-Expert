/// <summary>Teilnehmer der Projektaufgaben an den Compile-Ereignissen: Aufgaben vor dem Build.</summary>
/// <remarks>
/// Fragt vor jedem Compile den Läufer (IAtlasTaskRunner.BeforeCompile, tasks.beforeBuild, #900) und meldet, was der
/// Build mit den Aufgaben tat, als Schritt der Schrittübersicht (#2302). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Tasks.Adapters.Participant;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.Build.Tasks.Contract.Runner;

type
  /// <summary>Gibt CancelCompile an die Aufgaben weiter und merkt deren Schritt für StepReport.</summary>
  TAtlasTaskParticipant = class(TAtlasCompileParticipant)
  private
    FGet: TFunc<IAtlasTaskRunner>;
    FStep: TAtlasBuildStep;
  public
    /// <summary>AGet liefert den Läufer; liefert es nil, tut der Teilnehmer nichts.</summary>
    constructor Create(const AGet: TFunc<IAtlasTaskRunner>);
    /// <inheritdoc/>
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean; override;
    /// <inheritdoc/>
    function StepReport(const AProject: TAtlasCompileProject; ARan: Boolean; out AStep: TAtlasBuildStep): Boolean;
      override;
  end;

implementation

{ TAtlasTaskParticipant }

constructor TAtlasTaskParticipant.Create(const AGet: TFunc<IAtlasTaskRunner>);
begin
  inherited Create;
  FGet := AGet;
end;

function TAtlasTaskParticipant.CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean;
var
  mTasks: IAtlasTaskRunner;
begin
  AReason := '';
  FStep := Default(TAtlasBuildStep);
  mTasks := FGet();
  Result := (mTasks <> nil) and mTasks.BeforeCompile(AProject, True, AReason, FStep);
end;

function TAtlasTaskParticipant.StepReport(const AProject: TAtlasCompileProject; ARan: Boolean;
  out AStep: TAtlasBuildStep): Boolean;
var
  mTasks: IAtlasTaskRunner;
  mReason: string;
begin
  AStep := FStep;
  FStep := Default(TAtlasBuildStep);
  mTasks := FGet();
  if not ARan and (mTasks <> nil) then
  begin
    mTasks.BeforeCompile(AProject, False, mReason, AStep);
  end;
  Result := AStep.Id <> '';
end;

end.
