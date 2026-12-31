/// <summary>Optionen je Package: Besitzer der Elemente eines Knotens und Zusammenführen der Änderungen aller
/// Knoten.</summary>
/// <remarks>
/// Optionen je Package (#1903): Unter Tools › Optionen › Atlas › Module hat jedes
/// Package einen eigenen Knoten. Jeder Knoten zeigt dieselbe Seite, gefiltert auf
/// seinen Besitzer:
/// - TAtlasSettingsNodeScope: Wem gehört ein Element? Einstellungen über ihren
///   Modulschalter (x-module, '' = Base), Abschnitte der Module über deren Id.
///   Elemente ohne beides gehören Base.
/// - TAtlasSettingsMerge: Jeder Knoten hat seinen eigenen Stand. Beim Speichern
///   gehen nur die Werte, die der Knoten geändert hat, in den gespeicherten Stand;
///   so überschreibt ein zweiter Knoten die Änderungen des ersten nicht. Rebased
///   tut dasselbe für zwei IDEs, die dieselbe Ablage benutzen.
/// - TAtlasSettingsBatch: Die Änderungen aller Knoten eines Dialogs zusammen
///   (#2372). Nach OK wird einmal gespeichert und einmal gemeldet, nicht je
///   Knoten; ohne Änderung gar nicht. Ändern zwei Knoten dieselbe Liste (#3807:
///   eine Kachel anlegen und eine Verbindung umbenennen), gilt beides: Listen aus
///   Objekten mit "id" führt TJsonMerge je Eintrag zusammen. Der neue Eintrag
///   bleibt, wie er ist: Hängt die im selben Dialog angelegte Kachel an der
///   umbenannten Verbindung, nennt sie deren alten Namen, und der Benutzer wählt
///   die Verbindung neu.
/// Die Suche über die Einstellungen steht in Atlas.IDE.Base.Framework.SettingsTools.Search (#1884).
/// Ohne VCL und ohne Registry.
/// </remarks>
unit Atlas.Plugin.Settings.NodeScope;

interface

uses
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.History,
  Atlas.Plugin.Settings.Catalog,
  Atlas.Plugin.Settings.Groups;

type
  TAtlasSettingsNodeScope = record
  public const
    /// <summary>Vorsilbe der Schlüssel, die nur die Seite der Versionsverwaltung kennt („VcsProjects“).</summary>
    cVcsPrefix = 'Vcs';
    cVcsSwitch = 'vcs';
  public
    /// <summary>Id des Moduls (z. B. „atlas.tests“); '' = Base.</summary>
    ModuleId: string;
    /// <summary>Modulschalter (x-module) des Moduls, z. B. „tests“; '' ohne.</summary>
    Switch: string;
    /// <summary>Bereich von Base (Einstellungen ohne Modulschalter).</summary>
    class function Base: TAtlasSettingsNodeScope; static;
    /// <summary>Bereich des Moduls AModuleId mit Modulschalter ASwitch.</summary>
    class function Module(const AModuleId, ASwitch: string): TAtlasSettingsNodeScope; static;
    /// <summary>Ist das der Bereich von Base?</summary>
    function IsBase: Boolean;
    /// <summary>Gehört ein Element in diesen Knoten? AOwners: Knoten der Abschnitte, aus denen es stammt (Modul-Id
    /// des Besitzers bzw. Gastgebers); sie entscheiden allein. Sonst ASwitches, die Modulschalter seiner
    /// Einstellungen ('' = Base). Ohne beides: nur in Base.</summary>
    function Includes(const AOwners, ASwitches: TArray<string>): Boolean;
    /// <summary>Modulschalter (x-module) der Einstellung AName: der eigene oder der des nächsten Hauptschalters
    /// darüber, der einen hat; '' = Base.</summary>
    class function ModuleOf(ACatalog: TAtlasSettingsCatalog; AGroups: TAtlasSettingsGroups;
      const AName: string): string; static;
    /// <summary>Modulschalter des Knotens, in dem die Einstellung AKey steht (Name oder Schlüssel im Katalog);
    /// Schlüssel, die nur die Seite kennt, nach ihrer Vorsilbe; '' = Base.</summary>
    class function SwitchOfKey(ACatalog: TAtlasSettingsCatalog; AGroups: TAtlasSettingsGroups;
      const AKey: string): string; static;
  end;

  TAtlasSettingsMerge = class
  public
    /// <summary>Schreibt jeden Wert, der in AAfter anders ist als in ABefore, nach ATarget; liefert die Namen.
    /// </summary>
    class function Changes(const ABefore, AAfter, ATarget: IAtlasMemorySettingsStore): TArray<string>; static;
    /// <summary>Führt AOwn mit AForeign zusammen, dem Stand, den inzwischen eine andere IDE gespeichert hat; beide sind
    /// aus ABefore entstanden. Bei demselben Wert gilt AOwn, Listen aus Objekten mit "id" enthalten die Änderungen
    /// beider.</summary>
    class function Rebased(const ABefore, AOwn, AForeign: TAtlasPluginSettings): TAtlasPluginSettings; static;
  end;

  /// <summary>Änderungen aller Knoten eines Optionsdialogs (#2372): Jeder Knoten trägt beim Schließen ein, was er
  /// geändert hat; gespeichert und gemeldet wird danach einmal. Ein Knoten ohne Änderung trägt nichts ein.</summary>
  TAtlasSettingsBatch = record
  private
    /// <summary>Nur die geänderten Werte; nil, solange keiner eingetragen ist.</summary>
    FChanges: IAtlasMemorySettingsStore;
    /// <summary>Schreibt in AAfter jede Liste, die seit ABefore dieser und schon ein früherer Knoten geändert hat, mit
    /// den Änderungen beider.</summary>
    procedure MergeLists(const ABefore, AAfter: IAtlasMemorySettingsStore);
  public
    /// <summary>Trägt jeden Wert ein, der in AAfter anders ist als in ABefore (Stand beim Öffnen des Knotens);
    /// liefert die Namen. Ein späterer Knoten überschreibt denselben Wert eines früheren; Listen aus Objekten mit
    /// "id" enthalten danach die Änderungen beider.</summary>
    function Add(const ABefore, AAfter: TAtlasPluginSettings): TArray<string>;
    /// <summary>Gibt es gesammelte Änderungen?</summary>
    function HasChanges: Boolean;
    /// <summary>ASettings mit allen eingetragenen Änderungen, normalisiert; die übrigen Werte bleiben, wie sie in
    /// ASettings stehen (auch, was seit dem Öffnen anderswo gespeichert wurde).</summary>
    function ApplyTo(const ASettings: TAtlasPluginSettings): TAtlasPluginSettings;
    /// <summary>Gesammelte Änderungen verwerfen.</summary>
    procedure Clear;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.Json.Merge;

{ TAtlasSettingsBatch }

procedure TAtlasSettingsBatch.MergeLists(const ABefore, AAfter: IAtlasMemorySettingsStore);
var
  mName, mMerged: string;
begin
  if FChanges = nil then
  begin
    Exit;
  end;
  for mName in FChanges.Names do
  begin
    if (not FChanges.HasInteger(mName)) and (AAfter.Text(mName) <> ABefore.Text(mName)) and
      TJsonMerge.TryLists(ABefore.Text(mName), FChanges.Text(mName), AAfter.Text(mName), mMerged) then
    begin
      AAfter.WriteString(mName, mMerged);
    end;
  end;
end;

function TAtlasSettingsBatch.Add(const ABefore, AAfter: TAtlasPluginSettings): TArray<string>;
var
  mChanges, mBefore, mAfter: IAtlasMemorySettingsStore;
begin
  mBefore := TAtlasMemorySettingsStore.FromSettings(ABefore);
  mAfter := TAtlasMemorySettingsStore.FromSettings(AAfter);
  MergeLists(mBefore, mAfter);
  mChanges := FChanges;
  if mChanges = nil then
  begin
    mChanges := TAtlasMemorySettingsStore.Create;
  end;
  Result := TAtlasSettingsMerge.Changes(mBefore, mAfter, mChanges);
  if Length(Result) > 0 then
  begin
    FChanges := mChanges;
  end;
end;

function TAtlasSettingsBatch.HasChanges: Boolean;
begin
  Result := (FChanges <> nil) and (Length(FChanges.Names) > 0);
end;

function TAtlasSettingsBatch.ApplyTo(const ASettings: TAtlasPluginSettings): TAtlasPluginSettings;
var
  mTarget: IAtlasMemorySettingsStore;
  mName: string;
begin
  Result := ASettings;
  if not HasChanges then
  begin
    Exit;
  end;
  mTarget := TAtlasMemorySettingsStore.FromSettings(ASettings);
  for mName in FChanges.Names do
  begin
    if FChanges.HasInteger(mName) then
    begin
      mTarget.WriteInteger(mName, FChanges.ReadInteger(mName, 0));
    end
    else
    begin
      mTarget.WriteString(mName, FChanges.ReadString(mName, ''));
    end;
  end;
  Result.Load(mTarget);
  Result.Normalize;
end;

procedure TAtlasSettingsBatch.Clear;
begin
  FChanges := nil;
end;

{ TAtlasSettingsNodeScope }

class function TAtlasSettingsNodeScope.Base: TAtlasSettingsNodeScope;
begin
  Result := Default(TAtlasSettingsNodeScope);
end;

class function TAtlasSettingsNodeScope.Module(const AModuleId, ASwitch: string): TAtlasSettingsNodeScope;
begin
  Result.ModuleId := AModuleId;
  Result.Switch := ASwitch;
end;

function TAtlasSettingsNodeScope.IsBase: Boolean;
begin
  Result := ModuleId = '';
end;

function TAtlasSettingsNodeScope.Includes(const AOwners, ASwitches: TArray<string>): Boolean;
begin
  if (Length(AOwners) = 0) and (Length(ASwitches) = 0) then
  begin
    Exit(IsBase);
  end;
  // Zeilen aus Abschnitten: Es zählt, in welchem Knoten der Abschnitt steht (Besitzer oder Gastgeber eines
  // Beitrags), nicht das Modul der Einstellungen darin.
  if Length(AOwners) > 0 then
  begin
    Exit(MatchText(ModuleId, AOwners));
  end;
  if IsBase then
  begin
    Exit(MatchText('', ASwitches));
  end;
  Result := (Switch <> '') and MatchText(Switch, ASwitches);
end;

class function TAtlasSettingsNodeScope.ModuleOf(ACatalog: TAtlasSettingsCatalog; AGroups: TAtlasSettingsGroups;
  const AName: string): string;
var
  mNames: TArray<string>;
  mName: string;
  mIndex: Integer;
begin
  mNames := AGroups.AncestorsOf(AName);
  Insert(AName, mNames, 0);
  for mName in mNames do
  begin
    mIndex := ACatalog.IndexOfName(mName);
    if (mIndex >= 0) and (ACatalog[mIndex].Module <> '') then
    begin
      Exit(ACatalog[mIndex].Module);
    end;
  end;
  Result := '';
end;

class function TAtlasSettingsNodeScope.SwitchOfKey(ACatalog: TAtlasSettingsCatalog; AGroups: TAtlasSettingsGroups;
  const AKey: string): string;
var
  mIndex: Integer;
begin
  Result := '';
  if ACatalog.IndexOfName(AKey) >= 0 then
  begin
    Result := ModuleOf(ACatalog, AGroups, AKey);
    Exit;
  end;
  mIndex := ACatalog.IndexOfKey(AKey);
  if mIndex >= 0 then
  begin
    Result := ModuleOf(ACatalog, AGroups, ACatalog[mIndex].Name);
  end
  else if AKey.StartsWith(cVcsPrefix, True) then
  begin
    Result := cVcsSwitch;
  end;
end;

{ TAtlasSettingsMerge }

class function TAtlasSettingsMerge.Changes(const ABefore, AAfter, ATarget: IAtlasMemorySettingsStore): TArray<string>;
var
  mName: string;
begin
  Result := nil;
  for mName in AAfter.Names do
  begin
    if AAfter.Text(mName) = ABefore.Text(mName) then
    begin
      Continue;
    end;
    if AAfter.HasInteger(mName) then
    begin
      ATarget.WriteInteger(mName, AAfter.ReadInteger(mName, 0));
    end
    else
    begin
      ATarget.WriteString(mName, AAfter.ReadString(mName, ''));
    end;
    Result := Result + [mName];
  end;
end;

class function TAtlasSettingsMerge.Rebased(const ABefore, AOwn,
  AForeign: TAtlasPluginSettings): TAtlasPluginSettings;
var
  mBatch: TAtlasSettingsBatch;
begin
  Result := AOwn;
  mBatch := Default(TAtlasSettingsBatch);
  if Length(mBatch.Add(ABefore, AForeign)) > 0 then
  begin
    mBatch.Add(ABefore, AOwn);
    Result := mBatch.ApplyTo(ABefore);
  end;
end;

end.
