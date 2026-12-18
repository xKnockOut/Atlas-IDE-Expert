/// <summary>Werte der Plugin-Einstellungen nach Schlüssel (IAtlasSettingsValues) über einen Speicher mit
/// Registry-Namen.</summary>
/// <remarks>
/// Werte der Plugin-Einstellungen nach Schlüssel (#1455): IAtlasSettingsValues
/// über einen Speicher mit den Werten von TAtlasPluginSettings. Die Optionsseite
/// gibt damit den Abschnitten der Module (IAtlasSettingsSection) die Werte, die
/// noch im zentralen Record stehen: Schlüssel (x-key) und Art kommen aus dem
/// Katalog, der Wert steht unter dem Registry-Namen im Speicher. Wahrheitswerte
/// stehen dort als Zahl 0/1 (wie TAtlasPluginSettings.Save), Listen und
/// Objekte (issues.connections …) als JSON-Text: ReadString und WriteString
/// gelten für Text und JSON.
/// </remarks>
unit Atlas.Plugin.Settings.StoreValues;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Plugin.Settings.Catalog,
  Atlas.Plugin.Settings.History;

type
  TAtlasSettingsStoreValues = class(TInterfacedObject, IAtlasSettingsValues)
  private
    FCatalog: TAtlasSettingsCatalog;
    FStore: IAtlasMemorySettingsStore;
    FDefaults: IAtlasMemorySettingsStore;
    /// <summary>Registry-Name zu AKey in der Art AKind; sonst EAtlasSettingsKey.</summary>
    function NameOf(const AKey: string; AKind: TAtlasSettingKind): string;
    /// <summary>Wie NameOf für Text: Text oder JSON (als Text gespeichert).</summary>
    function TextNameOf(const AKey: string): string;
  public
    /// <summary>ACatalog gehört weiter dem Aufrufer und muss länger leben. ADefaults: Speicher mit den Vorgaben
    /// (Reset).</summary>
    constructor Create(ACatalog: TAtlasSettingsCatalog; const AStore, ADefaults: IAtlasMemorySettingsStore);
    /// <inheritdoc/>
    function Contains(const AKey: string): Boolean;
    /// <inheritdoc/>
    function ReadBoolean(const AKey: string): Boolean;
    /// <inheritdoc/>
    function ReadInteger(const AKey: string): Integer;
    /// <inheritdoc/>
    function ReadString(const AKey: string): string;
    /// <inheritdoc/>
    procedure WriteBoolean(const AKey: string; AValue: Boolean);
    /// <inheritdoc/>
    procedure WriteInteger(const AKey: string; AValue: Integer);
    /// <inheritdoc/>
    procedure WriteString(const AKey, AValue: string);
    /// <inheritdoc/>
    procedure Reset(const AKey: string);
    /// <inheritdoc/>
    function StoredKeys: TArray<string>;
    /// <summary>Registry-Name zu AKey (Plugin-Einstellung); '' ohne.</summary>
    class function PluginName(ACatalog: TAtlasSettingsCatalog; const AKey: string): string; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Localization.Language;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit.</summary>
  TStoreValuesText = (NotPlugin, OtherKind);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TAtlasLanguage, TStoreValuesText] of string = (
    (
     'Einstellung %s ist keine Plugin-Einstellung',
     'Einstellung %s hat eine andere Art'),
    (
     'Setting %s is not a plugin setting',
     'Setting %s has a different kind'));

/// <summary>Text AId in der Sprache der Oberfläche.</summary>
function UiText(AId: TStoreValuesText): string;
begin
  Result := cTexts[TAtlasTextLanguage.Current, AId];
end;

{ TAtlasSettingsStoreValues }

constructor TAtlasSettingsStoreValues.Create(ACatalog: TAtlasSettingsCatalog;
  const AStore, ADefaults: IAtlasMemorySettingsStore);
begin
  inherited Create;
  FCatalog := ACatalog;
  FStore := AStore;
  FDefaults := ADefaults;
end;

function TAtlasSettingsStoreValues.NameOf(const AKey: string; AKind: TAtlasSettingKind): string;
var
  mIndex: Integer;
begin
  mIndex := FCatalog.IndexOfKey(AKey);
  if (mIndex < 0) or (FCatalog[mIndex].Source <> asPlugin) then
  begin
    raise EAtlasSettingsKey.CreateFmt(UiText(TStoreValuesText.NotPlugin), [AKey]);
  end;
  if FCatalog[mIndex].Kind <> AKind then
  begin
    raise EAtlasSettingsKey.CreateFmt(UiText(TStoreValuesText.OtherKind), [AKey]);
  end;
  Result := FCatalog[mIndex].Name;
end;

function TAtlasSettingsStoreValues.TextNameOf(const AKey: string): string;
var
  mIndex: Integer;
begin
  mIndex := FCatalog.IndexOfKey(AKey);
  if (mIndex >= 0) and (FCatalog[mIndex].Kind = akJson) then
  begin
    Exit(NameOf(AKey, akJson));
  end;
  Result := NameOf(AKey, akString);
end;

function TAtlasSettingsStoreValues.Contains(const AKey: string): Boolean;
var
  mName: string;
begin
  mName := PluginName(FCatalog, AKey);
  Result := (mName <> '') and (FStore as IAtlasSettingsNames).Contains(mName);
end;

function TAtlasSettingsStoreValues.ReadBoolean(const AKey: string): Boolean;
var
  mName: string;
begin
  mName := NameOf(AKey, akBoolean);
  Result := FStore.ReadInteger(mName, FDefaults.ReadInteger(mName, 0)) <> 0;
end;

function TAtlasSettingsStoreValues.ReadInteger(const AKey: string): Integer;
var
  mName: string;
begin
  mName := NameOf(AKey, akInteger);
  Result := FStore.ReadInteger(mName, FDefaults.ReadInteger(mName, 0));
end;

function TAtlasSettingsStoreValues.ReadString(const AKey: string): string;
var
  mName: string;
begin
  mName := TextNameOf(AKey);
  Result := FStore.ReadString(mName, FDefaults.ReadString(mName, ''));
end;

procedure TAtlasSettingsStoreValues.WriteBoolean(const AKey: string; AValue: Boolean);
begin
  if AValue then
  begin
    FStore.WriteInteger(NameOf(AKey, akBoolean), 1);
  end
  else
  begin
    FStore.WriteInteger(NameOf(AKey, akBoolean), 0);
  end;
end;

procedure TAtlasSettingsStoreValues.WriteInteger(const AKey: string; AValue: Integer);
begin
  FStore.WriteInteger(NameOf(AKey, akInteger), AValue);
end;

procedure TAtlasSettingsStoreValues.WriteString(const AKey, AValue: string);
begin
  FStore.WriteString(TextNameOf(AKey), AValue);
end;

procedure TAtlasSettingsStoreValues.Reset(const AKey: string);
var
  mName: string;
begin
  mName := PluginName(FCatalog, AKey);
  if mName = '' then
  begin
    raise EAtlasSettingsKey.CreateFmt(UiText(TStoreValuesText.NotPlugin), [AKey]);
  end;
  if FDefaults.HasInteger(mName) then
  begin
    FStore.WriteInteger(mName, FDefaults.ReadInteger(mName, 0));
  end
  else
  begin
    FStore.WriteString(mName, FDefaults.ReadString(mName, ''));
  end;
end;

function TAtlasSettingsStoreValues.StoredKeys: TArray<string>;
var
  mName: string;
  mIndex: Integer;
  mKeys: TList<string>;
begin
  mKeys := TList<string>.Create;
  try
    for mName in FStore.Names do
    begin
      mIndex := FCatalog.IndexOfName(mName);
      if mIndex >= 0 then
      begin
        mKeys.Add(FCatalog[mIndex].Key);
      end;
    end;
    mKeys.Sort(TComparer<string>.Construct(
      function(const ALeft, ARight: string): Integer
      begin
        Result := CompareStr(ALeft, ARight);
      end));
    Result := mKeys.ToArray;
  finally
    mKeys.Free;
  end;
end;

class function TAtlasSettingsStoreValues.PluginName(ACatalog: TAtlasSettingsCatalog; const AKey: string): string;
var
  mIndex: Integer;
begin
  Result := '';
  mIndex := ACatalog.IndexOfKey(AKey);
  if (mIndex >= 0) and (ACatalog[mIndex].Source = asPlugin) then
  begin
    Result := ACatalog[mIndex].Name;
  end;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.Plugin.Settings.StoreValues', cTexts[TAtlasLanguage.German],
    cTexts[TAtlasLanguage.English]);

end.
