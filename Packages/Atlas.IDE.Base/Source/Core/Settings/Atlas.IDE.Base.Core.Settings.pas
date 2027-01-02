/// <summary>Einstellungen des Plugins aus Registry und settings.json und der aktuelle Stand für alle Teile des
/// Plugins.</summary>
/// <remarks>
/// Einstellungen des Plugins in der Registry (HKCU\Software\Atlas\IdePlugin,
/// #227) und der aktuelle Stand für alle Teile des Plugins. Gelesen wird
/// einmal beim ersten Zugriff, geschrieben über Update (Optionsseite, gezogene
/// Breiten, eingeklapptes Panel). Die Ablage in der Registry gibt die
/// Kompositionswurzel in den Konstruktor (Atlas.IDE.Base.Adapters.RegistryStore).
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
/// (TAtlasSettingsMerge.Rebased). Lesen, Zusammenführen und Schreiben laufen
/// unter einer Sperre für alle IDEs (#4347, Atlas.IDE.Base.Adapters.SettingsLock).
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
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.History,
  Atlas.Plugin.Settings.Catalog,
  Atlas.Plugin.Settings.QuickToggles,
  Atlas.Plugin.Settings.ModuleSwitches,
  Atlas.Plugin.Settings.QueryMigration,
  Atlas.Plugin.Settings.Contract.Store;

type
  /// <summary>Ablage der gespeicherten Plugin-Einstellungen (Registry); AWrite: zum Schreiben öffnen. Muss auch
  /// IAtlasSettingsNames unterstützen.</summary>
  TAtlasSettingsStoreFactory = reference to function(AWrite: Boolean): IAtlasSettingsStore;

  /// <summary>Führt AWork aus, während keine andere IDE ihre Einstellungen speichert.</summary>
  TAtlasSettingsLock = reference to procedure(const AWork: TProc);

  /// <summary>Gelesene und wirksame Einstellungen des Plugins samt Sitzungswerten, Schaltern und gemerkten
  /// Ständen. Ein Objekt je IDE, angelegt von der Kompositionswurzel von Base
  /// (Atlas.IDE.Base.Shell.Composition.PluginSettings); Module lesen über TAtlasSettings.</summary>
  TAtlasIdeSettings = class
  private type
    /// <summary>Teile des Katalogs, je einmal gelesen; die Schnellschalter neu nach einem Wechsel der Sprache.
    /// </summary>
    TCatalogParts = record
      Toggles: TArray<TAtlasQuickToggle>;
      TogglesEnglish: Boolean;
      TogglesBuilt: Boolean;
      Experimental: TArray<TAtlasCatalogEntry>;
      ExperimentalRead: Boolean;
      Modules: TArray<TAtlasModuleSwitch>;
      ModulesRead: Boolean;
    end;
  private
    FOnChanged: TProc;
    FStoreFactory: TAtlasSettingsStoreFactory;
    FLock: TAtlasSettingsLock;
    FStored: TAtlasPluginSettings;
    /// <summary>Stand in Registry und settings.json, wie ihn diese IDE zuletzt gelesen hat. Anders als FStored, wenn
    /// sich etwas nicht speichern ließ.</summary>
    FPersisted: TAtlasPluginSettings;
    FEffective: TAtlasPluginSettings;
    FSession: TAtlasToggleSession;
    FParts: TCatalogParts;
    FHistory: TAtlasSettingsHistory;
    /// <summary>settings-history.json war beim Lesen gesperrt: SaveHistory überschreibt sie nicht.</summary>
    FHistoryKept: Boolean;
    FLoaded: Boolean;
    /// <summary>Zählt jede Neuberechnung von FEffective (UpdateEffective); siehe Revision.</summary>
    FRevision: Cardinal;
    /// <summary>Kennungen der wirksam ausgeschalteten Module; entsteht mit FEffective. ModuleOn liest nur hier:
    /// Die Feature-Tabelle fragt es je Teil und Modulanmeldung, auch während eines Builds.</summary>
    FOffModules: TArray<string>;
    /// <summary>Liest die Einstellungen beim ersten Zugriff einmal ein und übernimmt alte Werte nach
    /// settings.json.</summary>
    procedure EnsureLoaded;
    /// <summary>Berechnet die wirksamen Werte neu und meldet die Änderung.</summary>
    procedure Changed;
    /// <summary>Ablage in der Registry (AWrite: zum Schreiben); ohne Fabrik eine leere Ablage im Speicher.</summary>
    function Store(AWrite: Boolean): IAtlasSettingsStore;
    /// <summary>Umbenannte Einstellungen (x-renamedFrom, #1280) in der Registry übernehmen; jede Übernahme steht
    /// einmal im Protokoll.</summary>
    procedure ApplyRenames;
    /// <summary>issues.query als Abfrage „Standard“ nach issues.queries (#1262); True, wenn ARouted geändert
    /// wurde. Der Registry-Name geht über RemoveLegacyQuery erst nach dem Speichern der Datei.</summary>
    function MigrateQuery(const ARouted: IAtlasSettingsStore;
      out AMigration: TAtlasSettingsQueryMigration): Boolean;
    /// <summary>Entfernt den früheren Registry-Namen von issues.query, wenn AMigration einen gefunden hat.</summary>
    procedure RemoveLegacyQuery(const AMigration: TAtlasSettingsQueryMigration);
    /// <summary>Schreibt die gemerkten Stände nach settings-history.json, außer die Datei war gesperrt.</summary>
    procedure SaveHistory;
    /// <summary>Gespeichert, darüber Sitzungswerte, Einstellungen ausgeschalteter Module auf „aus“ (#1454), ohne
    /// Hauptschalter experimentelle Werte auf Vorgabe.</summary>
    function EffectiveSettings: TAtlasPluginSettings;
    /// <summary>Wirksame Werte neu bilden, dazu die ausgeschalteten Module. Einmal je Änderung: Ob ein Modul aus
    /// ist, liest TAtlasModuleSwitches aus allen gespeicherten Werten.</summary>
    procedure UpdateEffective;
    /// <summary>Liest den Stand in Registry und settings.json; False, wenn die Datei da, aber nicht lesbar ist.
    /// </summary>
    function ReadPersisted(out ASettings: TAtlasPluginSettings): Boolean;
    /// <summary>Merkt den eben gelesenen oder geschriebenen Stand für den nächsten Vergleich; war die Datei nicht
    /// lesbar, bleibt der bisherige.</summary>
    procedure RememberPersisted;
    /// <summary>Übernimmt ASettings samt allem, was eine andere IDE inzwischen gespeichert hat, und speichert das
    /// Ergebnis. Läuft unter FLock.</summary>
    procedure MergeAndSave(const ASettings: TAtlasPluginSettings);
  public
    /// <summary>AStoreFactory legt die Ablage in der Registry an (Atlas.IDE.Base.Adapters.RegistryStore); nil: leere
    /// Ablage im Speicher, nichts landet in der Registry. ALock hält beim Speichern andere IDEs fern
    /// (Atlas.IDE.Base.Adapters.SettingsLock); nil: ohne Sperre. Gelesen wird erst beim ersten Zugriff.</summary>
    constructor Create(const AStoreFactory: TAtlasSettingsStoreFactory; const ALock: TAtlasSettingsLock);
    destructor Destroy; override;
    /// <summary>Wirksame Werte: gespeichert, darüber die Sitzungswerte der Schnellschalter (#604).</summary>
    function Current: TAtlasPluginSettings;
    /// <summary>Gespeicherte Werte (Registry) ohne Sitzungswerte; Grundlage für Optionsseite und Update.</summary>
    function Stored: TAtlasPluginSettings;
    /// <summary>Übernimmt und speichert ASettings (gespeicherte Werte, ohne Sitzungswerte).</summary>
    procedure Update(const ASettings: TAtlasPluginSettings);
    /// <summary>Wächst mit jeder Änderung der wirksamen Werte (#2929): Wer Current kopiert behält, fragt nur
    /// hier, ob die Kopie noch stimmt (TAtlasSettings).</summary>
    function Revision: Cardinal;
    /// <summary>Sitzungswerte der Schnellschalter (#604).</summary>
    function Session: TAtlasToggleSession;
    /// <summary>Setzt die Sitzungswerte der Schnellschalter und meldet die Änderung.</summary>
    procedure SetSession(const ASession: TAtlasToggleSession);
    /// <summary>Schnellschalter aus Plugin-Katalog und atlas.schema.json in der Sprache der Oberfläche.</summary>
    function QuickToggles: TArray<TAtlasQuickToggle>;
    /// <summary>Modul-Schalter aus dem Katalog (#1454), einmal gelesen.</summary>
    function ModuleSwitches: TArray<TAtlasModuleSwitch>;
    /// <summary>Ist das Modul AModule (x-module, z. B. "debug") wirksam an, auch nach Schnellschaltern? Unbekannte
    /// Kennung = an.</summary>
    function ModuleOn(const AModule: string): Boolean;
    /// <summary>Experimentelle Plugin-Einstellungen aus dem Katalog (#834), einmal gelesen.</summary>
    function ExperimentalEntries: TArray<TAtlasCatalogEntry>;
    /// <summary>Schlüssel der experimentellen Schalter, die gerade wirken (Plugin und settings.json); leer ohne
    /// Hauptschalter. Für Statusfeld, Fehlerbericht und Diagnoselog.</summary>
    function ActiveExperimental: TArray<string>;
    /// <summary>Gemerkte Einstellungsstände, neuester zuerst (#722).</summary>
    function History: TAtlasSettingsHistory;
    /// <summary>Gespeicherte Einstellungen auf Stand AIndex zurücksetzen; der jetzige Stand wird selbst
    /// gemerkt.</summary>
    procedure Restore(AIndex: Integer);
    /// <summary>Nach Update (Optionsseite, Menü Atlas): z. B. Tastenkürzel neu belegen (#494).</summary>
    property OnChanged: TProc read FOnChanged write FOnChanged;
  end;

implementation

uses
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Files.GlobalSettings,
  Atlas.Plugin.Files.TextFile,
  System.IOUtils,
  System.DateUtils,
  Atlas.Plugin.Settings.SchemaData,
  Atlas.Plugin.Settings.NodeScope,
  Atlas.Plugin.Settings.Scopes,
  Atlas.Plugin.Settings.Renames,
  Atlas.Plugin.Settings.Experimental,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.DataFile,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Files.Contract,
  Atlas.Text.AppData;

/// <summary>Katalog der eingebauten Schemata, einmal gelesen: Ihn je Änderung der Einstellungen neu zu parsen
/// (ActiveExperimental) kostete über eine halbe Sekunde im Hauptthread.</summary>
function Catalog: TAtlasSettingsCatalog;
begin
  Result := TAtlasSettingsCatalog.Shared;
end;

function HistoryFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Roaming, 'Atlas'), 'settings-history.json');
end;

{ TAtlasIdeSettings }

constructor TAtlasIdeSettings.Create(const AStoreFactory: TAtlasSettingsStoreFactory;
  const ALock: TAtlasSettingsLock);
begin
  inherited Create;
  FStoreFactory := AStoreFactory;
  FLock := ALock;
end;

destructor TAtlasIdeSettings.Destroy;
begin
  FHistory.Free;
  inherited Destroy;
end;

procedure TAtlasIdeSettings.ApplyRenames;
var
  mStore: IAtlasSettingsStore;
  mRename: TAtlasSettingsRename;
begin
  mStore := Store(True);
  for mRename in TAtlasSettingsRenames.Apply(mStore, mStore as IAtlasSettingsNames, Catalog) do
  begin
    TAtlasGuard.Log(mRename.LogLine);
  end;
end;

function TAtlasIdeSettings.MigrateQuery(const ARouted: IAtlasSettingsStore;
  out AMigration: TAtlasSettingsQueryMigration): Boolean;
var
  mLegacy: IAtlasSettingsStore;
begin
  mLegacy := Store(False);
  AMigration := TAtlasSettingsQueryMigrations.Migrate(mLegacy, mLegacy as IAtlasSettingsNames, ARouted);
  Result := AMigration.Moved;
end;

procedure TAtlasIdeSettings.RemoveLegacyQuery(const AMigration: TAtlasSettingsQueryMigration);
var
  mNames: IAtlasSettingsNames;
begin
  if not AMigration.Found then
  begin
    Exit;
  end;
  mNames := Store(True) as IAtlasSettingsNames;
  TAtlasSettingsQueryMigrations.RemoveLegacy(mNames);
  TAtlasGuard.Log(AMigration.LogLine);
end;

procedure TAtlasIdeSettings.SaveHistory;
var
  mSnapshots: TAtlasSettingsHistory;
begin
  // Erst laden: Das setzt FHistoryKept.
  mSnapshots := History;
  // Gesperrt gelesene Datei nicht mit den Ständen dieser Sitzung allein überschreiben.
  if not FHistoryKept then
  begin
    TAtlasDataFile.Write(HistoryFile, mSnapshots.ToJson);
  end;
end;

function TAtlasIdeSettings.EffectiveSettings: TAtlasPluginSettings;
begin
  Result := TAtlasExperimental.Apply(TAtlasModuleSwitches.Apply(FSession.Apply(FStored,
    QuickToggles), ModuleSwitches), ExperimentalEntries);
end;

procedure TAtlasIdeSettings.UpdateEffective;
begin
  FEffective := EffectiveSettings;
  FOffModules := TAtlasModuleSwitches.OffModules(FEffective, ModuleSwitches);
  // Ohne Überlauf: nach High(Cardinal) wieder bei 0, Leser vergleichen nur auf Gleichheit.
  if FRevision = High(Cardinal) then
  begin
    FRevision := 0;
  end
  else
  begin
    Inc(FRevision);
  end;
end;

function TAtlasIdeSettings.ReadPersisted(out ASettings: TAtlasPluginSettings): Boolean;
var
  mContent: TAtlasTextFileContent;
  mStore: IAtlasSettingsStore;
begin
  ASettings := TAtlasPluginSettings.Defaults;
  Result := TAtlasGlobalSettingsFile.Load(mContent);
  if Result then
  begin
    mStore := TAtlasRoutedSettingsStore.Create(Store(False), mContent.Text);
    ASettings.Load(mStore);
  end;
end;

procedure TAtlasIdeSettings.RememberPersisted;
var
  mNow: TAtlasPluginSettings;
begin
  if ReadPersisted(mNow) then
  begin
    FPersisted := mNow;
  end;
end;

procedure TAtlasIdeSettings.EnsureLoaded;
var
  mContent: TAtlasTextFileContent;
  mReadable: Boolean;
  mRouted: TAtlasRoutedSettingsStore;
  mStore: IAtlasSettingsStore;
  mChanged: Boolean;
  mMigration: TAtlasSettingsQueryMigration;
begin
  if FLoaded then
  begin
    Exit;
  end;
  FStored := TAtlasPluginSettings.Defaults;
  ApplyRenames;
  mReadable := TAtlasGlobalSettingsFile.Load(mContent);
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
    TAtlasGlobalSettingsFile.Save(mContent, mRouted.Text);
  end;
  if mReadable then
  begin
    RemoveLegacyQuery(mMigration);
  end;
  FStored.Load(mStore);
  FPersisted := FStored;
  FLoaded := True;
  UpdateEffective;
end;

procedure TAtlasIdeSettings.Changed;
begin
  UpdateEffective;
  if Assigned(FOnChanged) then
  begin
    FOnChanged();
  end;
end;

function TAtlasIdeSettings.Store(AWrite: Boolean): IAtlasSettingsStore;
begin
  Result := nil;
  if Assigned(FStoreFactory) then
  begin
    Result := FStoreFactory(AWrite);
  end;
  if Result = nil then
  begin
    // Ohne Fabrik (Werkzeuge, Tests): Vorgaben, nichts landet in der Registry.
    Result := TAtlasMemorySettingsStore.Create;
  end;
end;

function TAtlasIdeSettings.Current: TAtlasPluginSettings;
begin
  EnsureLoaded;
  Result := FEffective;
end;

function TAtlasIdeSettings.Stored: TAtlasPluginSettings;
begin
  EnsureLoaded;
  Result := FStored;
end;

function TAtlasIdeSettings.Revision: Cardinal;
begin
  EnsureLoaded;
  Result := FRevision;
end;

procedure TAtlasIdeSettings.Update(const ASettings: TAtlasPluginSettings);
var
  mSettings: TAtlasPluginSettings;
begin
  EnsureLoaded;
  if Assigned(FLock) then
  begin
    mSettings := ASettings;
    FLock(
      procedure
      begin
        MergeAndSave(mSettings);
      end);
  end
  else
  begin
    MergeAndSave(ASettings);
  end;
  // Ohne Sperre: Wer zuhört, darf selbst speichern oder ein Fenster zeigen.
  Changed;
end;

procedure TAtlasIdeSettings.MergeAndSave(const ASettings: TAtlasPluginSettings);
var
  mContent: TAtlasTextFileContent;
  mReadable: Boolean;
  mRouted: TAtlasRoutedSettingsStore;
  mStore: IAtlasSettingsStore;
  mNext, mForeign: TAtlasPluginSettings;
begin
  mNext := ASettings;
  mNext.Normalize;
  if ReadPersisted(mForeign) then
  begin
    mNext := TAtlasSettingsMerge.Rebased(FPersisted, mNext, mForeign);
  end;
  // Alten Stand merken (#722); Fehler beim Schreiben der Datei stören das Speichern nicht.
  try
    History.Push(FStored, mNext, TTimeZone.Local.ToUniversalTime(Now), mNext.SafeKeepSettingsHistory);
    SaveHistory;
  except
    // Der Grund steht einmal im Protokoll (ohne Pfad).
    on E: Exception do
      TAtlasDataFile.ReportNotWritten('Einstellungsverlauf', E);
  end;
  FStored := mNext;
  FLoaded := True;
  // settings.json frisch lesen: Der Dialog der globalen Einstellungen schreibt dieselbe Datei.
  mReadable := TAtlasGlobalSettingsFile.Load(mContent);
  mRouted := TAtlasRoutedSettingsStore.Create(Store(True), mContent.Text);
  mStore := mRouted;
  FStored.Save(mStore);
  // Frühere Schlüssel (hints.xmlDocFull) räumt das Speichern gleich mit ab, sonst meldet der Server sie weiter.
  mRouted.MigrateFormerKeys;
  if mReadable then
  begin
    TAtlasGlobalSettingsFile.Save(mContent, mRouted.Text);
  end;
  RememberPersisted;
end;

function TAtlasIdeSettings.Session: TAtlasToggleSession;
begin
  Result := FSession;
end;

procedure TAtlasIdeSettings.SetSession(const ASession: TAtlasToggleSession);
begin
  EnsureLoaded;
  FSession := ASession;
  Changed;
end;

function TAtlasIdeSettings.QuickToggles: TArray<TAtlasQuickToggle>;
var
  mEnglish: Boolean;
begin
  mEnglish := TAtlasStrings.Language = TAtlasLanguage.English;
  if not FParts.TogglesBuilt or (mEnglish <> FParts.TogglesEnglish) then
  begin
    FParts.Toggles := TAtlasQuickToggles.Build(TAtlasQuickToggles.PluginCatalog, AtlasSchemaJson, mEnglish);
    FParts.TogglesEnglish := mEnglish;
    FParts.TogglesBuilt := True;
  end;
  Result := FParts.Toggles;
end;

function TAtlasIdeSettings.ModuleSwitches: TArray<TAtlasModuleSwitch>;
begin
  if not FParts.ModulesRead then
  begin
    FParts.Modules := TAtlasModuleSwitches.Read(Catalog);
    FParts.ModulesRead := True;
  end;
  Result := FParts.Modules;
end;

function TAtlasIdeSettings.ModuleOn(const AModule: string): Boolean;
begin
  EnsureLoaded;
  // Der Schalter selbst gehört nicht zu seinen Mitgliedern: In FEffective steht sein Wert samt Sitzungswert,
  // OffModules entsteht daraus bei jeder Änderung (UpdateEffective).
  Result := TAtlasModuleSwitches.IsOnAmong(FOffModules, AModule);
end;

function TAtlasIdeSettings.ExperimentalEntries: TArray<TAtlasCatalogEntry>;
begin
  if not FParts.ExperimentalRead then
  begin
    FParts.Experimental := TAtlasExperimental.PluginEntries(Catalog);
    FParts.ExperimentalRead := True;
  end;
  Result := FParts.Experimental;
end;

function TAtlasIdeSettings.ActiveExperimental: TArray<string>;
begin
  EnsureLoaded;
  Result := TAtlasExperimental.Active(FSession.Apply(FStored, QuickToggles), TAtlasGlobalSettingsFile.Text, Catalog);
end;

function TAtlasIdeSettings.History: TAtlasSettingsHistory;
begin
  if FHistory = nil then
  begin
    FHistory := TAtlasSettingsHistory.Create;
    // Zustände (x-state) wie gemerkte Knöpfe und Breiten verdrängen keine echten Stände (#2546).
    FHistory.Ignored := TAtlasSettingsHistory.StateNames(Catalog);
    // Fehlt, unbrauchbar (dann als .defekt beiseitegelegt) oder gesperrt: ohne gemerkte Stände weiter.
    FHistoryKept := not TAtlasDataFile.Writable(TAtlasDataFile.Load(HistoryFile, 'Einstellungsverlauf',
      function(const AText: string): Boolean
      begin
        Result := FHistory.LoadJson(AText);
      end));
    if FHistoryKept then
    begin
      FHistory.Clear;
    end;
  end;
  Result := FHistory;
end;

procedure TAtlasIdeSettings.Restore(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex >= History.Count) then
  begin
    Exit;
  end;
  Update(History[AIndex].Settings);
end;

end.
