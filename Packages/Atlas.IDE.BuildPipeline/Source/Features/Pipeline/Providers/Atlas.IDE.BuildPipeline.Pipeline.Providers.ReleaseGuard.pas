/// <summary>Entscheidungen des Release-Wächters (#533) für die Shell, ohne laufenden Build.</summary>
/// <remarks>Dieselben Prüfungen, die der Teilnehmer an den Compile-Ereignissen vor dem Build
/// ausführt (Atlas.IDE.BuildPipeline.Pipeline.Internals.ReleaseGuard).</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Providers.ReleaseGuard;

interface

uses
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard;

type
  /// <summary>Setzt IAtlasReleaseGuard mit den Entscheidungen des Features um.</summary>
  TAtlasReleaseGuardDecisions = class(TInterfacedObject, IAtlasReleaseGuard)
  public
    /// <summary>Gilt AConfiguration mit den Einstellungen AConfig als Release?</summary>
    function IsRelease(const AConfig: TAtlasReleaseConfig; const AConfiguration: string): Boolean;
    /// <summary>Alle Verstöße der in AConfig eingeschalteten Prüfungen.</summary>
    function Evaluate(const AConfig: TAtlasReleaseConfig; const AOptions: TAtlasReleaseOptions):
      TAtlasReleaseFindings;
    /// <summary>Ausgabeordner mit eingesetztem $(Platform) und $(Config), ohne „.\“ vorn und „\“ hinten; "." für den
    /// Projektordner.</summary>
    function ResolveFolder(const AFolder, AConfiguration, APlatform: string): string;
  end;

implementation

uses
  Atlas.IDE.BuildPipeline.Pipeline.Internals.ReleaseGuard;

{ TAtlasReleaseGuardDecisions }

function TAtlasReleaseGuardDecisions.IsRelease(const AConfig: TAtlasReleaseConfig;
  const AConfiguration: string): Boolean;
begin
  Result := TAtlasReleaseSettings.From(AConfig).IsRelease(AConfiguration);
end;

function TAtlasReleaseGuardDecisions.Evaluate(const AConfig: TAtlasReleaseConfig; const AOptions: TAtlasReleaseOptions):
  TAtlasReleaseFindings;
begin
  Result := TAtlasReleaseGuard.Evaluate(TAtlasReleaseSettings.From(AConfig), AOptions);
end;

function TAtlasReleaseGuardDecisions.ResolveFolder(const AFolder, AConfiguration, APlatform: string): string;
begin
  Result := TAtlasReleaseGuard.ResolveFolder(AFolder, AConfiguration, APlatform);
end;


end.
