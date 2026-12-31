/// <summary>Teilnehmer an den Compile-Ereignissen, der nach einem Abbruch vor dem Compile den Ablauf zeigt
/// (#2302).</summary>
/// <remarks>Die Ansicht der Schritte (Entscheidungen in Atlas.IDE.BuildPipeline.Pipeline.Providers.StepOverview) und
/// die Ausgabe ins Meldungsfenster (Atlas.IDE.BuildPipeline.Pipeline.Hosting.Summary) reicht die Shell herein. Bricht
/// nie ab. Nur im Hauptthread.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Adapters.StepOverview;

interface

uses
  Atlas.Plugin.Build.Events,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.StepOverview;

type
  /// <summary>Zeigt den Ablauf eines abgebrochenen Builds. Die Ausgabe reiht er in den Hauptthread ein: Base schreibt
  /// seine Meldung nach dem Ereignis.</summary>
  TAtlasStepOverviewParticipant = class(TAtlasCompileParticipant)
  private
    FViewOf: TAtlasStepViewOfFunc;
    FShow: TAtlasStepShowProc;
  public
    /// <summary>AViewOf liefert die Ansicht der Schritte zu einem Projekt, AShow zeigt sie.</summary>
    constructor Create(const AViewOf: TAtlasStepViewOfFunc; const AShow: TAtlasStepShowProc);
    procedure CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string); override;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread;

constructor TAtlasStepOverviewParticipant.Create(const AViewOf: TAtlasStepViewOfFunc; const AShow: TAtlasStepShowProc);
begin
  inherited Create;
  FViewOf := AViewOf;
  FShow := AShow;
end;

procedure TAtlasStepOverviewParticipant.CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string);
var
  mView: TAtlasStepView;
  mShow: TAtlasStepShowProc;
begin
  mView := FViewOf(AProject);
  if not mView.Shown then
  begin
    Exit;
  end;
  // Der Eintrag darf den Teilnehmer überleben und hält deshalb nur die Ausgabe, nicht Self.
  mShow := FShow;
  // Base schreibt seine Meldung nach dem Ereignis; der Ablauf gehört darunter.
  TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
    procedure
    begin
      mShow(mView);
    end);
end;

end.
