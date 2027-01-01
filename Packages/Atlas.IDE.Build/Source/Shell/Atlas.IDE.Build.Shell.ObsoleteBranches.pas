/// <summary>Veraltete Versionszweige in der IDE: setzt die Dienste aus Serverbefehl, Projekt, Codeänderungen und
/// Meldungen zusammen.</summary>
/// <remarks>
/// Veraltete Versionszweige (#574) in der IDE: setzt die Dienste des Befehls „Veraltete Versionszweige auflösen“
/// (Atlas.IDE.Build.ObsoleteBranches.Hosting.Service) mit allem zusammen, was nur die IDE kann: den Serverbefehl im
/// Hintergrund (nebenläufig zu anderen Befehlen, gebunden an den Scope des Moduls), das aktive Projekt, die
/// Änderungen am Code von Base (Vorschau, ein Rückgängig-Schritt je Datei) und die Meldungsansicht. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.ObsoleteBranches;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasBuildShellObsoleteBranches = class
  public
    /// <summary>Dienste an den Teil anmelden; AScope bindet die Antworten des Servers an das Modul.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Dienste zurücknehmen; spätere Antworten erreichen nichts mehr.</summary>
    class procedure Stop; static;
    /// <summary>Sind die Dienste angemeldet?</summary>
    class function Started: Boolean; static;
    /// <summary>Befehl „Veraltete Versionszweige auflösen …“.</summary>
    class procedure Show; static;
  end;

implementation

uses
  Atlas.Plugin.Dialogs.Flow,
  Atlas.Plugin.Diagnostics.Contract,
  System.SysUtils,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Build.ObsoleteBranches.Contract,
  Atlas.IDE.Build.ObsoleteBranches.Hosting.Service;

var
  GScope: IAtlasModuleScope;
  /// <summary>Dienst des Fensters; nil, solange der Teil nicht läuft.</summary>
  GService: IAtlasDialogCommand;

/// <summary>Nebenläufig zu einem Hintergrundbefehl; startet den Server bei Bedarf.</summary>
function RunCommand(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
begin
  Result := (TAtlasIdeHost.ActiveSession <> nil) and
    TAtlasIdeHost.RunServerCommandAsync(GScope, TAtlasFeature.Build, ACommand, AArgumentsJson, ATimeoutMs, ADone);
end;

{ TAtlasBuildShellObsoleteBranches }

class procedure TAtlasBuildShellObsoleteBranches.Start(const AScope: IAtlasModuleScope);
var
  mServices: TAtlasObsoleteServices;
begin
  GScope := AScope;
  mServices := Default(TAtlasObsoleteServices);
  mServices.Run := RunCommand;
  mServices.Project :=
    function: string
    begin
      Result := TAtlasIdeFiles.ActiveProjectFile;
    end;
  // Änderungen am Code, die ein Modul bei der Registry anmeldet (Editor); nil ohne.
  if not TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasCodeEdits, mServices.CodeEdits) then
  begin
    mServices.CodeEdits := nil;
  end;
  mServices.Message :=
    procedure(AText: string)
    begin
      TAtlasIdeHost.Message(AText);
    end;
  GService := TAtlasObsoleteBranchesService.Create(mServices);
end;

class procedure TAtlasBuildShellObsoleteBranches.Stop;
begin
  if GService <> nil then
  begin
    GService.Close;
    GService := nil;
  end;
  GScope := nil;
end;

class function TAtlasBuildShellObsoleteBranches.Started: Boolean;
begin
  Result := GService <> nil;
end;

class procedure TAtlasBuildShellObsoleteBranches.Show;
begin
  if GService <> nil then
  begin
    GService.Execute;
  end;
end;

end.
