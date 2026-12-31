/// <summary>Teilnehmer an den Compile-Ereignissen: tauscht ein Design-Package beim Build aus.</summary>
/// <remarks>
/// Design-Packages nach dem Build neu laden (#534): Vor dem Compile eines Packages (Make oder Build, kein
/// Hintergrundlauf, build.reloadPackages an) lässt der Teilnehmer es entladen, nach dem Ende oder einem Abbruch wieder
/// laden. Gefragt wird nur bei einem Build des Benutzers, nie bei einem Auftrag. Den Compile bricht er nie ab. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Build.PackageReload.Adapters.Participant;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.Build.PackageReload.Contract;

type
  /// <summary>Teilnehmer an den Compile-Ereignissen; diese übernehmen ihn.</summary>
  TAtlasPackageReloadParticipant = class(TAtlasCompileParticipant)
  private
    FReload: IAtlasPackageReload;
    FLogic: IAtlasPackageReloadLogic;
    FWanted: TFunc<Boolean>;
    /// <summary>Ein Build, der das Package neu erzeugt (Make oder Build, kein Hintergrundlauf)?</summary>
    function BuildsPackage(const AProject: TAtlasCompileProject): Boolean;
  public
    /// <summary>AReload tauscht aus, ALogic erkennt Packages, AWanted liefert den jetzigen Stand der
    /// Einstellung.</summary>
    constructor Create(const AReload: IAtlasPackageReload; const ALogic: IAtlasPackageReloadLogic;
      const AWanted: TFunc<Boolean>);
    /// <inheritdoc/>
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean; override;
    /// <inheritdoc/>
    procedure CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string); override;
    /// <inheritdoc/>
    procedure ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean; ADurationMs: Int64);
      override;
  end;

implementation

{ TAtlasPackageReloadParticipant }

constructor TAtlasPackageReloadParticipant.Create(const AReload: IAtlasPackageReload;
  const ALogic: IAtlasPackageReloadLogic; const AWanted: TFunc<Boolean>);
begin
  inherited Create;
  FReload := AReload;
  FLogic := ALogic;
  FWanted := AWanted;
end;

function TAtlasPackageReloadParticipant.BuildsPackage(const AProject: TAtlasCompileProject): Boolean;
begin
  Result := not AProject.Background and (AProject.Kind in [TAtlasCompileKind.Make, TAtlasCompileKind.Build]) and
    FLogic.IsPackage(AProject.OutputFile);
end;

function TAtlasPackageReloadParticipant.CancelCompile(const AProject: TAtlasCompileProject;
  out AReason: string): Boolean;
begin
  AReason := '';
  Result := False;
  if FWanted() and BuildsPackage(AProject) then
  begin
    FReload.Before(AProject.OutputFile, AProject.RequestedBy = '');
  end;
end;

procedure TAtlasPackageReloadParticipant.CompileCancelled(const AProject: TAtlasCompileProject;
  const AReason: string);
begin
  FReload.After(AProject.OutputFile, False);
end;

procedure TAtlasPackageReloadParticipant.ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
  ADurationMs: Int64);
begin
  if FLogic.IsPackage(AProject.OutputFile) then
  begin
    FReload.After(AProject.OutputFile, ASucceeded);
  end;
end;

end.
