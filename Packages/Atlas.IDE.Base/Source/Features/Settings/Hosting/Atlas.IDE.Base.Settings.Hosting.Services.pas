/// <summary>Dienste von Base für die Optionsseiten und Einstellungsbefehle, gesetzt von der Shell.</summary>
/// <remarks>
/// Dienste von Base für die Optionsseiten und Einstellungsbefehle (#3093): Das Feature Settings sieht von Base nur
/// die Foundation. Registry der Module, Schnellschalter, die globale Einstellungsdatei, die Projektdatei .atlas und
/// den Anker für Popups reicht die Shell (Atlas.IDE.Base.Shell.Composition.SettingsServices) ab der
/// Unit-Initialisierung herein und nimmt sie beim Abbau zurück. Ohne Dienste liefern die Abfragen leere Werte
/// (keine Module, keine Schnellschalter, Module an), und Befehle tun nichts.
/// Gelesene und gespeicherte Einstellungen kommen nicht von hier, sondern über TAtlasSettings
/// (Atlas.Plugin.Settings.Access).</remarks>
unit Atlas.IDE.Base.Settings.Hosting.Services;

interface

uses
  System.SysUtils,
  System.Types,
  System.JSON,
  Atlas.Plugin.Registration.Contract,
  Atlas.Plugin.Settings.QuickToggles,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.Base.Settings.Contract.SectionPage;

type
  /// <summary>Aktive Beiträge unter einer Interface-GUID (Module, die gerade laufen, und Base).</summary>
  TAtlasSettingsActiveFunc = reference to function(const AIID: TGUID): TArray<IInterface>;
  /// <summary>Text der globalen Einstellungsdatei schreiben; False, wenn die Datei da, aber nicht lesbar ist.</summary>
  TAtlasSettingsSaveTextFunc = reference to function(const AText: string): Boolean;
  /// <summary>Stand der Projektdatei .atlas zu einer .dproj bzw. ihr Ort.</summary>
  TAtlasSettingsTeamFileFunc = reference to function(const AProject: string): TAtlasTeamSettings;
  TAtlasSettingsLocateFunc = reference to function(const AProject: string): string;
  /// <summary>Ist das Modul mit der Kennung AModule (x-module) wirksam an?</summary>
  TAtlasSettingsModuleOnFunc = reference to function(const AModule: string): Boolean;
  /// <summary>Ort für ein Popup: AOnAnchor (z. B. Statusfeld), sonst die Mitte des Editors.</summary>
  TAtlasSettingsAnchorFunc = reference to function(const AOnAnchor: TFunc<TPoint>): TPoint;

  /// <summary>Befehl mit Argumenten (JSON-Array) an den laufenden Server; nil ohne Server. Ergebnis gehört
  /// dem Aufrufer.</summary>
  TAtlasSettingsCommand = reference to function(const ACommand, AArgumentsJson: string): TJSONValue;

  /// <summary>Was die Shell den Optionsseiten von Base reicht.</summary>
  TAtlasSettingsServices = record
    /// <summary>Registry der Module.</summary>
    Registry: IAtlasModuleRegistry;
    /// <summary>Auf Änderungen der Registry hören (bis Revoke der Anmeldung).</summary>
    Subscribe: TAtlasRegistrySubscribe;
    /// <summary>Aktive Beiträge unter einer GUID (TAtlasModuleContributions.Active).</summary>
    Active: TAtlasSettingsActiveFunc;
    /// <summary>Schnellschalter aus Katalog und Schema in der Sprache der Oberfläche.</summary>
    QuickToggles: TFunc<TArray<TAtlasQuickToggle>>;
    /// <summary>Sitzungswerte der Schnellschalter (#604) lesen und setzen.</summary>
    Session: TFunc<TAtlasToggleSession>;
    SetSession: TProc<TAtlasToggleSession>;
    /// <summary>Ist ein Modul wirksam an, auch nach Schnellschaltern?</summary>
    ModuleOn: TAtlasSettingsModuleOnFunc;
    /// <summary>Schlüssel der experimentellen Schalter, die gerade wirken (#834).</summary>
    ActiveExperimental: TFunc<TArray<string>>;
    /// <summary>Inhalt von settings.json für Export und Import (#723) lesen und schreiben.</summary>
    GlobalText: TFunc<string>;
    SaveGlobalText: TAtlasSettingsSaveTextFunc;
    /// <summary>Projektdatei .atlas (#486): Stand zu einer .dproj, Ort, im Editor öffnen.</summary>
    ReadTeamFile: TAtlasSettingsTeamFileFunc;
    LocateTeamFile: TAtlasSettingsLocateFunc;
    OpenTeamFile: TProc;
    /// <summary>Ort für das Popup der Schnellschalter.</summary>
    PopupAnchor: TAtlasSettingsAnchorFunc;
    /// <summary>Bausteine der Optionsseite für einen Abschnitt eines Moduls (#1455).</summary>
    NewSectionHost: TAtlasSettingsSectionHostFactory;
    /// <summary>Weg zum laufenden Server; gilt, solange die Optionsseiten angemeldet sind.</summary>
    RunServer: TAtlasSettingsCommand;
    /// <summary>Pfad der AtlasServer.exe nach den Einstellungen; gilt, solange die Optionsseiten angemeldet
    /// sind.</summary>
    ServerPath: TFunc<string>;
  end;

  /// <summary>Die gesetzten Dienste; nur im Hauptthread.</summary>
  TAtlasSettingsHost = class
  private class var
    FServices: TAtlasSettingsServices;
  public
    /// <summary>Dienste setzen; Default(TAtlasSettingsServices) nimmt sie zurück.</summary>
    class procedure Use(const AServices: TAtlasSettingsServices); static;
    /// <summary>Die gesetzten Dienste (Tests merken sie sich damit).</summary>
    class function Services: TAtlasSettingsServices; static;
    /// <summary>Registry der Module; nil ohne Dienste.</summary>
    class function Registry: IAtlasModuleRegistry; static;
    /// <summary>AOnChange bei jeder Änderung der Registry; nil ohne Registry.</summary>
    class function Subscribe(const AOnChange: TAtlasRegistryChangeProc): IAtlasRegistration; static;
    /// <summary>Aktive Beiträge unter AIID; leer ohne Dienste.</summary>
    class function Active(const AIID: TGUID): TArray<IInterface>; static;
    /// <summary>Erster aktiver Beitrag unter AIID mit diesem Interface; False, wenn keiner da ist.</summary>
    class function First(const AIID: TGUID; out AItem): Boolean; static;
    /// <summary>Bausteine für einen Abschnitt auf der Seite APage; gesetzt, sobald es eine Registry gibt.</summary>
    class function NewSectionHost(const APage: IAtlasSettingsSectionPage): IAtlasSettingsSectionHost; static;
    /// <summary>Angemeldete Module in Reihenfolge der Anmeldung; leer ohne Registry.</summary>
    class function Modules: TArray<IAtlasModule>; static;
    /// <summary>Jedes Modul, das sich einmal angemeldet hat; leer ohne Registry.</summary>
    class function Known: TArray<TAtlasKnownModule>; static;
    /// <summary>Schnellschalter; leer ohne Dienst.</summary>
    class function QuickToggles: TArray<TAtlasQuickToggle>; static;
    /// <summary>Werte der Sitzung; Vorgabe ohne Dienst.</summary>
    class function Session: TAtlasToggleSession; static;
    /// <summary>Setzt die Werte der Sitzung ASession.</summary>
    class procedure SetSession(const ASession: TAtlasToggleSession); static;
    /// <summary>Ohne Dienste gilt jedes Modul als an.</summary>
    class function ModuleOn(const AModule: string): Boolean; static;
    /// <summary>Namen der wirkenden experimentellen Funktionen.</summary>
    class function ActiveExperimental: TArray<string>; static;
    /// <summary>Text der globalen Einstellungsdatei; leer ohne Dienst.</summary>
    class function GlobalText: string; static;
    /// <summary>False, wenn die Datei nicht geschrieben werden kann oder keine Dienste gesetzt sind.</summary>
    class function SaveGlobalText(const AText: string): Boolean; static;
    /// <summary>Einstellungen der Projektdatei zu AProject.</summary>
    class function ReadTeamFile(const AProject: string): TAtlasTeamSettings; static;
    /// <summary>Pfad der Projektdatei zu AProject; leer ohne.</summary>
    class function LocateTeamFile(const AProject: string): string; static;
    /// <summary>Öffnet die Projektdatei.</summary>
    class procedure OpenTeamFile; static;
    /// <summary>Ohne Dienste: AOnAnchor, sonst (0, 0).</summary>
    class function PopupAnchor(const AOnAnchor: TFunc<TPoint>): TPoint; static;
    /// <summary>Antwort des laufenden Servers auf ACommand; nil ohne Dienst oder Server. Gehört dem
    /// Aufrufer.</summary>
    class function RunServer(const ACommand, AArgumentsJson: string): TJSONValue; static;
    /// <summary>Pfad der AtlasServer.exe; leer ohne Dienst.</summary>
    class function ServerPath: string; static;
  end;

implementation

{ TAtlasSettingsHost }

class procedure TAtlasSettingsHost.Use(const AServices: TAtlasSettingsServices);
begin
  FServices := AServices;
end;

class function TAtlasSettingsHost.Services: TAtlasSettingsServices;
begin
  Result := FServices;
end;

class function TAtlasSettingsHost.Registry: IAtlasModuleRegistry;
begin
  Result := FServices.Registry;
end;

class function TAtlasSettingsHost.Subscribe(const AOnChange: TAtlasRegistryChangeProc): IAtlasRegistration;
begin
  Result := nil;
  if (FServices.Registry <> nil) and Assigned(FServices.Subscribe) then
  begin
    Result := FServices.Subscribe(FServices.Registry, AOnChange);
  end;
end;

class function TAtlasSettingsHost.NewSectionHost(const APage: IAtlasSettingsSectionPage): IAtlasSettingsSectionHost;
begin
  Result := FServices.NewSectionHost(APage);
end;

class function TAtlasSettingsHost.Active(const AIID: TGUID): TArray<IInterface>;
begin
  Result := nil;
  if Assigned(FServices.Active) then
  begin
    Result := FServices.Active(AIID);
  end;
end;

class function TAtlasSettingsHost.First(const AIID: TGUID; out AItem): Boolean;
var
  mItem: IInterface;
begin
  IInterface(AItem) := nil;
  for mItem in Active(AIID) do
  begin
    if Supports(mItem, AIID, AItem) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TAtlasSettingsHost.Modules: TArray<IAtlasModule>;
begin
  Result := nil;
  if FServices.Registry <> nil then
  begin
    Result := FServices.Registry.Modules;
  end;
end;

class function TAtlasSettingsHost.Known: TArray<TAtlasKnownModule>;
begin
  Result := nil;
  if FServices.Registry <> nil then
  begin
    Result := FServices.Registry.Known;
  end;
end;

class function TAtlasSettingsHost.QuickToggles: TArray<TAtlasQuickToggle>;
begin
  Result := nil;
  if Assigned(FServices.QuickToggles) then
  begin
    Result := FServices.QuickToggles();
  end;
end;

class function TAtlasSettingsHost.Session: TAtlasToggleSession;
begin
  Result := Default(TAtlasToggleSession);
  if Assigned(FServices.Session) then
  begin
    Result := FServices.Session();
  end;
end;

class procedure TAtlasSettingsHost.SetSession(const ASession: TAtlasToggleSession);
begin
  if Assigned(FServices.SetSession) then
  begin
    FServices.SetSession(ASession);
  end;
end;

class function TAtlasSettingsHost.ModuleOn(const AModule: string): Boolean;
begin
  Result := not Assigned(FServices.ModuleOn) or FServices.ModuleOn(AModule);
end;

class function TAtlasSettingsHost.ActiveExperimental: TArray<string>;
begin
  Result := nil;
  if Assigned(FServices.ActiveExperimental) then
  begin
    Result := FServices.ActiveExperimental();
  end;
end;

class function TAtlasSettingsHost.GlobalText: string;
begin
  Result := '';
  if Assigned(FServices.GlobalText) then
  begin
    Result := FServices.GlobalText();
  end;
end;

class function TAtlasSettingsHost.SaveGlobalText(const AText: string): Boolean;
begin
  Result := Assigned(FServices.SaveGlobalText) and FServices.SaveGlobalText(AText);
end;

class function TAtlasSettingsHost.ReadTeamFile(const AProject: string): TAtlasTeamSettings;
begin
  Result := Default(TAtlasTeamSettings);
  if Assigned(FServices.ReadTeamFile) then
  begin
    Result := FServices.ReadTeamFile(AProject);
  end;
end;

class function TAtlasSettingsHost.LocateTeamFile(const AProject: string): string;
begin
  Result := '';
  if Assigned(FServices.LocateTeamFile) then
  begin
    Result := FServices.LocateTeamFile(AProject);
  end;
end;

class procedure TAtlasSettingsHost.OpenTeamFile;
begin
  if Assigned(FServices.OpenTeamFile) then
  begin
    FServices.OpenTeamFile();
  end;
end;

class function TAtlasSettingsHost.PopupAnchor(const AOnAnchor: TFunc<TPoint>): TPoint;
begin
  if Assigned(FServices.PopupAnchor) then
  begin
    Result := FServices.PopupAnchor(AOnAnchor);
  end
  else if Assigned(AOnAnchor) then
  begin
    Result := AOnAnchor();
  end
  else
  begin
    Result := TPoint.Zero;
  end;
end;

class function TAtlasSettingsHost.RunServer(const ACommand, AArgumentsJson: string): TJSONValue;
begin
  Result := nil;
  if Assigned(FServices.RunServer) then
  begin
    Result := FServices.RunServer(ACommand, AArgumentsJson);
  end;
end;

class function TAtlasSettingsHost.ServerPath: string;
begin
  Result := '';
  if Assigned(FServices.ServerPath) then
  begin
    Result := FServices.ServerPath();
  end;
end;

end.
