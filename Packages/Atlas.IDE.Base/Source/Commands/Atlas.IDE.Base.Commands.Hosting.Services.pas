unit Atlas.IDE.Base.Commands.Hosting.Services;

// Dienste anderer Bereiche von Base für die Befehle, Menüs, Palette und Tasten (#3093): Hosted-Features binden
// weder die Host-Rollen (Registry und Beiträge der Module, Meldungsansicht, Palette des Hosts) noch andere Features
// ein. Die Shell setzt die Dienste beim Start über Use und nimmt sie beim Abbau mit Default(TAtlasCommandsHost)
// zurück; ohne gesetzten Dienst tun die Zugriffe nichts bzw. liefern leere Werte.
// Nur im Hauptthread verwenden.

interface

uses
  System.Types,
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Commands.Contract,
  Atlas.Plugin.Projects.Contract,
  Atlas.Plugin.Projects.PathCheck,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.ModuleContributions;

type
  /// <summary>Atlas-Befehle der Palette.</summary>
  TAtlasPaletteCommandsFunc = reference to function: TArray<TAtlasCommand>;
  /// <summary>Fläche, über der ein Popup oder eine Palette erscheint.</summary>
  TAtlasPopupAreaFunc = reference to function: TRect;
  /// <summary>Einstellungen eines Projekts (Suchpfade, Bedingungen …); leeres Project ohne.</summary>
  TAtlasProjectContextFunc = reference to function(const AProject: IOTAProject): TAtlasProjectContext;
  /// <summary>Makros ($(BDS), Umgebungsvariablen) zu den Einstellungen eines Projekts.</summary>
  TAtlasProjectMacrosFunc = reference to function(const AContext: TAtlasProjectContext): TAtlasPathMacros;

  /// <summary>Dienste, die die Shell hereinreicht.</summary>
  TAtlasCommandsHost = record
    /// <summary>Registry der Module.</summary>
    Registry: IAtlasModuleRegistry;
    /// <summary>Beiträge der Module (Befehle, Menüeinträge, Tasten …).</summary>
    Contributions: IAtlasModuleContributions;
    /// <summary>Zeile in der Meldungsansicht der IDE, Gruppe „Atlas“.</summary>
    Message: TProc<string>;
    /// <summary>Atlas-Befehle der Palette; nil ohne Palette.</summary>
    PaletteCommands: TAtlasPaletteCommandsFunc;
    /// <summary>Befehl der Palette ausführen; ohne Palette nichts.</summary>
    ExecuteCommand: TProc<string>;
    /// <summary>Fläche für Popups: aktives Formular, sonst Hauptfenster, sonst Arbeitsfläche.</summary>
    PopupArea: TAtlasPopupAreaFunc;
    /// <summary>Einstellungen eines Projekts für „Schnell öffnen“.</summary>
    ProjectContext: TAtlasProjectContextFunc;
    /// <summary>Makros zu den Einstellungen eines Projekts.</summary>
    ProjectMacros: TAtlasProjectMacrosFunc;
  end;

  TAtlasCommandsServices = class
  private class var
    FHost: TAtlasCommandsHost;
  public
    /// <summary>Dienste setzen; Default(TAtlasCommandsHost) nimmt sie zurück.</summary>
    class procedure Use(const AHost: TAtlasCommandsHost); static;
    class function Registry: IAtlasModuleRegistry; static;
    // Beiträge der Module (IAtlasModuleContributions); ohne gesetzten Dienst leer bzw. False.
    class function Active(const AIID: TGUID): TArray<IInterface>; static;
    class function First(const AIID: TGUID; out AItem): Boolean; static;
    class function Commands: TArray<TAtlasModuleCommand>; static;
    class function FindCommand(const AId: string; out ACommand: TAtlasModuleCommand): Boolean; static;
    class function IsVisible(const ACommand: TAtlasModuleCommand): Boolean; static;
    class function MenuEntries(APlace: TAtlasMenuPlace): TArray<TAtlasMenuEntry>; static;
    class function FindMenuEntry(APlace: TAtlasMenuPlace; const AId: string; out AEntry: TAtlasMenuEntry): Boolean;
      static;
    class function Keys: TArray<TAtlasModuleKey>; static;
    class procedure Message(const AText: string); static;
    class function PaletteCommands: TArray<TAtlasCommand>; static;
    class procedure ExecuteCommand(const AId: string); static;
    /// <summary>Fläche für Popups; ohne Dienst die leere Fläche.</summary>
    class function PopupArea: TRect; static;
    /// <summary>Einstellungen von AProject; ohne Dienst leer (Project = '').</summary>
    class function ProjectContext(const AProject: IOTAProject): TAtlasProjectContext; static;
    /// <summary>Makros zu AContext; ohne Dienst leer.</summary>
    class function ProjectMacros(const AContext: TAtlasProjectContext): TAtlasPathMacros; static;
  end;

implementation

{ TAtlasCommandsServices }

class procedure TAtlasCommandsServices.Use(const AHost: TAtlasCommandsHost);
begin
  FHost := AHost;
end;

class function TAtlasCommandsServices.Registry: IAtlasModuleRegistry;
begin
  Result := FHost.Registry;
end;

class function TAtlasCommandsServices.Active(const AIID: TGUID): TArray<IInterface>;
begin
  Result := nil;
  if FHost.Contributions <> nil then
  begin
    Result := FHost.Contributions.Active(AIID);
  end;
end;

class function TAtlasCommandsServices.First(const AIID: TGUID; out AItem): Boolean;
begin
  IInterface(AItem) := nil;
  Result := (FHost.Contributions <> nil) and FHost.Contributions.First(AIID, AItem);
end;

class function TAtlasCommandsServices.Commands: TArray<TAtlasModuleCommand>;
begin
  Result := nil;
  if FHost.Contributions <> nil then
  begin
    Result := FHost.Contributions.Commands;
  end;
end;

class function TAtlasCommandsServices.FindCommand(const AId: string; out ACommand: TAtlasModuleCommand): Boolean;
begin
  ACommand := Default(TAtlasModuleCommand);
  Result := (FHost.Contributions <> nil) and FHost.Contributions.FindCommand(AId, ACommand);
end;

class function TAtlasCommandsServices.IsVisible(const ACommand: TAtlasModuleCommand): Boolean;
begin
  Result := (FHost.Contributions <> nil) and FHost.Contributions.IsVisible(ACommand);
end;

class function TAtlasCommandsServices.MenuEntries(APlace: TAtlasMenuPlace): TArray<TAtlasMenuEntry>;
begin
  Result := nil;
  if FHost.Contributions <> nil then
  begin
    Result := FHost.Contributions.MenuEntries(APlace);
  end;
end;

class function TAtlasCommandsServices.FindMenuEntry(APlace: TAtlasMenuPlace; const AId: string;
  out AEntry: TAtlasMenuEntry): Boolean;
begin
  AEntry := Default(TAtlasMenuEntry);
  Result := (FHost.Contributions <> nil) and FHost.Contributions.FindMenuEntry(APlace, AId, AEntry);
end;

class function TAtlasCommandsServices.Keys: TArray<TAtlasModuleKey>;
begin
  Result := nil;
  if FHost.Contributions <> nil then
  begin
    Result := FHost.Contributions.Keys;
  end;
end;

class procedure TAtlasCommandsServices.Message(const AText: string);
begin
  if Assigned(FHost.Message) then
  begin
    FHost.Message(AText);
  end;
end;

class function TAtlasCommandsServices.PaletteCommands: TArray<TAtlasCommand>;
begin
  Result := nil;
  if Assigned(FHost.PaletteCommands) then
  begin
    Result := FHost.PaletteCommands();
  end;
end;

class procedure TAtlasCommandsServices.ExecuteCommand(const AId: string);
begin
  if Assigned(FHost.ExecuteCommand) then
  begin
    FHost.ExecuteCommand(AId);
  end;
end;

class function TAtlasCommandsServices.PopupArea: TRect;
begin
  Result := TRect.Empty;
  if Assigned(FHost.PopupArea) then
  begin
    Result := FHost.PopupArea();
  end;
end;

class function TAtlasCommandsServices.ProjectContext(const AProject: IOTAProject): TAtlasProjectContext;
begin
  Result := Default(TAtlasProjectContext);
  if Assigned(FHost.ProjectContext) then
  begin
    Result := FHost.ProjectContext(AProject);
  end;
end;

class function TAtlasCommandsServices.ProjectMacros(const AContext: TAtlasProjectContext): TAtlasPathMacros;
begin
  Result := Default(TAtlasPathMacros);
  if Assigned(FHost.ProjectMacros) then
  begin
    Result := FHost.ProjectMacros(AContext);
  end;
end;

end.
