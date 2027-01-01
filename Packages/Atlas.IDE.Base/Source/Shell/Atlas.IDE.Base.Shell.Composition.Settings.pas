/// <summary>Teil der Kompositionswurzel für Einstellungen und Thema (#227, #751).</summary>
/// <remarks>
/// Einstellungen und Thema: Optionsseiten (#227) mit ihren Haken, Prüfung und Regelkatalog des
/// Einstellungsdialogs, geänderte Einstellungen an alle Teile und Module (#1455) und das Thema der IDE (#751).
/// </remarks>
unit Atlas.IDE.Base.Shell.Composition.Settings;

interface

/// <summary>Optionsseiten, Befehle des Einstellungsdialogs und die Reaktion auf geänderte Einstellungen
/// anmelden.</summary>
procedure InstallSettings;
/// <summary>Reaktion auf geänderte Einstellungen lösen (vor dem Abbau der Teile).</summary>
procedure DetachSettings;
/// <summary>Wirksame experimentelle Funktionen (#834) im Statusfeld und im Protokoll nachführen; legt das Objekt beim
/// ersten Mal an.</summary>
procedure ApplyExperimental;
/// <summary>Experimentelle Funktionen (#834) freigeben, ihre Zeile verschwindet.</summary>
procedure StopExperimental;
/// <summary>Optionsseiten abmelden.</summary>
procedure UnregisterOptions;
/// <summary>Atlas-Symbol (#751) mit Titel und Beschreibung aus den Texten des Plugins und die Reaktion auf einen
/// Themenwechsel anmelden.</summary>
procedure RegisterSymbol;
/// <summary>Atlas-Symbol (#751) abmelden; nach den Optionsseiten und Fenstern, die es zeigen.</summary>
procedure UnregisterSymbol;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Product.Version,
  Atlas.Plugin.Diagnostics.TimeLimit,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Shell.Composition.PluginSettings,
  Atlas.ToolsApi.Theme.Symbol,
  Atlas.Plugin.Localization.FoundationTexts,
  Atlas.ToolsApi.Projects.TeamFile,
  Atlas.IDE.Base.Settings.Hosting.Options,
  Atlas.IDE.Base.Settings.Hosting.Services,
  Atlas.IDE.Base.Settings.Hosting.Experimental,
  Atlas.ToolsApi.Editor.Snippets,
  Atlas.IDE.Base.Shell.Composition.IdeAdapters,
  Atlas.IDE.Base.Core.Session.Paths,
  Atlas.IDE.Base.Shell.Composition.Session,
  Atlas.IDE.Base.Shell.Composition.Status,
  Atlas.IDE.Base.Shell.Composition.Undo,
  Atlas.IDE.Base.Shell.Composition.Tools,
  Atlas.IDE.Base.Shell.Composition.Features,
  Atlas.IDE.Base.Shell.Composition.Startup,
  Atlas.IDE.Base.Shell.Composition.Stability,
  Atlas.IDE.Base.Shell.Composition.HangGuard,
  Atlas.IDE.Base.Shell.Composition.Appearance;

var
  ExperimentalInstance: TAtlasIdeExperimental;

procedure ApplyExperimental;
begin
  if ExperimentalInstance = nil then
  begin
    ExperimentalInstance := TAtlasIdeExperimental.Create;
  end;
  ExperimentalInstance.ApplySettings;
end;

procedure StopExperimental;
begin
  FreeAndNil(ExperimentalInstance);
end;

/// <summary>Geänderte Einstellungen an die angemeldeten Module weitergeben (#1455), z. B. debug.* des Debuggers.
/// </summary>
procedure ModulesApplySettings;
var
  mFailure: string;
begin
  for mFailure in TAtlasModuleContributions.ApplySettings(AtlasModuleRegistry) do
  begin
    TAtlasGuard.Log('Einstellungen im Modul nicht übernommen: ' + mFailure);
  end;
end;

/// <summary>Teile mit eigenen Einstellungen außerhalb der Fenster: Änderungsprotokoll, Updates und
/// Diagnosemodus.</summary>
procedure ApplyPartSettings;
begin
  // undo.multiFile* (#721).
  ApplyUndoSettings;
  // updates.check (#495).
  if Updates <> nil then
  begin
    Updates.ApplySettings;
  end;
  // diagnosticMode.enabled (#479).
  if DiagnosticMode <> nil then
  begin
    DiagnosticMode.ApplySettings;
  end;
end;

/// <summary>Benachrichtigungen, Projektdatei, experimentelle Funktionen, Module, Zählung, Tipps und Zeitlimit.
/// </summary>
procedure ApplyServiceSettings;
begin
  // notifications.* (#601): an oder aus, Höchstzahl, Verhalten je Quelle.
  if Notifications <> nil then
  begin
    Notifications.ApplySettings;
  end;
  // Projektdatei .atlas an oder aus (#486).
  TAtlasIdeTeamFile.Refresh;
  // Wirksame experimentelle Funktionen im Statusfeld und im Protokoll (#834).
  ApplyExperimental;
  // Einstellungen der Module (#1455), z. B. debug.* des Debuggers.
  ModulesApplySettings;
  // Assistenten der Objektgalerie (#1821): generate.galleryWizards und Modulschalter.
  if Gallery <> nil then
  begin
    Gallery.Refresh;
  end;
  // tips.usageTracking (#757).
  if CommandUsage <> nil then
  begin
    CommandUsage.ApplySettings;
  end;
  // shortcutTips.* und neu belegte Tasten (#600); Zählung für „Atlas entdecken“ (#757).
  if ShortcutTips <> nil then
  begin
    ApplyShortcutTipsCounting;
    ShortcutTips.ApplySettings;
  end;
  TAtlasTimeLimit.LimitMs := PluginSettings.Current.ProviderTimeLimitMs;
  // Klarnamen in atlas.log nur ausdrücklich (#1478, diagnostics.log.names).
  TAtlasGuard.SetLogNames(PluginSettings.Current.LogNames);
  // Stabilitätsbuch an oder aus und seine Aufbewahrung (#4016).
  ApplyStabilitySettings;
  // Hänger-Sicherung aus (#4009): Bremsen lösen.
  ApplyHangGuardSettings;
end;

/// <summary>Geänderte Tastenkürzel sofort neu belegen, fremde Vervollständigung melden (#494); ein Schnellschalter
/// oder „Normal weiterarbeiten“ im abgesicherten Start meldet nach (#722).</summary>
procedure SettingsChanged;
begin
  RegisterFeatures;
  if SafeMode <> nil then
  begin
    SafeMode.UpdateFeatures;
  end;
  ApplyPartSettings;
  ApplyWindowSettings;
  ApplyServiceSettings;
  // Index-Optionen schreibt der Optionsdialog nach settings.json; der Server beobachtet die Datei (#652).
  // Statusfeld an, aus, Kurztext oder ausgeblendete Zeilen geändert (#591).
  RequestStatusRefresh;
end;

/// <summary>Optionsseiten (#227) mit ihren Haken: Die Seiten importieren die Features nicht, die sie
/// bedienen.</summary>
procedure RegisterOptions;
var
  mHooks: TAtlasOptionsHooks;
begin
  mHooks := Default(TAtlasOptionsHooks);
  // Kennzahlen, „Index neu aufbauen“ und „Index löschen“ der Einstellungsseite (#492), im Hintergrund (#874).
  mHooks.Command :=
    procedure(ACommand: string; ADone: TProc<TJSONValue>)
    begin
      ExecuteServerCommand(ACommand, ADone);
    end;
  mHooks.DefaultServerPath := TAtlasCodeInsightPaths.DefaultServerPath;
  mHooks.IdeTemplateFolder := TAtlasIdeSnippets.IdeTemplateFolder;
  mHooks.SnippetFolder := TAtlasIdeSnippets.SnippetFolder;
  TAtlasOptionsRegistration.Register(mHooks);
end;

/// <summary>Prüfung und Regelkatalog des Einstellungsdialogs (#227): nur ein laufender Server, keiner wird
/// gestartet.</summary>
function ProjectSettingsCommand(const ACommand, AArgumentsJson: string): TJSONValue;
const
  cCommandTimeoutMs = 5000;
begin
  Result := nil;
  if Manager <> nil then
  begin
    Result := Manager.RunServerCommand(ACommand, AArgumentsJson, cCommandTimeoutMs);
  end;
end;

/// <summary>Setzt den Weg zum Server und den Pfad seiner exe für die Optionsseiten; nil nimmt sie zurück.</summary>
procedure UseServer(const ARun: TAtlasSettingsCommand; const APath: TFunc<string>);
var
  mServices: TAtlasSettingsServices;
begin
  mServices := TAtlasSettingsHost.Services;
  mServices.RunServer := ARun;
  mServices.ServerPath := APath;
  TAtlasSettingsHost.Use(mServices);
end;

procedure RegisterSymbol;
begin
  TAtlasIdeSymbol.Register(TAtlasFoundationStrings.Fmt(TAtlasFoundationTextId.SymbolTitle,
    [TAtlasPluginVersion.cVersion]), TAtlasFoundationStrings.Text(TAtlasFoundationTextId.SymbolDescription),
    ThemeChanged);
end;

procedure UnregisterSymbol;
begin
  TAtlasIdeSymbol.Unregister;
end;

procedure InstallSettings;
begin
  InstallUiTheme;
  PluginSettings.OnChanged := SettingsChanged;
  UseServer(ProjectSettingsCommand, ServerPath);
  RegisterOptions;
end;

procedure DetachSettings;
begin
  PluginSettings.OnChanged := nil;
  UninstallUiTheme;
end;

procedure UnregisterOptions;
begin
  TAtlasOptionsRegistration.Unregister;
  UseServer(nil, nil);
end;

end.
