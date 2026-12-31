/// <summary>Hörer auf bewertete Bauten für die Regellücken: reicht die Meldungen echter Bauten weiter, die
/// Hintergrundprüfung nicht.</summary>
/// <remarks>
/// Hörer auf bewertete Bauten (#3933): erfüllt IAtlasBuildVerdictListener (Atlas.Plugin.Build.Contract) und reicht die
/// Compilermeldungen an den Abgleich der Regellücken weiter. Die Hintergrundprüfung von Atlas zählt nicht: Sie läuft
/// beim Tippen, ihre Meldungen gehören zu halbfertigem Text. Die Shell meldet den Hörer über den Scope des Moduls an
/// und löst ihn wieder (Regel 4).</remarks>
unit Atlas.IDE.Build.RuleGaps.Adapters.Listener;

interface

uses
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.RuleGaps.Contract;

type
  TAtlasRuleGapBuildListener = class(TInterfacedObject, IAtlasBuildVerdictListener)
  private
    FSink: TAtlasRuleGapSink;
  public
    /// <summary>Merkt, wohin die Meldungen eines Baus gehen.</summary>
    constructor Create(const ASink: TAtlasRuleGapSink);
    /// <inheritdoc/>
    procedure BuildEvaluated(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      const AVerdict: TAtlasBuildVerdict);
  end;

implementation

{ TAtlasRuleGapBuildListener }

constructor TAtlasRuleGapBuildListener.Create(const ASink: TAtlasRuleGapSink);
begin
  inherited Create;
  FSink := ASink;
end;

procedure TAtlasRuleGapBuildListener.BuildEvaluated(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; const AVerdict: TAtlasBuildVerdict);
begin
  if not AProject.Background and Assigned(FSink) then
  begin
    FSink(AMessages);
  end;
end;

end.
