/// <summary>Einstellungen des Plugins aus Registry und settings.json und der aktuelle Stand für alle Teile des
/// Plugins.</summary>
/// <remarks>
/// Einstellungen des Plugins in der Registry (HKCU\Software\Atlas\IdePlugin,
/// #227) und der aktuelle Stand für alle Teile des Plugins. Gelesen wird
/// einmal beim ersten Zugriff, geschrieben über Update (Optionsseite, gezogene
/// Breiten, eingeklapptes Panel). Die Ablage in der Registry setzt die
/// Kompositionswurzel ein (StoreFactory, Atlas.IDE.Base.Adapters.RegistryStore).
/// Schnellschalter (#604): Current liefert die wirksamen Werte, also die
/// gespeicherten mit den Sitzungswerten darüber (nur für diese Sitzung, „Alles
/// aus“); Stored die gespeicherten für Optionsseite und Update. Sitzungswerte
/// landen nie in der Registry.
/// Ort der Einstellungen: Index, Speicher, XMLDoc, Inlay-Hints, Schnellbefehle
/// und Kompilieren nach dem Speichern gelten auch für den Server und liegen in
/// %APPDATA%\Atlas\settings.json (TAtlasRoutedSettingsStore); der Server liest
/// die Datei selbst und beobachtet sie. Alte Werte aus der Registry übernimmt
/// das erste Lesen einmal in die Datei.
/// Zwei IDEs benutzen dieselbe Registry und dieselbe Datei: Update liest beide
/// vor dem Speichern neu und behält, was die andere IDE geändert hat
/// (TAtlasSettingsMerge.Rebased).
/// Abgesicherter Start (#722): Vor jeder gespeicherten Änderung kommt der alte
/// Stand in die Einstellungsstände (%APPDATA%\Atlas\settings-history.json),
/// höchstens safeMode.keepSettingsHistory; Restore setzt auf einen davon zurück.
/// Experimentelle Funktionen (#834): Ohne Hauptschalter experimental.enabled
/// liefert Current für jede Einstellung mit x-experimental die Vorgabe; Stored
/// behält den gespeicherten Wert.
/// Modul-Schalter (#1454): Ist ein Modul aus, liefert Current für jede
/// Einstellung des Moduls „aus“ (TAtlasModuleSwitches); Stored behält die
/// gespeicherten Werte.
/// Umbenannte Einstellungen (#1280, x-renamedFrom): Vor dem ersten Lesen
/// übernimmt TAtlasSettingsRenames frühere Registry-Namen (z. B.
/// WelcomePageIssuesTracker → IssuesTracker) und entfernt sie; jede Übernahme
/// steht einmal im Protokoll.
/// Abfragen (#1262): Ein früheres issues.query (Registry IssuesQuery bzw.
/// WelcomePageIssuesQuery) wird einmal zur Abfrage „Standard“ in
/// issues.queries (settings.json); der Registry-Name geht erst, wenn die Datei
/// geschrieben ist.</remarks>
unit Atlas.IDE.Base.Core.Settings;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.History,
  Atlas.Plugin.Settings.Catalog,
  Atlas.Plugin.Settings.QuickToggles,
  Atlas.Plugin.Settings.ModuleSwitches,
  Atlas.Plugin.Settings.Contract.Store;

type
  PAtlasPluginSettings = Atlas.Plugin.Settings.Values.PAtlasPluginSettings;

  /// <summary>Ablage der gespeicherten Plugin-Einstellungen (Registry); AWrite: zum Schreiben öffnen. Muss auch
  /// IAtlasSettingsNames unterstützen.</summary>
  TAtlasSettingsStoreFactory = reference to function(AWrite: Boolean): IAtlasSettingsStore;

  TAtlasIdeSettings = class
  private class var
    FOnChanged: TProc;
    FStoreFactory: TAtlasSettingsStoreFactory;
  private
    /// <summary>Liest die Einstellungen beim ersten Zugriff einmal ein und übernimmt alte Werte nach
    /// settings.json.</summary>
    class procedure EnsureLoaded; static;
    /// <summary>Berechnet die wirksamen Werte neu und meldet die Änderung.</summary>
    class procedure Changed; static;
    /// <summary>Ablage in der Registry (AWrite: zum Schreiben); ohne StoreFactory eine leere Ablage im Speicher.
    /// </summary>
    class function Store(AWrite: Boolean): IAtlasSettingsStore; static;
  public
    /// <summary>Globale Einstellungsdatei; öffentlich für die Seite Prüfregeln und das Fenster Atlas-Prüfung
    /// (#909), die Regeln ohne Projekt dort speichern.</summary>
    class function GlobalFile: string; static;
    /// <summary>False, wenn die Datei da, aber nicht lesbar ist; dann wird sie auch nicht geschrieben.
    /// Öffentlich für die gezielten Änderungen der Prüfregeln (#909).</summary>
    class function LoadGlobal(out AContent: TAtlasTextFileContent): Boolean; static;
    /// <summary>Schreibt AText nach settings.json, wenn er sich von AContent unterscheidet. False, wenn das nicht
    /// ging (Schreibrecht, Sperre): Die Werte gelten dann nur für die Sitzung.</summary>
    class function SaveGlobal(const AContent: TAtlasTextFileContent; const AText: string): Boolean; static;
    /// <summary>Wirksame Werte: gespeichert, darüber die Sitzungswerte der Schnellschalter (#604).</summary>
    class function Current: TAtlasPluginSettings; static;
    /// <summary>Gespeicherte Werte (Registry) ohne Sitzungswerte; Grundlage für Optionsseite und Update.</summary>
    class function Stored: TAtlasPluginSettings; static;
    /// <summary>Wirksame Werte ohne Kopie, für häufige Abfragen beim Zeichnen; nur lesen, nur im
    /// Hauptthread.</summary>
    class function CurrentRef: PAtlasPluginSettings; static;
    /// <summary>Übernimmt und speichert ASettings (gespeicherte Werte, ohne Sitzungswerte).</summary>
    class procedure Update(const ASettings: TAtlasPluginSettings); static;
    /// <summary>Wächst mit jeder Änderung der wirksamen Werte (#2929): Wer Current kopiert behält, fragt nur
    /// hier, ob die Kopie noch stimmt (TAtlasSettings).</summary>
    class function Revision: Cardinal; static;
    /// <summary>Inhalt von %APPDATA%\Atlas\settings.json ('' ohne Datei) für Export und Import (#723).</summary>
    class function GlobalText: string; static;
    /// <summary>Schreibt AText nach settings.json (#723); False, wenn die Datei nicht lesbar oder nicht schreibbar ist.
    /// Danach Update aufrufen, damit die umgeleiteten Plugin-Werte dazukommen.</summary>
    class function SaveGlobalText(const AText: string): Boolean; static;
    /// <summary>Sitzungswerte der Schnellschalter (#604).</summary>
    class function Session: TAtlasToggleSession; static;
    /// <summary>Setzt die Sitzungswerte der Schnellschalter und meldet die Änderung.</summary>
    class procedure SetSession(const ASession: TAtlasToggleSession); static;
    /// <summary>Schnellschalter aus Plugin-Katalog und atlas.schema.json in der Sprache der Oberfläche.</summary>
    class function QuickToggles: TArray<TAtlasQuickToggle>; static;
    /// <summary>Modul-Schalter aus dem Katalog (#1454), einmal gelesen.</summary>
    class function ModuleSwitches: TArray<TAtlasModuleSwitch>; static;
    /// <summary>Ist das Modul AModule (x-module, z. B. "debug") wirksam an, auch nach Schnellschaltern? Unbekannte
    /// Kennung = an.</summary>
    class function ModuleOn(const AModule: string): Boolean; static;
    /// <summary>Experimentelle Plugin-Einstellungen aus dem Katalog (#834), einmal gelesen.</summary>
    class function ExperimentalEntries: TArray<TAtlasCatalogEntry>; static;
    /// <summary>Schlüssel der experimentellen Schalter, die gerade wirken (Plugin und settings.json); leer ohne
    /// Hauptschalter. Für Statusfeld, Fehlerbericht und Diagnoselog.</summary>
    class function ActiveExperimental: TArray<string>; static;
    /// <summary>Gemerkte Einstellungsstände, neuester zuerst (#722).</summary>
    class function History: TAtlasSettingsHistory; static;
    /// <summary>Gespeicherte Einstellungen auf Stand AIndex zurücksetzen; der jetzige Stand wird selbst
    /// gemerkt.</summary>
    class procedure Restore(AIndex: Integer); static;
    /// <summary>Beim Entladen: Einstellungsstände freigeben.</summary>
    class procedure Release; static;
    /// <summary>Für Diagnose und Tests: gelesene Werte und Schalter verwerfen, beim nächsten Zugriff neu lesen.
    /// </summary>
    class procedure Reload; static;
    /// <summary>Nach Update (Optionsseite, Menü Atlas): z. B. Tastenkürzel neu belegen (#494).</summary>
    class property OnChanged: TProc read FOnChanged write FOnChanged;
    /// <summary>Legt die Ablage in der Registry an; setzt die Kompositionswurzel, bevor jemand Einstellungen liest
    /// (Atlas.IDE.Base.Adapters.RegistryStore).</summary>
    class property StoreFactory: TAtlasSettingsStoreFactory read FStoreFactory write FStoreFactory;
  end;

const
  /// <summary>Gleicher Wert wie im Vertrag; dort lesen ihn Hosting und Framework ohne Core (Rollenmatrix).</summary>
  cAtlasRegistryKey = Atlas.Plugin.Settings.Contract.Store.cAtlasRegistryKey;

implementation

uses
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.QueryMigration,
  System.IOUtils,
  System.DateUtils,
  Atlas.Plugin.Settings.SchemaData,
  Atlas.Plugin.Settings.Layers,
  Atlas.Plugin.Settings.NodeScope,
  Atlas.Plugin.Settings.Scopes,
  Atlas.Plugin.Settings.Renames,
  Atlas.Plugin.Settings.Experimental,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.DataFile,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Files.Contract,
  Atlas.Text.AppData;

type
  /// <summary>Zustand von TAtlasIdeSettings (gelesene, wirksame Werte, Schnellschalter, Stände, Katalogteile).
  /// </summary>
  TSettingsState = record
    Stored: TAtlasPluginSettings;
    /// <summary>Stand in Registry und settings.json, wie ihn diese IDE zuletzt gelesen hat. Anders als Stored, wenn
    /// sich etwas nicht speichern ließ.</summary>
    Persisted: TAtlasPluginSettings;
    Effective: TAtlasPluginSettings;
    Session: TAtlasToggleSession;
    Toggles: TArray<TAtlasQuickToggle>;
    TogglesEnglish: Boolean;
    TogglesBuilt: Boolean;
    History: TAtlasSettingsHistory;
    /// <summary>settings-history.json war beim Lesen gesperrt: SaveHistory überschreibt sie nicht.
    /// </summary>
    HistoryKept: Boolean;
    Loaded: Boolean;
    /// <summary>Zählt jede Neuberechnung von Effective (UpdateEffective); siehe TAtlasIdeSettings.Revision.
    /// </summary>
    Revision: Cardinal;
    Experimental: TArray<TAtlasCatalogEntry>;
    ExperimentalRead: Boolean;
    Modules: TArray<TAtlasModuleSwitch>;
    ModulesRead: Boolean;
    /// <summary>Kennungen der wirksam ausgeschalteten Module; entsteht mit Effective. ModuleOn liest nur hier:
    /// Die Feature-Tabelle fragt es je Teil und Modulanmeldung, auch während eines Builds.</summary>
    OffModules: TArray<string>;
  end;

var
  GState: TSettingsState;

/// <summary>Katalog der eingebauten Schemata, einmal gelesen: Ihn je Änderung der Einstellungen neu zu parsen
/// (ActiveExperimental) kostete über eine halbe Sekunde im Hauptthread.</summary>
function Catalog: TAtlasSettingsCatalog;
begin
  Result := TAtlasSettingsCatalog.Shared;
end;

/// <summary>Umbenannte Einstellungen (x-renamedFrom, #1280) in der Registry übernehmen; jede Übernahme steht
/// einmal im Protokoll.</summary>
procedure ApplyRenames;
var
  mStore: IAtlasSettingsStore;
  mRename: TAtlasSettingsRename;
begin
  mStore := TAtlasIdeSettings.Store(True);
  for mRename in TAtlasSettingsRenames.Apply(mStore, mStore as IAtlasSettingsNames, Catalog) do
  begin
    TAtlasGuard.Log(mRename.LogLine);
  end;
end;

/// <summary>issues.query als Abfrage „Standard“ nach issues.queries (#1262); True, wenn ARouted geändert
/// wurde. Der Registry-Name geht über RemoveLegacyQuery erst nach dem Speichern der Datei.</summary>
function MigrateQuery(const ARouted: IAtlasSettingsStore;
  out AMigration: TAtlasSettingsQueryMigration): Boolean;
var
  mLegacy: IAtlasSettingsStore;
begin
  mLegacy := TAtlasIdeSettings.Store(False);
  AMigration := TAtlasSettingsQueryMigrations.Migrate(mLegacy, mLegacy as IAtlasSettingsNames, ARouted);
  Result := AMigration.Moved;
end;

procedure RemoveLegacyQuery(const AMigration: TAtlasSettingsQueryMigration);
var
  mNames: IAtlasSettingsNames;
begin
  if not AMigration.Found then
  begin
    Exit;
  end;
  mNames := TAtlasIdeSettings.Store(True) as IAtlasSettingsNames;
  TAtlasSettingsQueryMigrations.RemoveLegacy(mNames);
  TAtlasGuard.Log(AMigration.LogLine);
end;

function HistoryFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Roaming, 'Atlas'), 'settings-history.json');
end;

procedure SaveHistory;
var
  mSnapshots: TAtlasSettingsHistory;
begin
  // Erst laden: Das setzt GState.HistoryKept.
  mSnapshots := TAtlasIdeSettings.History;
  // Gesperrt gelesene Datei nicht mit den Ständen dieser Sitzung allein überschreiben.
  if not GState.HistoryKept then
  begin
    TAtlasDataFile.Write(HistoryFile, mSnapshots.ToJson);
  end;
end;

/// <summary>Gespeichert, darüber Sitzungswerte, Einstellungen ausgeschalteter Module auf „aus“ (#1454), ohne
/// Hauptschalter experimentelle Werte auf Vorgabe.</summary>
function EffectiveSettings: TAtlasPluginSettings;
begin
  Result := TAtlasExperimental.Apply(TAtlasModuleSwitches.Apply(GState.Session.Apply(GState.Stored,
    TAtlasIdeSettings.QuickToggles), TAtlasIdeSettings.ModuleSwitches), TAtlasIdeSettings.ExperimentalEntries);
end;

/// <summary>Wirksame Werte neu bilden, dazu die ausgeschalteten Module. Einmal je Änderung: Ob ein Modul aus ist,
/// liest TAtlasModuleSwitches aus allen gespeicherten Werten (TAtlasMemorySettingsStore.FromSettings).</summary>
procedure UpdateEffective;
begin
  GState.Effective := EffectiveSettings;
  GState.OffModules := TAtlasModuleSwitches.OffModules(GState.Effective, TAtlasIdeSettings.ModuleSwitches);
  // Ohne Überlauf: nach High(Cardinal) wieder bei 0, Leser vergleichen nur auf Gleichheit.
  if GState.Revision = High(Cardinal) then
  begin
    GState.Revision := 0;
  end
  else
  begin
    Inc(GState.Revision);
  end;
end;

/// <summary>Liest den Stand in Registry und settings.json; False, wenn die Datei da, aber nicht lesbar ist.</summary>
function ReadPersisted(out ASettings: TAtlasPluginSettings): Boolean;
var
  mContent: TAtlasTextFileContent;
  mStore: IAtlasSettingsStore;
begin
  ASettings := TAtlasPluginSettings.Defaults;
  Result := TAtlasIdeSettings.LoadGlobal(mContent);
  if Result then
  begin
    mStore := TAtlasRoutedSettingsStore.Create(TAtlasIdeSettings.Store(False), mContent.Text);
    ASettings.Load(mStore);
  end;
end;

/// <summary>Merkt den eben gelesenen oder geschriebenen Stand für den nächsten Vergleich; war die Datei nicht lesbar,
/// bleibt der bisherige.</summary>
procedure RememberPersisted;
var
  mNow: TAtlasPluginSettings;
begin
  if ReadPersisted(mNow) then
  begin
    GState.Persisted := mNow;
  end;
end;

{ TAtlasIdeSettings }

class procedure TAtlasIdeSettings.EnsureLoaded;
var
  mContent: TAtlasTextFileContent;
  mReadable: Boolean;
  mRouted: TAtlasRoutedSettingsStore;
  mStore: IAtlasSettingsStore;
  mChanged: Boolean;
  mMigration: TAtlasSettingsQueryMigration;
begin
  if GState.Loaded then
  begin
    Exit;
  end;
  GState.Stored := TAtlasPluginSettings.Defaults;
  ApplyRenames;
  mReadable := LoadGlobal(mContent);
  mRouted := TAtlasRoutedSettingsStore.Create(Store(False), mContent.Text);
  mStore := mRouted;
  // Einmalig: Werte, die bis hierher in der Registry lagen, nach settings.json.
  mChanged := mRouted.Migrate;
  mMigration := Default(TAtlasSettingsQueryMigration);
  // Eine nicht lesbare Datei wird nicht geschrieben: dann bleibt auch issues.query in der Registry.
  if mReadable and MigrateQuery(mStore, mMigration) then
  begin
    mChanged := True;
  end;
  if mChanged and mReadable then
  begin
    SaveGlobal(mContent, mRouted.Text);
  end;
  if mReadable then
  begin
    RemoveLegacyQuery(mMigration);
  end;
  GState.Stored.Load(mStore);
  GState.Persisted := GState.Stored;
  GState.Loaded := True;
  UpdateEffective;
end;

class procedure TAtlasIdeSettings.Changed;
begin
  UpdateEffective;
  if Assigned(FOnChanged) then
  begin
    FOnChanged();
  end;
end;

class function TAtlasIdeSettings.Store(AWrite: Boolean): IAtlasSettingsStore;
begin
  Result := nil;
  if Assigned(FStoreFactory) then
  begin
    Result := FStoreFactory(AWrite);
  end;
  if Result = nil then
  begin
    // Ohne Kompositionswurzel (Werkzeuge, Tests): Vorgaben, nichts landet in der Registry.
    Result := TAtlasMemorySettingsStore.Create;
  end;
end;

class function TAtlasIdeSettings.GlobalFile: string;
begin
  Result := TAtlasSettingsFiles.GlobalFile(TAppData.Roaming);
end;

class function TAtlasIdeSettings.LoadGlobal(out AContent: TAtlasTextFileContent): Boolean;
begin
  AContent := Default(TAtlasTextFileContent);
  AContent.Encoding := TAtlasTextEncoding.Utf8;
  Result := True;
  try
    if (GlobalFile <> '') and TFile.Exists(GlobalFile) then
    begin
      AContent := TAtlasTextFile.Load(GlobalFile);
    end;
  except
    // Gesperrt oder unlesbar: wie keine Datei für diese Sitzung, aber nicht überschreiben.
    on E: Exception do
    begin
      if not TAtlasTextFile.IsReadError(E) then
      begin
        raise;
      end;
      AContent.Text := '';
      Result := False;
    end;
  end;
end;

class function TAtlasIdeSettings.SaveGlobal(const AContent: TAtlasTextFileContent; const AText: string): Boolean;
var
  mContent: TAtlasTextFileContent;
begin
  Result := AText = AContent.Text;
  if (GlobalFile = '') or Result then
  begin
    Exit;
  end;
  mContent := AContent;
  mContent.Text := AText;
  try
    ForceDirectories(ExtractFileDir(GlobalFile));
    TAtlasTextFile.Save(GlobalFile, mContent);
    Result := True;
  except
    // Ohne Schreibrecht oder bei fremder Sperre bleiben die Werte für diese Sitzung bestehen. Ins
    // Protokoll ohne Pfad: Die Meldung von EAtlasTextFileError nennt keinen, andere nur mit Klasse.
    on E: EAtlasTextFileError do
      TAtlasGuard.Log('Einstellungen nicht gespeichert: ' + TAtlasGuard.MessageText(E.Message));
    on E: Exception do
      TAtlasGuard.Log('Einstellungen nicht gespeichert: ' + E.ClassName);
  end;
end;

class function TAtlasIdeSettings.Current: TAtlasPluginSettings;
begin
  EnsureLoaded;
  Result := GState.Effective;
end;

class function TAtlasIdeSettings.Stored: TAtlasPluginSettings;
begin
  EnsureLoaded;
  Result := GState.Stored;
end;

class function TAtlasIdeSettings.CurrentRef: PAtlasPluginSettings;
begin
  EnsureLoaded;
  Result := @GState.Effective;
end;

class function TAtlasIdeSettings.Revision: Cardinal;
begin
  EnsureLoaded;
  Result := GState.Revision;
end;

class procedure TAtlasIdeSettings.Update(const ASettings: TAtlasPluginSettings);
var
  mContent: TAtlasTextFileContent;
  mReadable: Boolean;
  mRouted: TAtlasRoutedSettingsStore;
  mStore: IAtlasSettingsStore;
  mNext, mForeign: TAtlasPluginSettings;
begin
  EnsureLoaded;
  mNext := ASettings;
  mNext.Normalize;
  if ReadPersisted(mForeign) then
  begin
    mNext := TAtlasSettingsMerge.Rebased(GState.Persisted, mNext, mForeign);
  end;
  // Alten Stand merken (#722); Fehler beim Schreiben der Datei stören das Speichern nicht.
  try
    History.Push(GState.Stored, mNext, TTimeZone.Local.ToUniversalTime(Now), mNext.SafeKeepSettingsHistory);
    SaveHistory;
  except
    // Der Grund steht einmal im Protokoll (ohne Pfad).
    on E: Exception do
      TAtlasDataFile.ReportNotWritten('Einstellungsverlauf', E);
  end;
  GState.Stored := mNext;
  GState.Loaded := True;
  // settings.json frisch lesen: Der Dialog der globalen Einstellungen schreibt dieselbe Datei.
  mReadable := LoadGlobal(mContent);
  mRouted := TAtlasRoutedSettingsStore.Create(Store(True), mContent.Text);
  mStore := mRouted;
  GState.Stored.Save(mStore);
  // Frühere Schlüssel (hints.xmlDocFull) räumt das Speichern gleich mit ab, sonst meldet der Server sie weiter.
  mRouted.MigrateFormerKeys;
  if mReadable then
  begin
    SaveGlobal(mContent, mRouted.Text);
  end;
  RememberPersisted;
  Changed;
end;

class function TAtlasIdeSettings.GlobalText: string;
var
  mContent: TAtlasTextFileContent;
begin
  LoadGlobal(mContent);
  Result := mContent.Text;
end;

class function TAtlasIdeSettings.SaveGlobalText(const AText: string): Boolean;
var
  mContent: TAtlasTextFileContent;
begin
  Result := LoadGlobal(mContent) and SaveGlobal(mContent, AText);
end;

class function TAtlasIdeSettings.Session: TAtlasToggleSession;
begin
  Result := GState.Session;
end;

class procedure TAtlasIdeSettings.SetSession(const ASession: TAtlasToggleSession);
begin
  EnsureLoaded;
  GState.Session := ASession;
  Changed;
end;

class function TAtlasIdeSettings.QuickToggles: TArray<TAtlasQuickToggle>;
var
  mEnglish: Boolean;
begin
  mEnglish := TAtlasStrings.Language = TAtlasLanguage.English;
  if not GState.TogglesBuilt or (mEnglish <> GState.TogglesEnglish) then
  begin
    GState.Toggles := TAtlasQuickToggles.Build(TAtlasQuickToggles.PluginCatalog, AtlasSchemaJson, mEnglish);
    GState.TogglesEnglish := mEnglish;
    GState.TogglesBuilt := True;
  end;
  Result := GState.Toggles;
end;

class function TAtlasIdeSettings.ModuleSwitches: TArray<TAtlasModuleSwitch>;
begin
  if not GState.ModulesRead then
  begin
    GState.Modules := TAtlasModuleSwitches.Read(Catalog);
    GState.ModulesRead := True;
  end;
  Result := GState.Modules;
end;

class function TAtlasIdeSettings.ModuleOn(const AModule: string): Boolean;
begin
  EnsureLoaded;
  // Der Schalter selbst gehört nicht zu seinen Mitgliedern: In GState.Effective steht sein Wert samt Sitzungswert,
  // OffModules entsteht daraus bei jeder Änderung (UpdateEffective).
  Result := TAtlasModuleSwitches.IsOnAmong(GState.OffModules, AModule);
end;

class function TAtlasIdeSettings.ExperimentalEntries: TArray<TAtlasCatalogEntry>;
begin
  if not GState.ExperimentalRead then
  begin
    GState.Experimental := TAtlasExperimental.PluginEntries(Catalog);
    GState.ExperimentalRead := True;
  end;
  Result := GState.Experimental;
end;

class function TAtlasIdeSettings.ActiveExperimental: TArray<string>;
begin
  EnsureLoaded;
  Result := TAtlasExperimental.Active(GState.Session.Apply(GState.Stored, QuickToggles), GlobalText, Catalog);
end;

class function TAtlasIdeSettings.History: TAtlasSettingsHistory;
begin
  if GState.History = nil then
  begin
    GState.History := TAtlasSettingsHistory.Create;
    // Zustände (x-state) wie gemerkte Knöpfe und Breiten verdrängen keine echten Stände (#2546).
    GState.History.Ignored := TAtlasSettingsHistory.StateNames(Catalog);
    // Fehlt, unbrauchbar (dann als .defekt beiseitegelegt) oder gesperrt: ohne gemerkte Stände weiter.
    GState.HistoryKept := not TAtlasDataFile.Writable(TAtlasDataFile.Load(HistoryFile, 'Einstellungsverlauf',
      function(const AText: string): Boolean
      begin
        Result := GState.History.LoadJson(AText);
      end));
    if GState.HistoryKept then
    begin
      GState.History.Clear;
    end;
  end;
  Result := GState.History;
end;

class procedure TAtlasIdeSettings.Restore(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex >= History.Count) then
  begin
    Exit;
  end;
  Update(History[AIndex].Settings);
end;

class procedure TAtlasIdeSettings.Release;
begin
  FreeAndNil(GState.History);
  GState.Experimental := nil;
  GState.ExperimentalRead := False;
  GState.Modules := nil;
  GState.ModulesRead := False;
  GState.OffModules := nil;
end;

class procedure TAtlasIdeSettings.Reload;
begin
  GState.Loaded := False;
  // Den alten Stand nicht bis zum nächsten Lesen halten: Der nächste Zugriff liest ohnehin neu.
  GState.Stored := Default(TAtlasPluginSettings);
  GState.Persisted := Default(TAtlasPluginSettings);
  GState.Effective := Default(TAtlasPluginSettings);
  GState.OffModules := nil;
  GState.Toggles := nil;
  GState.TogglesBuilt := False;
end;

end.
