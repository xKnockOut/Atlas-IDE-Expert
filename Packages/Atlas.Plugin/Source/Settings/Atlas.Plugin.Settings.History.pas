/// <summary>Gemerkte Stände der Plugin-Einstellungen für den abgesicherten Start und die zuletzt geänderten
/// Einstellungen.</summary>
/// <remarks>
/// Gemerkte Stände der Plugin-Einstellungen (#722): Vor jeder gespeicherten
/// Änderung kommt der alte Stand in die Liste (neuester zuerst, höchstens
/// safeMode.keepSettingsHistory Einträge). Im abgesicherten Start lässt sich
/// so „Einstellungen auf den Stand vor … zurücksetzen“ anbieten, und die
/// zuletzt geänderten Einstellungen sind bekannt (Vorschlag, womit man beim
/// Wiedereinschalten anfängt). Ohne VCL und ohne Registry; die IDE-Schicht
/// legt die Liste als JSON unter %APPDATA%\Atlas ab.
/// TAtlasMemorySettingsStore hält Einstellungen im Arbeitsspeicher, mit den
/// Namen, die TAtlasPluginSettings.Save schreibt (TAtlasSettingsMemory als
/// IAtlasSettingsStore).
/// Zustände (x-state, z. B. gemerkte Knöpfe und Breiten, #2546) zählen nicht
/// als Änderung (Ignored): Ein Klick soll keinen echten Stand verdrängen und
/// nicht als zuletzt geänderte Einstellung erscheinen.
/// </remarks>
unit Atlas.Plugin.Settings.History;

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.Catalog,
  Atlas.Plugin.Settings.Memory,
  Atlas.Plugin.Settings.Contract.Store;

type
  /// <summary>Einstellungen im Arbeitsspeicher; Namen ohne Groß-/Kleinschreibung wie in der Registry.</summary>
  IAtlasMemorySettingsStore = interface(IAtlasSettingsStore)
    ['{8E1F4C62-3A7D-4B95-9C20-5D6E7F8A1B34}']
    /// <summary>Steht unter AName eine Zahl?</summary>
    function HasInteger(const AName: string): Boolean;
    /// <summary>Alle Namen in der Reihenfolge des ersten Schreibens.</summary>
    function Names: TArray<string>;
    /// <summary>Wert als Text (Zahl bzw. String) für Vergleiche; '' ohne.</summary>
    function Text(const AName: string): string;
    /// <summary>{"Name": Zahl | "Text", …}; der Aufrufer gibt es frei.</summary>
    function ToJson: TJSONObject;
    /// <summary>Werte aus ToJson; Unbekanntes wird übersprungen.</summary>
    procedure FromJson(AValues: TJSONObject);
  end;

  TAtlasMemorySettingsStore = class(TInterfacedObject, IAtlasSettingsStore, IAtlasMemorySettingsStore,
    IAtlasSettingsNames)
  private
    FMemory: TAtlasSettingsMemory;
  public
    /// <summary>Leerer Speicher.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    function ReadInteger(const AName: string; ADefault: Integer): Integer;
    /// <inheritdoc/>
    procedure WriteInteger(const AName: string; AValue: Integer);
    /// <inheritdoc/>
    function ReadString(const AName, ADefault: string): string;
    /// <inheritdoc/>
    procedure WriteString(const AName, AValue: string);
    /// <inheritdoc/>
    function HasInteger(const AName: string): Boolean;
    /// <inheritdoc/>
    function Names: TArray<string>;
    /// <inheritdoc/>
    function Text(const AName: string): string;
    /// <inheritdoc/>
    function ToJson: TJSONObject;
    /// <inheritdoc/>
    procedure FromJson(AValues: TJSONObject);
    /// <inheritdoc/>
    function Contains(const AName: string): Boolean;
    /// <inheritdoc/>
    procedure Remove(const AName: string);
    /// <summary>Speicher mit den Werten von ASettings.</summary>
    class function FromSettings(const ASettings: TAtlasPluginSettings): IAtlasMemorySettingsStore; static;
  end;

  TAtlasSettingsSnapshot = record
    /// <summary>Zeitpunkt der Änderung, die diesen Stand abgelöst hat (UTC).</summary>
    ChangedAt: TDateTime;
    Settings: TAtlasPluginSettings;
  end;

  TAtlasSettingsHistory = class
  public const
    cMaxKeep = 50;
  private
    FSnapshots: TList<TAtlasSettingsSnapshot>;
    FIgnored: TArray<string>;
    /// <summary>Anzahl der gemerkten Stände.</summary>
    function GetCount: Integer;
    /// <summary>Differences ohne die Namen in Ignored.</summary>
    function Changes(const ALeft, ARight: TAtlasPluginSettings): TArray<string>;
    /// <summary>Stand AIndex; 0 = neuester.</summary>
    function GetSnapshot(AIndex: Integer): TAtlasSettingsSnapshot;
  public
    /// <summary>Leere Liste.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>ABefore merken, bevor AAfter gespeichert wird; nichts, wenn sich nichts ändert oder AKeep 0
    /// ist. Danach höchstens AKeep Stände.</summary>
    procedure Push(const ABefore, AAfter: TAtlasPluginSettings; AChangedAt: TDateTime; AKeep: Integer);
    /// <summary>Namen der Einstellungen, die sich zwischen Stand AIndex und ACurrent unterscheiden.</summary>
    function ChangedKeys(AIndex: Integer; const ACurrent: TAtlasPluginSettings): TArray<string>;
    /// <summary>Namen, die die letzte Änderung (Stand 0 gegen ACurrent) betraf; leer ohne Stand.</summary>
    function LastChangedKeys(const ACurrent: TAtlasPluginSettings): TArray<string>;
    /// <summary>Alle gemerkten Stände verwerfen.</summary>
    procedure Clear;
    /// <summary>Alle Stände als JSON-Liste, neuester zuerst.</summary>
    function ToJson: string;
    /// <summary>Liste aus ToJson; ungültige Einträge fallen weg. False (und leer), wenn AText keine Liste ist.
    /// </summary>
    function LoadJson(const AText: string): Boolean;
    /// <summary>Anzahl der gemerkten Stände.</summary>
    property Count: Integer read GetCount;
    /// <summary>0 = neuester Stand.</summary>
    property Snapshots[AIndex: Integer]: TAtlasSettingsSnapshot read GetSnapshot; default;
    /// <summary>Unterschiedliche Namen zwischen zwei Ständen.</summary>
    class function Differences(const ALeft, ARight: TAtlasPluginSettings): TArray<string>; static;
    /// <summary>Namen der Zustände (x-state) des Plugins in ACatalog, für Ignored.</summary>
    class function StateNames(ACatalog: TAtlasSettingsCatalog): TArray<string>; static;
    /// <summary>Namen, die für Push, ChangedKeys und LastChangedKeys nicht als Änderung zählen.</summary>
    property Ignored: TArray<string> read FIgnored write FIgnored;
  end;

implementation

uses
  System.DateUtils,
  System.StrUtils,
  Atlas.Plugin.Settings.Renames,
  Atlas.Plugin.Settings.QueryMigration,
  Atlas.Text.Timestamps;

{ TAtlasMemorySettingsStore }

constructor TAtlasMemorySettingsStore.Create;
begin
  inherited Create;
  FMemory := TAtlasSettingsMemory.Create;
end;

destructor TAtlasMemorySettingsStore.Destroy;
begin
  FMemory.Free;
  inherited;
end;

function TAtlasMemorySettingsStore.ReadInteger(const AName: string; ADefault: Integer): Integer;
begin
  Result := FMemory.ReadInteger(AName, ADefault);
end;

procedure TAtlasMemorySettingsStore.WriteInteger(const AName: string; AValue: Integer);
begin
  FMemory.WriteInteger(AName, AValue);
end;

function TAtlasMemorySettingsStore.ReadString(const AName, ADefault: string): string;
begin
  Result := FMemory.ReadString(AName, ADefault);
end;

procedure TAtlasMemorySettingsStore.WriteString(const AName, AValue: string);
begin
  FMemory.WriteString(AName, AValue);
end;

function TAtlasMemorySettingsStore.HasInteger(const AName: string): Boolean;
begin
  Result := FMemory.HasInteger(AName);
end;

function TAtlasMemorySettingsStore.Names: TArray<string>;
begin
  Result := FMemory.Names;
end;

function TAtlasMemorySettingsStore.Text(const AName: string): string;
begin
  Result := FMemory.Text(AName);
end;

function TAtlasMemorySettingsStore.ToJson: TJSONObject;
begin
  Result := FMemory.ToJson;
end;

procedure TAtlasMemorySettingsStore.FromJson(AValues: TJSONObject);
begin
  FMemory.FromJson(AValues);
end;

function TAtlasMemorySettingsStore.Contains(const AName: string): Boolean;
begin
  Result := FMemory.Contains(AName);
end;

procedure TAtlasMemorySettingsStore.Remove(const AName: string);
begin
  FMemory.Remove(AName);
end;

class function TAtlasMemorySettingsStore.FromSettings(
  const ASettings: TAtlasPluginSettings): IAtlasMemorySettingsStore;
var
  mCopy_: TAtlasPluginSettings;
begin
  Result := TAtlasMemorySettingsStore.Create;
  mCopy_ := ASettings;
  mCopy_.Save(Result);
end;

{ TAtlasSettingsHistory }

constructor TAtlasSettingsHistory.Create;
begin
  inherited Create;
  FSnapshots := TList<TAtlasSettingsSnapshot>.Create;
end;

destructor TAtlasSettingsHistory.Destroy;
begin
  FSnapshots.Free;
  inherited;
end;

function TAtlasSettingsHistory.GetCount: Integer;
begin
  Result := FSnapshots.Count;
end;

function TAtlasSettingsHistory.GetSnapshot(AIndex: Integer): TAtlasSettingsSnapshot;
begin
  Result := FSnapshots[AIndex];
end;

procedure TAtlasSettingsHistory.Push(const ABefore, AAfter: TAtlasPluginSettings; AChangedAt: TDateTime;
  AKeep: Integer);
var
  mSnapshot: TAtlasSettingsSnapshot;
begin
  if Length(Changes(ABefore, AAfter)) = 0 then
  begin
    Exit;
  end;
  mSnapshot.ChangedAt := AChangedAt;
  mSnapshot.Settings := ABefore;
  FSnapshots.Insert(0, mSnapshot);
  if AKeep < 0 then
  begin
    AKeep := 0;
  end;
  if AKeep > cMaxKeep then
  begin
    AKeep := cMaxKeep;
  end;
  while FSnapshots.Count > AKeep do
  begin
    FSnapshots.Delete(FSnapshots.Count - 1);
  end;
end;

function TAtlasSettingsHistory.ChangedKeys(AIndex: Integer; const ACurrent: TAtlasPluginSettings): TArray<string>;
begin
  Result := Changes(FSnapshots[AIndex].Settings, ACurrent);
end;

function TAtlasSettingsHistory.Changes(const ALeft, ARight: TAtlasPluginSettings): TArray<string>;
var
  mName: string;
begin
  Result := nil;
  for mName in Differences(ALeft, ARight) do
  begin
    if not MatchText(mName, FIgnored) then
    begin
      Result := Result + [mName];
    end;
  end;
end;

class function TAtlasSettingsHistory.StateNames(ACatalog: TAtlasSettingsCatalog): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to ACatalog.Count - 1 do
  begin
    if ACatalog[mIndex].State and (ACatalog[mIndex].Source = asPlugin) then
    begin
      Result := Result + [ACatalog[mIndex].Name];
    end;
  end;
end;

function TAtlasSettingsHistory.LastChangedKeys(const ACurrent: TAtlasPluginSettings): TArray<string>;
begin
  Result := nil;
  if FSnapshots.Count > 0 then
  begin
    Result := ChangedKeys(0, ACurrent);
  end;
end;

procedure TAtlasSettingsHistory.Clear;
begin
  FSnapshots.Clear;
end;

function TAtlasSettingsHistory.ToJson: string;
var
  mRoot: TJSONArray;
  mItem: TJSONObject;
  mSnapshot: TAtlasSettingsSnapshot;
  mStore: IAtlasMemorySettingsStore;
begin
  mRoot := TJSONArray.Create;
  try
    for mSnapshot in FSnapshots do
    begin
      mStore := TAtlasMemorySettingsStore.FromSettings(mSnapshot.Settings);
      mItem := TJSONObject.Create;
      mItem.AddPair('changedAt', TJSONString.Create(DateToISO8601(mSnapshot.ChangedAt, True)));
      mItem.AddPair('settings', mStore.ToJson);
      mRoot.AddElement(mItem);
    end;
    Result := mRoot.ToJSON;
  finally
    mRoot.Free;
  end;
end;

function TAtlasSettingsHistory.LoadJson(const AText: string): Boolean;
var
  mRoot, mValues: TJSONValue;
  mElement: TJSONValue;
  mSnapshot: TAtlasSettingsSnapshot;
  mStore: IAtlasMemorySettingsStore;
  mStamp: string;
  mCatalog: TAtlasSettingsCatalog;
begin
  FSnapshots.Clear;
  mCatalog := nil;
  mRoot := TJSONObject.ParseJSONValue(AText);
  try
    Result := mRoot is TJSONArray;
    if not Result then
    begin
      Exit;
    end;
    for mElement in TJSONArray(mRoot) do
    begin
      if not (mElement is TJSONObject) then
      begin
        Continue;
      end;
      mValues := TJSONObject(mElement).GetValue('settings');
      mStamp := TJSONObject(mElement).GetValue<string>('changedAt', '');
      if not (mValues is TJSONObject) or (mStamp = '') then
      begin
        Continue;
      end;
      mStore := TAtlasMemorySettingsStore.Create;
      mStore.FromJson(TJSONObject(mValues));
      // Stände von vor einer Umbenennung (#1280): frühere Namen wie beim Start übernehmen.
      if mCatalog = nil then
      begin
        mCatalog := TAtlasSettingsCatalog.CreateDefault;
      end;
      TAtlasSettingsRenames.Apply(mStore, mStore as IAtlasSettingsNames, mCatalog);
      // Einzelne Abfrage von vor #1262: als „Standard“ in die Liste der Abfragen.
      TAtlasSettingsQueryMigrations.Migrate(mStore, mStore as IAtlasSettingsNames, mStore);
      TAtlasSettingsQueryMigrations.RemoveLegacy(mStore as IAtlasSettingsNames);
      mSnapshot.Settings := TAtlasPluginSettings.Defaults;
      mSnapshot.Settings.Load(mStore);
      if not TTextTimestamp.TryParseIso(mStamp, True, mSnapshot.ChangedAt) then
      begin
        Continue;
      end;
      FSnapshots.Add(mSnapshot);
    end;
  finally
    mCatalog.Free;
    mRoot.Free;
  end;
end;

class function TAtlasSettingsHistory.Differences(const ALeft, ARight: TAtlasPluginSettings): TArray<string>;
var
  mLeft, mRight: IAtlasMemorySettingsStore;
  mName: string;
begin
  mLeft := TAtlasMemorySettingsStore.FromSettings(ALeft);
  mRight := TAtlasMemorySettingsStore.FromSettings(ARight);
  Result := nil;
  for mName in mLeft.Names do
  begin
    if mLeft.Text(mName) <> mRight.Text(mName) then
    begin
      Result := Result + [mName];
    end;
  end;
end;

end.
