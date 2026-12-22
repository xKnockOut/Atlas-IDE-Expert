unit Atlas.IDE.BuildPipeline.Pipeline.ReleaseBuildEvents;

interface

uses
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard;

const
  cReleaseBuildEventsRule = 'release-build-events';

type
  TAtlasReleaseBuildEvents = class
  public
    class function Findings(const AOptions: TAtlasReleaseOptions): TAtlasReleaseFindings; static;
  end;

implementation

class function TAtlasReleaseBuildEvents.Findings(const AOptions: TAtlasReleaseOptions): TAtlasReleaseFindings;
begin
  Result := nil;
end;

end.
