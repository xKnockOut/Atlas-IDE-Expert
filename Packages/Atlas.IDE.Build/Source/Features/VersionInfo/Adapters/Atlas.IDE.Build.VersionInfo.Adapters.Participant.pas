/// <summary>Teilnehmer der Versionsinfo an den Compile-Ereignissen: nach einem Build die Buildnummer.</summary>
/// <remarks>
/// Meldet jeden fertigen Make und Build an den Rückruf (#790), außer der Hintergrundprüfung und dem Bauen beim Öffnen;
/// ob und wie die Buildnummer steigt, entscheidet erst der Kern nach der Einstellung dialogs.versionInfo.autoIncrement.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.VersionInfo.Adapters.Participant;

interface

uses
  Atlas.Plugin.Build.Events,
  Atlas.IDE.Build.VersionInfo.Contract;

type
  /// <summary>Lässt nach jedem Build des Benutzers die Buildnummer erhöhen.</summary>
  TAtlasVersionInfoParticipant = class(TAtlasCompileParticipant)
  private
    FBuilt: TAtlasVersionBuilt;
  public
    /// <summary>Teilnehmer, der fertige Builds an ABuilt meldet.</summary>
    constructor Create(const ABuilt: TAtlasVersionBuilt);
    /// <inheritdoc/>
    procedure ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
      ADurationMs: Int64); override;
  end;

implementation

const
  /// <summary>Auftraggeber des Bauens beim Öffnen (RequestedBy der Compile-Ereignisse).</summary>
  cRequestedByOpen = 'open';

{ TAtlasVersionInfoParticipant }

constructor TAtlasVersionInfoParticipant.Create(const ABuilt: TAtlasVersionBuilt);
begin
  inherited Create;
  FBuilt := ABuilt;
end;

procedure TAtlasVersionInfoParticipant.ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
  ADurationMs: Int64);
begin
  // Nur Builds des Benutzers (oder eines KI-Assistenten): nicht Atlas' eigene Hintergrundprüfung, nicht Code Insight
  // und nicht das Bauen beim Öffnen, das bei jedem Öffnen die Nummer hochzählen würde.
  if AProject.Background or (AProject.RequestedBy = cRequestedByOpen) or
    not (AProject.Kind in [TAtlasCompileKind.Make, TAtlasCompileKind.Build]) then
  begin
    Exit;
  end;
  FBuilt(AProject.FileName, AProject.Configuration, AProject.Platform, ASucceeded);
end;

end.
