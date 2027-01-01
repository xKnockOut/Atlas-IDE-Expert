/// <summary>Teil der Kompositionswurzel für das Hauptmenü Atlas (#227).</summary>
/// <remarks>
/// Hauptmenü Atlas in der Menüleiste der IDE: Fortschritt des Servers im Titel und die Ziele der Einträge, die andere
/// Teile der Komposition brauchen (Serverbefehle, Fehlerbericht, Fenster „Atlas-Server“, Umbenennen, Einrichtung,
/// Tastenkürzel-Übersicht). Die Werkzeuge selbst legt Atlas.IDE.Base.Shell.Composition.Tools an.</remarks>
unit Atlas.IDE.Base.Shell.Composition.Menu;

interface

uses
  Atlas.IDE.Base.Shell.MainMenu;

/// <summary>Hauptmenü Atlas mit Schnellschaltern und Einstellungen; nil ohne.</summary>
function MainMenu: TAtlasMainMenu;
/// <summary>Hauptmenü „Atlas“ (#227) anlegen und seine Haken setzen.</summary>
procedure StartMainMenu;
/// <summary>Hauptmenü „Atlas“ (#227) freigeben.</summary>
procedure StopMainMenu;
/// <summary>Läuft das Hauptmenü „Atlas“ (#227)?</summary>
function MainMenuStarted: Boolean;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Base.Shell.Composition.DiagnosticsAccess,
  Atlas.IDE.Base.Shell.Composition.PluginSettings,
  Atlas.IDE.Base.Shell.Composition.Session,
  Atlas.IDE.Base.Shell.Composition.Status,
  Atlas.IDE.Base.Shell.Composition.Tools;

var
  MainMenuInstance: TAtlasMainMenu;

function MainMenu: TAtlasMainMenu;
begin
  Result := MainMenuInstance;
end;

/// <summary>Fortschritt im Menütitel nur, wenn er nicht ins Statusfeld gehört (IndexProgressPlace).</summary>
function MenuProgress: string;
begin
  Result := '';
  if (Manager <> nil) and PluginSettings.Current.IndexProgressInMenu then
  begin
    Result := Manager.ServerProgress;
  end;
end;

procedure StartMainMenu;
begin
  MainMenuInstance := TAtlasMainMenu.Create(MenuProgress,
    procedure(ACommand: string; ADone: TProc<TJSONValue>)
    begin
      ExecuteServerCommand(ACommand, ADone);
    end,
    Warnings());
  MainMenuInstance.OnBugReport := CreateBugReport;
  MainMenuInstance.OnServerStatus := ShowServerWindow;
  MainMenuInstance.OnRename := RenameSymbol;
  MainMenuInstance.OnSetup :=
    procedure
    begin
      if Setup <> nil then
      begin
        Setup.ShowWindow;
      end;
    end;
  MainMenuInstance.OnKeyMap :=
    procedure
    begin
      if KeyMap <> nil then
      begin
        KeyMap.ShowWindow;
      end;
    end;
end;

procedure StopMainMenu;
begin
  FreeAndNil(MainMenuInstance);
end;

function MainMenuStarted: Boolean;
begin
  Result := MainMenuInstance <> nil;
end;

end.
