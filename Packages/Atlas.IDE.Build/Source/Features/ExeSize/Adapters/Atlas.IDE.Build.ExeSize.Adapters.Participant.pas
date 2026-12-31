/// <summary>Teilnehmer an den Compile-Ereignissen: meldet nach einem Build des Benutzers die Größe der exe.</summary>
/// <remarks>
/// Größe der exe nach Units (#559): Nach einem erfolgreichen Build des Benutzers (build.analyzeExeSize) stößt der
/// Teilnehmer die Meldung mit der Größe und der größten Zunahme an. Hintergrundläufe, Aufträge und reine Prüfungen
/// zählen nicht. Einstellung und Meldung kommen als Methodenreferenzen. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.ExeSize.Adapters.Participant;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.Build.ExeSize.Contract;

type
  /// <summary>Teilnehmer an den Compile-Ereignissen; diese übernehmen ihn.</summary>
  TAtlasExeSizeParticipant = class(TAtlasCompileParticipant)
  private
    FWanted: TFunc<Boolean>;
    FAfterBuild: TAtlasExeSizeAfterBuild;
    /// <summary>Ein Build des Benutzers (kein Hintergrundlauf, kein Auftrag), der das Programm neu erzeugt?</summary>
    class function Applies(const AProject: TAtlasCompileProject): Boolean; static;
  public
    /// <summary>AWanted liefert den jetzigen Stand der Einstellung, AAfterBuild meldet das Ergebnis.</summary>
    constructor Create(const AWanted: TFunc<Boolean>; const AAfterBuild: TAtlasExeSizeAfterBuild);
    /// <inheritdoc/>
    procedure ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean; ADurationMs: Int64);
      override;
  end;

implementation

{ TAtlasExeSizeParticipant }

constructor TAtlasExeSizeParticipant.Create(const AWanted: TFunc<Boolean>;
  const AAfterBuild: TAtlasExeSizeAfterBuild);
begin
  inherited Create;
  FWanted := AWanted;
  FAfterBuild := AAfterBuild;
end;

class function TAtlasExeSizeParticipant.Applies(const AProject: TAtlasCompileProject): Boolean;
begin
  Result := not AProject.Background and (AProject.RequestedBy = '') and
    (AProject.Kind in [TAtlasCompileKind.Make, TAtlasCompileKind.Build]);
end;

procedure TAtlasExeSizeParticipant.ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
  ADurationMs: Int64);
begin
  if ASucceeded and FWanted() and Applies(AProject) then
  begin
    FAfterBuild(AProject.FileName, AProject.Configuration, AProject.Platform);
  end;
end;

end.
