unit Atlas.IDE.Build.Shell.ObsoleteBranches;

// Veraltete Versionszweige (#574) in der IDE: setzt die Dienste des Befehls „Veraltete Versionszweige auflösen“
// (Atlas.IDE.Build.ObsoleteBranches.Hosting.Service) mit allem zusammen, was nur die IDE kann: den Serverbefehl im
// Hintergrund (nebenläufig zu anderen Befehlen, gebunden an den Scope des Moduls), das aktive Projekt, die
// Änderungen am Code von Base (Vorschau, ein Rückgängig-Schritt je Datei) und die Meldungsansicht. Nur im
// Hauptthread.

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
    class function Started: Boolean; static;
    /// <summary>Befehl „Veraltete Versionszweige auflösen …“.</summary>
    class procedure Show; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Build.ObsoleteBranches.Contract,
  Atlas.IDE.Build.ObsoleteBranches.Hosting.Service;

var
  GScope: IAtlasModuleScope;
  GStarted: Boolean;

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
  mServices.CodeEdits :=
    function: IAtlasCodeEdits
    var
      mItem: IInterface;
    begin
      Result := nil;
      for mItem in AtlasModuleRegistry.FindAll(IAtlasCodeEdits) do
      begin
        Result := mItem as IAtlasCodeEdits;
      end;
    end;
  mServices.Message :=
    procedure(AText: string)
    begin
      TAtlasIdeHost.Message(AText);
    end;
  TAtlasIdeObsoleteBranches.Install(mServices);
  GStarted := True;
end;

class procedure TAtlasBuildShellObsoleteBranches.Stop;
begin
  TAtlasIdeObsoleteBranches.Uninstall;
  GScope := nil;
  GStarted := False;
end;

class function TAtlasBuildShellObsoleteBranches.Started: Boolean;
begin
  Result := GStarted;
end;

class procedure TAtlasBuildShellObsoleteBranches.Show;
begin
  TAtlasIdeObsoleteBranches.Execute;
end;

end.
