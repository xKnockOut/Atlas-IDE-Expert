/// <summary>Texte zur Versionsquelle des Release-Wächters: Herkunft der Version und Grund, wenn sie fehlt.</summary>
/// <remarks>
/// Texte zur Versionsquelle des Release-Wächters (#2642): Herkunft der Version („Konstante X“, „Tag v1.2“) und der
/// Grund, wenn sie sich nicht bestimmen lässt. Die Konstante fragt
/// Atlas.IDE.BuildPipeline.Pipeline.Providers.ReleaseConstant beim Server ab, die Entscheidung trifft
/// Atlas.IDE.BuildPipeline.Pipeline.Providers.ReleaseVersion.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.ReleaseVersionTexts;

interface

uses
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard;

type
  /// <summary>Anzeigetexte zu einer aufgelösten Version.</summary>
  TAtlasReleaseVersionTexts = class
  public
    /// <summary>Herkunft der Version in der Meldung: „Konstante X“ bzw. „Tag v1.2“.</summary>
    class function OriginText(const AVersion: TAtlasResolvedVersion): string; static;
    /// <summary>Grund, warum die Version nicht bestimmbar ist; '' ohne Problem.</summary>
    class function ProblemText(const AVersion: TAtlasResolvedVersion): string; static;
  end;

implementation

uses
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Texts;

class function TAtlasReleaseVersionTexts.OriginText(const AVersion: TAtlasResolvedVersion): string;
begin
  if AVersion.IsTag then
  begin
    Result := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.ReleaseOriginTag, [AVersion.Name]);
  end
  else
  begin
    Result := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.ReleaseOriginConstant, [AVersion.Name]);
  end;
end;

/// <summary>Text des Servers; ohne Text (Zeitlimit, Verbindung weg) „keine Antwort“.</summary>
function ServerReason(const AText: string): string;
begin
  Result := AText;
  if Result = '' then
  begin
    Result := TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.ReleaseVersionNoServer);
  end;
end;

class function TAtlasReleaseVersionTexts.ProblemText(const AVersion: TAtlasResolvedVersion): string;
begin
  case AVersion.Problem of
    TAtlasVersionProblem.ServerMissing:
      Result := TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.ReleaseVersionNoServer);
    TAtlasVersionProblem.ConstantFailed:
      Result := ServerReason(AVersion.Detail);
    TAtlasVersionProblem.NoTag:
      Result := TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.ReleaseVersionNoTag);
    TAtlasVersionProblem.NoNumber:
      Result := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.ReleaseVersionNoNumber, [AVersion.Detail]);
  else
    Result := '';
  end;
end;

end.
