/// <summary>Design-Packages nach dem Build neu laden in der IDE: setzt die Dienste zusammen und trägt den Teilnehmer an
/// den Compile-Ereignissen ein.</summary>
/// <remarks>
/// Design-Packages nach dem Build neu laden (#534) in der IDE: setzt die Dienste von
/// Atlas.IDE.Build.PackageReload.Hosting.Service mit allem zusammen, was nur die IDE kann (installierte Packages und
/// offene Formulare über die Open Tools API, die Rückfrage, die Meldungsansicht), und trägt einen Teilnehmer an den
/// Compile-Ereignissen ein: Vor dem Build eines installierten Packages entlädt er es (build.reloadPackages), nach
/// dem Ende oder einem Abbruch lädt er es wieder. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.PackageReload;

interface

type
  TAtlasBuildShellPackageReload = class
  public
    /// <summary>Dienste anmelden und den Teilnehmer an den Compile-Ereignissen eintragen.</summary>
    class procedure Start; static;
    /// <summary>Teilnehmer zurücknehmen und entladene Packages wieder laden.</summary>
    class procedure Stop; static;
    /// <summary>Sind die Dienste angemeldet?</summary>
    class function Started: Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Packages.Service,
  Atlas.IDE.Build.PackageReload.Contract,
  Atlas.IDE.Build.PackageReload.Providers.View,
  Atlas.IDE.Build.PackageReload.Hosting.Service,
  Atlas.IDE.Build.PackageReload.Hosting.Dialog,
  Atlas.IDE.Build.Shell.Settings;

type
  /// <summary>Package vor dem Build entladen und danach wieder laden.</summary>
  TReloadParticipant = class(TAtlasCompileParticipant)
  public
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean; override;
    procedure CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string); override;
    procedure ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean; ADurationMs: Int64);
      override;
  end;

var
  GStarted: Boolean;
  GParticipant: TReloadParticipant;
  GLogic: IAtlasPackageReloadLogic;

/// <summary>Ein Build, der das Package neu erzeugt (Make oder Build, kein Hintergrundlauf)?</summary>
function BuildsPackage(const AProject: TAtlasCompileProject): Boolean;
begin
  Result := not AProject.Background and (AProject.Kind in [TAtlasCompileKind.Make, TAtlasCompileKind.Build]) and
    GLogic.IsPackage(AProject.OutputFile);
end;

function Files: TArray<string>;
begin
  Result := TAtlasIdePackages.Files;
end;

function Describe(AIndex: Integer; out AInfo: TAtlasPackageReloadInfo): Boolean;
begin
  AInfo := Default(TAtlasPackageReloadInfo);
  Result := TAtlasIdePackages.Describe(AIndex, AInfo.Loaded, AInfo.IdePackage, AInfo.Components);
end;

function Forms: TArray<TAtlasPackageReloadForm>;
var
  mOpen: TAtlasIdeOpenForm;
  mForm: TAtlasPackageReloadForm;
begin
  Result := nil;
  for mOpen in TAtlasIdePackages.OpenForms do
  begin
    mForm.Name := mOpen.ModuleFile;
    mForm.Classes := mOpen.Classes;
    Result := Result + [mForm];
  end;
end;

procedure HostMessage(const AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

{ TReloadParticipant }

function TReloadParticipant.CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean;
begin
  AReason := '';
  Result := False;
  if TAtlasBuildShellSettings.Current.BuildReloadPackages and BuildsPackage(AProject) then
  begin
    TAtlasIdePackageReload.Before(AProject.OutputFile, AProject.RequestedBy = '');
  end;
end;

procedure TReloadParticipant.CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string);
begin
  TAtlasIdePackageReload.After(AProject.OutputFile, False);
end;

procedure TReloadParticipant.ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
  ADurationMs: Int64);
begin
  if GLogic.IsPackage(AProject.OutputFile) then
  begin
    TAtlasIdePackageReload.After(AProject.OutputFile, ASucceeded);
  end;
end;

{ TAtlasBuildShellPackageReload }

class procedure TAtlasBuildShellPackageReload.Start;
var
  mServices: TAtlasPackageReloadServices;
  mEvents: TAtlasCompileEvents;
begin
  mServices := Default(TAtlasPackageReloadServices);
  GLogic := TAtlasPackageReloadView.Create;
  mServices.Logic := GLogic;
  mServices.Files := Files;
  mServices.Describe := Describe;
  mServices.Forms := Forms;
  mServices.CloseForm := TAtlasIdePackages.CloseForm;
  mServices.SetLoaded := TAtlasIdePackages.SetLoaded;
  mServices.Ask := TAtlasPackageReloadDialog.Ask;
  mServices.Message := HostMessage;
  TAtlasIdePackageReload.Install(mServices);
  mEvents := TAtlasIdeHost.CompileEvents;
  if mEvents <> nil then
  begin
    GParticipant := TReloadParticipant.Create;
    mEvents.Add(GParticipant);
  end;
  GStarted := True;
end;

class procedure TAtlasBuildShellPackageReload.Stop;
var
  mEvents: TAtlasCompileEvents;
begin
  mEvents := TAtlasIdeHost.CompileEvents;
  if (mEvents <> nil) and (GParticipant <> nil) then
  begin
    mEvents.Remove(GParticipant);
  end;
  GParticipant := nil;
  GLogic := nil;
  TAtlasIdePackageReload.Uninstall;
  GStarted := False;
end;

class function TAtlasBuildShellPackageReload.Started: Boolean;
begin
  Result := GStarted;
end;

end.
