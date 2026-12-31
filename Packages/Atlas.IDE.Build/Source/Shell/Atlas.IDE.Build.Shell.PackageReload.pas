/// <summary>Design-Packages nach dem Build neu laden in der IDE: setzt die Dienste zusammen und trägt den Teilnehmer an
/// den Compile-Ereignissen ein.</summary>
/// <remarks>
/// Design-Packages nach dem Build neu laden (#534) in der IDE: setzt die Dienste von
/// Atlas.IDE.Build.PackageReload.Providers.Reload mit allem zusammen, was nur die IDE kann (installierte Packages und
/// offene Formulare über die Open Tools API, die Rückfrage, die Meldungsansicht), und trägt den Teilnehmer
/// an den Compile-Ereignissen ein (Atlas.IDE.Build.PackageReload.Adapters.Participant). Nur im Hauptthread.</remarks>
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
  Atlas.Plugin.Build.Contract.Participants,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Packages.Service,
  Atlas.IDE.Build.PackageReload.Contract,
  Atlas.IDE.Build.PackageReload.Adapters.Participant,
  Atlas.IDE.Build.PackageReload.Providers.View,
  Atlas.IDE.Build.PackageReload.Providers.Reload,
  Atlas.IDE.Build.PackageReload.Hosting.Dialog,
  Atlas.IDE.Build.PackageReload.Hosting.Texts,
  Atlas.IDE.Build.Shell.Settings;

var
  GStarted: Boolean;
  GReload: IAtlasPackageReload;
  GParticipant: IAtlasCompileParticipant;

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

/// <summary>Einstellung build.reloadPackages.</summary>
function ReloadWanted: Boolean;
begin
  Result := TAtlasBuildShellSettings.Current.BuildReloadPackages;
end;

{ TAtlasBuildShellPackageReload }

class procedure TAtlasBuildShellPackageReload.Start;
var
  mServices: TAtlasPackageReloadServices;
  mLogic: IAtlasPackageReloadLogic;
  mEvents: TAtlasCompileEvents;
begin
  mServices := Default(TAtlasPackageReloadServices);
  mLogic := TAtlasPackageReloadView.Create;
  mServices.Logic := mLogic;
  mServices.Files := Files;
  mServices.Describe := Describe;
  mServices.Forms := Forms;
  mServices.CloseForm := TAtlasIdePackages.CloseForm;
  mServices.SetLoaded := TAtlasIdePackages.SetLoaded;
  mServices.Ask := TAtlasPackageReloadDialog.Ask;
  mServices.Message := HostMessage;
  mServices.NoteText := TAtlasPackageReloadStrings.NoteText;
  GReload := TAtlasPackageReload.Create(mServices);
  mEvents := TAtlasIdeHost.CompileEvents;
  if mEvents <> nil then
  begin
    GParticipant := TAtlasPackageReloadParticipant.Create(GReload, mLogic, ReloadWanted);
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
  if GReload <> nil then
  begin
    GReload.Finish;
    GReload := nil;
  end;
  GStarted := False;
end;

class function TAtlasBuildShellPackageReload.Started: Boolean;
begin
  Result := GStarted;
end;

end.
