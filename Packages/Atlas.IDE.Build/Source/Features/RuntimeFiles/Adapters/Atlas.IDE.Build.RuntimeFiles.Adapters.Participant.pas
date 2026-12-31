/// <summary>Teilnehmer an den Compile-Ereignissen: meldet Laufzeitdateien nach einem Release-Build.</summary>
/// <remarks>
/// Laufzeitdateien ermitteln (#573): Nach einem erfolgreichen Release-Build des Benutzers
/// (build.runtimeFilesAfterRelease) stößt der Teilnehmer die Meldung an, was fehlt. Hintergrundläufe, Aufträge, reine
/// Prüfungen und andere Konfigurationen zählen nicht. Einstellung und Meldung kommen als Methodenreferenzen. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Build.RuntimeFiles.Adapters.Participant;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.Build.RuntimeFiles.Contract;

type
  /// <summary>Teilnehmer an den Compile-Ereignissen; diese übernehmen ihn.</summary>
  TAtlasRuntimeFilesParticipant = class(TAtlasCompileParticipant)
  private
    FWanted: TFunc<Boolean>;
    FAfterRelease: TAtlasRuntimeFilesAfterRelease;
    /// <summary>Ein Release-Build des Benutzers (kein Hintergrundlauf, kein Auftrag)?</summary>
    class function Applies(const AProject: TAtlasCompileProject): Boolean; static;
  public
    /// <summary>AWanted liefert den jetzigen Stand der Einstellung, AAfterRelease meldet das Ergebnis.</summary>
    constructor Create(const AWanted: TFunc<Boolean>; const AAfterRelease: TAtlasRuntimeFilesAfterRelease);
    /// <inheritdoc/>
    procedure ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean; ADurationMs: Int64);
      override;
  end;

implementation

const
  cReleaseConfig = 'Release';

{ TAtlasRuntimeFilesParticipant }

constructor TAtlasRuntimeFilesParticipant.Create(const AWanted: TFunc<Boolean>;
  const AAfterRelease: TAtlasRuntimeFilesAfterRelease);
begin
  inherited Create;
  FWanted := AWanted;
  FAfterRelease := AAfterRelease;
end;

class function TAtlasRuntimeFilesParticipant.Applies(const AProject: TAtlasCompileProject): Boolean;
begin
  Result := not AProject.Background and (AProject.RequestedBy = '') and
    (AProject.Kind in [TAtlasCompileKind.Make, TAtlasCompileKind.Build]) and
    SameText(AProject.Configuration, cReleaseConfig);
end;

procedure TAtlasRuntimeFilesParticipant.ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
  ADurationMs: Int64);
begin
  if ASucceeded and FWanted() and Applies(AProject) then
  begin
    FAfterRelease(AProject.FileName, AProject.Configuration, AProject.Platform);
  end;
end;

end.
