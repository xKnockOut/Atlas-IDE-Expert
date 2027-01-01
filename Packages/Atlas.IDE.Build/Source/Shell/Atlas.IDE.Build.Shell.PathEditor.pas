/// <summary>Pfad-Editor in der IDE: setzt Pfadlisten, Ebenen, Ordnerprüfung und Meldungen zusammen.</summary>
/// <remarks>
/// Pfad-Editor (#781) in der IDE: reicht dem Fenster (Atlas.IDE.Build.PathEditor.Hosting.Service) die Pfadlisten
/// (Atlas.IDE.Build.Adapters.PathEditor mit den Ebenen aus PathEditor.Providers.Levels), die Ordnerprüfung
/// (PathEditor.Providers.Folders) und die Meldungsansicht. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.PathEditor;

interface

type
  TAtlasBuildShellPathEditor = class
  public
    /// <summary>Dienste an den Teil anmelden.</summary>
    class procedure Start; static;
    /// <summary>Dienste zurücknehmen.</summary>
    class procedure Stop; static;
    /// <summary>Sind die Dienste angemeldet?</summary>
    class function Started: Boolean; static;
    /// <summary>Befehl „Suchpfad bearbeiten …“ (Suchpfad des aktiven Projekts).</summary>
    class procedure ShowSearch; static;
    /// <summary>Befehl „Bibliothekspfad bearbeiten …“ (Bibliothekspfad der IDE je Plattform).</summary>
    class procedure ShowLibrary; static;
  end;

implementation

uses
  Atlas.IDE.Build.Framework.Paths.Contract,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Build.Adapters.PathEditor,
  Atlas.IDE.Build.PathEditor.Contract,
  Atlas.IDE.Build.PathEditor.Providers.Folders,
  Atlas.IDE.Build.PathEditor.Providers.Levels,
  Atlas.IDE.Build.PathEditor.Hosting.Texts,
  Atlas.IDE.Build.PathEditor.Hosting.Service;

var
  /// <summary>Dienst des Fensters; nil, solange der Teil nicht läuft.</summary>
  GService: IAtlasPathEditorService;

/// <summary>Name der Ebene Basis in der jetzigen Sprache.</summary>
function BaseText: string;
begin
  Result := TAtlasPathEditorStrings.Text(TAtlasPathEditorTextId.LevelBase);
end;

procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

{ TAtlasBuildShellPathEditor }

class procedure TAtlasBuildShellPathEditor.Start;
var
  mServices: TAtlasPathEditorServices;
  mLogic: IAtlasPathLevelLogic;
begin
  mLogic := TAtlasPathLevelLogic.Create(BaseText);
  mServices := Default(TAtlasPathEditorServices);
  mServices.Lists := TAtlasIdePathLists.Create(mLogic);
  mServices.Folders := TAtlasPathFolders.Create;
  mServices.Message := HostMessage;
  GService := TAtlasPathEditorService.Create(mServices);
end;

class procedure TAtlasBuildShellPathEditor.Stop;
begin
  if GService <> nil then
  begin
    GService.Close;
    GService := nil;
  end;
end;

class function TAtlasBuildShellPathEditor.Started: Boolean;
begin
  Result := GService <> nil;
end;

class procedure TAtlasBuildShellPathEditor.ShowSearch;
begin
  if GService <> nil then
  begin
    GService.Execute(TAtlasPathKind.Search);
  end;
end;

class procedure TAtlasBuildShellPathEditor.ShowLibrary;
begin
  if GService <> nil then
  begin
    GService.Execute(TAtlasPathKind.Libraries);
  end;
end;

end.
