/// <summary>Teilnehmer der Versionsinfo an den Compile-Ereignissen: nach einem Build die Buildnummer.</summary>
/// <remarks>
/// Meldet fertige Make und Build an den Rückruf (#790), aber nur die des Benutzers (auch „Bauen“ auf der Startseite)
/// und die eines KI-Assistenten. Hintergrundprüfung, Bauen beim Öffnen, Matrix, Testläufe, Fehlerbehebung und jeder
/// andere Auftraggeber zählen nicht (#4569). Ob und wie die Buildnummer steigt, entscheidet erst der Kern nach der
/// Einstellung dialogs.versionInfo.autoIncrement. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.VersionInfo.Adapters.Participant;

interface

uses
  Atlas.Plugin.Build.Events,
  Atlas.IDE.Build.VersionInfo.Contract;

type
  /// <summary>Lässt nach jedem Build des Benutzers oder eines KI-Assistenten die Buildnummer erhöhen.</summary>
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

uses
  System.StrUtils;

const
  /// <summary>Auftraggeber (RequestedBy der Compile-Ereignisse), deren Builds zählen: der Benutzer in der IDE, ein
  /// KI-Assistent und „Bauen“ auf der Startseite. Ein neuer Auftraggeber zählt erst, wenn er hier steht.</summary>
  cCountedRequesters: array[0..2] of string = ('', 'mcp', 'welcome');

{ TAtlasVersionInfoParticipant }

constructor TAtlasVersionInfoParticipant.Create(const ABuilt: TAtlasVersionBuilt);
begin
  inherited Create;
  FBuilt := ABuilt;
end;

procedure TAtlasVersionInfoParticipant.ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
  ADurationMs: Int64);
begin
  if AProject.Background or not MatchText(AProject.RequestedBy, cCountedRequesters) or
    not (AProject.Kind in [TAtlasCompileKind.Make, TAtlasCompileKind.Build]) then
  begin
    Exit;
  end;
  FBuilt(AProject.FileName, AProject.Configuration, AProject.Platform, ASucceeded);
end;

end.
