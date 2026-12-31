/// <summary>Teilnehmer des sauberen Neubaus an den Compile-Ereignissen.</summary>
/// <remarks>
/// Fragt vor jedem Compile den Ablauf (IAtlasRebuild), ob er abbrechen soll, stellt nach dem Abbruch die Rückfrage und
/// lässt nach dem Build den Stand speichern (#569). Konfiguration und Plattform, die das Ereignis nicht nennt, ergänzt
/// der Rückruf der Shell: Der Schlüssel des Befunds muss für den Zeitgeber und den Compile derselbe sein. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Build.Rebuild.Adapters.Participant;

interface

uses
  Atlas.Plugin.Build.Events,
  Atlas.IDE.Build.Rebuild.Contract;

type
  /// <summary>Reicht die Compile-Ereignisse an den Ablauf weiter.</summary>
  TAtlasRebuildParticipant = class(TAtlasCompileParticipant)
  private
    FRebuild: IAtlasRebuild;
    FResolve: TAtlasRebuildResolve;
  public
    /// <summary>Teilnehmer für den Ablauf ARebuild; AResolve ergänzt Konfiguration und Plattform.</summary>
    constructor Create(const ARebuild: IAtlasRebuild; const AResolve: TAtlasRebuildResolve);
    /// <inheritdoc/>
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean; override;
    /// <inheritdoc/>
    procedure CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string); override;
    /// <inheritdoc/>
    procedure ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
      ADurationMs: Int64); override;
  end;

implementation

{ TAtlasRebuildParticipant }

constructor TAtlasRebuildParticipant.Create(const ARebuild: IAtlasRebuild; const AResolve: TAtlasRebuildResolve);
begin
  inherited Create;
  FRebuild := ARebuild;
  FResolve := AResolve;
end;

function TAtlasRebuildParticipant.CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean;
begin
  AReason := '';
  Result := FRebuild.CancelCompile(FResolve(AProject), AReason);
end;

procedure TAtlasRebuildParticipant.CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string);
begin
  FRebuild.CompileCancelled(FResolve(AProject));
end;

procedure TAtlasRebuildParticipant.ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
  ADurationMs: Int64);
begin
  FRebuild.Finished(FResolve(AProject), ASucceeded);
end;

end.
