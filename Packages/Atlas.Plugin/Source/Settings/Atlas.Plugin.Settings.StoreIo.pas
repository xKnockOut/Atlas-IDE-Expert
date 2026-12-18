/// <summary>Laden und Speichern der Plugin-Einstellungen über eine Ablage IAtlasSettingsStore.</summary>
/// <remarks>
/// Einstellungen des IDE-Plugins aus Sicht von Base (#227, #2929): Die Werte (TAtlasPluginSettings) liegen in
/// Atlas.Plugin.Settings.Values, damit Module sie ohne Fachcode von Base lesen. Hier Laden und Speichern über
/// eine Ablage IAtlasSettingsStore (Atlas.Plugin.Settings.Contract.Store); SettingsIo macht daraus die Lese- und
/// Schreibfunktionen der Werte.
/// </remarks>
unit Atlas.Plugin.Settings.StoreIo;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.Contract.Store;

type
  /// <summary>Ablage für Einstellungen (Atlas.Plugin.Settings.Contract.Store).</summary>
  IAtlasSettingsStore = Atlas.Plugin.Settings.Contract.Store.IAtlasSettingsStore;
  /// <summary>Ablage, die gespeicherte Namen kennt und entfernen kann (Atlas.Plugin.Settings.Contract.Store).</summary>
  IAtlasSettingsNames = Atlas.Plugin.Settings.Contract.Store.IAtlasSettingsNames;
  /// <summary>Werte der Plugin-Einstellungen (Atlas.Plugin.Settings.Values).</summary>
  TAtlasPluginSettings = Atlas.Plugin.Settings.Values.TAtlasPluginSettings;

  /// <summary>Laden und Speichern der Plugin-Einstellungen über eine Ablage von Base.</summary>
  TAtlasPluginSettingsStoreHelper = record helper for TAtlasPluginSettings
  public
    /// <summary>Vorgaben, dann die Werte aus AStore, in ihre Grenzen gebracht.</summary>
    procedure Load(const AStore: IAtlasSettingsStore);
    /// <summary>Werte in ihre Grenzen bringen und nach AStore schreiben.</summary>
    procedure Save(const AStore: IAtlasSettingsStore);
  end;

/// <summary>Lese- und Schreibfunktionen, die an AStore weitergehen.</summary>
function SettingsIo(const AStore: IAtlasSettingsStore): TAtlasSettingsIo;

implementation

function SettingsIo(const AStore: IAtlasSettingsStore): TAtlasSettingsIo;
var
  mStore: IAtlasSettingsStore;
begin
  mStore := AStore;
  Result.ReadInteger :=
    function(const AName: string; ADefault: Integer): Integer
    begin
      Result := mStore.ReadInteger(AName, ADefault);
    end;
  Result.WriteInteger :=
    procedure(const AName: string; AValue: Integer)
    begin
      mStore.WriteInteger(AName, AValue);
    end;
  Result.ReadString :=
    function(const AName, ADefault: string): string
    begin
      Result := mStore.ReadString(AName, ADefault);
    end;
  Result.WriteString :=
    procedure(const AName, AValue: string)
    begin
      mStore.WriteString(AName, AValue);
    end;
end;

{ TAtlasPluginSettingsStoreHelper }

procedure TAtlasPluginSettingsStoreHelper.Load(const AStore: IAtlasSettingsStore);
begin
  LoadFrom(SettingsIo(AStore));
end;

procedure TAtlasPluginSettingsStoreHelper.Save(const AStore: IAtlasSettingsStore);
begin
  SaveTo(SettingsIo(AStore));
end;

end.
