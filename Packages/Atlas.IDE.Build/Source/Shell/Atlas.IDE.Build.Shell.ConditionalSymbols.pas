/// <summary>Bedingte Symbole in der IDE: setzt die Dienste aus Serverbefehl, aktivem Projekt, Sprung und Meldungen
/// zusammen.</summary>
/// <remarks>
/// Bedingte Symbole (#572) in der IDE: setzt die Dienste des Fensters „Bedingte Symbole“
/// (Atlas.IDE.Build.ConditionalSymbols.Hosting.Service) mit allem zusammen, was nur die IDE kann: den Serverbefehl im
/// Hintergrund (nebenläufig zu anderen Befehlen, gebunden an den Scope des Moduls), das aktive Projekt, den Sprung zu
/// einer Stelle im Editor und die Meldungsansicht. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.ConditionalSymbols;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasBuildShellConditionalSymbols = class
  public
    /// <summary>Dienste an den Teil anmelden; AScope bindet die Antworten des Servers an das Modul.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Dienste zurücknehmen; spätere Antworten erreichen nichts mehr.</summary>
    class procedure Stop; static;
    /// <summary>Sind die Dienste angemeldet?</summary>
    class function Started: Boolean; static;
    /// <summary>Befehl „Bedingte Symbole …“.</summary>
    class procedure Show; static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Contract,
  System.SysUtils,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Build.ConditionalSymbols.Contract,
  Atlas.IDE.Build.ConditionalSymbols.Providers.View,
  Atlas.IDE.Build.ConditionalSymbols.Hosting.Service;

var
  GScope: IAtlasModuleScope;
  GStarted: Boolean;

/// <summary>Nebenläufig zu einem Hintergrundbefehl; startet den Server bei Bedarf.</summary>
function RunCommand(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
begin
  Result := (TAtlasIdeHost.ActiveSession <> nil) and
    TAtlasIdeHost.RunServerCommandAsync(GScope, TAtlasFeature.Build, ACommand, AArgumentsJson, ATimeoutMs, ADone);
end;

procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

{ TAtlasBuildShellConditionalSymbols }

class procedure TAtlasBuildShellConditionalSymbols.Start(const AScope: IAtlasModuleScope);
var
  mServices: TAtlasConditionalServices;
begin
  GScope := AScope;
  mServices := Default(TAtlasConditionalServices);
  mServices.Logic := TAtlasConditionalReader.Create;
  mServices.Run := RunCommand;
  mServices.Project :=
    function: string
    begin
      Result := TAtlasIdeFiles.ActiveProjectFile;
    end;
  mServices.Open :=
    procedure(const APlace: TAtlasConditionalPlace)
    begin
      // Zeile und Spalte des Berichts zählen ab 1, die IDE-Hilfe ab 0.
      TAtlasIdeNavigation.GoToLocation(APlace.FileName, APlace.Line - 1, APlace.Column - 1);
    end;
  mServices.Message := HostMessage;
  TAtlasIdeConditionalSymbols.Install(mServices);
  GStarted := True;
end;

class procedure TAtlasBuildShellConditionalSymbols.Stop;
begin
  TAtlasIdeConditionalSymbols.Uninstall;
  GScope := nil;
  GStarted := False;
end;

class function TAtlasBuildShellConditionalSymbols.Started: Boolean;
begin
  Result := GStarted;
end;

class procedure TAtlasBuildShellConditionalSymbols.Show;
begin
  TAtlasIdeConditionalSymbols.Execute;
end;

end.
